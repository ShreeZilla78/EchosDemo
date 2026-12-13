extends Button

func _on_pressed():
	MainMaps.save_game = MainMaps.save_game.load_savefile()
	MainMaps._load_level()
	
