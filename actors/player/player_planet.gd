extends Area2D
class_name Player

signal ark_completed
signal planet_destroyed
signal city_lost(city_name: String)
signal city_rebuilt(city_name: String)

@export var sun_node: Node2D
@export var is_in_menu: bool = false           # Toggle in Inspector! Keeps cities immortal & hides HUD in menus

@export var base_orbit_radius: float = 112.0
@export var base_orbit_speed: float = 0.6      # Natural 1x revolution speed (rad/sec)
@export var forward_boost_speed: float = 2.2   # Holding Right
@export var rewind_speed: float = -1.8         # Holding Left
@export var steer_responsiveness: float = 6.0  # Smooth acceleration/braking feel

# --- Survival, Satellites & Rebuilding ---
@export var max_health: int = 4
var current_health: int = 4

@export var ark_build_duration: float = 90.0 # Seconds of full stability to complete the Ark
var ark_progress: float = 0.0 # 0.0 to 1.0

@export var city_rebuild_time: float = 30.0  # Seconds for a destroyed city + satellite to rebuild
@export var satellite_orbit_radius: float = 23.0
@export var satellite_spin_speed: float = 1.6

# Add near your other variables at the top of Player.gd:
var light_tween: Tween
var base_atmos_color: Color
var base_shadow_tint: Color
var is_sun_dead: bool = false
var sun_heat_multiplier: float = 1.0
var ambient_freeze_rate: float = 0.0

@onready var sprite_mat: ShaderMaterial = $PlanetSprite.material

# Each satellite is a Dictionary: { "angle_offset": float, "radius": float }
var satellites: Array[Dictionary] = []
var satellite_base_angle: float = 0.0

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
var city_alive: Dictionary = {
	"North": true,
	"East": true,
	"South": true,
	"West": true
}
var city_rebuild_timers: Dictionary = {
	"North": 0.0,
	"East": 0.0,
	"South": 0.0,
	"West": 0.0
}

@export var heat_rate: float = 0.25          # How fast cities heat up or freeze
@export var danger_threshold: float = 0.65   # When city arcs start flashing warning colors
@export var city_arc_radius: float = 15.5    # Radius of the 4 seamless city lines over the planet

@export var small_explosion_scene : PackedScene

var is_destroyed: bool = false
var is_ark_completed: bool = false
var is_godmode : bool = false

func _ready() -> void:
	current_orbit_radius = base_orbit_radius
	current_health = max_health
	base_atmos_color = sprite_mat.get_shader_parameter("atmosphere_color")
	base_shadow_tint = sprite_mat.get_shader_parameter("shadow_tint")
	Events.sun_stage_changed.connect(_on_sun_stage_changed)
	_init_satellites(max_health)
	_update_orbital_position()

func _init_satellites(count: int) -> void:
	satellites.clear()
	for i in range(count):
		var target_offset: float = (TAU / float(max(count, 1))) * float(i)
		satellites.append({
			"angle_offset": target_offset,
			"radius": satellite_orbit_radius
		})

func _process(delta: float) -> void:
	if not is_menu_locked:
		$WorldGear.rotation += current_angular_speed * 1.8 * delta

func _physics_process(delta: float) -> void:
	if sun_node:
		_update_sun_lighting()
	
	if is_menu_locked:
		orbit_angle = lerp_angle(orbit_angle, menu_target_angle, 5.0 * delta)
		_update_orbital_position()
		queue_redraw()
		return
	
	# 1. Determine target orbital speed
	var target_speed: float = base_orbit_speed
	if not is_in_menu and not is_destroyed:
		if Input.is_action_pressed("move_right"):
			target_speed = forward_boost_speed
		elif Input.is_action_pressed("move_left"):
			target_speed = rewind_speed
	
	current_angular_speed = lerp(current_angular_speed, target_speed, steer_responsiveness * delta)
	
	# 2. Advance angle & update polar position
	orbit_angle = wrapf(orbit_angle + current_angular_speed * delta, 0.0, TAU)
	_update_orbital_position()
	
	# 3. Gameplay simulation (Cities, Rebuilding, Satellites, Ark)
	if not is_in_menu:
		_update_cities_and_ark(delta)
		_update_satellites(delta)
	
	if not is_in_menu and not is_destroyed and not is_ark_completed:
		GameManager.run_stats["time"] += delta
	queue_redraw()

func _update_orbital_position() -> void:
	var center: Vector2 = sun_node.global_position if sun_node else Vector2(320, 180)
	global_position = center + Vector2.RIGHT.rotated(orbit_angle) * current_orbit_radius

