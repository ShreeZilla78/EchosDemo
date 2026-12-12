extends Area2D

func _ready():
	pass
	
func _process(_delta):
	pass

func _on_body_entered(body: Node2D):
	if body.name == "player":
		MainMaps.last_checkpoint = global_position
		MainMaps.save_game.player_stats.update_save(body.MAX_HEALTH, body.health, body.last_direction, body.strength, body.enemy, body.is_dead)
