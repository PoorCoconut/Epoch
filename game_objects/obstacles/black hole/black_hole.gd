extends Area2D
class_name BlackHole

@export var drift_velocity: Vector2 = Vector2(18.0, 6.0)
@export var lifetime: float = 20.0
@export var player_drag_radius: float = 85.0
@export var player_drag_strength: float = 10.0

var current_pull: float = 0.0

var _age: float = 0.0
var _player: Player
var _despawning: bool = false
var _base_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	add_to_group("black_holes")
	$BlackHoleAmb.pitch_scale = randf_range(0.85, 1.2)
	_pop_in(0.45)

func setup(start_pos: Vector2, vel: Vector2, player: Player) -> void:
	global_position = start_pos
	drift_velocity = vel
	_player = player

func _physics_process(delta: float) -> void:
	_age += delta
	global_position += drift_velocity * delta

	current_pull = 0.0
	# Gently disrupt Player's angular speed when drifting near them
	if not _despawning and _player and not _player.is_destroyed and not _player.is_in_menu:
		var dist: float = global_position.distance_to(_player.global_position)
		if dist < player_drag_radius:
			current_pull = 1.0 - (dist / player_drag_radius)
			_player.current_angular_speed = lerp(
				_player.current_angular_speed,
				0.0,
				player_drag_strength * current_pull * delta
			)

	if _age >= lifetime:
		_pop_out_and_free(0.35)

func _pop_in(duration: float = 0.45) -> void:
	_base_scale = scale
	scale = Vector2.ZERO
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", _base_scale, duration)

func _pop_out_and_free(duration: float = 0.35) -> void:
	if _despawning:
		return
	_despawning = true
	current_pull = 0.0
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector2.ZERO, duration)
	tw.tween_property(self, "player_drag_strength", 0.0, duration)
	tw.tween_property($BlackHoleAmb, "pitch_scale", 0.01, duration)
	tw.chain().tween_callback(queue_free)
