extends CharacterBody2D

signal died

@export var SPEED: float = 400.0
@export var MAX_HEALTH: int = 30
const SORT_FEET_OFFSET: float = 21.5

var health: int = MainMaps.save_game.player_stats.health
var last_direction: Vector2 = MainMaps.save_game.player_stats.last_direction
var strength: int = MainMaps.save_game.player_stats.strength
var enemy = MainMaps.save_game.player_stats.enemy
var is_dead: bool = MainMaps.save_game.player_stats.is_dead

@export var DASH_SPEED: float = 1200.0
@export var DASH_TIME: float = 0.15
@export var DASH_COOLDOWN: float = 1
var dash_unlocked: bool = false
var dash_time_left: float = 0.0
var dash_cooldown_left: float = 0.0

var hitbox_offset: Vector2
var is_attacking: bool = false
var allow_attack: bool = true

## Attacks like Sol's peck are parried if they land within this many seconds of pressing attack.
@export var PARRY_WINDOW: float = 0.25
var parry_time_left: float = 0.0

@export var FRICTION: float = 400.0
var is_knocked_back: bool = false

@onready var hitbox: Area2D = $Hitbox
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: Node2D = $Healthbar
@onready var attack_timer: Timer = $Timer

func _ready() -> void:
	# The player's root now sits at the feet for correct tree sorting.
	# Convert the scene's feet-relative hitbox position back to body-center offsets.
	hitbox_offset = hitbox.position + Vector2(0.0, SORT_FEET_OFFSET)
	
	go_to_position(MainMaps.last_checkpoint)
	
	update_hitbox_offset()
	
	health_bar.update_health_bar(health, MAX_HEALTH)

func _physics_process(delta: float) -> void:
	#print("FPS %d" % Engine.get_frames_per_second())

	if is_dead:
		velocity = Vector2.ZERO
		die()
		return
		
	if Input.is_action_just_pressed("Save Game"):
		MainMaps.save_game.player_stats.update_save(MAX_HEALTH, health, last_direction, strength, enemy, is_dead)
	
	dash_cooldown_left -= delta
	parry_time_left -= delta
	if dash_unlocked and not is_attacking and not is_knocked_back and dash_cooldown_left <= 0.0 and Input.is_action_just_pressed("dash"):
		dash_time_left = DASH_TIME
		dash_cooldown_left = DASH_COOLDOWN

	if dash_time_left > 0.0:
		dash_time_left -= delta
		velocity = last_direction.normalized() * DASH_SPEED
		animation("walk", last_direction)
		move_and_slide()
		return
	
	if Input.is_action_just_pressed("attack") and allow_attack:
		attack()

	if is_attacking and not is_knocked_back:
		velocity = Vector2.ZERO
		return
			
	if is_knocked_back:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

		if velocity.length() < 250.0:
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
		velocity = direction * SPEED
		last_direction = direction
	else:
		velocity = Vector2.ZERO
	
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
	# Only a fresh swing opens the window, so mashing attack doesn't keep it open.
	if not is_attacking:
		parry_time_left = PARRY_WINDOW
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
	if body.has_method("take_damage"):
		enemy = body
	
func _on_animated_sprite_2d_animation_finished() -> void:
	if not is_attacking:
		return
	is_attacking = false

	if allow_attack:
		if is_instance_valid(enemy) and enemy.has_method("take_damage"):
			enemy.take_damage(strength, global_position)
			
		attack_timer.start(0.5)
		allow_attack = false
		
	return
	
func _on_timer_timeout():
	allow_attack = true
	attack_timer.stop()

func _on_hitbox_body_exited(body: Node2D) -> void:
	if enemy == body:
		enemy = null

func take_damage(damage: int, attacker_position: Vector2, applied_knockback: float) -> void:
	health -= damage
	health_bar.update_health_bar(maxi(health, 0), MAX_HEALTH)

	if is_dead:
		return
	elif health <= 0:
		is_dead = true
	else:
		var knockback_direction = (global_position - attacker_position).normalized()
		
		if knockback_direction == Vector2.ZERO:
			knockback_direction = Vector2.RIGHT
	
		velocity = knockback_direction * applied_knockback
		
		is_knocked_back = true
		update_hitbox_offset()

## Attacks like Sol's Void Burst ask this so a dash can pass through them.
func is_dashing() -> bool:
	return dash_time_left > 0.0

## Sol's peck asks this to see if it gets reflected.
func is_parrying() -> bool:
	return parry_time_left > 0.0

func go_to_position(pos: Vector2 = Vector2.ZERO):
	global_position = pos
		
func die():
	died.emit()
	
	go_to_position(MainMaps.last_checkpoint)
	health = MAX_HEALTH
	health_bar.update_health_bar(health, MAX_HEALTH)
	enemy = null
	is_dead = false
	
	MainMaps.save_game.player_stats.update_save(MAX_HEALTH, health, last_direction, strength, enemy, is_dead)
