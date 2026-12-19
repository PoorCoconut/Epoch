extends Area2D
class_name Asteroid

@export var initial_velocity: Vector2 = Vector2.ZERO
@export var max_speed: float = 85.0
@export var gravity_multiplier: float = 0.45 # Heavy, so it drifts slower than comets
@export var shrapnel_scene: PackedScene
@export var shrapnel_count: int = 8
@export var shrapnel_speed: float = 135.0
@export var lifetime: float = 18.0
@export var _sun_node: Node2D
@export var rocky_explosion_scene : PackedScene

var velocity: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _exploded: bool = false
var _sprite_mat: ShaderMaterial
var _is_sun_dead: bool = false
@onready var sprite: ColorRect = $AsteroidSprite

func _ready() -> void:
	_pop_in(0.28)
	velocity = initial_velocity
	area_entered.connect(_on_area_entered)
	
	Events.sun_stage_changed.connect(_on_sun_stage_changed)

	_sun_node = get_tree().get_first_node_in_group("sun") as Node2D
	if not _sun_node and get_parent():
		_sun_node = get_parent().get_node_or_null("Sun") as Node2D

	if sprite and sprite.material is ShaderMaterial:
		_sprite_mat = sprite.material.duplicate() as ShaderMaterial
		sprite.material = _sprite_mat
		_update_sun_lighting()

func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_age += delta
	rotation += 0.6 * delta
	var accel: Vector2 = GravityPullComponent.get_total_accel_at(get_tree(), global_position) * gravity_multiplier
	velocity += accel * delta
	if velocity.length() > max_speed:
		velocity = velocity.normalized() * max_speed
	global_position += velocity * delta
	if _age >= lifetime:
		_explode()
	
	_update_sun_lighting()

func _on_area_entered(area: Area2D) -> void:
	if _exploded:
		return

	if area is Player:
		area.take_damage(1, true)
		GameManager.record_hit("asteroid_hits")
		_explode()
	elif area is Sun or area is GasGiant or area is BlackHole:
		_explode()

func _explode() -> void:
	_exploded = true
	if shrapnel_scene:
		var base_angle: float = randf() * TAU
		for i in range(shrapnel_count):
			var pellet := shrapnel_scene.instantiate() as Node2D
			if not pellet:
				continue
			var a: float = base_angle + (TAU / float(shrapnel_count)) * i + randf_range(-0.18, 0.18)
			var dir := Vector2.RIGHT.rotated(a)
			# Spawn slightly offset outward so they don't immediately clip/die inside the Sun or GasGiant
			pellet.global_position = global_position + dir * 18.0
			pellet.scale = Vector2(0.55, 0.55)
			if pellet is Comet:
				pellet.initial_velocity = dir * shrapnel_speed * randf_range(0.85, 1.25)
				pellet.max_speed = 260.0
				pellet.gravity_multiplier = 0.28 # Escapes the Sun's gravity well nicely
				pellet.lifetime = 8.0
			get_parent().call_deferred("add_child", pellet)
	GameManager.do_camera_shake(2.0, 0.25)
	_pop_out_and_free(0.16)

func _update_sun_lighting() -> void:
	if not _sun_node or not _sprite_mat:
		return
	var to_sun: Vector2 = (_sun_node.global_position - global_position).normalized()
	var local_dir: Vector2 = to_sun.rotated(-rotation)
	var z_angle: float = -0.85 if _is_sun_dead else 0.25
	_sprite_mat.set_shader_parameter("sun_direction", Vector3(local_dir.x, local_dir.y, z_angle))

func _on_sun_stage_changed(stage: String, duration: float) -> void:
	if not _sprite_mat:
		return
	match stage:
		"red_giant":
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_sprite_mat, "shader_parameter/night_brightness", 0.04, duration)
		"collapse":
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_sprite_mat, "shader_parameter/night_brightness", 0.01, duration)
		"supernova":
			_sprite_mat.set_shader_parameter("night_brightness", 0.55)
			var tw := create_tween()
			tw.tween_property(_sprite_mat, "shader_parameter/night_brightness", 0.22, duration * 0.5)
		"darkness":
			_is_sun_dead = true
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_sprite_mat, "shader_parameter/night_brightness", 0.0, duration)
			tw.tween_property(_sprite_mat, "shader_parameter/shadow_tint", Color(0.01, 0.01, 0.03, 1.0), duration)

var _despawning: bool = false
var _base_scale: Vector2 = Vector2.ONE

func _pop_in(duration: float = 0.22) -> void:
	_base_scale = scale
	scale = Vector2.ZERO
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", _base_scale, duration)

func _pop_out_and_free(duration: float = 0.18) -> void:
	if _despawning:
		return
	_despawning = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if rocky_explosion_scene:
		var boom := rocky_explosion_scene.instantiate() as Node2D
		boom.global_position = global_position
		get_parent().add_child(boom)
	var rng = randi_range(1,3)
	if rng == 1:
		SoundBank.play_sfx("rock1")
	elif rng == 2:
		SoundBank.play_sfx("rock2")
	else:
		SoundBank.play_sfx("rock3")
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector2.ZERO, duration)
	tw.tween_callback(queue_free)
