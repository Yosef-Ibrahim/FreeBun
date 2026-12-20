extends Node

## Autoload `AudioDirector`: the run's sound design in one place.
##
## Layers, from the bottom up:
##   Ambient  - a drone plus a slow pulse under the map music, thinned out in
##              the last minute so the room feels emptier, not louder, and the
##              room's own tone (see room_tone.gd): the hum of the place, its
##              air, its water, and the small noises a building makes.
##   Monster  - per-monster 3D breathing/growls (see monster_voice.gd), plus the
##              player's own heartbeat, which is driven by proximity AND by what
##              you are carrying.
##   SFX/UI   - footsteps, grabs, drops, pad payouts, stings, menu clicks.
##
## Buses: Master -> Music -> Ambient, and Master -> SFX -> (UI, Monster). The
## ambient bed is ducked whenever a monster cue fires, so the thing that can eat
## you is never buried under the thing that sets the mood.

signal sting_played(kind: String)

const BUS_SETUP := [
	{"name": "Music", "send": "Master", "db": 0.0},
	{"name": "Ambient", "send": "Music", "db": -5.0},
	{"name": "SFX", "send": "Master", "db": 0.0},
	{"name": "UI", "send": "SFX", "db": -2.0},
	{"name": "Monster", "send": "SFX", "db": 1.5},
]

const DRONE_PATH := "res://assets/audio/ambient/drone.wav"
const PULSE_PATH := "res://assets/audio/ambient/pulse.wav"
const HUM_PATH := "res://assets/audio/ambient/pad_hum.wav"

const FINAL_MINUTE := 60.0
const DRONE_DB := -3.0
const PULSE_DB := -9.0
const DRONE_THIN_DB := -8.0
const PULSE_THIN_DB := -44.0
const AMBIENT_DUCK_DB := -9.0
const MUSIC_DUCK_DB := -3.5

var room: RoomTone
var _drone: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _hum: AudioStreamPlayer3D
var _heart: AudioStreamPlayer
var _heart_alt: AudioStreamPlayer
var _stings: Array[AudioStreamPlayer] = []
var _sting_next := 0

var _run_active := false
var _run_seconds := 0.0
var _time_left := 0.0
var _thin := false
var _drone_db := -60.0
var _pulse_db := -60.0
var _duck_timer := 0.0
var _duck_amount := 0.0
var _music_duck := 0.0
var _ambient_base_db := -5.0
var _music_base_db := 0.0

var player = null
var monsters: Array = []
var zone = null

var _threat := 0.0
var _beat_timer := 0.0
var _dub_timer := 0.0

## Evidence hook: when true, every cue is appended to `trace` with a timestamp.
var trace_enabled := false
var trace: Array = []
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_build_players()
	apply_settings()
	if has_node("/root/Settings"):
		Settings.settings_changed.connect(apply_settings)


func _ensure_buses() -> void:
	for spec in BUS_SETUP:
		var name: String = str(spec["name"])
		var idx := AudioServer.get_bus_index(name)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, name)
			AudioServer.set_bus_send(idx, str(spec["send"]))
			AudioServer.set_bus_volume_db(idx, float(spec["db"]))
		elif AudioServer.get_bus_send(idx) != str(spec["send"]):
			AudioServer.set_bus_send(idx, str(spec["send"]))


func _build_players() -> void:
	# The room layer lives here so it starts and stops with the run, and so every
	# duck that pulls the bed down pulls the room down with it.
	room = RoomTone.new()
	room.name = "RoomTone"
	add_child(room)
	_drone = _make_player(DRONE_PATH, "Ambient", -60.0)
	_pulse = _make_player(PULSE_PATH, "Ambient", -60.0)
	_heart = _make_player("res://assets/audio/sfx/heart_1.wav", "SFX", -60.0)
	_heart_alt = _make_player("res://assets/audio/sfx/heart_2.wav", "SFX", -60.0)
	for i in 3:
		_stings.append(_make_player("", "SFX", -6.0))
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = "Ambient"
	_hum.unit_size = 5.0
	_hum.max_distance = 34.0
	_hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_hum.volume_db = -60.0
	add_child(_hum)


