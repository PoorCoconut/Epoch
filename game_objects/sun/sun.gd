extends Area2D
class_name Sun

signal supernova

@export var in_menu: bool = false
@export var expansion_duration: float = 5 * 60
@export var collapse_duration: float = 5.0
@export var supernova_duration: float = 10.0

@export var nova_ocean: Color = Color("#f0370d")
@export var nova_land: Color = Color("#e9c200")
@export var nova_cloud: Color = Color("#f2a700")
@export var nova_atmosphere: Color = Color("#dea20043")

const START_SURFACE_RADIUS: float = 0.083
const START_ATMOS_RADIUS: float = 0.15
const MAX_SURFACE_RADIUS: float = 0.25
const MAX_ATMOS_RADIUS: float = 0.45

@onready var sun_sprite: ColorRect = $SunSprite
@onready var nova_1: ColorRect = $Nova1
@onready var nova_2: ColorRect = $Nova2
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_frozen: bool = false

var _start_ocean: Color
var _start_land: Color
var _start_cloud: Color
var _start_atmos: Color

var active_tween: Tween

func _ready() -> void:
	sun_sprite.material.set_shader_parameter("opacity", 1.0)
	_start_ocean = sun_sprite.material.get_shader_parameter("ocean_color")
	_start_land = sun_sprite.material.get_shader_parameter("land_color")
	_start_cloud = sun_sprite.material.get_shader_parameter("cloud_color")
	_start_atmos = sun_sprite.material.get_shader_parameter("atmosphere_color")
	
	sun_sprite.material.set_shader_parameter("pixel_scale", 192)
	sun_sprite.material.set_shader_parameter("surface_radius", START_SURFACE_RADIUS)
	sun_sprite.material.set_shader_parameter("atmosphere_radius", START_ATMOS_RADIUS)

	nova_1.visible = false
	nova_2.visible = false
	nova_1.material.set_shader_parameter("progress", 0.0)
	nova_2.material.set_shader_parameter("progress", 0.0)

	if not in_menu:
		expand_sun_to_double()

func expand_sun_to_double() -> void:
	if active_tween and active_tween.is_valid():
		active_tween.kill()

	var quarter_duration: float = expansion_duration * 0.25
	active_tween = create_tween().set_parallel(true) # <-- Create tween FIRST

	var circle := collision_shape.shape as CircleShape2D
	if circle:
		circle.radius = 16.0
		active_tween.tween_property(circle, "radius", 48.0, expansion_duration)

	active_tween.tween_property(sun_sprite.material, "shader_parameter/surface_radius", MAX_SURFACE_RADIUS, expansion_duration)
	active_tween.tween_property(sun_sprite.material, "shader_parameter/atmosphere_radius", MAX_ATMOS_RADIUS, expansion_duration)
	active_tween.tween_property(sun_sprite.material, "shader_parameter/ocean_color", nova_ocean, expansion_duration)
	active_tween.tween_property(sun_sprite.material, "shader_parameter/land_color", nova_land, expansion_duration)
	active_tween.tween_property(sun_sprite.material, "shader_parameter/cloud_color", nova_cloud, expansion_duration)
	active_tween.tween_property(sun_sprite.material, "shader_parameter/atmosphere_color", nova_atmosphere, expansion_duration)

	active_tween.tween_callback(func() -> void:
		Events.sun_stage_changed.emit("red_giant", quarter_duration)
		SoundBank.play_sfx("sun_danger")
	).set_delay(quarter_duration)

	active_tween.chain().tween_callback(do_supernova)

func halt_for_victory() -> void:
	is_frozen = true
	if active_tween and active_tween.is_valid():
		active_tween.kill()

	# Hide any active supernova blast
	nova_1.visible = false
	nova_2.visible = false
	nova_1.material.set_shader_parameter("progress", 0.0)
	nova_2.material.set_shader_parameter("progress", 0.0)

	# Restore sun visibility & starting shader parameters so the planet stays lit
	sun_sprite.visible = true
	sun_sprite.material.set_shader_parameter("surface_radius", START_SURFACE_RADIUS)
	sun_sprite.material.set_shader_parameter("atmosphere_radius", START_ATMOS_RADIUS)
	sun_sprite.material.set_shader_parameter("ocean_color", _start_ocean)
	sun_sprite.material.set_shader_parameter("land_color", _start_land)
	sun_sprite.material.set_shader_parameter("cloud_color", _start_cloud)
	sun_sprite.material.set_shader_parameter("atmosphere_color", _start_atmos)

	# Disable collision safely
	collision_shape.set_deferred("disabled", true)

func do_supernova() -> void:
	if active_tween and active_tween.is_valid():
		active_tween.kill()

	Events.sun_stage_changed.emit("collapse", collapse_duration)
	SoundBank.play_sfx("sun_collapse")
	var burn_gold := Color(0.914, 0.761, 0.0, 1.0)
	active_tween = create_tween()

	# --- Phase 1 (5.0s): Collapse shader radii down to a minuscule core ---
	var collapse := active_tween.set_parallel(true)
	collapse.tween_property(sun_sprite.material, "shader_parameter/surface_radius", 0.008, collapse_duration)\
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	collapse.tween_property(sun_sprite.material, "shader_parameter/atmosphere_radius", 0.015, collapse_duration)\
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	collapse.tween_property(sun_sprite.material, "shader_parameter/ocean_color", burn_gold, collapse_duration)
	collapse.tween_property(sun_sprite.material, "shader_parameter/land_color", burn_gold, collapse_duration)
	collapse.tween_property(sun_sprite.material, "shader_parameter/cloud_color", burn_gold, collapse_duration)
	collapse.tween_property(sun_sprite.material, "shader_parameter/atmosphere_color", burn_gold, collapse_duration)
	var circle := collision_shape.shape as CircleShape2D
	if circle:
		collapse.tween_property(circle, "radius", 2.0, collapse_duration)\
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	# --- Phase 2 (10.0s): Detonate Nova1 & Nova2 remnant + hide SunSprite at peak flash ---
	active_tween.chain().tween_callback(func() -> void:
		nova_1.visible = true
		nova_2.visible = true
		supernova.emit()
		Events.sun_stage_changed.emit("supernova", supernova_duration)
	)
	
	var blast := active_tween.set_parallel(true)
	blast.tween_property(nova_1.material, "shader_parameter/progress", 1.0, supernova_duration)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	blast.tween_property(nova_2.material, "shader_parameter/progress", 1.0, supernova_duration)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	
	blast.tween_property(nova_1, "rotation", deg_to_rad(28.0), supernova_duration)
	blast.tween_property(nova_2, "rotation", deg_to_rad(-22.0), supernova_duration)
	
	# Hide SunSprite at peak white flash (~0.15s in)
	blast.tween_callback(func() -> void:
		sun_sprite.visible = false
		collision_shape.set_deferred("disabled", true)
		GameManager.do_camera_shake(5.0, 5)
		SoundBank.play_sfx("supernova")
	).set_delay(0.15)

	# Plunge system into darkness as the remnant fades out (at 50% progress)
	blast.tween_callback(func() -> void:
		Events.sun_stage_changed.emit("darkness", supernova_duration * 0.25)
	).set_delay(supernova_duration * 0.5)
