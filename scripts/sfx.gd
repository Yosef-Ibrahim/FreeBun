extends Node

const RATE := 22050

var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_build_streams()

func play(sound: String, pitch := 1.0, volume_db := -8.0) -> void:
	if not streams.has(sound):
		return
	var p: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()

func _build_streams() -> void:
	streams["pickup"] = _make([
		{"f0": 520.0, "f1": 780.0, "dur": 0.07, "wave": "square", "vol": 0.22},
		{"f0": 780.0, "f1": 1040.0, "dur": 0.08, "wave": "square", "vol": 0.18},
	])
	streams["deliver"] = _make([
		{"f0": 523.0, "f1": 523.0, "dur": 0.09, "wave": "sine", "vol": 0.24},
		{"f0": 659.0, "f1": 659.0, "dur": 0.09, "wave": "sine", "vol": 0.24},
		{"f0": 784.0, "f1": 784.0, "dur": 0.09, "wave": "sine", "vol": 0.24},
		{"f0": 1047.0, "f1": 1047.0, "dur": 0.14, "wave": "sine", "vol": 0.26},
	])
	streams["throw"] = _make([
		{"f0": 260.0, "f1": 80.0, "dur": 0.2, "wave": "saw", "vol": 0.16},
	])
	streams["drop"] = _make([
		{"f0": 120.0, "f1": 60.0, "dur": 0.1, "wave": "square", "vol": 0.2},
	])
	streams["break"] = _make([
		{"f0": 180.0, "f1": 40.0, "dur": 0.22, "wave": "noise", "vol": 0.3},
		{"f0": 110.0, "f1": 45.0, "dur": 0.2, "wave": "square", "vol": 0.18},
	])
	streams["hurt"] = _make([
		{"f0": 330.0, "f1": 120.0, "dur": 0.22, "wave": "saw", "vol": 0.24},
	])
	streams["death"] = _make([
		{"f0": 440.0, "f1": 60.0, "dur": 0.55, "wave": "saw", "vol": 0.26},
		{"f0": 90.0, "f1": 40.0, "dur": 0.4, "wave": "noise", "vol": 0.22},
	])
	streams["honk"] = _make([
		{"f0": 180.0, "f1": 140.0, "dur": 0.16, "wave": "square", "vol": 0.26},
		{"f0": 140.0, "f1": 190.0, "dur": 0.18, "wave": "square", "vol": 0.24},
	])
	streams["boing"] = _make([
		{"f0": 200.0, "f1": 900.0, "dur": 0.16, "wave": "sine", "vol": 0.26},
		{"f0": 900.0, "f1": 250.0, "dur": 0.24, "wave": "sine", "vol": 0.2},
	])
	streams["trip"] = _make([
		{"f0": 300.0, "f1": 90.0, "dur": 0.28, "wave": "sine", "vol": 0.22},
	])
	streams["sulk"] = _make([
		{"f0": 160.0, "f1": 90.0, "dur": 0.3, "wave": "saw", "vol": 0.16},
	])
	streams["dance"] = _make([
		{"f0": 440.0, "f1": 440.0, "dur": 0.1, "wave": "square", "vol": 0.16},
		{"f0": 660.0, "f1": 660.0, "dur": 0.1, "wave": "square", "vol": 0.16},
		{"f0": 880.0, "f1": 880.0, "dur": 0.14, "wave": "square", "vol": 0.16},
	])
	streams["talk"] = _make([
		{"f0": 300.0, "f1": 430.0, "dur": 0.09, "wave": "square", "vol": 0.2},
		{"f0": 400.0, "f1": 260.0, "dur": 0.11, "wave": "square", "vol": 0.18},
	])

func _make(segments: Array) -> AudioStreamWAV:
	var total := 0
	for seg in segments:
		total += int(float(seg["dur"]) * RATE)
	var data := PackedByteArray()
	data.resize(total * 2)
	var idx := 0
	for seg in segments:
		var n := int(float(seg["dur"]) * RATE)
		var phase := 0.0
		var f0: float = seg["f0"]
		var f1: float = seg["f1"]
		var wave: String = seg["wave"]
		var vol: float = seg["vol"]
		for i in n:
			var t := float(i) / float(maxi(n, 1))
			phase += lerpf(f0, f1, t) / float(RATE)
			var raw := 0.0
			match wave:
				"sine":
					raw = sin(TAU * phase)
				"square":
					raw = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				"saw":
					raw = 2.0 * fmod(phase, 1.0) - 1.0
				"noise":
					raw = randf_range(-1.0, 1.0)
				_:
					raw = sin(TAU * phase)
			var env := clampf(minf(t / 0.06, (1.0 - t) / 0.1), 0.0, 1.0)
			var v := int(clampf(raw * vol * env, -1.0, 1.0) * 32767.0)
			data[idx] = v & 0xFF
			data[idx + 1] = (v >> 8) & 0xFF
			idx += 2
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream
