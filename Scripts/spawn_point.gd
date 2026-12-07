extends Area2D

func _ready():
	pass
	
func _process(_delta):
	pass

func _on_body_entered(body: Node2D):
	if body.name == "player":
		MainMaps.last_checkpoint_position = global_position
