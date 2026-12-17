extends Node

signal track_changed(track_name: String)
signal layers_changed(active_layers: PackedStringArray)

const BUS := "Music"

## Drag your MusicTrack resources here in the Inspector
@export var music_tracks: Array[MusicTrack] = []

var current_track: MusicTrack

var _player: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _names: Array[String] = []          # layer index -> layer name
var _sections: Array[String] = []       # layer index -> section name (lowercase)
var _gains: Array[float] = []           # layer index -> current fade (0..1)
var _enabled: Array[bool] = []          # layer index -> should it be playing?
var _section_volumes: Dictionary = {}   # section name -> 0..1, kept between tracks
var _tweens: Dictionary = {}


## Start a track. All stems start together; the cue decides which are audible.
## An empty cue means everything is audible.
func change_music(track_name: String, cue_name: String = "", crossfade_time: float = 2.0) -> void:
	var track := _find_track(track_name)
	if track == null:
		push_error("MusicManager: Track '%s' not found!" % track_name)
		return
	if track == current_track:
		if cue_name != "":
			apply_cue(cue_name)
		return

	stop_music(crossfade_time)
	current_track = track
	_sync = AudioStreamSynchronized.new()

	var streams: Array[AudioStream] = []
	for section in track.sections:
		for stem in section.stems:
			if streams.size() >= AudioStreamSynchronized.MAX_STREAMS:
				push_warning("MusicManager: too many stems, extras ignored")
				break
			streams.append(stem)
			_names.append(stem.resource_path.get_file().get_basename())
			_sections.append(section.section_name.to_lower())

	_sync.stream_count = streams.size()
	for i in streams.size():
		if streams[i] is AudioStreamOggVorbis:
			streams[i].loop = true
		_sync.set_sync_stream(i, streams[i])
		_gains.append(0.0)
		_enabled.append(false)

	var cue := _find_cue(cue_name)
	if cue_name != "" and cue == null:
		push_warning("MusicManager: Cue '%s' not found, playing everything" % cue_name)
	var wanted: Array[int] = []
	if cue:
		wanted = _resolve(Array(cue.layers))
	else:
		wanted.assign(range(streams.size()))
	for i in wanted:
		_enabled[i] = true
		_gains[i] = 1.0
	for i in streams.size():
		_update_volume(i)

	_player = AudioStreamPlayer.new()
	_player.stream = _sync
	_player.bus = BUS
	_player.volume_linear = 0.0
	add_child(_player)
	_player.play()
	_fade("player", _player, 0.0, 1.0, crossfade_time,
			func(v: float): _player.volume_linear = v)

	track_changed.emit(track.track_name)
	layers_changed.emit(get_active_layers())


func stop_music(fade_time: float = 2.0) -> void:
	if _player == null:
		return
	for key in _tweens.keys():
		if not key.begins_with("section:"):
			_tweens[key].kill()
			_tweens.erase(key)

	var old := _player
	_player = null
	current_track = null
	_sync = null
	_names.clear()
	_sections.clear()
	_gains.clear()
	_enabled.clear()

	var tween := create_tween()
	tween.tween_property(old, "volume_linear", 0.0, maxf(fade_time, 0.01))
	tween.tween_callback(old.queue_free)


## Switch to a preset made in the Inspector
func apply_cue(cue_name: String, fade_time: float = -1.0) -> void:
	var cue := _find_cue(cue_name)
	if cue == null:
		push_warning("MusicManager: Cue '%s' not found" % cue_name)
		return
	set_layers(Array(cue.layers), cue.fade_time if fade_time < 0.0 else fade_time)


## ONLY these play. Accepts section names and/or layer names.
func set_layers(items: Array, fade_time: float = 1.0) -> void:
	var wanted := _resolve(items)
	for i in _names.size():
		_set_enabled(i, i in wanted, fade_time)
	layers_changed.emit(get_active_layers())


## Bring these in, leave everything else alone
func add_layers(items: Array, fade_time: float = 1.0) -> void:
	for i in _resolve(items):
		_set_enabled(i, true, fade_time)
	layers_changed.emit(get_active_layers())


## Take these out, leave everything else alone
func remove_layers(items: Array, fade_time: float = 1.0) -> void:
	for i in _resolve(items):
		_set_enabled(i, false, fade_time)
	layers_changed.emit(get_active_layers())


## Play only the first `amount` layers of a section (0 = none)
func set_section_amount(section_name: String, amount: int, fade_time: float = 1.0) -> void:
	var count := 0
	for i in _resolve([section_name]):
		_set_enabled(i, count < amount, fade_time)
		count += 1
	layers_changed.emit(get_active_layers())


## Volume of a whole section, 0.0 to 1.0
func set_section_volume(section_name: String, volume: float, fade_time: float = 1.0) -> void:
	var key := section_name.to_lower()
	_fade("section:" + key, self, _section_volumes.get(key, 1.0), clampf(volume, 0.0, 1.0),
			fade_time, func(v: float):
				_section_volumes[key] = v
				for i in _names.size():
					if _sections[i] == key:
						_update_volume(i))


func get_active_layers() -> PackedStringArray:
	var result := PackedStringArray()
	for i in _names.size():
		if _enabled[i]:
			result.append(_names[i])
	return result


# --- internals ---

func _set_enabled(i: int, on: bool, fade_time: float) -> void:
	_enabled[i] = on
	_fade("layer:%d" % i, self, _gains[i], 1.0 if on else 0.0, fade_time,
			func(v: float):
				_gains[i] = v
				_update_volume(i))


func _update_volume(i: int) -> void:
	var linear: float = _gains[i] * _section_volumes.get(_sections[i], 1.0)
	_sync.set_sync_stream_volume(i, maxf(linear_to_db(linear), -80.0))


# One tween per key, so a new call always overrides the old fade
func _fade(key: String, owner_node: Node, from: float, to: float, time: float, setter: Callable) -> void:
	if _tweens.has(key):
		_tweens[key].kill()
		_tweens.erase(key)
	if time <= 0.0:
		setter.call(to)
		return
	var tween := owner_node.create_tween()
	tween.tween_method(setter, from, to, time)
	_tweens[key] = tween


# Turns ["Base", "Tick"] into layer indices
func _resolve(items: Array) -> Array[int]:
	var result: Array[int] = []
	for item in items:
		var wanted := String(item).to_lower()
		var found := false
		for i in _names.size():
			if _sections[i] == wanted or _names[i].to_lower() == wanted:
				found = true
				if not i in result:
					result.append(i)
		if not found:
			push_warning("MusicManager: no section or layer called '%s'" % item)
	return result


func _find_track(track_name: String) -> MusicTrack:
	for track in music_tracks:
		if track.track_name.to_lower() == track_name.to_lower():
			return track
	return null


func _find_cue(cue_name: String) -> MusicCue:
	if current_track:
		for cue in current_track.cues:
			if cue.cue_name.to_lower() == cue_name.to_lower():
				return cue
	return null
