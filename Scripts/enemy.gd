extends CharacterBody2D

const SPEED = 100.0
const KNOCKBACK_FORCE = 100.0

var target = null
var health = 20
var is_alive = true
var strength = 5
var is_attacking: bool = false

var allow_attack: bool = true

@onready var health_bar: Node2D = $Healthbar
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var timer: Timer = $Timer

func _ready() -> void:
	animated_sprite_2d.play("idle")

<<<<<<< HEAD
=======
func _ready() -> void:
	animated_sprite_2d.play("idle")


>>>>>>> 41a3299812eae4c4aa7496303684763522ddbb94
func _physics_process(_delta: float) -> void:
	if not is_alive:
		velocity = Vector2.ZERO
		return
	if is_instance_valid(target):
		var direction: Vector2 = (target.global_position - global_position).normalized()
		velocity = direction * SPEED
	else:
		velocity = Vector2.ZERO
	move_and_slide()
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
	health_bar.update_health_bar(maxi(health, 0))
	if health <= 0:
		_die()
	else:
		#knockback
		var knockback_direction = (position - attacker_position).normalized()
		var target_position = position + knockback_direction * KNOCKBACK_FORCE

		var tween = create_tween()
		tween.set_ease(Tween.EASE_OUT)
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(self, "position", target_position, 0.1)

func _die() -> void:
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
		# animated_sprite_2d.play("Idle")

<<<<<<< HEAD
=======

>>>>>>> 41a3299812eae4c4aa7496303684763522ddbb94
func _on_attack_area_body_entered(body: Node2D) -> void:
	if body.name == "player":
		if not is_alive:
			return
		
		if allow_attack:
			body.take_damage(strength, position)
			
			timer.start(0.5)
			allow_attack = false

# Check if timer ended
func _on_timer_timeout():
	allow_attack = true
	timer.stop()
