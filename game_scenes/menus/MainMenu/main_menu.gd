extends Control

@onready var button_play: Button = %Button_Play
@onready var button_settings: Button = %Button_Settings
@onready var button_credits: Button = %Button_Credits
@onready var button_exit: Button = %Button_Exit

@onready var slider_ma_vol: HSlider = %Slider_MaVol
@onready var slider_mu_vol: HSlider = %Slider_MuVol
@onready var slider_s_vol: HSlider = %Slider_SVol

@export_file("*.tscn") var next_level_path : String
@onready var player_planet: Area2D = $PlayerPlanet
@onready var buttons: Array[Button] = [
	$Button_Play,     # Index 0 -> 0.0 rad (Right)
	$Button_Settings, # Index 1 -> PI * 0.5 (Bottom)
	$Button_Exit,     # Index 2 -> PI (Left)
	$Button_Credits   # Index 3 -> PI * 1.5 (Top)
]
const BUTTON_ANGLES: Array[float] = [0.0, PI * 0.5, PI, PI * 1.5]

var current_index: int = 0
var has_engaged_menu: bool = false # False when returning from gameplay so planet orbits freely!

func _ready() -> void:
	slider_ma_vol.value = SettingsManager.master_vol
	slider_mu_vol.value = SettingsManager.music_vol
	slider_s_vol.value = SettingsManager.sfx_vol
	
	# Configure focus neighbors manually or disable default grid focus so Left/Right strictly rotates clockwise/CCW
	for i in range(buttons.size()):
		buttons[i].focus_mode = Control.FOCUS_NONE
		buttons[i].mouse_entered.connect(_on_button_hovered.bind(i))

	# Check if returning from a run (e.g., via your GameManager autoload)
	if GameManager.returning_from_game:
		has_engaged_menu = false
		player_planet.release_to_free_orbit() # Planet revolves freely until a key is pressed!
		_highlight_button(0, false)            # Highlight PLAY visually without locking planet yet
	else:
		# Fresh boot: start highlighted on PLAY (0) with planet locked right below it
		has_engaged_menu = true
		_highlight_button(0, true)

func _unhandled_input(event: InputEvent) -> void:
	# Pressing Right moves clockwise (+1 index: Play -> Settings -> Exit -> Credits)
	if event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
		_step_selection(1)
		get_viewport().set_input_as_handled()
	# Pressing Left moves counter-clockwise (-1 index: Play -> Credits -> Exit -> Settings)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
		_step_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("continue"):
		buttons[current_index].pressed.emit()
		get_viewport().set_input_as_handled()

func _step_selection(dir: int) -> void:
	if not has_engaged_menu:
		# First key press after returning to Main Menu locks the planet onto the current button!
		has_engaged_menu = true
		_highlight_button(current_index, true)
		return

	current_index = posmod(current_index + dir, buttons.size())
	_highlight_button(current_index, true)

func _on_button_hovered(index: int) -> void:
	current_index = index
	has_engaged_menu = true
	_highlight_button(current_index, true)

func _highlight_button(index: int, move_planet: bool) -> void:
	# Visual highlight (scale/modulate or custom shader/stylebox)
	for i in range(buttons.size()):
		var is_selected := (i == index)
		buttons[i].modulate = Color(1.2, 1.15, 0.95, 1.0) if is_selected else Color(0.651, 0.651, 0.698, 0.463)
		buttons[i].scale = Vector2(1.1, 1.1) if is_selected else Vector2.ONE

	if move_planet:
		player_planet.snap_or_move_to_menu_angle(BUTTON_ANGLES[index], false)

func _on_button_play_pressed() -> void:
	GameManager.load_next_level(next_level_path)

func _on_button_settings_pressed() -> void:
	%SettingsContainer.show()

func _on_button_credits_pressed() -> void:
	pass

func _on_button_exit_pressed() -> void:
	get_tree().quit()

func _on_back_button_pressed() -> void:
	%SettingsContainer.hide()
	%WarningLabel.hide()
	%NukeButton.hide()
	%ResetButton.show()

func _on_reset_button_pressed() -> void:
	%WarningLabel.show()
	%NukeButton.show()
	%ResetButton.hide()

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


func _on_button_1080p_pressed() -> void:
	print("CLICKED 1080p BUTTON")
	DisplayServer.window_set_size(Vector2i(1980, 1080))

func _on_button_720p_pressed() -> void:
	print("CLICKED 720p BUTTON")
	DisplayServer.window_set_size(Vector2i(1280, 720))

func _on_button_540p_pressed() -> void:
	print("CLICKED 540p BUTTON")
	DisplayServer.window_set_size(Vector2i(990, 540))

func _on_button_windowed_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_button_fullscreen_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _on_button_exclusive_fullscreen_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

##CONTROLS SETTINGS AND STUFF
@onready var action_list_container : GridContainer = %RebindContainer
func _on_controls_reset_pressed() -> void:
	SettingsManager.reset_keybinds_to_default()
