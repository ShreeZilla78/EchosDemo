extends CharacterBody2D

@export var is_boss = false

const SPEED = 100.0
const MAX_HEALTH = 20

var target = null
var health = MAX_HEALTH
var is_alive = true
var strength = 5
var is_attacking: bool = false

var allow_attack: bool = true

const KNOCKBACK_FORCE: int = 400
const FRICTION: int = 400
var is_knocked_back: bool = false

const APPLIED_KNOCKBACK: int = 400

@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var timer: Timer = $Timer

func _ready() -> void:
	animated_sprite_2d.play("idle")
	
	if not is_boss:
		add_to_group("basic_enemies")

func _physics_process(delta: float) -> void:
	if not is_alive:
		velocity = Vector2.ZERO
		return
	
	# Apply knockback casued by player's attack
	if is_knocked_back:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

		if velocity.length() < 250.0:
			velocity = Vector2.ZERO
			is_knocked_back = false
	else:
		if is_instance_valid(target):
			var direction: Vector2 = (target.global_position - global_position).normalized()
			velocity = direction * SPEED
		else:
			velocity = Vector2.ZERO
			
	move_and_slide()
	
	# Attack player if inside of attack area
	var player_inside: Node2D = _check_overlaps()
	if player_inside != null:
		animated_sprite_2d.play("idle")
		
		if allow_attack:
			player_inside.take_damage(strength, global_position, APPLIED_KNOCKBACK)
			
			timer.start(0.5)
			allow_attack = false
			
		return
	
	# Play animations
	if velocity.length_squared() > 0.0:
		animated_sprite_2d.play("run")
		if velocity.x != 0.0:
			animated_sprite_2d.flip_h = velocity.x < 0.0
	else:
		animated_sprite_2d.play("idle")

func take_damage(amount: int, attacker_position: Vector2) -> void:
	if !is_alive:
		return
	health -= amount
	health_bar.update_health_bar(maxi(health, 0), MAX_HEALTH)
	if health <= 0:
		_die()
	else:
		var knockback_direction = (global_position - attacker_position).normalized()
		
		if knockback_direction == Vector2.ZERO:
			knockback_direction = Vector2.RIGHT
	
		velocity = knockback_direction * KNOCKBACK_FORCE
		
		is_knocked_back = true

func _die() -> void:
	remove_from_group("basic_enemies")
	
	is_alive = false
	velocity = Vector2.ZERO
	
	$hitbox.set_deferred("disabled", true)
	$Wander/CollisionShape2D.set_deferred("disabled", true)
	
	animated_sprite_2d.play("death")
	await animated_sprite_2d.animation_finished
	
	queue_free()

func _on_wander_body_entered(body: Node2D) -> void:
	# target = body
	if body.name == "player":
		target = body
	
func _on_wander_body_exited(body: Node2D) -> void:
	if body.name == "player":
		target = null
		
func _on_timer_timeout():
	allow_attack = true
	timer.stop()

# Check if the player is inside of our attack area
func _check_overlaps() -> Node2D:
	var overlapping: Array[Node2D] = $Attack_Area.get_overlapping_bodies()
	if overlapping.is_empty():
		return null
	for node: Node2D in overlapping:
		if node.name == "player":
			return node
	
	return null
