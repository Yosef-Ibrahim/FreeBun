extends Node

## Autoload `Sfx`: loads pre-rendered original foley and comedy-horror WAV files
## from `res://assets/audio/sfx/` and round-robins across 8 AudioStreamPlayers.
## Keeps `Sfx.play(name, pitch, volume_db)` stable for all callers.

const VOICES := 8
const SFX_NAMES := [
	"pickup", "deliver", "throw", "drop", "break", "hurt", "death",
	"honk", "boing", "trip", "sulk", "dance", "talk", "step",
	"menu", "buy", "alert", "hide_in", "hide_out", "flashlight", "extract_tick",
	"ui_hover", "ui_click", "ui_select", "ui_open",
	"step_1", "step_2", "step_3", "step_4", "step_5", "step_6",
	"step_carry_1", "step_carry_2", "step_carry_3", "step_carry_4",
	"step_buddy_1", "step_buddy_2", "step_buddy_3",
	"grab_light", "grab_heavy", "drop_light", "drop_heavy",
	"deposit_low", "deposit_mid", "deposit_high", "deposit_huge",
	"heart_1", "heart_2", "breath_1", "breath_2", "breath_3", "growl_1", "growl_2",
	"sting_start", "sting_success", "sting_fail", "sting_final_minute",
	# Monster signatures: every role is identifiable by ear before it is visible.
	"listener_click", "brute_stomp", "brute_snort", "brute_charge",
	"swarm_skitter", "swarm_chitter", "mimic_hum", "mimic_call",
	# The room's own small noises, and the floor under the player's boots.
	"creak_1", "creak_2", "creak_3", "metal_settle_1", "metal_settle_2",
	"drip_1", "drip_2",
	"step_metal_1", "step_metal_2", "step_metal_3",
	"step_water_1", "step_water_2", "step_water_3",
	"step_wood_1", "step_wood_2", "step_wood_3",
	"step_stone_1", "step_stone_2", "step_stone_3",
]

var streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _next := 0
var _ui_next := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus()
	_load_streams()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for i in 4:
		var u := AudioStreamPlayer.new()
		u.bus = "UI" if AudioServer.get_bus_index("UI") != -1 else "SFX"
		add_child(u)
		_ui_players.append(u)

func play(sound_name: String, pitch := 1.0, volume_db := -8.0) -> void:
	if not streams.has(sound_name):
		return
	# Menu sounds live on the UI bus so the UI slider can ride them separately.
	var ui := sound_name.begins_with("ui_")
	var p: AudioStreamPlayer
	if ui and not _ui_players.is_empty():
		p = _ui_players[_ui_next]
		_ui_next = (_ui_next + 1) % _ui_players.size()
	else:
		p = _players[_next]
		_next = (_next + 1) % _players.size()
	p.stream = streams[sound_name]
	p.pitch_scale = clampf(pitch, 0.4, 2.5)
	p.volume_db = volume_db
	p.play()

## The stream for a sound name, or null. Lets callers own their own players
## (3D footsteps, monster breaths, the ambient bed) without duplicating the load.
func stream(sound_name: String) -> AudioStream:
	return streams.get(sound_name, null)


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
