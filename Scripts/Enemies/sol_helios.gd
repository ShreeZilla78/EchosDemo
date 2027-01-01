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

const MAX_HEALTH: int = 300
## Shown above the boss health bar.
const BOSS_NAME: String = "SOL HELIOS"
## Must match the animation's name in the AnimatedSprite2D's SpriteFrames.
const VOID_BURST_ANIM: StringName = &"attack_voidBurst"

@export var attack_damage: int = 10
@export var attack_cooldown: float = 1.5
## Knockback Sol applies to the player. player.gd ends knockback below 250, so keep it above that.
@export var player_knockback: float = 400.0
## Sol staggers (FALLEN) every (number of) hits he survives.
## Hits during a stagger don't count, so he can't be locked down.
@export var hits_per_stagger: int = 5
@export var fallen_duration: float = 1.5
## How long Sol takes to fade away when he dies.
@export var death_fade_time: float = 1.5

@export_group("Attack Pattern")
## The Boss runs these attacks in the order, then starts over.
@export var attack_pattern: Array[BossAttack] = [BossAttack.VOID_BURST, BossAttack.PECK, BossAttack.VOID_BURST, BossAttack.VOID_BURST, BossAttack.PECK]
## Sol rests a random time between these two values after each attack.
@export var rest_time_min: float = 0.8
@export var rest_time_max: float = 2.2

## Sol gets angrier each time his health passes a diamond on the health bar (2/3 and 1/3).
## Phase 1: single attacks. Phase 2: double pecks. Phase 3: double pecks and double rings.
@export_group("Phases")
## Rest times are multiplied by these in phases 1, 2 and 3.
@export var phase_rest_scale: Array[float] = [1.0, 0.75, 0.5]
@export var phase_light_colors: Array[Color] = [Color(1, 1, 0.784), Color(1, 0.72, 0.4), Color(1, 0.4, 0.3)]
@export var second_peck_delay: float = 0.9
## Keep this above the player's 1 second dash cooldown, or the second ring can't be dodged.
@export var second_ring_delay: float = 1.25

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
var phase: int = 1

@onready var health_bar: BossHealthBar = $BossHealthBar
@onready var arena: BossArena = $Arena
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
## Optional: add an Area2D named "Attack" to the scene so Sol can hit the player.
@onready var attack_area: Area2D = $Attack_Area
@onready var light: PointLight2D = $PointLight2D

var fallen_timer: Timer
var attack_timer: Timer
var pattern_timer: Timer
## Time the second hit of a double attack.
var second_peck_timer: Timer
var second_ring_timer: Timer


func _ready() -> void:
	fallen_timer = _make_timer(_on_fallen_timeout)
	attack_timer = _make_timer(_on_attack_timer_timeout)
	pattern_timer = _make_timer(_on_pattern_timer_timeout)
	second_peck_timer = _make_timer(_spawn_peck)
	second_ring_timer = _make_timer(_spawn_void_burst)

	# frame_changed is already connected in sol_helios.tscn.
	animated_sprite_2d.animation_finished.connect(_on_animated_sprite_2d_animation_finished)

	if attack_area:
		attack_area.body_entered.connect(_on_attack_body_entered)
		attack_area.body_exited.connect(_on_attack_body_exited)
	else:
		push_warning("Sol Helios has no 'Attack' Area2D, so he cannot attack the player.")

	arena.player_escaped.connect(end_fight)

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

## Starts the fight if Sol has been revealed and the player is in the Attack area.
## Called when the player walks in, and by the tutorial when Sol roars.
func try_start_fight() -> void:
	if not visible or fight_target != null or current_state == SolState.DEAD:
		return
	_update_state()
	if player != null:
		start_fight(player)

## Starts the fight and sets the target to the player.
func start_fight(target: Node2D) -> void:
	fight_target = target
	pattern_index = 0
	if target.has_signal("died") and not target.is_connected("died", end_fight):
		target.connect("died", end_fight)
	arena.close(target)
	health_bar.show_boss(BOSS_NAME, health, MAX_HEALTH)
	_schedule_next_attack()

func end_fight() -> void:
	if current_state == SolState.DEAD:
		return
	# The player respawns far away, so the camera jumps straight back instead of panning.
	arena.open(true)
	health_bar.hide_boss()
	fight_target = null
	player = null
	current_state = SolState.IDLE

	# Cancel anything still waiting to happen
	_cancel_attacks()
	_clear_projectiles()
	fallen_timer.stop()
	attack_timer.stop()
	can_attack = true
	# Also stops a void burst that's partway through its animation
	_play("idle")

	# Reset Sol for the next attempt
	pattern_index = 0
	hits_taken = 0
	health = MAX_HEALTH
	_set_phase(1)

## Schedules the next attack to occur after a random rest period so that the boss isn't 
## repatitively predictable.
func _schedule_next_attack() -> void:
	if fight_target == null or current_state == SolState.DEAD:
		return
	pattern_timer.start(randf_range(rest_time_min, rest_time_max) * phase_rest_scale[phase - 1])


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
	else:
		push_warning("Sol Helios has no '%s' animation, so the shockwave fires right away." % VOID_BURST_ANIM)
		_fire_void_burst()
		_schedule_next_attack()


