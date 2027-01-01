extends Node

@export var player: Node2D
@export var boss: Node2D
@export var light: DirectionalLight2D

@export var move_goal := 1.0               # seconds of walking before step 1 is ROAR
@export var boss_reached_distance := 250.0

@onready var boss_fight: Node = $"Boss Fight"
@onready var roar_timer: Timer = $Timer

enum Step { MOVE, ATTACK, CLEAR, DASH, ROAR, DONE }

var step := Step.MOVE
var moved := 0.0
var label := Label.new()
var arrows := Node2D.new()

func _ready() -> void:
	# On-screen instruction text
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 30
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)

	# Arrows are drawn in code, so no art is needed
	arrows.z_index = 100
	arrows.draw.connect(_draw_arrows)
	add_child(arrows)

	#player.set("dash_unlocked", true)
	_set_step(Step.MOVE)

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
		
	match step:
		Step.MOVE:
			if Input.get_vector("left", "right", "up", "down") != Vector2.ZERO:
				moved += delta
			if moved >= move_goal:
				_set_step(Step.ATTACK)
		Step.ATTACK:
			if _enemies().is_empty() or _any_enemy_hurt():
				_set_step(Step.CLEAR)
		Step.CLEAR:
			arrows.queue_redraw()
			
			if _enemies().is_empty():
				player.set("dash_unlocked", true)
				_set_step(Step.DASH)
		Step.DASH:
			if Input.is_action_just_pressed("dash"):
				_set_step(Step.ROAR)
		Step.ROAR:
			if light.energy > -0.2:
				light.energy -= 0.6 * delta
			else:
				boss.show()
				# The player may already be standing in his area
				boss.try_start_fight()
				boss_fight.roar(boss.global_position)
				
				_set_step(Step.DONE)

func _set_step(new_step: Step) -> void:
	step = new_step
	
	match step:
		Step.MOVE:
			label.text = "Use WASD or the arrow keys to move"
		Step.ATTACK:
			label.text = "Walk up to an enemy and press SPACE to attack"
		Step.CLEAR:
			label.text = "Follow the arrows and defeat all the enemies!"
		Step.DASH:
			label.text = "Dash unlocked! Press X to dash."
		Step.ROAR:
			label.queue_free()
		Step.DONE:
			pass
		
func _enemies() -> Array:
	return get_tree().get_nodes_in_group("basic_enemies").filter(
		func(e): return not e.is_queued_for_deletion())

func _any_enemy_hurt() -> bool:
	return _enemies().any(func(e): return e.health < e.MAX_HEALTH)

func _draw_arrows() -> void:
	if step == Step.CLEAR:
		for enemy in _enemies():
			_draw_arrow(enemy.global_position, Color.YELLOW)

func _draw_arrow(target: Vector2, color: Color) -> void:
	var center := player.global_position + Vector2(0.0, -21.5)  # your player's origin is at its feet
	var offset := target - center
	if offset.length() < 100.0:
		return  # already close, no arrow needed
	var direction := offset.normalized()
	var side := direction.orthogonal() * 12.0
	var tip := center + direction * 80.0
	var back := tip - direction * 24.0
	arrows.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), color)
