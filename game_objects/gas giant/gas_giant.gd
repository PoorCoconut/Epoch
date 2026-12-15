extends Area2D

@export var sun_node: Node2D
@export var base_orbit_radius: float = 112.0
@export var base_orbit_speed: float = 0.6      # Natural 1x revolution speed (rad/sec)
@export var steer_responsiveness: float = 6.0  # Smooth acceleration/braking feel

# Current polar state
var orbit_angle: float = 0.0
var current_orbit_radius: float = 112.0
var current_angular_speed: float = 0.6

func _ready() -> void:
	current_orbit_radius = base_orbit_radius
	_update_orbital_position()

func _physics_process(delta: float) -> void:
	var target_speed: float = base_orbit_speed
	current_angular_speed = lerp(current_angular_speed, target_speed, steer_responsiveness * delta)
	orbit_angle = wrapf(orbit_angle + current_angular_speed * delta, 0.0, TAU)
	
	_update_orbital_position()
	
	var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
	$ColorRect.material.set_shader_parameter("sun_direction", Vector3(to_sun.x, to_sun.y, 0.25))

func _update_orbital_position() -> void:
	var center: Vector2 = sun_node.global_position if sun_node else Vector2(320, 180)
	global_position = center + Vector2.RIGHT.rotated(orbit_angle) * current_orbit_radius
