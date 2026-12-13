extends Resource
class_name SaveGame

const SAVE_GAME_PATH := "user:://savefile.tres"

@export var player_stats: PlayerStats = PlayerStats.new()

func write_savefile() -> void:
	ResourceSaver.save(self, SAVE_GAME_PATH)
	print("Saved Successfully")
	
func load_savefile() -> Resource:
	if ResourceLoader.exists(SAVE_GAME_PATH):
		return load(SAVE_GAME_PATH)
	return SaveGame.new()