func _make_player(path: String, bus: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = db
	if path != "" and ResourceLoader.exists(path):
		p.stream = _loop(load(path))
	add_child(p)
	return p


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


# ------------------------------------------------------------------ settings

func apply_settings() -> void:
	var master := 1.0
	var music := 0.7
	var sfx := 0.85
	var ambient := 0.8
	if has_node("/root/Settings"):
		master = Settings.master_volume
		music = Settings.music_volume
		sfx = Settings.sfx_volume
		ambient = Settings.ambient_volume
	_set_bus("Master", master)
	_set_bus("Music", music)
	_set_bus("SFX", sfx)
	_set_bus("UI", sfx)
	_set_bus("Monster", sfx)
	_ambient_base_db = linear_to_db(maxf(music * ambient, 0.0001))
	_music_base_db = linear_to_db(maxf(music, 0.0001))
	_set_bus("Ambient", music * ambient)
	_apply_duck()


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


# --------------------------------------------------------------------- world

## Called by game_manager once the level exists. The director polls these three
## references each frame instead of reaching into the scene itself.
func attach_world(player_node, monster_list: Array, pad_node) -> void:
	player = player_node
	monsters = monster_list
	zone = pad_node
	if zone != null and _hum != null:
		_hum.reparent(zone, false)
		_hum.position = Vector3(0.0, 1.2, 0.0)
		if _hum.stream == null and ResourceLoader.exists(HUM_PATH):
			_hum.stream = _loop(load(HUM_PATH))


## `tone` is the place's room profile (see `RoomTone.profile_for_level`). An
## empty dictionary means "no room layer", which is what a probe that only wants
## the bed asks for.
func start_run(run_seconds: float, tone: Dictionary = {}) -> void:
	_run_active = true
	_run_seconds = maxf(run_seconds, 1.0)
	_time_left = _run_seconds
	_thin = false
	_drone_db = -60.0
	_pulse_db = -60.0
	_duck_timer = 0.0
	_duck_amount = 0.0
	_music_duck = 0.0
	_beat_timer = 0.0
	_threat = 0.0
	_clock = 0.0
	if _drone != null:
		_drone.volume_db = _drone_db
		_drone.play()
	if _pulse != null:
		_pulse.volume_db = _pulse_db
		_pulse.play()
	if _hum != null:
		_hum.volume_db = -16.0
		_hum.play()
	if room != null:
		if tone.is_empty():
			room.stop()
		else:
			room.start(tone)
	sting("start")


func stop_run() -> void:
	_run_active = false
	_thin = false
	if room != null:
		room.stop()
	for p in [_drone, _pulse, _hum, _heart, _heart_alt]:
		if p != null:
			p.stop()
	_duck_timer = 0.0
	_duck_amount = 0.0
	_music_duck = 0.0
	_apply_duck()


func end_run(success: bool) -> void:
	sting("success" if success else "fail")
	stop_run()


## The clock the director uses for thinning and the final-minute cue.
func set_time_left(seconds: float) -> void:
	_time_left = maxf(seconds, 0.0)


func _process(delta: float) -> void:
	if not _run_active:
		return
	_clock += delta
	_update_bed(delta)
	_update_threat(delta)
	_update_duck(delta)
	if player != null and is_instance_valid(player) and _hum != null and zone != null:
		var d: float = player.global_position.distance_to(zone.global_position)
		var near: float = clampf(1.0 - d / 9.0, 0.0, 1.0)
		_hum.volume_db = -16.0 + near * 9.0


## The bed fades in over the first seconds, then thins out for the last minute.
func _update_bed(delta: float) -> void:
	if _time_left <= FINAL_MINUTE and not _thin:
		_thin = true
		sting("final_minute")
		_log("bed_thin", {"time_left": _time_left})
	var target_drone := DRONE_THIN_DB if _thin else DRONE_DB
	var target_pulse := PULSE_THIN_DB if _thin else PULSE_DB
	var rate := 1.2 if _thin else 0.6
	_drone_db = lerpf(_drone_db, target_drone, minf(delta * rate, 1.0))
	_pulse_db = lerpf(_pulse_db, target_pulse, minf(delta * rate, 1.0))
	if _drone != null:
		_drone.volume_db = _drone_db
	if _pulse != null:
		_pulse.volume_db = _pulse_db


## Heartbeat: proximity times what you are carrying. Empty hands, quiet heart.
func _update_threat(delta: float) -> void:
	var nearest := 999.0
	for m in monsters:
		if m == null or not is_instance_valid(m) or not m.is_visible_in_tree():
			continue
		var d: float = player.global_position.distance_to(m.global_position) if player != null else 999.0
		nearest = minf(nearest, d)
	var proximity: float = clampf(1.0 - (nearest - 2.0) / 14.0, 0.0, 1.0)
	var carried := _carried_value()
	var value_norm: float = clampf(float(carried) / 300.0, 0.0, 1.0)
	_threat = proximity * (0.22 + 0.78 * value_norm)
	if _threat < 0.10:
		return
	var interval: float = lerpf(0.95, 0.40, _threat)
	var db: float = lerpf(-30.0, -7.0, _threat)
	_beat_timer -= delta
	if _dub_timer > 0.0:
		_dub_timer -= delta
		if _dub_timer <= 0.0 and _heart_alt != null:
			_heart_alt.volume_db = db - 5.0
			_heart_alt.pitch_scale = lerpf(1.0, 1.08, _threat)
			_heart_alt.play()
			_note("heart_dub", "SFX", db - 5.0)
	if _beat_timer <= 0.0:
		_beat_timer = interval
		_dub_timer = 0.17
		if _heart != null:
			_heart.volume_db = db
			_heart.pitch_scale = lerpf(1.0, 1.05, _threat)
			_heart.play()
			_note("heart", "SFX", db)


func _carried_value() -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var grabber = player.get("grabber")
	if grabber == null:
		return 0
	var held = grabber.get("held")
	if held == null or not is_instance_valid(held):
		return 0
	if held.has_method("get_value"):
		return int(held.call("get_value"))
	return 0


func _update_duck(delta: float) -> void:
	var before := _duck_amount
	if _duck_timer > 0.0:
		_duck_timer -= delta
		if _duck_timer <= 0.0:
			_duck_amount = 0.0
	if not is_equal_approx(before, _duck_amount):
		_apply_duck()


## Called when a monster cue plays: get the ambient bed out of the way.
func duck(seconds := 1.6) -> void:
	_duck_timer = maxf(_duck_timer, seconds)
	_duck_amount = AMBIENT_DUCK_DB
	_music_duck = MUSIC_DUCK_DB
	_apply_duck()


func _apply_duck() -> void:
	var ambient := AudioServer.get_bus_index("Ambient")
	var music := AudioServer.get_bus_index("Music")
	if ambient != -1:
		AudioServer.set_bus_volume_db(ambient, _ambient_base_db + _duck_amount)
	if music != -1:
		AudioServer.set_bus_volume_db(music, _music_base_db + _music_duck)


# --------------------------------------------------------------------- cues

func note_step(db: float) -> void:
	_note("step", "SFX", db)


func note_monster_cue() -> void:
	_note("monster_cue", "Monster", -8.0)
	duck()


## Pad payout, scaled by what the thing was worth.
func deposit(value: int) -> void:
	var tier := 0
	var db := -8.0
	if value >= 300:
		tier = 3
		db = -3.0
	elif value >= 150:
		tier = 2
		db = -5.0
	elif value >= 60:
		tier = 1
		db = -7.0
	var sound_name: String = ["deposit_low", "deposit_mid", "deposit_high", "deposit_huge"][tier]
	_play_one(sound_name, db, randf_range(0.98, 1.02))
	_note("deposit_" + sound_name, "SFX", db)


func grab_sound(mass: float) -> void:
	_play_one("grab_heavy" if mass >= 8.0 else "grab_light", -8.0, randf_range(0.95, 1.06))
	_note("grab", "SFX", -8.0)


func drop_sound(mass: float) -> void:
	_play_one("drop_heavy" if mass >= 8.0 else "drop_light", -9.0, randf_range(0.95, 1.05))
	_note("drop", "SFX", -9.0)


func sting(kind: String) -> void:
	var sound_name := "sting_" + kind
	var stream := Sfx.stream(sound_name)
	if stream == null or _stings.is_empty():
		return
	var p := _stings[_sting_next]
	_sting_next = (_sting_next + 1) % _stings.size()
	p.stream = stream
	p.volume_db = -4.0
	p.pitch_scale = 1.0
	p.play()
	_note(sound_name, "SFX", -4.0)
	sting_played.emit(kind)


func _play_one(name: String, db: float, pitch: float) -> void:
	Sfx.play(name, pitch, db)


func _note(what: String, bus: String, db: float) -> void:
	_log(what, {"bus": bus, "db": db})


func _log(what: String, extra: Dictionary) -> void:
	if not trace_enabled:
		return
	var entry := {"t": _clock, "what": what, "threat": _threat, "time_left": _time_left}
	entry.merge(extra, true)
	trace.append(entry)
	if trace.size() > 800:
		trace.pop_front()


## Snapshot for the audio probe / debug overlay.
func state() -> Dictionary:
	return {
		"running": _run_active,
		"time_left": _time_left,
		"threat": _threat,
		"thin": _thin,
		"drone_db": _drone_db,
		"pulse_db": _pulse_db,
		"carried": _carried_value(),
		"room": room.state() if room != null else {},
	}
