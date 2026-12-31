extends Sprite2D
class_name PeckStrike

## Change this to wherever you put beak.png.
const BEAK: Texture2D = preload("res://Assets/Boss/The Sun BIrd/beak.png")
const STRIKE_SCALE := 4.5

@export var damage: int = 6
@export var knockback: float = 400.0
@export var hit_radius: float = 30.0

var target: Node2D
var origin: Vector2
var direction := Vector2.DOWN

func _ready() -> void:
	texture = BEAK
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 1
	hide()
	# Deferred so the boss can set our position first
	peck.call_deferred()

func peck() -> void:
	if not is_instance_valid(target):
		queue_free()
		return
	origin = global_position
	direction = origin.direction_to(target.global_position)
	rotation = direction.angle() - PI / 2.0  # the art points down

	global_position = origin - direction * 6.0
	scale = Vector2.ONE * 0.3
	modulate.a = 0.0
	show()

	var tween := create_tween()

	# Wind-up
	_move(tween, origin - direction * 4.0, 1.0, 0.35, Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.35)

	# Hold to warn the player
	tween.tween_interval(0.20)

	# Strike: the tip lands where the player was when the peck began
	var tip := target.global_position
	var half_length := BEAK.get_height() * STRIKE_SCALE / 2.0
	var end := tip - direction * half_length
	_move(tween, end, STRIKE_SCALE, 0.20, Tween.EASE_IN)

	# Impact
	tween.tween_callback(_hit.bind(tip))
	tween.tween_interval(0.15)

	# Fade
	_move(tween, end + direction * 15.0, 5.4, 0.30, Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.30)
	tween.tween_callback(queue_free)

func _move(tween: Tween, to: Vector2, size: float, time: float, ease_type: Tween.EaseType) -> void:
	tween.tween_property(self, "global_position", to, time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)
	tween.parallel().tween_property(self, "scale", Vector2.ONE * size, time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)

func _hit(tip: Vector2) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("is_dashing") and target.is_dashing():
		return
	if tip.distance_to(target.global_position) <= hit_radius:
		target.take_damage(damage, origin, knockback)
