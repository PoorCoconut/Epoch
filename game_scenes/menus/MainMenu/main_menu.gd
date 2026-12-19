extends Control

enum MenuState { MAIN, SETTINGS, CREDITS, TRANSITIONING }
var state: MenuState = MenuState.MAIN
var active_tween: Tween

@onready var button_play: Button = %Button_Play
@onready var button_settings: Button = %Button_Settings
@onready var button_credits: Button = %Button_Credits
@onready var button_exit: Button = %Button_Exit

@onready var slider_ma_vol: HSlider = %Slider_MaVol
@onready var slider_mu_vol: HSlider = %Slider_MuVol
@onready var slider_s_vol: HSlider = %Slider_SVol

@export_file("*.tscn") var next_level_path: String
@onready var player_planet: Area2D = $PlayerPlanet
@onready var buttons: Array[Button] = [
	$Button_Play,     # Index 0 -> 0.0 rad (Right)
	$Button_Settings, # Index 1 -> PI * 0.5 (Bottom)
	$Button_Exit,     # Index 2 -> PI (Left)
	$Button_Credits   # Index 3 -> PI * 1.5 (Top)
]
const BUTTON_ANGLES: Array[float] = [0.0, PI * 0.5, PI, PI * 1.5]

var current_index: int = -1
var has_engaged_menu: bool = false

@onready var wcc: WorldCameraComponent = $WorldCameraComponent

func _ready() -> void:
	GameManager.reset_stats()
	MusicManager.change_music("Epochalypse", "Intro")
	
	# Initialize camera and credits alpha cleanly
	wcc.target = $Sun
	wcc.position_smoothing_enabled = false
	$GasGiant/GameDev.modulate = Color(1.0, 1.0, 1.0, 0.0)
	$GasGiant/ShaderCredits.modulate = Color(1.0, 1.0, 1.0, 0.0)
	
	slider_ma_vol.value = SettingsManager.master_vol
	slider_mu_vol.value = SettingsManager.music_vol
	slider_s_vol.value = SettingsManager.sfx_vol
	
	# Disable default grid focus so Left/Right strictly rotates clockwise/CCW
	get_viewport().gui_release_focus()
	for i in range(buttons.size()):
		buttons[i].focus_mode = Control.FOCUS_NONE
		buttons[i].mouse_entered.connect(_on_button_hovered.bind(i))

	# Always enter with nothing highlighted and the planet orbiting freely
	state = MenuState.MAIN
	has_engaged_menu = false
	current_index = -1
	_clear_all_highlights()
	_set_main_buttons_interactive(true)
	player_planet.release_to_free_orbit()

func _input(event: InputEvent) -> void:
	if state != MenuState.CREDITS:
		return

	var clicked : bool = event is InputEventMouseButton and event.pressed
	var tapped : bool = event is InputEventScreenTouch and event.pressed
	var pressed_key : bool = event is InputEventKey and event.pressed and not event.echo

	if clicked or tapped or pressed_key:
		_return_from_credits()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	# Block all orbital menu navigation while transitioning or inside Settings/Credits
	if state != MenuState.MAIN:
		if event.is_action_pressed("ui_cancel"):
			if state == MenuState.CREDITS:
				_return_from_credits()
				get_viewport().set_input_as_handled()
			elif state == MenuState.SETTINGS:
				_on_back_button_pressed()
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
		_step_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
		_step_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("continue") and has_engaged_menu and current_index != -1:
		buttons[current_index].pressed.emit()
		get_viewport().set_input_as_handled()

func _step_selection(dir: int) -> void:
	if not has_engaged_menu or current_index == -1:
		has_engaged_menu = true
		current_index = 0
		_highlight_button(current_index, true)
		return

	current_index = posmod(current_index + dir, buttons.size())
	_highlight_button(current_index, true)

func _on_button_hovered(index: int) -> void:
	if state != MenuState.MAIN:
		return
	has_engaged_menu = true
	current_index = index
	_highlight_button(current_index, true)

func _highlight_button(index: int, move_planet: bool) -> void:
	for i in range(buttons.size()):
		var is_selected := (i == index)
		buttons[i].modulate = Color(1.2, 1.15, 0.95, 1.0) if is_selected else Color(0.651, 0.651, 0.698, 0.463)
		buttons[i].scale = Vector2(1.1, 1.1) if is_selected else Vector2.ONE

	if move_planet:
		player_planet.snap_or_move_to_menu_angle(BUTTON_ANGLES[index], false)

func _clear_all_highlights() -> void:
	current_index = -1
	for btn in buttons:
		btn.modulate = Color(0.65, 0.65, 0.7, 0.85)
		btn.scale = Vector2.ONE