func _update_cities_and_ark(delta: float) -> void:
	if not sun_node or is_in_menu or is_destroyed or is_ark_completed:
		return
		
	var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
	var active_cities: int = 0
	
	# First pass: update living cities (if one dies and drops HP to 0, is_destroyed becomes true)
	for city_name in city_directions:
		if city_alive[city_name]:
			var dir: Vector2 = city_directions[city_name]
			var sun_exposure: float = dir.dot(to_sun)
			
			# --- UPDATED LINES HERE ---
			var thermal_delta: float = (sun_exposure * sun_heat_multiplier) - ambient_freeze_rate
			city_temps[city_name] += thermal_delta * heat_rate * delta
			# --------------------------
			
			if abs(city_temps[city_name]) >= 1.0:
				city_temps[city_name] = clamp(city_temps[city_name], -1.0, 1.0)
				city_alive[city_name] = false
				city_rebuild_timers[city_name] = city_rebuild_time
				city_lost.emit(city_name)
				take_damage(1)
				if is_destroyed:
					return
			else:
				active_cities += 1

	# Stop immediately if zero cities or zero satellites remain
	if active_cities <= 0 or current_health <= 0 or satellites.is_empty():
		_trigger_planet_destruction()
		return

	# Second pass: only count down rebuild timers while the planet is still alive
	for city_name in city_directions:
		if not city_alive[city_name]:
			city_rebuild_timers[city_name] -= delta
			if city_rebuild_timers[city_name] <= 0.0:
				_rebuild_city(city_name)
				active_cities += 1

	# Build the Stellar Ark in real-time based on active cities
	# Build the Stellar Ark in real-time based on active cities
	if is_ark_completed:
		return

	var efficiency: float = float(active_cities) / 4.0
	ark_progress = min(1.0, ark_progress + (delta / ark_build_duration) * efficiency)
	if ark_progress >= 1.0 and not is_ark_completed:
		is_ark_completed = true
		ark_completed.emit()

func _rebuild_city(city_name: String) -> void:
	city_alive[city_name] = true
	city_temps[city_name] = 0.0 # Restored at a safe, balanced temperature
	city_rebuilt.emit(city_name)
	heal_satellite(1)
	GameManager.record_city_healed()

func take_damage(amount: int = 1, destroy_city: bool = false) -> void:
	SoundBank.play_sfx("player_hit")
	GameManager.do_camera_shake(3, 0.5)
	
	if is_in_menu or is_destroyed or is_ark_completed or is_godmode:
		return
	
	current_health = max(0, current_health - amount)
	for i in range(amount):
		if satellites.size() > 0:
			var lost_sat: Dictionary = satellites.pop_back()
			var a: float = satellite_base_angle + lost_sat["angle_offset"]
			var local_sat_pos: Vector2 = Vector2.RIGHT.rotated(a) * lost_sat["radius"]
			_spawn_satellite_explosion(global_position + local_sat_pos)
			
		# If hit by a Comet/external obstacle, also knock out a random living city so it rebuilds & regens the satellite
		if destroy_city:
			var alive_names: Array[String] = []
			for city_name in city_alive:
				if city_alive[city_name]:
					alive_names.append(city_name)
			if not alive_names.is_empty():
				var victim: String = alive_names.pick_random()
				city_alive[victim] = false
				city_rebuild_timers[victim] = city_rebuild_time
				city_lost.emit(victim)
			
	if current_health <= 0 or satellites.is_empty():
		_trigger_planet_destruction()

func heal_satellite(amount: int = 1) -> void:
	# Never heal or launch satellites once the planet is destroyed
	if is_in_menu or is_destroyed or current_health <= 0:
		return
		
	for i in range(amount):
		if current_health < max_health:
			current_health += 1
			SoundBank.play_sfx("player_regen")
			var spawn_angle: float = satellites.back()["angle_offset"] + 0.5 if satellites.size() > 0 else 0.0
			satellites.append({
				"angle_offset": spawn_angle,
				"radius": 0.0
			})

func _update_satellites(delta: float) -> void:
	satellite_base_angle = wrapf(satellite_base_angle + satellite_spin_speed * delta, 0.0, TAU)
	var count: int = satellites.size()
	if count == 0:
		return
		
	var ideal_step: float = TAU / float(count)
	for i in range(count):
		var target_offset: float = ideal_step * float(i)
		# Smoothly re-arrange into Square (4) -> Triangle (3) -> Line (2) -> Single (1)
		satellites[i]["angle_offset"] = lerp_angle(satellites[i]["angle_offset"], target_offset, 6.0 * delta)
		# Smoothly lift newly rebuilt satellites from ground (0.0) up to orbit radius
		satellites[i]["radius"] = lerp(satellites[i]["radius"], satellite_orbit_radius, 3.5 * delta)

