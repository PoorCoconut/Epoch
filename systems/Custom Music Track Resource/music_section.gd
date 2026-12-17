extends Resource
class_name MusicSection

## Section name, e.g. "Base", "Drums", "Fx"
@export var section_name: String = ""

## The layers in this section. Each layer is named after its file (Drum_Kick.ogg -> "Drum_Kick").
## Order matters for set_section_amount(): the first ones come in first.
@export var stems: Array[AudioStream] = []
