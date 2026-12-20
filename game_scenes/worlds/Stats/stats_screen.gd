extends Control

@export_file("*.tscn") var menu_path: String
@export var input_delay: float = 0.4 # Prevents accidental instant skip

@onready var player_time: Label = $MarginContainer/VBoxContainer/TimeStat/PlayerTime
@onready var player_hit: Label = $MarginContainer/VBoxContainer/HitStat/PlayerHit
@onready var player_comet_hit: Label = $MarginContainer/VBoxContainer/HitStat2/PlayerCometHit
@onready var player_asteroid_hit: Label = $MarginContainer/VBoxContainer/HitStat3/PlayerAsteroidHit
@onready var player_chunk_hit: Label = $MarginContainer/VBoxContainer/HitStat4/PlayerChunkHit
@onready var player_ray_hit: Label = $MarginContainer/VBoxContainer/HitStat5/PlayerRayHit
@onready var player_flare_hit: Label = $MarginContainer/VBoxContainer/HitStat6/PlayerFlareHit
@onready var player_healed: Label = $MarginContainer/VBoxContainer/HealedStat/PlayerHealed
@onready var player_modes: Label = $MarginContainer/VBoxContainer/Gamemode/PlayerModes

var _can_continue: bool = false
var _leaving: bool = false

func _ready() -> void:
	MusicManager.change_music("Epochalypse", "Intro")
	MusicManager.add_layers(["Pads"])
	
	var s: Dictionary = GameManager.run_stats
	player_time.text = "%.1f SECONDS" % s["time"]
	player_hit.text = "%d TIMES" % s["total_hits"]
	player_comet_hit.text = "%d TIMES" % s["comet_hits"]
	player_asteroid_hit.text = "%d TIMES" % s["asteroid_hits"]
	player_chunk_hit.text = "%d TIMES" % s["shrapnel_hits"]
	player_ray_hit.text = "%d TIMES" % s["laser_hits"]
	player_flare_hit.text = "%d TIMES" % s["flare_hits"]
	player_healed.text = "%d CITIES" % s["cities_healed"]
	
	var modes: Array[String] = []
	if GameManager.active_modes["god"]:
		modes.append("god")
	if GameManager.active_modes["bullet"]:
		modes.append("bullet")
	if GameManager.active_modes["hard"]:
		modes.append("hard")
	if GameManager.active_modes["endless"]:
		modes.append("endless")

	if modes.is_empty():
		player_modes.text = "Normal mode"
	else:
		player_modes.text = ", ".join(modes) + " mode"
	
	await get_tree().create_timer(input_delay).timeout
	_can_continue = true

func _input(event: InputEvent) -> void:
	if not _can_continue or _leaving:
		return

	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_click: bool = event is InputEventMouseButton and event.pressed
	if is_key or is_click:
		_leaving = true
		if menu_path != "":
			GameManager.load_next_level(menu_path)
