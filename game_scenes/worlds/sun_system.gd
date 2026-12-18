extends Node2D

@export_file("*.tscn") var next_level_path: String
@onready var game_over_anim: AnimationPlayer = $GameOverText/GameOverAnim
var resettable : bool = false

func _ready() -> void:
	MusicManager.change_music("Epochalypse", "Normal")
	MusicManager.add_layers(["Pads", "Perc"])
	MusicManager.add_layers(["Drum_Clap"], 20.0)
	MusicManager.add_layers(["Drum_Hats"], 30.0)
	MusicManager.add_layers(["Drum_Snare"], 40.0)
	Events.sun_stage_changed.connect(_react_to_sun_stage)

func _react_to_sun_stage(stage: String, _duration: float) -> void:
	print(stage)
	match stage:
		"red_giant":
			MusicManager.add_layers(["Tick"])
			pass
		"collapse":
			MusicManager.add_layers(["Vocals"])
		"supernova":
			pass
		"darkness":
			MusicManager.change_music("Epochalypse", "Pads")


func _on_player_planet_ark_completed() -> void:
	print("YOU WIN")

func _on_player_planet_planet_destroyed() -> void:
	MusicManager.change_music("Epochalypse", "Pads", 10.0)
	game_over_anim.play("gameover")


func _on_player_planet_city_lost(_city_name: String) -> void:
	MusicManager.add_layers(["Risers"])

func _unhandled_input(_event: InputEvent) -> void:
	if resettable:
		if Input.is_anything_pressed():
			GameManager.load_next_level(next_level_path)


func _on_game_over_anim_animation_finished(_anim_name: StringName) -> void:
	resettable = true
