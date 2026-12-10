extends Node

## Autoload `Sfx`: loads pre-rendered original foley and comedy-horror WAV files
## from `res://assets/audio/sfx/` and round-robins across 8 AudioStreamPlayers.
## Keeps `Sfx.play(name, pitch, volume_db)` stable for all callers.

const VOICES := 8
const SFX_NAMES := [
	"pickup", "deliver", "throw", "drop", "break", "hurt", "death",
	"honk", "boing", "trip", "sulk", "dance", "talk", "step",
	"menu", "buy", "alert", "hide_in", "hide_out", "flashlight", "extract_tick",
]

var streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_load_streams()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)

func play(sound_name: String, pitch := 1.0, volume_db := -8.0) -> void:
	if not streams.has(sound_name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = streams[sound_name]
	p.pitch_scale = clampf(pitch, 0.4, 2.5)
	p.volume_db = volume_db
	p.play()

func _ensure_bus() -> void:
	if AudioServer.get_bus_index("SFX") != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "SFX")
	AudioServer.set_bus_send(idx, "Master")

func _load_streams() -> void:
	for sound_name in SFX_NAMES:
		var path := "res://assets/audio/sfx/%s.wav" % sound_name
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream != null:
				streams[sound_name] = stream