func _set_main_buttons_interactive(enabled: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	for btn in buttons:
		btn.mouse_filter = filter

# --- Button Callbacks ---

func _on_button_play_pressed() -> void:
	SoundBank.play_sfx("ui_play")
	if state != MenuState.MAIN:
		return
	state = MenuState.TRANSITIONING
	_set_main_buttons_interactive(false)
	
	if active_tween and active_tween.is_valid():
		active_tween.kill()
		
	wcc.position_smoothing_enabled = false
	wcc.target = $Sun
	GameManager.load_next_level(next_level_path)

func _on_button_settings_pressed() -> void:
	SoundBank.play_sfx("ui_open")
	MusicManager.change_music("Epochalypse", "Settings")
	if state != MenuState.MAIN:
		return
	state = MenuState.SETTINGS
	_set_main_buttons_interactive(false)
	%SettingsContainer.show()
	slider_ma_vol.grab_focus()

func _on_button_credits_pressed() -> void:
	MusicManager.change_music("Epochalypse", "Credits")
	# Allow clicking the Credits button again while in Credits to go back
	if state == MenuState.CREDITS:
		_return_from_credits()
		return
	if state != MenuState.MAIN:
		return

	state = MenuState.TRANSITIONING
	_set_main_buttons_interactive(false)

	if active_tween and active_tween.is_valid():
		active_tween.kill()

	wcc.target = $GasGiant
	wcc.position_smoothing_enabled = true

	# Parallel tween handles the 1.5s pan wait + label fade-in simultaneously without blocking awaits
	active_tween = create_tween().set_parallel(true)
	active_tween.tween_interval(1.5)
	active_tween.tween_property($GasGiant/GameDev, "modulate:a", 1.0, 0.5).set_delay(0.4)
	active_tween.tween_property($GasGiant/ShaderCredits, "modulate:a", 1.0, 0.5).set_delay(0.4)

	active_tween.chain().tween_callback(func() -> void:
		wcc.position_smoothing_enabled = false
		state = MenuState.CREDITS
		button_credits.mouse_filter = Control.MOUSE_FILTER_STOP # Re-enable if reused as Back button
	)

func _return_from_credits() -> void:
	if state != MenuState.CREDITS:
		return

	state = MenuState.TRANSITIONING
	_set_main_buttons_interactive(false)

	if active_tween and active_tween.is_valid():
		active_tween.kill()

	wcc.target = $Sun
	wcc.position_smoothing_enabled = true

	active_tween = create_tween().set_parallel(true)
	active_tween.tween_property($GasGiant/GameDev, "modulate:a", 0.0, 0.3)
	active_tween.tween_property($GasGiant/ShaderCredits, "modulate:a", 0.0, 0.3)
	active_tween.tween_interval(1.5)

	active_tween.chain().tween_callback(func() -> void:
		wcc.position_smoothing_enabled = false
		state = MenuState.MAIN
		_set_main_buttons_interactive(true)
	)
	
	MusicManager.change_music("Epochalypse", "Intro")

func _on_button_exit_pressed() -> void:
	if state != MenuState.MAIN:
		return
	get_tree().quit()

func _on_back_button_pressed() -> void:
	SoundBank.play_sfx("ui_close")
	if state == MenuState.CREDITS:
		_return_from_credits()
		return
	if state != MenuState.SETTINGS:
		return
	MusicManager.change_music("Epochalypse", "Intro")
	%SettingsContainer.hide()
	%WarningLabel.hide()
	%NukeButton.hide()
	%ResetButton.show()
	
	get_viewport().gui_release_focus()
	state = MenuState.MAIN
	_set_main_buttons_interactive(true)

func _on_reset_button_pressed() -> void:
	SoundBank.play_sfx("ui_reset")
	%WarningLabel.show()
	%NukeButton.show()
	%ResetButton.hide()
	
	%NukeButton.grab_focus()

func _on_slider_ma_vol_value_changed(value: float) -> void:
	SettingsManager.master_vol = value
	SettingsManager.save_settings()

func _on_slider_mu_vol_value_changed(value: float) -> void:
	SettingsManager.music_vol = value
	SettingsManager.save_settings()

func _on_slider_s_vol_value_changed(value: float) -> void:
	SettingsManager.sfx_vol = value
	SettingsManager.save_settings()

func _on_nuke_button_pressed() -> void:
	SoundBank.play_sfx("supernova")
	GameManager.reset_stats()
	#Reset ALL Settings to default, including player position
	%WarningLabel.hide()
	%NukeButton.hide()
	%ResetButton.show()
	
	#RESETTING AUDIO
	SettingsManager.master_vol = 1.0
	SettingsManager.music_vol = 1.0
	SettingsManager.sfx_vol = 1.0
	SettingsManager.save_settings()
	
	slider_ma_vol.value = SettingsManager.master_vol
	slider_mu_vol.value = SettingsManager.music_vol
	slider_s_vol.value = SettingsManager.sfx_vol
	
	#PLAYER POSITION [ALSO CALL YOUR "RESET PLAYER STATS" HERE]
	# Check if the save file exists, and if it does, delete it forever.
	var save_path = "user://savegame.json"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
		print("Save data wiped! Next run starts from the bottom.")
	
	#RESET KEYBINDS
	SettingsManager.reset_keybinds_to_default()

func _on_button_windowed_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_button_fullscreen_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _on_button_exclusive_fullscreen_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

##CONTROLS SETTINGS AND STUFF
@onready var action_list_container : GridContainer = %RebindContainer
func _on_controls_reset_pressed() -> void:
	var rng := randi_range(1,2)
	if rng == 1:
		SoundBank.play_sfx("ui_interact1")
	else:
		SoundBank.play_sfx("ui_interact2")
	SettingsManager.reset_keybinds_to_default()
