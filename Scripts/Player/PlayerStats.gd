extends Resource
class_name PlayerStats

@export var MAX_HEALTH: int = 100
## Original Max Health is 30

@export var health: int = MAX_HEALTH
@export var last_direction: Vector2 = Vector2.RIGHT
@export var strength: int = 25
## Orginal Strengh is 8
@export var enemy = null
@export var is_dead: bool = false

@export var position: Vector2

func update_save(max_health: int, xhealth: int, xlast_direction: Vector2, xstrength: int, xenemy, xis_dead: bool, pos: Vector2 = MainMaps.last_checkpoint):
	MAX_HEALTH = max_health
	
	health = xhealth
	last_direction = xlast_direction
	strength = xstrength
	enemy = xenemy
	is_dead = xis_dead

	position = pos

	MainMaps.save_game.write_savefile()
