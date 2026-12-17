extends Node
class_name GravityPullComponent

## Pull strength in pixels/sec^2 at unit distance (higher = stronger slingshot)
@export var strength: float = 18000.0
## Prevents infinite velocity spikes when objects pass dead-center
@export var min_distance: float = 28.0
## Optional max range (0.0 = infinite)
@export var max_range: float = 0.0
@export var enabled: bool = true

func get_accel_on(target_pos: Vector2) -> Vector2:
	if not enabled:
		return Vector2.ZERO

	var parent_2d := get_parent() as Node2D
	if not parent_2d:
		return Vector2.ZERO

	var to_body: Vector2 = parent_2d.global_position - target_pos
	var dist_sq: float = to_body.length_squared()

	if max_range > 0.0 and dist_sq > (max_range * max_range):
		return Vector2.ZERO

	dist_sq = max(dist_sq, min_distance * min_distance)
	return to_body.normalized() * (strength / dist_sq)

## Static helper: sums gravity from every GravityPullComponent in the "gravity_sources" group
static func get_total_accel_at(tree: SceneTree, target_pos: Vector2) -> Vector2:
	var total := Vector2.ZERO
	for node in tree.get_nodes_in_group("gravity_sources"):
		if node is GravityPullComponent:
			total += node.get_accel_on(target_pos)
	return total
