extends Node2D
class_name BossArena

## Locks the player in a circle around the boss and zooms the camera out to show all of it.
## The boss calls close() when the fight starts and open() when it ends.

## Emitted if the player somehow ends up outside while the arena is closed.
signal player_escaped
## Emitted when the view is back on the player's own camera.
signal camera_restored

## Keep this bigger than the boss's Attack_Area (720), so the wall rises behind the player.
@export var radius: float = 880.0
@export var camera_zoom: float = 0.6
## Where the camera centres during the fight, relative to the boss.
@export var camera_offset: Vector2 = Vector2(0, 312)
@export var zoom_out_time: float = 1.2
@export var zoom_in_time: float = 1.0
## How long the camera stays on the arena after the boss is beaten.
@export var victory_hold: float = 1.0

@export_group("Barrier Look")
@export var wall_color: Color = Color(1.0, 0.75, 0.2)
@export var wall_height: float = 70.0

const SEGMENTS := 96
## The trees already close off the top, so the glow is only drawn below this height.
const GLOW_TOP := 190.0

var is_closed: bool = false
var player: Node2D
var player_camera: Camera2D
var camera: Camera2D
var wall_shape: CollisionPolygon2D

## 0 = normal player camera, 1 = the whole arena in view.
var blend: float = 0.0
var wall_rise: float = 0.0
var camera_tween: Tween
var wall_tween: Tween


func _ready() -> void:
	# Ignore the boss's own draw order so the glow sits on top of the ground and the player.
	z_index = 2
	# Glows at full brightness even when the level is dark
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = glow

	var points := PackedVector2Array()
	for i in SEGMENTS:
		points.append(Vector2.from_angle(TAU * i / SEGMENTS) * radius)

	var wall := StaticBody2D.new()
	wall_shape = CollisionPolygon2D.new()
	# Segments make a hollow ring. A solid polygon would push the player out.
	wall_shape.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	wall_shape.polygon = points
	wall_shape.disabled = true
	wall.add_child(wall_shape)
	add_child(wall)

	camera = Camera2D.new()
	camera.enabled = false
	camera.top_level = true
	add_child(camera)


func _process(_delta: float) -> void:
	if camera.enabled:
		_update_camera()
	if wall_rise > 0.0:
		queue_redraw()


func _physics_process(_delta: float) -> void:
	if is_closed and is_instance_valid(player):
		if global_position.distance_to(player.global_position) > radius + 60.0:
			player_escaped.emit()


func close(target: Node2D) -> void:
	if is_closed:
		return
	is_closed = true
	player = target
	# Deferred because this can run from a physics callback
	wall_shape.set_deferred("disabled", false)
	_animate_wall(1.0)

	if player_camera == null:
		player_camera = target.get_node_or_null("Camera2D")
	if player_camera == null:
		return
	if not camera.enabled:
		blend = 0.0
		# A screen shake may be running, so don't leave the player's camera off-centre
		player_camera.offset = Vector2.ZERO
		_update_camera()
		camera.enabled = true
		camera.make_current()
	_animate_camera(1.0, zoom_out_time)


## instant skips the camera pan, for when the player respawns far away.
func open(instant: bool = false) -> void:
	if not is_closed:
		return
	is_closed = false
	wall_shape.set_deferred("disabled", true)
	_animate_wall(0.0)

	if not camera.enabled:
		return
	if instant:
		if camera_tween:
			camera_tween.kill()
		_restore_player_camera()
	else:
		_animate_camera(0.0, zoom_in_time, victory_hold)
		camera_tween.tween_callback(_restore_player_camera)


func _restore_player_camera() -> void:
	blend = 0.0
	camera.offset = Vector2.ZERO
	camera.enabled = false
	if is_instance_valid(player_camera):
		player_camera.make_current()
	camera_restored.emit()


func _update_camera() -> void:
	if not is_instance_valid(player_camera):
		return
	camera.global_position = player_camera.global_position.lerp(global_position + camera_offset, blend)
	camera.zoom = player_camera.zoom.lerp(Vector2.ONE * camera_zoom, blend)


func _animate_camera(to: float, time: float, delay: float = 0.0) -> void:
	if camera_tween:
		camera_tween.kill()
	camera_tween = create_tween()
	camera_tween.tween_property(self, "blend", to, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(delay)


func _animate_wall(to: float) -> void:
	if wall_tween:
		wall_tween.kill()
	wall_tween = create_tween()
	wall_tween.tween_property(self, "wall_rise", to, 0.6) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# One last redraw so nothing is left on screen
	wall_tween.tween_callback(queue_redraw)


## A wall of light: bright at the ground and fading out upwards.
func _draw() -> void:
	if wall_rise <= 0.0:
		return
	var time := Time.get_ticks_msec() / 1000.0
	var clear := Color(wall_color, 0.0)
	for i in SEGMENTS:
		var a := Vector2.from_angle(TAU * i / SEGMENTS) * radius
		var b := Vector2.from_angle(TAU * (i + 1) / SEGMENTS) * radius
		if minf(a.y, b.y) < GLOW_TOP:
			continue
		# Uneven heights that shimmer, like flames
		var height := wall_height * wall_rise * (0.75 + 0.25 * sin(time * 3.0 + i * 1.7))
		# A nearly flat shape can't be drawn
		if height < 1.0:
			continue
		var up := Vector2(0, -height)
		var base := Color(wall_color, 0.65 * wall_rise)
		draw_polygon(PackedVector2Array([a, b, b + up, a + up]), PackedColorArray([base, base, clear, clear]))
		draw_line(a, b, Color(1.0, 0.95, 0.7, wall_rise), 5.0)
