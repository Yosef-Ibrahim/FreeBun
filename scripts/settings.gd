extends Node

## Autoload `Settings`: central persistent game settings + session menu state.
## Saved to `user://save.cfg` alongside progress/upgrades.
##
## Two things here are more than a value:
##
## 1. KEY BINDINGS. `binds` maps an action name to a physical keycode and is
##    written to `[input]` in the save. `apply_binds()` pushes it into InputMap,
##    so the controls page can rebind anything and the change survives a restart.
##    The project's own `project.godot` events stay the defaults: a bind is only
##    stored once the player changes it.
## 2. ACTION MODES. `action_modes` says whether an action is a single press
##    (a toggle) or has to be held. Everything that used to be hold-only is a
##    toggle by default, because a hold is a thing to learn and a press is not.

signal settings_changed

const SAVE_PATH := "user://save.cfg"

## Every action the controls page can rebind, in the order it lists them.
## `mode` is true for the actions that can be a toggle or a hold.
const BIND_GROUPS := [
	{"title": "MOVEMENT", "rows": [
		{"action": "move_forward", "label": "Forward"},
		{"action": "move_back", "label": "Back"},
		{"action": "move_left", "label": "Left"},
		{"action": "move_right", "label": "Right"},
		{"action": "sprint", "label": "Sprint", "mode": true},
		{"action": "crouch", "label": "Crouch", "mode": true},
	]},
	{"title": "HANDS", "rows": [
		{"action": "grab", "label": "Grab / release"},
		{"action": "drop", "label": "Drop"},
		{"action": "flashlight", "label": "Flashlight"},
		{"action": "use_item", "label": "Use supply"},
		{"action": "extract", "label": "Extract early"},
		{"action": "talk", "label": "Talk (makes noise)"},
	]},
	{"title": "CREW", "rows": [
		{"action": "buddy_fetch", "label": "Fetch"},
		{"action": "buddy_stay", "label": "Stay"},
		{"action": "buddy_distract", "label": "Distract"},
		{"action": "buddy_regroup", "label": "Regroup"},
		{"action": "buddy_energy", "label": "Ask for energy"},
	]},
	{"title": "SYSTEM", "rows": [
		{"action": "pause", "label": "Pause"},
		{"action": "chat", "label": "Type to a buddy"},
		{"action": "voice_talk", "label": "Push to talk"},
	]},
]

var master_volume := 1.0
var music_volume := 0.7
var sfx_volume := 0.85
var ambient_volume := 0.8
var mouse_sensitivity := 0.002
var invert_y := false
## True when sprint is a single press. Backed by `action_modes`.
var sprint_toggle := true:
	get:
		return mode_of("sprint") == "toggle"
	set(value):
		action_modes["sprint"] = "toggle" if value else "hold"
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

## action -> physical keycode, for the actions the player has changed.
var binds: Dictionary = {}
## action -> "toggle" | "hold", for the actions that can be either.
var action_modes: Dictionary = {"sprint": "toggle", "crouch": "toggle"}
## The project's own event for each action, captured once at boot so a bind can
## always be undone without guessing.
var _defaults: Dictionary = {}

## Session flag: true on initial launch, false across Restart / Next Run / Map pick.
var start_in_menu := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cache_defaults()
	load_settings()
	apply_binds()
	call_deferred("apply_all")

func _cache_defaults() -> void:
	_defaults.clear()
	for group in BIND_GROUPS:
		for row in group["rows"]:
			var action := str(row["action"])
			var events := InputMap.action_get_events(action)
			for event in events:
				if event is InputEventKey:
					_defaults[action] = (event as InputEventKey).physical_keycode
					break

## The key an action uses right now: the player's bind, or the project default.
func key_of(action: String) -> int:
	if binds.has(action):
		return int(binds[action])
	return int(_defaults.get(action, 0))

func default_key_of(action: String) -> int:
	return int(_defaults.get(action, 0))

## "Toggle" or "Hold" for an action. Anything not listed is a plain press.
func mode_of(action: String) -> String:
	return str(action_modes.get(action, "toggle"))

func set_mode(action: String, mode: String) -> void:
	action_modes[action] = "hold" if mode == "hold" else "toggle"
	save()
	settings_changed.emit()

## True when the action is a single press rather than something to hold.
func is_toggle(action: String) -> bool:
	return mode_of(action) == "toggle"

## Replaces the action's events with the player's key. Returns false when the
## key is already somebody else's, so the page can say which.
func set_bind(action: String, keycode: int) -> bool:
	if keycode == 0:
		return false
	for group in BIND_GROUPS:
		for row in group["rows"]:
			var other := str(row["action"])
			if other != action and key_of(other) == keycode:
				return false
	binds[action] = keycode
	save()
	apply_binds()
	settings_changed.emit()
	return true

## Which action already owns this key, for the "that key is taken" line.
func action_holding(keycode: int) -> String:
	for group in BIND_GROUPS:
		for row in group["rows"]:
			if key_of(str(row["action"])) == keycode:
				return str(row["label"])
	return ""

func clear_bind(action: String) -> void:
	binds.erase(action)
	save()
	apply_binds()
	settings_changed.emit()

func reset_binds() -> void:
	binds.clear()
	action_modes = {"sprint": "toggle", "crouch": "toggle"}
	save()
	apply_binds()
	settings_changed.emit()

## Pushes `binds` into InputMap. Every action in BIND_GROUPS keeps exactly one
## key event, so a rebound action can never fire two keys at once.
func apply_binds() -> void:
	for group in BIND_GROUPS:
		for row in group["rows"]:
			var action := str(row["action"])
			if not InputMap.has_action(action):
				continue
			var keycode := key_of(action)
			if keycode == 0:
				continue
			InputMap.action_erase_events(action)
			var event := InputEventKey.new()
			event.physical_keycode = keycode
			InputMap.action_add_event(action, event)

## "Left Shift", "Ctrl", "E": what the player reads on the controls page.
static func key_text(keycode: int) -> String:
	if keycode == 0:
		return "-"
	var text := OS.get_keycode_string(keycode)
	if text == "":
		return "-"
	return text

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
	# An old save stores the sprint choice as a bool; the new one stores modes.
	action_modes["sprint"] = "toggle" if bool(cfg.get_value("settings", "sprint_toggle", true)) else "hold"
	action_modes["crouch"] = str(cfg.get_value("controls", "mode.crouch", "toggle"))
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
	binds.clear()
	if cfg.has_section("input"):
		for key in cfg.get_section_keys("input"):
			if not str(key).begins_with("key."):
				continue
			var action := str(key).substr(4)
			var code := int(cfg.get_value("input", key, 0))
			if code != 0:
				binds[action] = code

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
	for action in action_modes:
		cfg.set_value("controls", "mode.%s" % str(action), str(action_modes[action]))
	for action in binds:
		cfg.set_value("input", "key.%s" % str(action), int(binds[action]))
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
	binds.clear()
	action_modes = {"sprint": "toggle", "crouch": "toggle"}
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
	apply_binds()
	apply_all()

## Wipes the progress of the case that is open, and nothing else: settings,
## key binds and the other two cases stay exactly as they were.
func reset_save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.erase_section("progress")
	cfg.erase_section("upgrades")
	cfg.erase_section("museum")
	cfg.erase_section("unlocks")
	cfg.erase_section("stats")
	cfg.erase_section("items")
	cfg.erase_section("crew")
	cfg.erase_section("endless")
	cfg.save(SAVE_PATH)
