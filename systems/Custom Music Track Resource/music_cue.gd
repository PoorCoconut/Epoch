extends Resource
class_name MusicCue

## Name you call from code, e.g. "explore" or "combat"
@export var cue_name: String = ""

## Section names and/or layer names, e.g. ["Base", "Tick", "Drum_Kick"]
@export var layers: PackedStringArray = []

@export var fade_time: float = 1.0
