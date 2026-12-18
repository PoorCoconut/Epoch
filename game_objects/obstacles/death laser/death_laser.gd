extends Node2D
class_name DeathLaser

@export var track_duration: float = 3.5   # 3.5 + 0.78 = 4.28s (matches laser_charge SFX)
@export var lock_duration: float = 0.78   # Freezes in place before firing (dodge window!)
@export var beam_duration: float = 0.28   # Active kill beam
@export var beam_length: float = 520.0
@export var beam_half_width: float = 10.0

var sun_node: Node2D
var gas_giant_node: Node2D
var player_node: Player

var _angle: float = 0.0
var _elapsed: float = 0.0
var _state: String = "track" # "track" -> "lock" -> "fire"
var _hit_player: bool = false

func _ready() -> void:
	SoundBank.play_sfx("laser_charge")

func setup(sun: Node2D, outer_planet: Node2D, player: Player) -> void:
	sun_node = sun
	gas_giant_node = outer_planet
	player_node = player
	global_position = sun.global_position if sun else Vector2(320, 180)
	if player_node:
		_angle = (player_node.global_position - global_position).angle()

func _physics_process(delta: float) -> void:
	if sun_node:
		global_position = sun_node.global_position
	_elapsed += delta
	match _state:
		"track":
			if player_node and not player_node.is_destroyed:
				var target_ang: float = (player_node.global_position - global_position).angle()
				_angle = lerp_angle(_angle, target_ang, 4.5 * delta)
			if _elapsed >= track_duration:
				_elapsed = 0.0
				_state = "lock"
		"lock":
			if _elapsed >= lock_duration:
				_elapsed = 0.0
				_state = "fire"
				SoundBank.play_sfx("laser_attack")
				GameManager.do_camera_shake(2.5, 0.25)
		"fire":
			_check_beam_hit()
			if _elapsed >= beam_duration:
				queue_free()
	queue_redraw()

func _check_beam_hit() -> void:
	if _hit_player or not player_node or player_node.is_destroyed or player_node.is_in_menu:
		return

	var dir := Vector2.RIGHT.rotated(_angle)
	var to_player: Vector2 = player_node.global_position - global_position
	var along: float = to_player.dot(dir)
	if along < 0.0 or along > beam_length:
		return

	# Distance from the player to the beam line
	var perp: float = abs(to_player.cross(dir))
	if perp <= beam_half_width:
		# Check if GasGiant is blocking the line between Sun and Player
		if gas_giant_node:
			var to_giant: Vector2 = gas_giant_node.global_position - global_position
			var giant_along: float = to_giant.dot(dir)
			if giant_along > 0.0 and giant_along < along and abs(to_giant.cross(dir)) < 22.0:
				return
		_hit_player = true
		player_node.take_damage(1, true)
		GameManager.record_hit("laser_hits")

func _draw() -> void:
	var dir := Vector2.RIGHT.rotated(_angle)
	match _state:
		"track":
			draw_line(Vector2.ZERO, dir * beam_length, Color(1.0, 0.25, 0.35, 0.38), 1.5)
		"lock":
			var blink: float = 0.5 + 0.5 * sin(_elapsed * 40.0)
			draw_line(Vector2.ZERO, dir * beam_length, Color(1.0, 0.85, 0.25, 0.45 + 0.45 * blink), 2.5)
		"fire":
			var fade: float = 1.0 - (_elapsed / beam_duration)
			draw_line(Vector2.ZERO, dir * beam_length, Color(1.0, 0.2, 0.25, 0.85 * fade), 18.0 * fade)
			draw_line(Vector2.ZERO, dir * beam_length, Color(1.0, 0.98, 0.9, fade), 6.0 * fade)
