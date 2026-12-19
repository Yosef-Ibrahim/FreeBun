class_name MonsterVoice
extends Node3D

## Positional presence for one monster: a looping signature you can locate by
## ear, plus a rarer one-shot growl. Distance attenuation is the engine's; the
## volume floor is low enough that the loop reads as "somewhere over there"
## until the thing is actually near you.
##
## Every role gets its own signature, because a monster you can identify by sound
## before you can see it is a monster you can make a decision about:
##
##   WATCHER   breath, slow and wet
##   LISTENER  dry tongue clicks and a wet inhale
##   STALKER   a huffing sniff, in and out
##   PATROLLER a breath under a servo whine
##   BRUTE     three heavy footfalls on tile, and grit dragged after them
##   SWARM     many small feet, never quite in step
##   MIMIC     the crew's own servo whine, detuned just enough to notice

@export var breath_volume_db := -14.0
@export var growl_volume_db := -8.0
@export var max_distance := 26.0
@export var unit_size := 4.0

## role id -> {"loop": stream name, "one": stream name, "pitch": float,
##             "unit": extra metres, "db": extra dB}
const PROFILES := {
	0: {"loop": "breath", "one": "growl", "pitch": 1.0, "unit": 0.0, "db": 0.0},
	1: {"loop": "listener_click", "one": "growl", "pitch": 1.12, "unit": -1.0, "db": -2.0},
	3: {"loop": "breath", "one": "growl", "pitch": 0.82, "unit": 1.0, "db": 1.0},
	4: {"loop": "breath", "one": "growl", "pitch": 0.94, "unit": 0.0, "db": 0.0},
	5: {"loop": "brute_stomp", "one": "brute_snort", "pitch": 0.88, "unit": 3.0, "db": 3.0},
	6: {"loop": "swarm_skitter", "one": "swarm_chitter", "pitch": 1.0, "unit": -2.5, "db": -3.0},
	7: {"loop": "mimic_hum", "one": "mimic_call", "pitch": 1.0, "unit": 1.0, "db": -1.0},
}

var _breath: AudioStreamPlayer3D
var _growl: AudioStreamPlayer3D
var _timer := 0.0
var _seed := 0
var _role := 0
var _profile: Dictionary = PROFILES[0]
var _interest := 0.0


func setup(seed_value: int, role := 0) -> void:
	_seed = seed_value
	_role = role
	_profile = PROFILES.get(role, PROFILES[0])
	position = Vector3(0.0, 1.7, 0.0)
	if _breath == null:
		_breath = AudioStreamPlayer3D.new()
		_breath.bus = "Monster"
		_breath.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(_breath)
	if _growl == null:
		_growl = AudioStreamPlayer3D.new()
		_growl.bus = "Monster"
		_growl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(_growl)
	var loop_name := str(_profile["loop"])
	var stream: AudioStream = null
	if loop_name == "breath":
		stream = Sfx.stream("breath_%d" % (1 + _seed % 3))
	else:
		stream = Sfx.stream(loop_name)
	_breath.stream = _loop(stream)
	_breath.unit_size = unit_size + float(_profile["unit"])
	_breath.max_distance = max_distance + float(_profile["unit"]) * 4.0
	_breath.volume_db = breath_volume_db + float(_profile["db"])
	_breath.pitch_scale = float(_profile["pitch"])
	_breath.play()

	var one_name := str(_profile["one"])
	if one_name == "growl":
		one_name = "growl_%d" % (1 + _seed % 2)
	_growl.stream = Sfx.stream(one_name)
	_growl.unit_size = unit_size + 1.0 + float(_profile["unit"])
	_growl.max_distance = max_distance + 6.0 + float(_profile["unit"]) * 4.0
	_growl.volume_db = growl_volume_db + float(_profile["db"])
	_growl.pitch_scale = float(_profile["pitch"])
	_timer = randf_range(4.0, 9.0)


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
		_play_one(0.0, 1.0)


## How interested this thing is, 0 (wandering) to 1 (locked on). The signature
## gets faster and louder as it closes in, which is the telegraph you hear
## before you see anything.
func interest(level: float) -> void:
	if _breath == null:
		return
	var t := clampf(level, 0.0, 1.0)
	_interest = t
	var base_pitch := float(_profile["pitch"])
	_breath.pitch_scale = lerpf(base_pitch, base_pitch * 1.35, t)
	_breath.volume_db = lerpf(breath_volume_db + float(_profile["db"]),
		breath_volume_db + float(_profile["db"]) + 7.0, t)
	if t > 0.5 and _growl != null:
		_growl.pitch_scale = lerpf(base_pitch, base_pitch * 0.8, t)


## A short, louder one-shot for the moment the monster actually notices you.
func alert() -> void:
	if _growl == null or not is_visible_in_tree():
		return
	_play_one(3.0, randf_range(0.92, 1.06))


## The lunge. Louder than the alert, and it lands on the Monster bus so the
## ambient bed ducks out of its way.
func charge() -> void:
	if _growl == null or not is_visible_in_tree():
		return
	var stream: AudioStream = Sfx.stream("brute_charge")
	if stream != null:
		_growl.stream = stream
	_play_one(5.0, 0.95)


## The mimic borrowing a crew member's voice.
func call_out() -> void:
	if _growl == null or not is_visible_in_tree():
		return
	_play_one(1.0, randf_range(0.9, 0.96))


func _play_one(extra_db: float, pitch: float) -> void:
	if _growl == null:
		return
	_growl.pitch_scale = pitch * float(_profile["pitch"])
	_growl.volume_db = growl_volume_db + float(_profile["db"]) + extra_db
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


## Evidence hook: which signature this body is currently carrying.
func signature() -> String:
	return "%s/%s@%.2f" % [str(_profile["loop"]), str(_profile["one"]),
		float(_breath.pitch_scale) if _breath != null else 0.0]
