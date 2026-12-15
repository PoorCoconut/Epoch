extends Area2D

@export var sun_node: Node2D
@export var base_orbit_radius: float = 112.0
@export var base_orbit_speed: float = 0.6      # Natural 1x revolution speed (rad/sec)
@export var forward_boost_speed: float = 2.2   # Holding Right
@export var rewind_speed: float = -1.8         # Holding Left
@export var steer_responsiveness: float = 6.0  # Smooth acceleration/braking feel

# Current polar state
var orbit_angle: float = 0.0
var current_orbit_radius: float = 112.0
var current_angular_speed: float = 0.6
var is_menu_locked: bool = false
var menu_target_angle: float = 0.0

# 4 City Sectors (Directions on a non-rotating planet: North, East, South, West)
var city_directions: Dictionary = {
	"North": Vector2.UP,
	"East": Vector2.RIGHT,
	"South": Vector2.DOWN,
	"West": Vector2.LEFT
}
var city_temps: Dictionary = {
	"North": 0.0,
	"East": 0.0,
	"South": 0.0,
	"West": 0.0
}

@export var heat_rate: float = 0.25 # How fast cities heat up or freeze

func _ready() -> void:
	current_orbit_radius = base_orbit_radius
	_update_orbital_position()

func _process(_delta: float) -> void:
	$WorldGear.rotation += current_angular_speed * 0.03

func _physics_process(delta: float) -> void:
	if sun_node:
		var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
		$ColorRect.material.set_shader_parameter("sun_direction", Vector3(to_sun.x, to_sun.y, 0.25))
	
	if is_menu_locked:
		# Smoothly rotate along the shortest arc to the highlighted button's angle, then stop dead
		orbit_angle = lerp_angle(orbit_angle, menu_target_angle, 5.0 * delta)
		_update_orbital_position()
		return
	
	# 1. Determine target orbital speed from 2-button input (Left/Right)
	var target_speed: float = base_orbit_speed
	
	if Input.is_action_pressed("move_right"):
		target_speed = forward_boost_speed
	elif Input.is_action_pressed("move_left"):
		target_speed = rewind_speed
	
	# Smoothly interpolate speed so changing direction feels weighty
	current_angular_speed = lerp(current_angular_speed, target_speed, steer_responsiveness * delta)
	
	# 2. Advance angle (wrapf keeps it neatly between 0 and TAU / 360 degrees)
	orbit_angle = wrapf(orbit_angle + current_angular_speed * delta, 0.0, TAU)
	
	# 3. Apply polar position relative to the Sun (zero rotation needed!)
	_update_orbital_position()
	
	# 4. Update the 4 city temperatures based on Sun direction
	_update_city_temperatures(delta)

func _update_orbital_position() -> void:
	var center: Vector2 = sun_node.global_position if sun_node else Vector2(320, 180)
	global_position = center + Vector2.RIGHT.rotated(orbit_angle) * current_orbit_radius

func _update_city_temperatures(delta: float) -> void:
	if not sun_node:
		return
		
	var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
	
	for city_name in city_directions:
		var dir: Vector2 = city_directions[city_name]
		# Dot product gives +1.0 at Noon, 0.0 at Dawn/Dusk, -1.0 at Midnight
		var sun_exposure: float = dir.dot(to_sun)
		city_temps[city_name] = clamp(city_temps[city_name] + sun_exposure * heat_rate * delta, -1.0, 1.0)

func snap_or_move_to_menu_angle(new_angle: float, instant: bool = false) -> void:
	is_menu_locked = true
	menu_target_angle = wrapf(new_angle, 0.0, TAU)
	if instant:
		orbit_angle = menu_target_angle
		_update_orbital_position()

func release_to_free_orbit() -> void:
	is_menu_locked = false