## One ring, or two in the last phase.
func _fire_void_burst() -> void:
	_spawn_void_burst()
	if phase >= 3:
		second_ring_timer.start(second_ring_delay)


func _spawn_void_burst() -> void:
	var burst := VOID_BURST_SCENE.instantiate() as VoidBurst
	burst.target = fight_target
	burst.add_to_group("sol_attacks")
	# Add it to the level, not to Sol, so it lives on its own.
	get_parent().add_child(burst)
	# Centre the ring on Sol's feet (his hitbox) so it travels along the ground.
	burst.global_position = $hitbox.global_position

## One peck, or two from the second phase on.
func _peck() -> void:
	_spawn_peck()
	if phase >= 2:
		second_peck_timer.start(second_peck_delay)
	_schedule_next_attack()


func _spawn_peck() -> void:
	var strike := PeckStrike.new()
	strike.target = fight_target
	strike.source = self
	strike.add_to_group("sol_attacks")
	# Add it to the level, like the void burst
	get_parent().add_child(strike)
	# Raise or lower this -40 until it starts at Sol's head
	strike.global_position = global_position + Vector2(0, -40)

## attacker_position is kept so the player's attack code can call this like any other enemy.
func take_damage(damage: int, _attacker_position: Vector2) -> void:
	# He can only be hurt during the fight, so not before the roar reveals him.
	if current_state == SolState.DEAD or fight_target == null:
		return

	health -= damage
	health_bar.set_health(maxi(health, 0))

	if health <= 0:
		die()
		return

	_update_phase()

	if current_state == SolState.FALLEN:
		return
	hits_taken += 1
	if hits_taken % hits_per_stagger == 0:
		fallen()


func fallen() -> void:
	current_state = SolState.FALLEN
	# A stagger interrupts whatever attack Sol was doing.
	_cancel_attacks()
	## Amazing new feature that I discoved is that you can tell it to play a an animation 
	## only if it exists in the sprite frames, otherwise it falls back to "idle".
	_play("fallen" if animated_sprite_2d.sprite_frames.has_animation("fallen") else "idle")
	fallen_timer.start(fallen_duration)


func die() -> void:
	current_state = SolState.DEAD
	fallen_timer.stop()
	attack_timer.stop()
	_cancel_attacks()
	# So the player can't be killed by a leftover attack after winning
	_clear_projectiles()
	$hitbox.set_deferred("disabled", true)
	if attack_area:
		attack_area.set_deferred("monitoring", false)
	health_bar.hide_boss(1.5)
	arena.open()
	if animated_sprite_2d.sprite_frames.has_animation("death"):
		animated_sprite_2d.play("death")
		await animated_sprite_2d.animation_finished

	# Fade Sol and his light away
	var tween := create_tween()
	tween.tween_property(animated_sprite_2d, "modulate:a", 0.0, death_fade_time)
	tween.parallel().tween_property(light, "energy", 0.0, death_fade_time)
	await tween.finished

	# The arena camera and the health bar are Sol's children, so let them finish first.
	if arena.camera.enabled:
		await arena.camera_restored
	if health_bar.visible:
		await health_bar.visibility_changed
	queue_free()


#-----------------------------------------------
# Helpers
#-----------------------------------------------

## Moves to the phase that matches Sol's health.
func _update_phase() -> void:
	var new_phase := 1
	if health * 3 <= MAX_HEALTH:
		new_phase = 3
	elif health * 3 <= MAX_HEALTH * 2:
		new_phase = 2
	if new_phase != phase:
		_set_phase(new_phase)


## His light turns redder as he gets angrier.
func _set_phase(new_phase: int) -> void:
	phase = new_phase
	create_tween().tween_property(light, "color", phase_light_colors[phase - 1], 0.5)


## Stops every attack that hasn't spawned yet.
func _cancel_attacks() -> void:
	pattern_timer.stop()
	second_peck_timer.stop()
	second_ring_timer.stop()


## Removes rings and pecks that are already flying.
func _clear_projectiles() -> void:
	for attack in get_tree().get_nodes_in_group("sol_attacks"):
		attack.queue_free()


## Picks ATTACK or IDLE from whether the player is in the Attack area.
## Never leaves FALLEN or DEAD; those end on their own.
func _update_state() -> void:
	if current_state == SolState.DEAD or current_state == SolState.FALLEN:
		return
	player = _check_overlaps()
	current_state = SolState.ATTACK if player != null else SolState.IDLE


## Sol doesn't move, but he still turns to face the player.
func _update_facing() -> void:
	if current_state == SolState.DEAD or not is_instance_valid(fight_target):
		return
	var facing := fight_target.global_position.x - global_position.x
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
	try_start_fight()


## The arena keeps the player in, so stepping out of this area doesn't end the fight.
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
		_fire_void_burst()


func _on_animated_sprite_2d_animation_finished() -> void:
	if animated_sprite_2d.animation == VOID_BURST_ANIM:
		_play("idle")
		_schedule_next_attack()
