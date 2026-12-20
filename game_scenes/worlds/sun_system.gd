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

var _loading_next: bool = false
var _game_over_skippable: bool = false

# --- BLACK HOLE PITCH SHIFT ---
var _music_bus_idx: int = -1
var _pitch_effect: AudioEffectPitchShift
const PITCH_EFFECT_IDX: int = 1

func _ready() -> void:
	MusicManager.change_music("Epochalypse", "Normal")
	MusicManager.add_layers(["Pads", "Perc"])
	MusicManager.add_layers(["Drum_Clap"], 20.0)
	MusicManager.add_layers(["Drum_Hats"], 30.0)
	MusicManager.add_layers(["Drum_Snare"], 40.0)
	Events.sun_stage_changed.connect(_react_to_sun_stage)

	_music_bus_idx = AudioServer.get_bus_index("Music")
	if _music_bus_idx != -1 and AudioServer.get_bus_effect_count(_music_bus_idx) > PITCH_EFFECT_IDX:
		_pitch_effect = AudioServer.get_bus_effect(_music_bus_idx, PITCH_EFFECT_IDX) as AudioEffectPitchShift
		#_reset_pitch_effect()

func _process(delta: float) -> void:
	if not _pitch_effect:
		return

	var max_pull: float = 0.0
	if not (game_won or resettable):
		for bh in get_tree().get_nodes_in_group("black_holes"):
			max_pull = max(max_pull, bh.current_pull)

	var target_pitch: float = lerp(1.0, 1.1, max_pull)
	_pitch_effect.pitch_scale = lerp(_pitch_effect.pitch_scale, target_pitch, 4.0 * delta)

func _reset_pitch_effect() -> void:
	if _pitch_effect and _music_bus_idx != -1:
		_pitch_effect.pitch_scale = 1.0
		AudioServer.set_bus_effect_enabled(_music_bus_idx, PITCH_EFFECT_IDX, false)

func _exit_tree() -> void:
	_reset_pitch_effect()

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
	_reset_pitch_effect()
	ark_warp_animation.play("win")

func _on_player_planet_planet_destroyed() -> void:
	touch_controls.visible = false
	_reset_pitch_effect()
	MusicManager.change_music("Epochalypse", "Pads", 10.0)
	game_over_anim.play("gameover")
	# Brief grace window so a tap/key held at death doesn't instantly skip
	await get_tree().create_timer(0.3).timeout
	if game_over_anim.is_playing() and game_over_anim.current_animation == "gameover":
		_game_over_skippable = true


func _on_player_planet_city_lost(_city_name: String) -> void:
	MusicManager.add_layers(["Risers"])

func _input(event: InputEvent) -> void:
	if _loading_next:
		return

	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_click: bool = event is InputEventMouseButton and event.pressed
	var is_touch: bool = event is InputEventScreenTouch and event.pressed
	if not (is_key or is_click or is_touch):
		return

	# 1. Skip the 9s gameover fade-in if it's currently playing
	if _game_over_skippable and not resettable:
		_game_over_skippable = false
		game_over_anim.seek(game_over_anim.current_animation_length, true)
		game_over_anim.advance(0.0)
		# Fallback in case advance(0.0) doesn't emit animation_finished
		if not resettable:
			_on_game_over_anim_animation_finished(&"gameover")
		get_viewport().set_input_as_handled()
		return

	# 2. Otherwise, proceed to stats screen once won or resettable
	if not (game_won or resettable):
		return

	_loading_next = true
	get_viewport().set_input_as_handled()
	_reset_pitch_effect()
	GameManager.load_next_level(stats_path)


func _on_game_over_anim_animation_finished(_anim_name: StringName) -> void:
	_game_over_skippable = false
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
			_reset_pitch_effect()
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
