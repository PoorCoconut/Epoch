extends Resource
class_name MusicTrack

## The name of the track
@export var track_name: String = "New Track"

## Base, Drums, Fx, Pads, Vocals... (32 stems max across all sections)
@export var sections: Array[MusicSection] = []

## Presets of which layers should be playing
@export var cues: Array[MusicCue] = []

@export var bpm: int = 120
