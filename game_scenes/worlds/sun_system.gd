extends Node2D

@export_file("*.tscn") var menu_path: String
@export_file("*.tscn") var stats_path: String
@onready var game_over_anim: AnimationPlayer = $GameOverText/GameOverAnim
@onready var ark_warp_animation: AnimationPlayer = $ArkWarpAnimation
var resettable : bool = false
var game_won : bool= false
@onready var touch_controls: CanvasLayer = $TouchControls
@onready var pause_menu_component: PauseMenuComponent = $PauseMenuComponent

@export var sun: Sun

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
	touch_controls.visible = false
	ark_warp_animation.play("win")

func _on_player_planet_planet_destroyed() -> void:
	touch_controls.visible = false
	MusicManager.change_music("Epochalypse", "Pads", 10.0)
	game_over_anim.play("gameover")


func _on_player_planet_city_lost(_city_name: String) -> void:
	MusicManager.add_layers(["Risers"])

var _loading_next: bool = false

func _input(event: InputEvent) -> void:
	if _loading_next:
		return
	if not (game_won or resettable):
		return

	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_click: bool = event is InputEventMouseButton and event.pressed
	var is_touch: bool = event is InputEventScreenTouch and event.pressed
	if is_key or is_click or is_touch:
		_loading_next = true
		get_viewport().set_input_as_handled()
		GameManager.load_next_level(stats_path)


func _on_game_over_anim_animation_finished(_anim_name: StringName) -> void:
	resettable = true

func _on_ark_warp_animation_animation_finished(_anim_name: StringName) -> void:
	game_won = true


func _on_pause_menu_component_visibility_changed() -> void:
	if not (game_won or resettable):
		touch_controls.visible = not pause_menu_component.visible

func _on_button_pressed() -> void:
	if game_won or resettable:
		if not _loading_next:
			_loading_next = true
			GameManager.load_next_level(stats_path)
		return
	# Inject a synthetic "pause" action so mobile taps trigger the Konami manager
	var pause_event := InputEventAction.new()
	pause_event.action = "pause"
	pause_event.pressed = true
	
	Input.parse_input_event(pause_event)
	var pause_release := InputEventAction.new()
	pause_release.action = "pause"
	pause_release.pressed = false
	Input.parse_input_event(pause_release)
	
	#pause_menu_component.show_menu()
