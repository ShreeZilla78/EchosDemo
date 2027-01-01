extends CanvasLayer
class_name BossHealthBar

## Boss bar at the top of the screen, styled after Minecraft Dungeons:
## the name in chunky white letters above a wide, dark-framed red bar.

## How long the pale "damage just taken" part waits before it drains.
@export var chip_delay: float = 0.35
@export var chip_time: float = 0.4

@onready var root: Control = $Root
@onready var name_label: Label = $Root/Name
@onready var fill: TextureProgressBar = $Root/Fill
@onready var chip: TextureProgressBar = $Root/Chip

var chip_tween: Tween
var fade_tween: Tween


func _ready() -> void:
	hide()


func show_boss(boss_name: String, health: int, max_health: int) -> void:
	name_label.text = boss_name
	fill.max_value = max_health
	chip.max_value = max_health
	chip.value = 0
	fill.value = 0
	if chip_tween:
		chip_tween.kill()
	# Fills up from empty as the fight starts
	chip_tween = create_tween()
	chip_tween.tween_property(fill, "value", health, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	chip_tween.tween_callback(chip.set_value.bind(health))

	root.modulate.a = 0.0
	show()
	_fade(1.0, 0.3)


func set_health(health: int) -> void:
	# Keep the pale part where the red was before this hit
	chip.value = maxf(chip.value, fill.value)
	fill.value = health
	if chip_tween:
		chip_tween.kill()
	chip_tween = create_tween()
	chip_tween.tween_interval(chip_delay)
	chip_tween.tween_property(chip, "value", health, chip_time)


## delay leaves the empty bar up for a moment after the boss dies.
func hide_boss(delay: float = 0.0) -> void:
	_fade(0.0, 0.4, delay)
	fade_tween.tween_callback(hide)


func _fade(alpha: float, time: float, delay: float = 0.0) -> void:
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_property(root, "modulate:a", alpha, time).set_delay(delay)
