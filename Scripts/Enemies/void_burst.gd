extends Node2D
class_name VoidBurst


@export var damage: int = 15
@export var knockback: float = 400.0
@export var start_radius: float = 60.0
@export var max_radius: float = 900.0
## Seconds the ring takes to grow from start radius to maxradius.
@export var expand_time: float = 1.4
## Width of the wall in pixels. The hit zone is exactly as wide as what you see.
@export var thickness: float = 20.0
@export var color: Color = Color(0.75, 0.35, 1.0)
#color of the ring itself

#I set no glow to the ring so we are going to have to do that later.

## This is set by Sol Helios when he spawns the ring.
## Inted to be the target of the ring's damage, usually the player.
## The ring will only hit this target once, and it will look at the target's dash state.
var target: Node2D

var radius: float
var previous_radius: float
var has_hit: bool = false


func _ready() -> void:
	radius = start_radius
	previous_radius = start_radius

	var tween := create_tween()
	# Linear growth keeps the dodge timing predictable for the player.
	tween.tween_property(self, "radius", max_radius, expand_time)
	# Fade out over the last 30% while it keeps growing.
	tween.parallel().tween_property(self, "modulate:a", 0.0, expand_time * 0.3).set_delay(expand_time * 0.7)
	tween.tween_callback(queue_free)


func _physics_process(_delta: float) -> void:
	_check_hit()
	previous_radius = radius
	queue_redraw()


func _check_hit() -> void:
	if has_hit or not is_instance_valid(target):
		return
	if target.has_method("is_dashing") and target.is_dashing():
		return

	var dist := global_position.distance_to(target.global_position)
	var half := thickness / 2.0
	# Check the whole band the wall swept through since last frame, not just where
	# it is now, so a fast ring can't skip over the player between two frames.
	if dist >= previous_radius - half and dist <= radius + half:
		has_hit = true
		target.take_damage(damage, global_position, knockback)


func _draw() -> void:
	var points := 128
	# Soft glow behind the wall/ring, then the solid wall itself.
	var glow := Color(color, color.a * 0.3)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, points, glow, thickness * 2.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, points, color, thickness, true)
