extends CharacterBody2D

class_name Bob
# Called when the node enters the scene tree for the first time.
const MAX_HEALTH: int = 100
const KNOCKBACK_FORCE: float = 120.0



var health: int = MAX_HEALTH
var is_dead: bool = false
var strength: int = 15
var charge_direction: Vector2 = Vector2.RIGHT
var is_attacking: bool = false
var player: Node2D = null
var in_range: bool = false
var SPEED: float = 200.0
var is_knocked_back: bool = false


var current_state: BobState = BobState.IDLE


@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D2
@onready var Fallen_timer: Timer = $Fallen
@onready var Attack_timer: Timer = $Attack2


# @export var state: BobState = BobState.IDLE
@export var attack_range: float = 50.0
@export var attack_cooldown: float = 1.5
@export var attack_damage: int = 10

func _ready() -> void:


	if not is_dead:
		animated_sprite_2d.play("idle")
	pass # Replace with function body.

enum BobState {
	IDLE,
	WANDER,
	ATTACK,
	DEAD,
	FALLEN,
	CHARGE_START,
	CHARGE_END,
}





# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	match current_state:
		BobState.IDLE:
			animated_sprite_2d.play("idle")
			SPEED = 150
			var rng = RandomNumberGenerator.new()
			var random_offset = Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
		BobState.ATTACK:
			if player != null and not is_dead and in_range and not is_attacking:
				player.take_damage(attack_damage, position, KNOCKBACK_FORCE)
				var direction: Vector2 = (player.global_position - global_position).normalized()
				charge_direction = direction
				velocity = direction * SPEED
				is_attacking = true
				# animated_sprite_2d.play("attack")
				Attack_timer.start(attack_cooldown)
				
			move_and_slide()
		BobState.WANDER:
			if player != null and not is_dead and not in_range:
				animated_sprite_2d.play("run")
				var direction: Vector2 = (player.global_position - global_position).normalized()
				charge_direction = direction
				velocity = direction * SPEED
				move_and_slide()

		BobState.FALLEN:
			velocity = Vector2.ZERO
			
		BobState.DEAD:
			die()
			

#-----------------------------------------------
# Attack Logic
#-----------------------------------------------

func take_damage(damage: int, attacker_position: Vector2) -> void:
	if is_dead:
		return

	health -= damage
	health_bar.update_health_bar(maxi(health, 0), MAX_HEALTH)

	if health <= 0:
		current_state = BobState.DEAD
	else:
		var knockback_direction = (global_position - attacker_position).normalized()

		if knockback_direction == Vector2.ZERO:
			knockback_direction = Vector2.RIGHT
	
		velocity = knockback_direction * KNOCKBACK_FORCE
		
		is_knocked_back = true

	if health % 3 == 0:
		fallen()
	


func _check_overlaps() -> Node2D:
	var overlapping: Array[Node2D] = $Attack_Area.get_overlapping_bodies()
	if overlapping.is_empty():
		return null
	for node: Node2D in overlapping:
		if node.name == "player":
			return node
	
	return null


func die() -> void:
	if is_dead:
		return
	is_dead = true
	animated_sprite_2d.play("death")
	velocity = Vector2.ZERO
	$hitbox.set_deferred("disabled", true)
	$Attack.set_deferred("monitoring", true)
	$Wander/CollisionShape2D.set_deferred("monitoring", true)
	await animated_sprite_2d.animation_finished
	health_bar.queue_free()

func fallen() -> void:
	current_state = BobState.FALLEN
	velocity = Vector2.ZERO
	Fallen_timer.start(1.5)


#-----------------------------------------------
# Signal Callbacks
#-----------------------------------------------


func _on_attack_body_entered(body: Node2D) -> void:
	if body.name == "player" and not is_dead:
		in_range = true
		current_state = BobState.ATTACK


func _on_wander_body_entered(body: Node2D) -> void:
	if body.name == "player" and not is_dead:
		player = body
		current_state = BobState.WANDER


func _on_attack_body_exited(body: Node2D) -> void:
	current_state = BobState.WANDER
	in_range = false

func _on_wander_body_exited(body: Node2D) -> void:
	player = null
	current_state = BobState.IDLE

func _on_fallen_timeout() -> void:
	current_state = BobState.ATTACK
	# allow_attack = true


func _on_attack_2_timeout() -> void:
	is_attacking = false
