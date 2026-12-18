extends Node2D

@export_file("*.tscn") var level: String
@export var fade_duration: float = 0.55

@onready var label_1: RichTextLabel = $Label1
@onready var label_2: RichTextLabel = $Label2
@onready var label_3: RichTextLabel = $Label3
@onready var label_4: RichTextLabel = $Label4
@onready var label_5: RichTextLabel = $Label5
@onready var label_6: RichTextLabel = $Label6
@onready var press_any_continue: RichTextLabel = $PressAnyContinue

var _labels: Array[RichTextLabel] = []
var _current_index: int = 0
var _waiting_for_input: bool = false
var _transitioning: bool = false
var _active_tween: Tween

func _ready() -> void:
	MusicManager.change_music("Epochalypse", "Normal")

	_labels = [label_1, label_2, label_3, label_4, label_5, label_6]

	# Hide all labels immediately so they don't overlap on frame 1
	for lbl in _labels:
		lbl.modulate.a = 0.0
	press_any_continue.modulate.a = 0.0

	_show_label(0)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _active_tween and _active_tween.is_valid():
			_active_tween.kill()
		_finish_tutorial()
		return
	
	# Accept any keyboard press (ignore held key echo) or mouse click
	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_click: bool = event is InputEventMouseButton and event.pressed

	if not (is_key or is_click):
		return

	if _waiting_for_input and not _transitioning:
		_advance_to_next()

func _show_label(index: int) -> void:
	if index >= _labels.size():
		_finish_tutorial()
		return

	_transitioning = true
	_waiting_for_input = false
	_current_index = index

	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween()
	# 1. Fade in the current tutorial text
	_active_tween.tween_property(_labels[index], "modulate:a", 1.0, fade_duration)
	# 2. Fade in "Press any to continue" right after
	_active_tween.tween_property(press_any_continue, "modulate:a", 1.0, fade_duration * 0.6)
	_active_tween.tween_callback(func() -> void:
		_transitioning = false
		_waiting_for_input = true
	)

func _advance_to_next() -> void:
	_transitioning = true
	_waiting_for_input = false

	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()

	_active_tween = create_tween().set_parallel(true)
	# Fade out both the current label and the continue prompt at the same time
	_active_tween.tween_property(_labels[_current_index], "modulate:a", 0.0, fade_duration * 0.7)
	_active_tween.tween_property(press_any_continue, "modulate:a", 0.0, fade_duration * 0.4)
	_active_tween.chain().tween_callback(func() -> void:
		_show_label(_current_index + 1)
	)

func _finish_tutorial() -> void:
	if level != "":
		GameManager.load_next_level(level)


func _on_skip_button_pressed() -> void:
	if _active_tween and _active_tween.is_valid():
			_active_tween.kill()
	_finish_tutorial()
