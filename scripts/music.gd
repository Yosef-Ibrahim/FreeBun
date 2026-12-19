extends Node

## Autoload `Music`: seamless looping multi-instrument WAV tracks per map and menu,
## plus audio bus management for Master / Music / SFX volumes.

const TRACKS := [
	"res://assets/audio/music/storage.wav",
	"res://assets/audio/music/cold.wav",
	"res://assets/audio/music/vault.wav",
	"res://assets/audio/music/boiler.wav",
	"res://assets/audio/music/attic.wav",
	"res://assets/audio/music/pyramid.wav",
]
const MENU_TRACK := "res://assets/audio/music/menu.wav"

var _player: AudioStreamPlayer
var _current_path := ""
var _chasing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = -6.0
	add_child(_player)

func play_menu() -> void:
	_chasing = false
	_play_path(MENU_TRACK)

## Silence the bed without picking a new track: the museum is its own room tone.
func stop() -> void:
	_chasing = false
	_current_path = ""
	if _player != null:
		_player.stop()

func play_theme(index: int) -> void:
	_chasing = false
	var path: String = TRACKS[clampi(index, 0, TRACKS.size() - 1)]
	_play_path(path)

func set_chase_intensity(active: bool) -> void:
	if _chasing == active:
		return
	_chasing = active
	if _player == null:
		return
	var target_pitch := 1.06 if active else 1.0
	var target_vol := -3.5 if active else -6.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_player, "pitch_scale", target_pitch, 0.4)
	tw.tween_property(_player, "volume_db", target_vol, 0.4)

func _play_path(path: String) -> void:
	if path == _current_path and _player.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var loaded := load(path)
	if loaded == null:
		return
	_current_path = path
	var stream := loaded.duplicate()
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		if wav.stereo:
			bytes_per_sample *= 2
		wav.loop_end = wav.data.size() / maxi(bytes_per_sample, 1)
	_player.stream = stream
	_player.pitch_scale = 1.0
	_player.volume_db = -6.0
	_player.play()

func apply_volumes(master_vol: float, music_vol: float, sfx_vol: float) -> void:
	_set_bus_db("Master", master_vol)
	_set_bus_db("Music", music_vol)
	_set_bus_db("SFX", sfx_vol)

func _set_bus_db(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(idx, value <= 0.001)

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
