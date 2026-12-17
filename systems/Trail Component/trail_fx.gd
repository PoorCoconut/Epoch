extends Line2D
class_name Trail

@export var MAX_LENGTH: int = 12
@export var target_node: Node2D # Optional: auto-uses parent if left empty

var queue: Array[Vector2] = []

func _ready() -> void:
	# Crucial: detach from parent's transform so global_position points stay put in world space
	top_level = true
	if not target_node and get_parent() is Node2D:
		target_node = get_parent()

func _process(_delta: float) -> void:
	if not target_node:
		return

	queue.push_front(target_node.global_position)
	if queue.size() > MAX_LENGTH:
		queue.pop_back()

	clear_points()
	for point in queue:
		add_point(point)
