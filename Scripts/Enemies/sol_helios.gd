extends CharacterBody2D
class_name Sol

enum SolState {
	IDLE,    # no player nearby
	CHASE,   # player inside Wander area, outside Attack area
	ATTACK,  # player inside Attack area
	FALLEN,  # staggered/stunned after taking several hits
	DEAD,
}

const MAX_HEALTH: int = 100
const FRICTION: float = 600.0

@export var speed: float = 150.0
@export var attack_damage: int = 10
@export var attack_cooldown: float = 1.5
## Knockback Bob applies to the player. player.gd ends knockback below 250, so keep it above that.
@export var player_knockback: float = 400.0
## Knockback Bob receives when hit.
@export var received_knockback: float = 300.0
## Bob staggers (FALLEN) every (number of) hits he survives.
@export var hits_per_stagger: int = 3
@export var fallen_duration: float = 1.5

var health: int = MAX_HEALTH
var current_state: SolState = SolState.IDLE
var player: Node2D = null
var in_range: bool = false
var can_attack: bool = true
var hits_taken: int = 0
var knockback: Vector2 = Vector2.ZERO

@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
#@onready var fallen_timer: Timer = $Fallen
#@onready var attack_timer: Timer = $Attack2


func _ready() -> void:
	animated_sprite_2d.play("idle")

func _physics_process(delta: float) -> void:
	if current_state == SolState.DEAD:
		return

	knockback = knockback.move_toward(Vector2.ZERO, FRICTION * delta)

	match current_state:
		SolState.IDLE, SolState.FALLEN:
			velocity = knockback
		SolState.CHASE:
			velocity = _direction_to_player() * speed + knockback
		SolState.ATTACK:
			velocity = knockback
			if can_attack:
				_attack()

	move_and_slide()
	_update_animation()


#-----------------------------------------------
# Combat
#-----------------------------------------------

func _attack() -> void:
	if not is_instance_valid(player):
		return
	player.take_damage(attack_damage, global_position, player_knockback)
	can_attack = false
	#attack_timer.start(attack_cooldown)

func take_damage(damage: int, attacker_position: Vector2) -> void:
	if current_state == SolState.DEAD:
		return

	health -= damage
	health_bar.update_health_bar(maxi(health, 0), MAX_HEALTH)

	if health <= 0:
		die()
		return

	var knockback_direction := attacker_position.direction_to(global_position)
	if knockback_direction == Vector2.ZERO:
		knockback_direction = Vector2.RIGHT
	knockback = knockback_direction * received_knockback

	hits_taken += 1
	if hits_taken % hits_per_stagger == 0:
		fallen()


func fallen() -> void:
	current_state = SolState.FALLEN
	#fallen_timer.start(fallen_duration)


func die() -> void:
	current_state = SolState.DEAD
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	#fallen_timer.stop()
	#attack_timer.stop()
	$hitbox.set_deferred("disabled", true)
	$Attack.set_deferred("monitoring", false)
	$Wander.set_deferred("monitoring", false)
	health_bar.hide()
	animated_sprite_2d.play("death")
	# Bob's corpse stays in the level. Add `queue_free()` after this await to remove him instead.
	await animated_sprite_2d.animation_finished


#-----------------------------------------------
# Helpers
#-----------------------------------------------

## Picks the right state from what Bob currently knows about the player.
## Never leaves FALLEN or DEAD; those end on their own.
func _update_state() -> void:
	var player_inside: Node2D = _check_overlaps()
	if player_inside != null:
		current_state = SolState.ATTACK
		return
	
	if current_state == SolState.DEAD or current_state == SolState.FALLEN:
		return
	if not is_instance_valid(player):
		current_state = SolState.IDLE
	else:
		current_state = SolState.CHASE


func _direction_to_player() -> Vector2:
	if not is_instance_valid(player):
		return Vector2.ZERO
	return global_position.direction_to(player.global_position)


func _update_animation() -> void:
	if current_state == SolState.CHASE:
		animated_sprite_2d.play("run")
	else:
		animated_sprite_2d.play("idle")

	var facing := _direction_to_player().x
	if facing != 0.0:
		animated_sprite_2d.flip_h = facing < 0.0


func _is_player(body: Node2D) -> bool:
	return body.name == "player"


#-----------------------------------------------
# Signal Callbacks
#-----------------------------------------------

func _on_wander_body_entered(body: Node2D) -> void:
	if _is_player(body):
		player = body
		_update_state()


func _on_wander_body_exited(body: Node2D) -> void:
	if body == player:
		player = null
		in_range = false
		_update_state()


func _on_attack_body_entered(body: Node2D) -> void:
	if _is_player(body):
		player = body
		in_range = true
		_update_state()


func _on_attack_body_exited(body: Node2D) -> void:
	if _is_player(body):
		in_range = false
		_update_state()

# Check if the player is inside of our attack area
func _check_overlaps() -> Node2D:
	var overlapping: Array[Node2D] = $Attack.get_overlapping_bodies()
	if overlapping.is_empty():
		return null
	for node: Node2D in overlapping:
		if node.name == "player":
			return node
	
	return null

func _on_fallen_timeout() -> void:
	if current_state != SolState.FALLEN:
		return
	current_state = SolState.IDLE
	_update_state()

func _on_attack_2_timeout() -> void:
	can_attack = true
