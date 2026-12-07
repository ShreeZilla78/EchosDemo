extends Node2D


# Called when the node enters the scene tree for the first time.
@onready var health_bar: Sprite2D = $Healthbar
@onready var default_width = health_bar.region_rect.size.x
@onready var default_height = health_bar.region_rect.size.y

func update_health_bar(new_health: int, max_health: int) -> void:
	#resize the health bar
	var new_width = (float(new_health) / max_health) * default_width
	health_bar.region_rect = Rect2(0,0, new_width, default_height)