func _draw() -> void:
	if is_in_menu or is_menu_locked:
		return

	# A. Seamless 4-Quadrant City Ring wrapping completely around the planet
	var blink: bool = sin(Time.get_ticks_msec() * 0.02) > 0.0
	var quarter_circle: float = (PI * 0.5) + 0.02
	
	for city_name in city_directions:
		var dir: Vector2 = city_directions[city_name]
		var center_angle: float = dir.angle()
		var temp: float = city_temps[city_name]
		var col: Color = Color("f2d173f2") # Healthy warm gold

		if not city_alive[city_name]:
			# Subtle pulsing progress hint as the city nears rebuilding!
			var rebuild_ratio: float = 1.0 - clamp(city_rebuild_timers[city_name] / city_rebuild_time, 0.0, 1.0)
			col = Color("383d4d73").lerp(Color(0.65, 0.78, 0.85, 0.75), rebuild_ratio * 0.5)
		elif temp > danger_threshold:
			col = Color("ff4d33ff") if blink else Color(1.0, 0.75, 0.3, 1.0) # Overheating flash
		elif temp < -danger_threshold:
			col = Color("66f2ffff") if blink else Color(0.85, 0.95, 1.0, 1.0) # Freezing flash

		draw_arc(
			Vector2.ZERO,
			city_arc_radius,
			center_angle - quarter_circle * 0.5,
			center_angle + quarter_circle * 0.5,
			16,
			col,
			1.5
		)

	# B. Orbiting HP Satellites (Square -> Triangle -> Line -> Dot)
	for sat in satellites:
		var r: float = sat["radius"]
		# Only draw once the rising satellite clears the planet's surface (~12px)
		if r < 11.0:
			continue
		var a: float = satellite_base_angle + sat["angle_offset"]
		var sat_pos: Vector2 = Vector2.RIGHT.rotated(a) * r
		
		# Faint orbital tether dot + crisp 3x3 satellite body with a tiny solar panel glint
		draw_rect(Rect2(sat_pos - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(1.0, 0.8, 0.518, 1.0))
		draw_rect(Rect2(sat_pos - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), Color(0.45, 0.85, 1.0, 1.0))

func snap_or_move_to_menu_angle(new_angle: float, instant: bool = false) -> void:
	is_menu_locked = true
	menu_target_angle = wrapf(new_angle, 0.0, TAU)
	if instant:
		orbit_angle = menu_target_angle
		_update_orbital_position()

func release_to_free_orbit() -> void:
	is_menu_locked = false

func _spawn_satellite_explosion(world_pos: Vector2) -> void:
	if not small_explosion_scene:
		return
	var boom: Node2D = small_explosion_scene.instantiate()
	boom.global_position = world_pos
	get_parent().add_child(boom)

func _trigger_planet_destruction() -> void:
	if is_destroyed or is_ark_completed:
		return
	SoundBank.play_sfx("player_gameover")
	is_destroyed = true
	current_health = 0
	satellites.clear()
	planet_destroyed.emit()

func _update_sun_lighting() -> void:
	var to_sun: Vector2 = (sun_node.global_position - global_position).normalized()
	var z_angle: float = -0.85 if is_sun_dead else 0.25
	sprite_mat.set_shader_parameter("sun_direction", Vector3(to_sun.x, to_sun.y, z_angle))

func _on_sun_stage_changed(stage: String, duration: float) -> void:
	if light_tween and light_tween.is_valid():
		light_tween.kill()
	light_tween = create_tween().set_parallel(true)

	match stage:
		"red_giant":
			var hot_atmos := base_atmos_color.lerp(Color(1.0, 0.32, 0.08, base_atmos_color.a), 0.7)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", hot_atmos, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.04, duration)
			light_tween.tween_property(self, "sun_heat_multiplier", 1.85, duration)

		"collapse":
			var dim_atmos := Color(base_atmos_color.r, base_atmos_color.g, base_atmos_color.b, base_atmos_color.a * 0.2)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", dim_atmos, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.01, duration)
			light_tween.tween_property(self, "sun_heat_multiplier", 0.2, duration)

		"supernova":
			sprite_mat.set_shader_parameter("night_brightness", 0.55)
			sprite_mat.set_shader_parameter("atmosphere_color", Color(0.75, 0.95, 1.0, 0.9))
			sun_heat_multiplier = 2.4
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.22, duration * 0.5)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", Color(0.45, 0.25, 0.85, 0.55), duration * 0.5)
			light_tween.tween_property(self, "sun_heat_multiplier", 0.4, duration)

		"darkness":
			is_sun_dead = true
			sun_heat_multiplier = 0.0
			ambient_freeze_rate = 0.35 # All 4 cities begin losing heat in the dark!
			light_tween.tween_property(sprite_mat, "shader_parameter/night_brightness", 0.0, duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/shadow_tint", Color(0.01, 0.01, 0.03, 1.0), duration)
			light_tween.tween_property(sprite_mat, "shader_parameter/atmosphere_color", Color(0.05, 0.08, 0.18, 0.08), duration)
