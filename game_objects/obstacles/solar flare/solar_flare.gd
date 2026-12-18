extends Node2D
class_name SolarFlare

@export var telegraph_duration: float = 2
@export var wave_speed: float = 140.0
@export var max_radius: float = 150.0          # Stops shortly past the orbit ring
@export var min_cone_half_angle: float = 0.25  # ~29 deg total
@export var max_cone_half_angle: float = 0.55  # ~63 deg total
@export var heat_spike: float = 0.45

var angle: float = 0.0
var cone_half_angle: float = 0.38
var sun_node: Node2D
var gas_giant_node: Node2D
var player_node: Player

var _elapsed: float = 0.0
var _wave_radius: float = 16.0
var _firing: bool = false
var _hit_player: bool = false

@onready var flare_sprite: ColorRect = $FlareSprite

func _ready() -> void:
	SoundBank.play_sfx("flare_warning")
	if flare_sprite and flare_sprite.material is ShaderMaterial:
		flare_sprite.material = flare_sprite.material.duplicate()
		_apply_shader_params()
		_randomize_visuals()

func setup(start_angle: float, sun: Node2D, outer_planet: Node2D, player: Player) -> void:
	# Fully randomize direction (0 -> TAU) and cone width so BOTH visuals & kill cone match
	angle = randf_range(0.0, TAU)
	cone_half_angle = randf_range(min_cone_half_angle, max_cone_half_angle)
	sun_node = sun
	gas_giant_node = outer_planet
	player_node = player
	global_position = sun.global_position if sun else Vector2(320, 180)

	# In case setup() is ever called after add_child()
	if is_node_ready():
		_apply_shader_params()

func _apply_shader_params() -> void:
	var mat := flare_sprite.material as ShaderMaterial
	mat.set_shader_parameter("flare_angle", angle)
	mat.set_shader_parameter("cone_half_angle", cone_half_angle)
	mat.set_shader_parameter("telegraph", 0.0)
	mat.set_shader_parameter("progress", 0.0)

func _randomize_visuals() -> void:
	var mat := flare_sprite.material as ShaderMaterial
	mat.set_shader_parameter("seed", randf_range(0.0, 100.0))
	mat.set_shader_parameter("time_offset", randf_range(0.0, 100.0))
	mat.set_shader_parameter("lobe_count", randi_range(2, 5))
	mat.set_shader_parameter("lobe_irregularity", randf_range(0.35, 0.90))
	mat.set_shader_parameter("lobe_blend", randf_range(0.08, 0.18))
	mat.set_shader_parameter("curve_amount", randf_range(-0.14, 0.14))
	mat.set_shader_parameter("sway_speed", randf_range(1.8, 3.6))
	mat.set_shader_parameter("wave_noise_scale", randf_range(6.5, 16.0))

func _physics_process(delta: float) -> void:
	if sun_node:
		global_position = sun_node.global_position

	var mat := flare_sprite.material as ShaderMaterial if flare_sprite else null

	if not _firing:
		_elapsed += delta
		var tele_ratio: float = clamp(_elapsed / telegraph_duration, 0.0, 1.0)
		if mat:
			mat.set_shader_parameter("telegraph", tele_ratio)
			mat.set_shader_parameter("progress", 0.0)
		if _elapsed >= telegraph_duration:
			_firing = true
			SoundBank.play_sfx("flare_attack")
	else:
		_wave_radius += wave_speed * delta
		var prog: float = clamp(_wave_radius / max_radius, 0.0, 1.0)
		if mat:
			mat.set_shader_parameter("telegraph", 0.0)
			mat.set_shader_parameter("progress", prog)
		_check_player_hit()
		if _wave_radius >= max_radius:
			queue_free()

func _is_shielded_by_gas_giant() -> bool:
	if not gas_giant_node or not player_node:
		return false
	var dist_giant: float = global_position.distance_to(gas_giant_node.global_position)
	var dist_player: float = global_position.distance_to(player_node.global_position)
	if dist_giant >= dist_player:
		return false

	var angle_giant: float = (gas_giant_node.global_position - global_position).angle()
	var angle_player: float = (player_node.global_position - global_position).angle()
	return abs(angle_difference(angle_giant, angle_player)) < 0.22

func _check_player_hit() -> void:
	if _hit_player or not player_node or player_node.is_destroyed or player_node.is_in_menu:
		return

	var to_player: Vector2 = player_node.global_position - global_position
	var dist: float = to_player.length()
	if abs(dist - _wave_radius) > 22.0:
		return

	var diff: float = abs(angle_difference(to_player.angle(), angle))
	if diff <= cone_half_angle and not _is_shielded_by_gas_giant():
		_hit_player = true
		var to_sun: Vector2 = -to_player.normalized()
		for city_name in player_node.city_directions:
			if player_node.city_alive[city_name]:
				var exposure: float = player_node.city_directions[city_name].dot(to_sun)
				if exposure > 0.1:
					player_node.city_temps[city_name] += heat_spike * max(exposure, 0.5)

		var tween := create_tween()
		tween.tween_property(player_node, "modulate", Color(1.8, 0.9, 0.5, 1.0), 0.1)
		tween.tween_property(player_node, "modulate", Color.WHITE, 0.25)
		GameManager.record_hit("flare_hits")
		GameManager.do_camera_shake(3.0, 0.4)
