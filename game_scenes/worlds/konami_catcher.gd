extends Node
class_name KonamiCatcher

@export var player : Player
@export var obs_spawn : ObstacleSpawner
@export var background : ColorRect
@export var pause_menu : PauseMenuComponent

#73e9ff
#7854a2

func _ready() -> void:
	KonamiManager.code_entered.connect(_fire_code)

func _fire_code(code_name : String) -> void:
	var bg_tween : Tween = get_tree().create_tween()
	bg_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	match code_name:
		"god":
			bg_tween.tween_property(background.material, "shader_parameter/colour_muiltiplier", Color(1.0, 0.988, 0.0, 1.0), 1.0)
			player.is_godmode = true
			GameManager.active_modes["god"] = true
		"bullet":
			bg_tween.tween_property(background.material, "shader_parameter/colour_muiltiplier", Color(0.071, 1.0, 0.345, 1.0), 1.0)
			obs_spawn.comet_interval = 2.0
			obs_spawn.flare_interval = 4.0
			obs_spawn.asteroid_interval = 4.5
			obs_spawn.laser_interval = 4.5
			obs_spawn.ramp_rate = 0.03
			GameManager.active_modes["bullet"] = true
		"hard":
			bg_tween.tween_property(background.material, "shader_parameter/colour_muiltiplier", Color(1.0, 0.259, 0.306, 1.0), 1.0)
			player.heat_rate = 0.25
			GameManager.active_modes["hard"] = true
	
	pause_menu.update_mode_labels()
