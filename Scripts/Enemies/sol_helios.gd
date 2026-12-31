extends CharacterBody2D
class_name Sol

## Sol Helios is a stationary boss: he never moves and is never knocked back.

enum SolState {
	IDLE,    # player not in attack range
	ATTACK,  # player inside Attack area
	FALLEN,  # staggered/stunned after taking several hits
	DEAD,
}

enum BossAttack {
	VOID_BURST,
	PECK,
}

const MAX_HEALTH: int = 100
## Must match the animation's name in the AnimatedSprite2D's SpriteFrames.
const VOID_BURST_ANIM: StringName = &"attack_voidBurst"

@export var attack_damage: int = 10
@export var attack_cooldown: float = 1.5
## Knockback Sol applies to the player. player.gd ends knockback below 250, so keep it above that.
@export var player_knockback: float = 400.0
## Sol staggers (FALLEN) every (number of) hits he survives.
@export var hits_per_stagger: int = 3
@export var fallen_duration: float = 1.5

@export_group("Attack Pattern")
## The Boss runs these attacks in the order, then starts over.
@export var attack_pattern: Array[BossAttack] = [BossAttack.VOID_BURST, BossAttack.PECK, BossAttack.VOID_BURST, BossAttack.VOID_BURST, BossAttack.PECK]
## Sol rests a random time between these two values after each attack.
@export var rest_time_min: float = 0.8
@export var rest_time_max: float = 3.8

## This just preloads the void burst scene so it can be instantiated when needed.
## it just makes it so that everything is already ready and can be spawned immediately when needed.
@export_group("Void Burst")
const VOID_BURST_SCENE: PackedScene = preload("res://Scenes/void_burst.tscn")
## The shockwave spawns when this frame of the void burst animation ends.
## It can't be the animation's last frame, because the next frame triggers the spawn.
@export var void_burst_frame: int = 18

var health: int = MAX_HEALTH
var current_state: SolState = SolState.IDLE
var player: Node2D = null
var can_attack: bool = true
var hits_taken: int = 0

## Just sets the entity that Sol will target during the fight. This is usually the player, but can be any Node2D that Sol should focus on.
var fight_target: Node2D = null
var pattern_index: int = 0

@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
## Optional: add an Area2D named "Attack" to the scene so Sol can hit the player.
@onready var attack_area: Area2D = $Attack_Area

var fallen_timer: Timer
var attack_timer: Timer
var pattern_timer: Timer


func _ready() -> void:
	fallen_timer = _make_timer(_on_fallen_timeout)
	attack_timer = _make_timer(_on_attack_timer_timeout)
	pattern_timer = _make_timer(_on_pattern_timer_timeout)

	# frame_changed is already connected in sol_helios.tscn.
	animated_sprite_2d.animation_finished.connect(_on_animated_sprite_2d_animation_finished)

	if attack_area:
		attack_area.body_entered.connect(_on_attack_body_entered)
		attack_area.body_exited.connect(_on_attack_body_exited)
	else:
		push_warning("Sol Helios has no 'Attack' Area2D, so he cannot attack the player.")

	_play("idle")


func _physics_process(_delta: float) -> void:
	_update_facing()

#-----------------------------------------------
# Combat
#-----------------------------------------------

func _attack() -> void:
	if not is_instance_valid(player):
		return
	player.take_damage(attack_damage, global_position, player_knockback)
	can_attack = false
	attack_timer.start(attack_cooldown)


#-----------------------------------------------
# Attack Pattern
#-----------------------------------------------

## Call this when the boss fight begins (the tutorial does it after the roar).

## Starts the fight and sets the target to the player.
func start_fight(target: Node2D) -> void:
	fight_target = target
	pattern_index = 0
	if target.has_signal("died") and not target.is_connected("died", end_fight):
		target.connect("died", end_fight)
	_schedule_next_attack()

func end_fight() -> void:
	if current_state == SolState.DEAD:
		return
	fight_target = null
	player = null
	current_state = SolState.IDLE

	# Cancel anything still waiting to happen
	pattern_timer.stop()
	fallen_timer.stop()
	attack_timer.stop()
	can_attack = true
	# Also stops a void burst that's partway through its animation
	_play("idle")

	# Reset Sol for the next attempt
	pattern_index = 0
	hits_taken = 0
	health = MAX_HEALTH
	health_bar.update_health_bar(health, MAX_HEALTH)

## Schedules the next attack to occur after a random rest period so that the boss isn't 
## repatitively predictable.
func _schedule_next_attack() -> void:
	if fight_target == null or current_state == SolState.DEAD:
		return
	pattern_timer.start(randf_range(rest_time_min, rest_time_max))


func _start_next_attack() -> void:
	if attack_pattern.is_empty():
		return
	var next: BossAttack = attack_pattern[pattern_index]
	pattern_index = (pattern_index + 1) % attack_pattern.size()

	match next:
		BossAttack.VOID_BURST:
			_void_burst()
		BossAttack.PECK:
			_peck()


