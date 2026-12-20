extends Node

var CURRENT_WORLD_STATE : String = "Nothing"
var returning_from_game : bool = true
const SAVE_PATH : String = "user://savegame.json"

func _ready() -> void:
	print("GAME MANAGER LOADED!")

var run_stats: Dictionary = {
	"time": 0.0,
	"total_hits": 0,
	"comet_hits": 0,
	"asteroid_hits": 0,
	"shrapnel_hits": 0,
	"laser_hits": 0,
	"flare_hits": 0,
	"cities_healed": 0,
}

var active_modes: Dictionary = {
	"god": false,
	"bullet": false,
	"hard": false,
	"endless": false,
}

func reset_stats() -> void:
	for key in run_stats:
		run_stats[key] = 0.0 if key == "time" else 0
	for key in active_modes:
		active_modes[key] = false

func record_hit(source: String) -> void:
	run_stats["total_hits"] += 1
	if run_stats.has(source):
		run_stats[source] += 1

func record_city_healed() -> void:
	run_stats["cities_healed"] += 1

##SAVE FILE LOGIC
func save_player_position(player_pos: Vector2) -> void:
	var save_data = {
		"player_x": player_pos.x,
		"player_y": player_pos.y
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(save_data, "\t"))
	print("Game Saved!")

func load_player_position():
	#Check if the player has ever saved the game before
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file found. Starting from the bottom!")
		return null # Returning null lets the Player node know to use its default spawn
		
	#Open the file and read the text
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var json_text = file.get_as_text()
	
	#Parse the JSON back into a dictionary
	var save_data = JSON.parse_string(json_text)
	
	#Extract the coordinates and return them as a usable Vector2
	if save_data and save_data.has("player_x") and save_data.has("player_y"):
		var loaded_pos = Vector2(save_data["player_x"], save_data["player_y"])
		print("Save loaded! Teleporting player to: ", loaded_pos)
		return loaded_pos
	return null

##Next Level Helper Functions
func load_next_level(next_level_path : String) -> void:
	await ScreenTransition.trans_in().finished
	LoadingScreen.load_level(next_level_path)

##Camera Helper Functions
func do_camera_shake(intensity:float, time:float):
	if get_tree().get_first_node_in_group("camera"):
		var camera = get_tree().get_first_node_in_group("camera")
		var camera_tween = get_tree().create_tween()
		camera_tween.tween_method(camera.startCameraShake, intensity, 1.0, time)
		camera.startCameraShake(intensity)
		await get_tree().create_timer(time).timeout
		if camera == null:
			return
		camera.resetCameraOffset()

func move_camera_to_player(player_pos : Vector2):
	if get_tree().get_first_node_in_group("camera"):
		var camera = get_tree().get_first_node_in_group("camera")
		camera.moveCameraToEntity(player_pos)
