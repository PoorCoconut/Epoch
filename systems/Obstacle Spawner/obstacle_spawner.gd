extends Node
class_name ObstacleSpawner

@export var sun_node: Node2D
@export var gas_giant_node: Node2D
@export var player_node: Player

@export var comet_scene: PackedScene
@export var solar_flare_scene: PackedScene
@export var black_hole_scene: PackedScene
@export var asteroid_scene: PackedScene
@export var death_laser_scene: PackedScene

@export var comet_interval: float = 4.5
@export var flare_interval: float = 8.0
@export var black_hole_interval: float = 28.0
@export var spawn_radius: float = 380.0

@export var asteroid_interval: float = 11.0
@export var laser_interval: float = 9.5
@export var ramp_rate: float = 0.018 # +1.8% faster spawns every second

var is_endless: bool = false

var _asteroid_timer: float = 7.0
var _laser_timer: float = 10.0
var _run_time: float = 0.0

var _comet_timer: float = 2.0
var _flare_timer: float = 5.0
var _bh_timer: float = 18.0
var _current_stage: String = "normal"
var _active: bool = true

func _ready() -> void:
	Events.sun_stage_changed.connect(_on_sun_stage_changed)
	if player_node:
		player_node.ark_completed.connect(_stop_spawning)
		player_node.planet_destroyed.connect(_stop_spawning)

func _physics_process(delta: float) -> void:
	if not _active or not player_node or player_node.is_in_menu:
		return

	_run_time += delta
	# Normal mode caps at 3.0x chaos (~111s). Endless keeps climbing smoothly.
	var difficulty_mult: float = (
		1.0 + _run_time * ramp_rate
		if is_endless
		else clamp(1.0 + _run_time * ramp_rate, 1.0, 3.0)
	)
	var endless_boost: float = sqrt(difficulty_mult) if is_endless else 1.0

	# 1. Comets spawn throughout the entire run (faster during red_giant)
	var comet_rate: float = 1.45 if _current_stage == "red_giant" else 1.0
	_comet_timer -= delta * comet_rate * endless_boost
	if _comet_timer <= 0.0:
		_spawn_comet()
		_comet_timer = comet_interval * randf_range(0.75, 1.25)

	# 2. Solar flares only fire while the Sun is alive (especially during red_giant)
	if _current_stage == "normal" or _current_stage == "red_giant":
		var flare_rate: float = 1.6 if _current_stage == "red_giant" else 0.7
		_flare_timer -= delta * flare_rate * endless_boost
		if _flare_timer <= 0.0:
			_spawn_solar_flare()
			_flare_timer = flare_interval * randf_range(0.8, 1.2)

	# 3. Wandering Black Holes
	if _current_stage != "supernova":
		_bh_timer -= delta * endless_boost
		if _bh_timer <= 0.0:
			_spawn_black_hole()
			_bh_timer = black_hole_interval * randf_range(0.85, 1.2)

	# 4. Asteroids & Death Lasers (scale linearly with difficulty_mult)
	_asteroid_timer -= delta * difficulty_mult
	if _asteroid_timer <= 0.0:
		_spawn_asteroid()
		_asteroid_timer = asteroid_interval * randf_range(0.8, 1.2)

	_laser_timer -= delta * difficulty_mult
	if _laser_timer <= 0.0:
		_spawn_death_laser()
		_laser_timer = laser_interval * randf_range(0.8, 1.2)

func _spawn_comet() -> void:
	if not comet_scene or not sun_node:
		return
	var comet := comet_scene.instantiate() as Comet
	var spawn_angle: float = randf() * TAU
	var center: Vector2 = sun_node.global_position
	comet.global_position = center + Vector2.RIGHT.rotated(spawn_angle) * spawn_radius

	# Aim slightly off-center toward the orbital ring so gravity bends it dramatically
	var aim_offset := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(50.0, 125.0)
	var dir: Vector2 = ((center + aim_offset) - comet.global_position).normalized()
	comet.initial_velocity = dir * randf_range(85.0, 130.0)
	get_parent().add_child(comet)

func _spawn_solar_flare() -> void:
	if not solar_flare_scene or not sun_node:
		return
	var flare := solar_flare_scene.instantiate() as SolarFlare
	var target_angle: float = (player_node.global_position - sun_node.global_position).angle() + randf_range(-0.35, 0.35)
	flare.setup(target_angle, sun_node, gas_giant_node, player_node)
	get_parent().add_child(flare)

func _spawn_black_hole() -> void:
	if not black_hole_scene or not sun_node:
		return
	var bh := black_hole_scene.instantiate() as BlackHole
	var side: float = -1.0 if randf() < 0.5 else 1.0
	var start_pos := sun_node.global_position + Vector2(side * 370.0, randf_range(-140.0, 140.0))
	var vel := Vector2(-side * randf_range(16.0, 26.0), randf_range(-6.0, 6.0))
	bh.setup(start_pos, vel, player_node)
	get_parent().add_child(bh)

func _spawn_asteroid() -> void:
	if not asteroid_scene or not sun_node:
		return
	var rock := asteroid_scene.instantiate() as Asteroid
	var a: float = randf() * TAU
	var center: Vector2 = sun_node.global_position
	rock.global_position = center + Vector2.RIGHT.rotated(a) * spawn_radius
	var aim_offset := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 120.0)
	rock.initial_velocity = ((center + aim_offset) - rock.global_position).normalized() * randf_range(45.0, 70.0)
	get_parent().add_child(rock)

func _spawn_death_laser() -> void:
	if not death_laser_scene or not sun_node:
		return
	var laser := death_laser_scene.instantiate() as DeathLaser
	laser.setup(sun_node, gas_giant_node, player_node)
	get_parent().add_child(laser)

func _on_sun_stage_changed(stage: String, _duration: float) -> void:
	_current_stage = stage

func _stop_spawning() -> void:
	_active = false
