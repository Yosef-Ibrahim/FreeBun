class_name MonsterVoice
extends Node3D

## Positional presence for one monster: a looping breath you can locate by ear,
## plus the occasional growl. Distance attenuation is the engine's; the volume
## floor is low enough that the breath reads as "somewhere over there" until the
## thing is actually near you.

@export var breath_volume_db := -14.0
@export var growl_volume_db := -8.0
@export var max_distance := 26.0
@export var unit_size := 4.0

var _breath: AudioStreamPlayer3D
var _growl: AudioStreamPlayer3D
var _timer := 0.0
var _seed := 0


func setup(seed_value: int) -> void:
	_seed = seed_value
	position = Vector3(0.0, 1.7, 0.0)
	_breath = AudioStreamPlayer3D.new()
	_breath.bus = "Monster"
	_breath.unit_size = unit_size
	_breath.max_distance = max_distance
	_breath.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_breath.volume_db = breath_volume_db
	_breath.stream = _loop(Sfx.stream("breath_%d" % (1 + _seed % 3)))
	add_child(_breath)
	_growl = AudioStreamPlayer3D.new()
	_growl.bus = "Monster"
	_growl.unit_size = unit_size + 1.0
	_growl.max_distance = max_distance + 6.0
	_growl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_growl.volume_db = growl_volume_db
	_growl.stream = Sfx.stream("growl_%d" % (1 + _seed % 2))
	add_child(_growl)
	_timer = randf_range(4.0, 9.0)
	_breath.play()


func _process(delta: float) -> void:
	if _breath == null:
		return
	if not is_visible_in_tree():
		if _breath.playing:
			_breath.stop()
		return
	if not _breath.playing:
		_breath.play()
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(9.0, 17.0)
		_growl.pitch_scale = randf_range(0.85, 1.05)
		_growl.play()
		AudioDirector.note_monster_cue()


## How interested this thing is, 0 (wandering) to 1 (locked on). The breath
## gets faster and louder as it closes in, which is the telegraph you hear
## before you see anything.
func interest(level: float) -> void:
	if _breath == null:
		return
	var t := clampf(level, 0.0, 1.0)
	_breath.pitch_scale = lerpf(1.0, 1.35, t)
	_breath.volume_db = lerpf(breath_volume_db, breath_volume_db + 7.0, t)
	if t > 0.5 and _growl != null:
		_growl.pitch_scale = lerpf(1.0, 0.8, t)


## A short, louder growl for the moment the monster actually notices you.
func alert() -> void:
	if _growl == null or not is_visible_in_tree():
		return
	_growl.pitch_scale = randf_range(0.9, 1.1)
	_growl.volume_db = growl_volume_db + 3.0
	_growl.play()
	AudioDirector.note_monster_cue()


func _loop(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		if wav.stereo:
			bytes *= 2
		wav.loop_end = wav.data.size() / maxi(bytes, 1)
		return wav
	return stream
