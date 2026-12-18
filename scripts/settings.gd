extends Node

## Autoload `Settings`: central persistent game settings + session menu state.
## Saved to `user://save.cfg` alongside progress/upgrades.

signal settings_changed

const SAVE_PATH := "user://save.cfg"

var master_volume := 1.0
var music_volume := 0.7
var sfx_volume := 0.85
var ambient_volume := 0.8
var mouse_sensitivity := 0.002
var invert_y := false
var sprint_toggle := false
var fov := 75.0
var fullscreen := true
var vsync := true
var head_bob := true
var screen_shake := true
var subtitles := true
var show_hints := true
var show_fps := false
var difficulty := 1 ## index into Difficulty.MODES (1 = Standard)
var adaptive_assist := true
var ui_scale := 1.0
var subtitle_size := 18
var reduced_motion := false
## First-run tutorial is shown once; replaying it from Help sets this false.
var tutorial_seen := false
## Voice: replies are offline OS text-to-speech; input needs a local recognizer.
var voice_replies := false
var voice_volume := 0.8
var voice_input := false
var chat_text_only := false

## Session flag: true on initial launch, false across Restart / Next Run / Map pick.
var start_in_menu := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	call_deferred("apply_all")

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", 0.7)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.85)), 0.0, 1.0)
	ambient_volume = clampf(float(cfg.get_value("audio", "ambient", 0.8)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value("settings", "mouse_sensitivity", 0.002)), 0.0005, 0.006)
	invert_y = bool(cfg.get_value("settings", "invert_y", false))
	sprint_toggle = bool(cfg.get_value("settings", "sprint_toggle", false))
	fov = clampf(float(cfg.get_value("settings", "fov", 75.0)), 60.0, 105.0)
	fullscreen = bool(cfg.get_value("settings", "fullscreen", true))
	vsync = bool(cfg.get_value("settings", "vsync", true))
	head_bob = bool(cfg.get_value("settings", "head_bob", true))
	screen_shake = bool(cfg.get_value("settings", "screen_shake", true))
	subtitles = bool(cfg.get_value("settings", "subtitles", true))
	show_hints = bool(cfg.get_value("settings", "show_hints", true))
	show_fps = bool(cfg.get_value("settings", "show_fps", false))
	difficulty = clampi(int(cfg.get_value("settings", "difficulty", 1)), 0, Difficulty.count() - 1)
	adaptive_assist = bool(cfg.get_value("settings", "adaptive_assist", true))
	ui_scale = clampf(float(cfg.get_value("settings", "ui_scale", 1.0)), 0.8, 1.15)
	subtitle_size = clampi(int(cfg.get_value("settings", "subtitle_size", 18)), 14, 30)
	reduced_motion = bool(cfg.get_value("settings", "reduced_motion", false))
	tutorial_seen = bool(cfg.get_value("settings", "tutorial_seen", false))
	voice_replies = bool(cfg.get_value("voice", "replies", false))
	voice_volume = clampf(float(cfg.get_value("voice", "volume", 0.8)), 0.0, 1.0)
	voice_input = bool(cfg.get_value("voice", "input", false))
	chat_text_only = bool(cfg.get_value("voice", "text_only", false))

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "ambient", ambient_volume)
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "invert_y", invert_y)
	cfg.set_value("settings", "sprint_toggle", sprint_toggle)
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "vsync", vsync)
	cfg.set_value("settings", "head_bob", head_bob)
	cfg.set_value("settings", "screen_shake", screen_shake)
	cfg.set_value("settings", "subtitles", subtitles)
	cfg.set_value("settings", "show_hints", show_hints)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "adaptive_assist", adaptive_assist)
	cfg.set_value("settings", "ui_scale", ui_scale)
	cfg.set_value("settings", "subtitle_size", subtitle_size)
	cfg.set_value("settings", "reduced_motion", reduced_motion)
	cfg.set_value("settings", "tutorial_seen", tutorial_seen)
	cfg.set_value("voice", "replies", voice_replies)
	cfg.set_value("voice", "volume", voice_volume)
	cfg.set_value("voice", "input", voice_input)
	cfg.set_value("voice", "text_only", chat_text_only)
	cfg.save(SAVE_PATH)

func apply_all() -> void:
	if has_node("/root/Music"):
		get_node("/root/Music").apply_volumes(master_volume, music_volume, sfx_volume)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
		var target_vsync := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(target_vsync)
	var window := get_window()
	if window != null and not is_equal_approx(window.content_scale_factor, ui_scale):
		window.content_scale_factor = ui_scale
	settings_changed.emit()

func reset_defaults() -> void:
	master_volume = 1.0
	music_volume = 0.7
	sfx_volume = 0.85
	ambient_volume = 0.8
	mouse_sensitivity = 0.002
	invert_y = false
	sprint_toggle = false
	fov = 75.0
	fullscreen = true
	vsync = true
	head_bob = true
	screen_shake = true
	subtitles = true
	show_hints = true
	show_fps = false
	difficulty = 1
	adaptive_assist = true
	ui_scale = 1.0
	subtitle_size = 18
	reduced_motion = false
	tutorial_seen = false
	voice_replies = false
	voice_volume = 0.8
	voice_input = false
	chat_text_only = false
	save()
	apply_all()

func reset_save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.erase_section("progress")
	cfg.erase_section("upgrades")
	cfg.erase_section("museum")
	cfg.save(SAVE_PATH)