func _void_burst() -> void:
	if animated_sprite_2d.sprite_frames.has_animation(VOID_BURST_ANIM):
		# The ring spawns when void_burst_frame ends (see the frame_changed callback).
		animated_sprite_2d.play(VOID_BURST_ANIM)
		print("burst fired")
	else:
		push_warning("Sol Helios has no '%s' animation, so the shockwave fires right away." % VOID_BURST_ANIM)
		_spawn_void_burst()
		_schedule_next_attack()


func _spawn_void_burst() -> void:
	var burst := VOID_BURST_SCENE.instantiate() as VoidBurst
	burst.target = fight_target
	# Add it to the level, not to Sol, so it lives on its own.
	get_parent().add_child(burst)
	# Centre the ring on Sol's feet (his hitbox) so it travels along the ground.
	burst.global_position = $hitbox.global_position

func _peck() -> void:
	var strike := PeckStrike.new()
	strike.target = fight_target
	# Add it to the level, like the void burst
	get_parent().add_child(strike)
	# Raise or lower this -40 until it starts at Sol's head
	strike.global_position = global_position + Vector2(0, -40)
	_schedule_next_attack()

## attacker_position is kept so the player's attack code can call this like any other enemy.
func take_damage(damage: int, _attacker_position: Vector2) -> void:
	if current_state == SolState.DEAD:
		return

	health -= damage
	health_bar.update_health_bar(maxi(health, 0), MAX_HEALTH)

	if health <= 0:
		die()
		return

	hits_taken += 1
	if hits_taken % hits_per_stagger == 0:
		fallen()


func fallen() -> void:
	current_state = SolState.FALLEN
	# A stagger interrupts whatever attack Sol was doing.
	pattern_timer.stop()
	## Amazing new feature that I discoved is that you can tell it to play a an animation 
	## only if it exists in the sprite frames, otherwise it falls back to "idle".
	_play("fallen" if animated_sprite_2d.sprite_frames.has_animation("fallen") else "idle")
	fallen_timer.start(fallen_duration)


func die() -> void:
	current_state = SolState.DEAD
	fallen_timer.stop()
	attack_timer.stop()
	pattern_timer.stop()
	$hitbox.set_deferred("disabled", true)
	if attack_area:
		attack_area.set_deferred("monitoring", false)
	health_bar.hide()
	if animated_sprite_2d.sprite_frames.has_animation("death"):
		animated_sprite_2d.play("death")
		await animated_sprite_2d.animation_finished
	# Sol's body stays in the level. Add `queue_free()` here to remove him instead.


#-----------------------------------------------
# Helpers
#-----------------------------------------------

## Picks ATTACK or IDLE from whether the player is in the Attack area.
## Never leaves FALLEN or DEAD; those end on their own.
func _update_state() -> void:
	if current_state == SolState.DEAD or current_state == SolState.FALLEN:
		return
	player = _check_overlaps()
	current_state = SolState.ATTACK if player != null else SolState.IDLE


## Sol doesn't move, but he still turns to face the player.
func _update_facing() -> void:
	if current_state == SolState.DEAD or not is_instance_valid(player):
		return
	var facing := player.global_position.x - global_position.x
	if facing != 0.0:
		animated_sprite_2d.flip_h = facing < 0.0


func _play(anim: StringName) -> void:
	if animated_sprite_2d.sprite_frames.has_animation(anim):
		animated_sprite_2d.play(anim)


func _make_timer(callback: Callable) -> Timer:
	var timer := Timer.new()
	timer.one_shot = true
	timer.timeout.connect(callback)
	add_child(timer)
	return timer

func _is_player(body: Node2D) -> bool:
	return body.name == "player"

## Returns the player if they're inside the Attack area, otherwise null.
func _check_overlaps() -> Node2D:
	if attack_area == null:
		return null
	for node: Node2D in attack_area.get_overlapping_bodies():
		if _is_player(node):
			return node
	return null

#-----------------------------------------------
# Signal Callbacks
#-----------------------------------------------

func _on_attack_body_entered(body: Node2D) -> void:
	if not _is_player(body):
		return
	_update_state()
	if fight_target == null and current_state != SolState.DEAD:
		print("fight started")
		start_fight(body)


func _on_attack_body_exited(body: Node2D) -> void:
	if _is_player(body):
		_update_state()


func _on_fallen_timeout() -> void:
	if current_state != SolState.FALLEN:
		return
	current_state = SolState.IDLE
	_update_state()
	_play("idle")
	_schedule_next_attack()


func _on_attack_timer_timeout() -> void:
	can_attack = true


func _on_pattern_timer_timeout() -> void:
	if current_state == SolState.FALLEN or current_state == SolState.DEAD:
		return
	_start_next_attack()


func _on_animated_sprite_2d_frame_changed() -> void:
	if current_state == SolState.DEAD:
		return
	# frame_changed fires when a frame starts, so void_burst_frame ends when the next one starts.
	if animated_sprite_2d.animation == VOID_BURST_ANIM and animated_sprite_2d.frame == void_burst_frame + 1:
		_spawn_void_burst()


func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite_2d.animation == VOID_BURST_ANIM:
		_play("idle")
		_schedule_next_attack()
