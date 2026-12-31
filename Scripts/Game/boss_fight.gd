extends Node

var flash: TextureRect
var flash_texture: GradientTexture2D

func _ready() -> void:
	# Gradient that fades from bright (left) to transparent (right)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 0.9, 0.7, 0.9), Color(1, 0.9, 0.7, 0)])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(1, 0)

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	flash = TextureRect.new()
	flash.texture = texture
	flash.material = mat
	flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	layer.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_texture = texture

func roar(boss_position: Vector2) -> void:
	# Convert the boss's world position to a position on screen
	var screen_pos := get_viewport().get_canvas_transform() * boss_position
	var center := get_viewport().get_visible_rect().size / 2.0
	var dir := (screen_pos - center).normalized()

	if dir == Vector2.ZERO:
		dir = Vector2.UP

	# Stretch so the gradient starts at a screen edge or corner
	dir /= maxf(absf(dir.x), absf(dir.y))

	flash_texture.fill_from = Vector2(0.5, 0.5) + dir * 0.5
	flash_texture.fill_to = Vector2(0.5, 0.5) - dir * 0.5

	var flash_tween := create_tween()
	flash_tween.tween_property(flash, "modulate:a", 1.0, 0.05)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.5)

	var shake_tween := create_tween()
	shake_tween.tween_method(_shake, 8.0, 0.0, 2.5)

func _shake(strength: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera:
		camera.offset = Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength))
