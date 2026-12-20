extends Area2D
class_name GasGiant

@export var sun_node: Node2D
@export var base_orbit_radius: float = 112.0
@export var base_orbit_speed: float = 0.6
@export var steer_responsiveness: float = 6.0

var orbit_angle: float = 0.0
var current_orbit_radius: float = 112.0
var current_angular_speed: float = 0.6

var light_tween: Tween
var base_atmos_color: Color
var base_shadow_tint: Color
var is_sun_dead: bool = false

@onready var sprite_mat: ShaderMaterial = $PlanetSprite.material

func _ready() -> void:
	sprite_mat.set_shader_parameter("opacity", 1.0)
	current_orbit_radius = base_orbit_radius
	base_atmos_color = sprite_mat.get_shader_parameter("atmosphere_color")
	base_shadow_tint = sprite_mat.get_shader_parameter("shadow_tint")
	Events.sun_stage_changed.connect(_on_sun_stage_changed)
	_update_orbital_position()

func _physics_process(delta: float) -> void:
	var target_speed: float = base_orbit_speed
	current_angular_speed = lerp(current_angular_speed, target_speed, steer_responsiveness * delta)
	orbit_angle = wrapf(orbit_angle + current_angular_speed * delta, 0.0, TAU)
	
	_update_orbital_position()
	_update_sun_lighting()

func _update_orbital_position() -> void:
	var center: Vector2 = sun_node.global_position if sun_node else Vector2(320, 180)
	global_position = center + Vector2.RIGHT.rotated(orbit_angle) * current_orbit_radius

func _update_sun_lighting() -> void:
	if not sun_node:
		return
	var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
	# Once the Sun dies, tilt sun_direction away (-0.85 Z) so the entire sphere falls into shadow!
	var z_angle: float = -0.85 if is_sun_dead else 0.25
	sprite_mat.set_shader_parameter("sun_direction", Vector3(to_sun.x, to_sun.y, z_angle))

func _on_sun_stage_changed(stage: String, duration: float) -> void:
	if light_tween and light_tween.is_valid():
		light_tween.kill()
	light_tween = create_tween().set_parallel(true)

	match stage:
		"red_giant":
			# Harsh fiery orange atmospheric glow and deeper night shadow
			var hot_atmos := base_atmos_color.lerp(Color(1.0, 0.32, 0.08, base_atmos_color.a), 0.7)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", hot_atmos, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.04, duration)

		"collapse":
			# Twilight dimming as the Sun shrinks to a pinpoint
			var dim_atmos := Color(base_atmos_color.r, base_atmos_color.g, base_atmos_color.b, base_atmos_color.a * 0.2)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", dim_atmos, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.01, duration)

		"supernova":
			# Instant blinding cyan/white flash, then colorful nebula glow across the planet
			sprite_mat.set_shader_parameter("night_brightness", 0.55)
			sprite_mat.set_shader_parameter("atmosphere_color", Color(0.75, 0.95, 1.0, 0.9))
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.22, duration * 0.5)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", Color(0.45, 0.25, 0.85, 0.55), duration * 0.5)

		"darkness":
			# Sun is gone: pitch-black shadow covers the entire planet
			is_sun_dead = true
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.0, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/shadow_tint", Color(0.01, 0.01, 0.03, 1.0), duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", Color(0.05, 0.08, 0.18, 0.08), duration)
