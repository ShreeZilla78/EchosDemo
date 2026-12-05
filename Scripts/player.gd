extends CharacterBody2D

const SPEED: float = 201.0
const MAX_HEALTH: int = 30
const SORT_FEET_OFFSET: float = 21.5
<<<<<<< HEAD
=======
const KNOCKBACK_FORCE: float = 85.0
>>>>>>> 41a3299812eae4c4aa7496303684763522ddbb94

var health: int = MAX_HEALTH
var last_direction: Vector2 = Vector2.RIGHT
var is_attacking: bool = false
var hitbox_offset: Vector2
var strength: int = 8
var enemy = null
var is_dead: bool = false

const KNOCKBACK_FORCE: float = 400.0
const FRICTION: float = 400.0
var is_knocked_back: bool = false

@onready var hitbox: Area2D = $Hitbox
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: Node2D = $Healthbar

func _ready() -> void:
	# The player's root now sits at the feet for correct tree sorting.
	# Convert the scene's feet-relative hitbox position back to body-center offsets.
	hitbox_offset = hitbox.position + Vector2(0.0, SORT_FEET_OFFSET)
<<<<<<< HEAD
=======
	update_hitbox_offset()


func _physics_process(_delta: float) -> void:
	#hitbox.monitoring = false
	if is_dead:
		velocity = Vector2.ZERO
		return
	
	if Input.is_action_just_pressed("attack") and not is_attacking:
		attack()

	if is_attacking:
		velocity = Vector2.ZERO
		return

	_process_movement()
	process_animation()
	move_and_slide()



func _process_movement() -> void:
	var direction := Input.get_vector("left", "right", "up", "down")
	
	velocity = direction * SPEED

	if direction != Vector2.ZERO:
		velocity = direction * SPEED
		last_direction = direction
	else:
		velocity = Vector2.ZERO

	
>>>>>>> 41a3299812eae4c4aa7496303684763522ddbb94
	update_hitbox_offset()


func _physics_process(delta: float) -> void:
	#hitbox.monitoring = false
	if is_dead:
		velocity = Vector2.ZERO
		return
	
	if Input.is_action_just_pressed("attack") and not is_attacking:
		attack()

	if is_attacking and not is_knocked_back:
		velocity = Vector2.ZERO
		return
		
	if is_knocked_back:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

		if velocity.length() < 150.0:
			velocity = Vector2.ZERO
			is_knocked_back = false
	else:
		_process_movement()

	process_animation()
	move_and_slide()

func _process_movement() -> void:
	var direction := Input.get_vector("left", "right", "up", "down")
	velocity = direction * SPEED

	if direction != Vector2.ZERO:
		last_direction = direction

	update_hitbox_offset()

func process_animation() -> void:
	if is_attacking:
		animation("Attack", last_direction)
		return
	if velocity != Vector2.ZERO:
		animation("walk", last_direction)
	else:
		animation("idle", last_direction)

func animation(prefix: String, dir: Vector2) -> void:
	if dir.x != 0:
		animated_sprite_2d.flip_h = dir.x < 0
		animated_sprite_2d.play(prefix + "-Right")
	elif dir.y != 0:
		animated_sprite_2d.play(prefix + "-North" if dir.y < 0 else prefix + "-South")

# ----------------------------------------------
# Attack functions
#-----------------------------------------------

func attack() -> void:
	is_attacking = true
	#hitbox.monitoring = true
	
	animation("Attack", last_direction)
	#put the name of the animation as attack

# Hitbox functions
func update_hitbox_offset() -> void:
	var center_to_feet := Vector2(0.0, -SORT_FEET_OFFSET)
	var offset_from_body_center: Vector2
	if absf(last_direction.x) >= absf(last_direction.y):
		offset_from_body_center = Vector2(signf(last_direction.x) * hitbox_offset.x, hitbox_offset.y)
	elif last_direction.y < 0.0:
		offset_from_body_center = Vector2(hitbox_offset.y, -hitbox_offset.x)
	else:
		offset_from_body_center = Vector2(-hitbox_offset.y, hitbox_offset.x)
	hitbox.position = offset_from_body_center + center_to_feet

func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.name.begins_with("Termite"):
		enemy = body

func _on_animated_sprite_2d_animation_finished() -> void:
	if not is_attacking:
		return
	is_attacking = false
	if is_instance_valid(enemy) and enemy.name.begins_with("Termite"):
		enemy.take_damage(strength, global_position)
<<<<<<< HEAD
	
	enemy = null
=======
	enemy = null


func _on_hitbox_body_exited(body: Node2D) -> void:
	if enemy == body:
		enemy = null
>>>>>>> 41a3299812eae4c4aa7496303684763522ddbb94

func _on_hitbox_body_exited(body: Node2D) -> void:
	if enemy == body:
		enemy = null

func take_damage(damage: int, attacker_position: Vector2) -> void:
	health -= damage
	health_bar.update_health_bar(maxi(health, 0))

	if is_dead:
		return
	elif health <= 0:
		is_dead = true
	else:
		var knockback_direction = (global_position - attacker_position).normalized()
		
		if knockback_direction == Vector2.ZERO:
			knockback_direction = Vector2.RIGHT
	
		velocity = knockback_direction * KNOCKBACK_FORCE
		
		is_knocked_back = true
		update_hitbox_offset()
