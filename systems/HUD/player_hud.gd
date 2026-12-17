extends CanvasLayer
class_name PlayerHUD

@export var player_node: Player

@onready var ark_bar: TextureProgressBar = %ArkBar

func _ready() -> void:
	ark_bar.min_value = 0.0
	ark_bar.max_value = 100.0
	ark_bar.value = 0.0

	if player_node:
		player_node.ark_completed.connect(_on_ark_completed)

func _process(_delta: float) -> void:
	if not player_node or player_node.is_in_menu:
		visible = false
		return

	visible = true
	ark_bar.value = player_node.ark_progress * 100.0

func _on_ark_completed() -> void:
	ark_bar.value = 100.0
	var tween := create_tween()
	tween.tween_property(ark_bar, "modulate", Color(1.4, 1.3, 0.8, 1.0), 0.25)
	tween.tween_property(ark_bar, "modulate", Color.WHITE, 0.4)
