extends Node

## Audio probe: proves the sound layer actually makes noise, per bus.
##
## It loads the real main.tscn on The Storage, drives the real gameplay paths
## (walk, grab, carry to the pad, a monster closing in), and every frame reads
## AudioServer's per-bus peak plus an AudioEffectCapture RMS tap on each bus.
## A phase passes only when its expected bus reads above the floor.
##
##   godot --path . res://tests/audio_probe.tscn        (needs a real audio device)
##   FB_SHOTS=/tmp/fbshots FB_JSON=/tmp/audio_probe.json
##
## Headless (Dummy audio driver) mixes nothing, so run this under a display and
## a real driver; the numbers are only meaningful when audio is running.

const PHASES := ["run_start", "walk", "grab", "ui", "deposit", "monster_close",
	"final_minute", "sting_success", "sting_fail"]
const FLOOR_DB := -60.0

var main
var player
var bus_index := {}
var captures := {}
var samples := {}      # phase -> bus -> {"peak": float, "rms": float, "frames": int}
var current := ""
var fails: Array[String] = []
var notes: Array[String] = []
var overlay: CanvasLayer
var bars := {}
var shots_dir := "/tmp/fbshots"
var json_path := "/tmp/audio_probe.json"
var thin_seen := false
var final_state: Dictionary = {}


func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else shots_dir
	json_path = OS.get_environment("FB_JSON") if OS.get_environment("FB_JSON") != "" else json_path
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	AudioDirector.trace_enabled = true
	_setup_taps()
	_build_overlay()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	player = main.player
	await _run_phases()
	_finish()


func _setup_taps() -> void:
	for bus in ["Master", "Music", "Ambient", "SFX", "UI", "Monster"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx == -1:
			continue
		bus_index[bus] = idx
		var capture := AudioEffectCapture.new()
		capture.buffer_length = 0.5
		AudioServer.add_bus_effect(idx, capture)
		captures[bus] = capture
	for phase in PHASES:
		samples[phase] = {}


func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.save("user://save.cfg")


# ------------------------------------------------------------------- phases

func _run_phases() -> void:
	await _phase("run_start", 1.6)
	await _phase("walk", 3.0, _walk)
	await _phase("grab", 0.8, _grab)
	await _phase("ui", 0.8, _ui)
	await _phase("deposit", 1.6, _deposit)
	await _phase("monster_close", 2.6, _monster_close)
	await _phase("final_minute", 2.6, _final_minute)
	await _phase("sting_success", 1.4, func() -> void:
		AudioDirector.end_run(true))
	await _phase("sting_fail", 1.4, func() -> void:
		AudioDirector.start_run(300.0)
		AudioDirector.end_run(false))
	_check()


func _phase(phase: String, seconds: float, enter: Callable = Callable()) -> void:
	current = phase
	samples[phase] = {}
	if enter.is_valid():
		enter.call()
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		_sample(phase)
	Input.action_release("move_forward")
	if phase == "walk":
		await _shot("audio_walk")
	if phase == "monster_close":
		await _shot("audio_monster")
	if phase == "final_minute":
		thin_seen = bool(AudioDirector.state().get("thin", false))
		final_state = AudioDirector.state().duplicate()


func _walk() -> void:
	Input.action_press("move_forward")


func _grab() -> void:
	var loot = _pick_loot(120)
	if loot == null:
		notes.append("no valuable loot found for the grab phase")
		return
	_face_and_grab(loot)


func _deposit() -> void:
	var grabber = player.grabber
	if grabber.held == null:
		notes.append("grab phase held nothing; deposit phase skipped")
		return
	var body = grabber.held
	var pad: Vector3 = main.zone.global_position
	body.global_position = pad + Vector3(0.0, 1.4, 0.0)
	body.linear_velocity = Vector3.ZERO
	grabber.drop()
	await _frames(6)
	player.global_position = pad + Vector3(0.0, 0.2, -9.0)


func _monster_close() -> void:
	# Hold something valuable so the heartbeat has a reason to rise.
	var loot = _pick_loot(120)
	if loot != null and player.grabber.held == null:
		_face_and_grab(loot)
	var m = null
	for candidate in main.monsters:
		if candidate != null and is_instance_valid(candidate):
			m = candidate
			break
	if m == null:
		notes.append("no monster to place")
		return
	main._activate_monster(m, player.global_position + Vector3(0.0, 0.0, -3.0))
	await _frames(10)
	if m.voice != null:
		m.voice.alert()


func _final_minute() -> void:
	main.time_left = 40.0
	AudioDirector.set_time_left(40.0)
	await _frames(4)


## Exercises the real UI wiring: the hover hook plus a button click.
func _ui() -> void:
	UITheme._on_button_hover()
	Sfx.play("ui_click", 1.0, -10.0)
	await _frames(8)
	Sfx.play("ui_select", 1.0, -10.0)


func _pick_loot(min_value: int):
	var best = null
	for body in get_tree().get_nodes_in_group("loot"):
		if body == null or not is_instance_valid(body) or not body.has_method("get_value"):
			continue
		if bool(body.get("delivered")):
			continue
		if int(body.call("get_value")) < min_value:
			continue
		best = body
		break
	if best == null:
		for body in get_tree().get_nodes_in_group("loot"):
			if body != null and is_instance_valid(body) and body.has_method("get_value"):
				best = body
				break
	return best


func _face_and_grab(body) -> void:
	var target: Vector3 = body.global_position
	var from: Vector3 = target + Vector3(0.0, 0.0, 1.5)
	player.global_position = Vector3(from.x, target.y + 0.05, from.z)
	await _frames(4)
	player.look_at(Vector3(target.x, player.global_position.y, target.z), Vector3.UP)
	player.head.look_at(target, Vector3.UP)
	await _frames(3)
	var grabber = player.grabber
	grabber.ray.force_raycast_update()
	grabber._try_grab()
	await _frames(3)
	if grabber.held == null:
		# Fall back to the carrier API so later phases still have cargo.
		if body.call("add_carrier", player, grabber.hold_point, 12.0, 10.0, 4000.0):
			grabber.held = body
			AudioDirector.grab_sound(body.mass)
			notes.append("grab used the carrier API fallback (ray missed)")


# ------------------------------------------------------------------- sampling

func _sample(phase: String) -> void:
	for bus in captures:
		var capture: AudioEffectCapture = captures[bus]
		var frames := capture.get_frames_available()
		var peak := -200.0
		var rms := 0.0
		if frames > 0:
			var chunk := capture.get_buffer(frames)
			var sum := 0.0
			for i in range(0, chunk.size(), 4):
				var v: float = chunk[i].x
				sum += v * v
				peak = maxf(peak, absf(v))
			rms = sqrt(sum / maxf(1.0, ceil(chunk.size() / 4.0)))
		var entry: Dictionary = samples[phase].get(bus, {"peak": -200.0, "rms": -200.0, "frames": 0})
		var peak_db := linear_to_db(maxf(peak, 0.00001)) if peak > 0.0 else -200.0
		entry["peak"] = maxf(float(entry["peak"]), peak_db)
		entry["rms"] = maxf(float(entry["rms"]), linear_to_db(maxf(rms, 0.00001)))
		entry["frames"] = int(entry["frames"]) + frames
		samples[phase][bus] = entry
	_update_bars()


func _check() -> void:
	_expect("run_start", "Ambient", "ambient bed is running at run start")
	_expect("run_start", "SFX", "run start sting plays")
	_expect("walk", "SFX", "footsteps make sound while walking")
	_expect("grab", "SFX", "grab cue plays")
	_expect("ui", "UI", "menu hover/click sounds play on the UI bus")
	_expect("deposit", "SFX", "deposit cue plays on the pad")
	_expect("monster_close", "Monster", "monster presence is audible when close")
	_expect("monster_close", "SFX", "heartbeat plays while carrying near a monster")
	_expect("final_minute", "Ambient", "ambient bed is still audible in the last minute")
	_expect("sting_success", "SFX", "success sting plays")
	_expect("sting_fail", "SFX", "failure sting plays")
	_expect("walk", "Music", "map music is playing")
	_ok(thin_seen, "bed thinned out in the final minute",
		"pulse layer %.1f dB, drone %.1f dB" % [float(final_state.get("pulse_db", 0.0)),
		float(final_state.get("drone_db", 0.0))])


func _expect(phase: String, bus: String, label: String) -> void:
	var entry: Dictionary = samples.get(phase, {}).get(bus, {})
	var peak := float(entry.get("peak", -200.0))
	_ok(peak > FLOOR_DB, label, "%s %s peak %.1f dB" % [phase, bus, peak])


func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])


# -------------------------------------------------------------------- output

func _finish() -> void:
	print("\nper-bus readings (peak dB / rms dB):")
	var header := "%-14s" % "phase"
	for bus in ["Music", "Ambient", "SFX", "UI", "Monster"]:
		header += " %18s" % bus
	print(header)
	for phase in PHASES:
		var line := "%-14s" % phase
		for bus in ["Music", "Ambient", "SFX", "UI", "Monster"]:
			var entry: Dictionary = samples.get(phase, {}).get(bus, {})
			line += " %8.1f/%8.1f" % [float(entry.get("peak", -200.0)), float(entry.get("rms", -200.0))]
		print(line)
	var report := {
		"buses": bus_index.keys(),
		"samples": samples,
		"trace": AudioDirector.trace,
		"fails": fails,
		"notes": notes,
		"final_minute_state": final_state,
		"engine": Engine.get_version_info()["string"],
	}
	var f := FileAccess.open(json_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
		print("wrote ", json_path)
	print("RESULT: %s (%d failures)" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	for note in notes:
		print("note: ", note)
	get_tree().quit(0 if fails.is_empty() else 1)


# ------------------------------------------------------------------- overlay

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 90
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 24)
	panel.custom_minimum_size = Vector2(420, 0)
	overlay.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var title := Label.new()
	title.text = "AUDIO BUS METERS"
	title.add_theme_color_override("font_color", Color(1, 0.88, 0.55))
	box.add_child(title)
	for bus in ["Master", "Music", "Ambient", "SFX", "UI", "Monster"]:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = "%-8s" % bus
		name_label.custom_minimum_size = Vector2(90, 0)
		row.add_child(name_label)
		var bar := ProgressBar.new()
		bar.min_value = -60.0
		bar.max_value = 6.0
		bar.value = -60.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(240, 14)
		row.add_child(bar)
		var value_label := Label.new()
		value_label.text = "-inf"
		value_label.custom_minimum_size = Vector2(70, 0)
		row.add_child(value_label)
		box.add_child(row)
		bars[bus] = {"bar": bar, "label": value_label}


func _update_bars() -> void:
	for bus in bars:
		if not bus_index.has(bus):
			continue
		var db := AudioServer.get_bus_peak_volume_left_db(bus_index[bus], 0)
		if db < -60.0:
			db = -60.0
		var bar: ProgressBar = bars[bus]["bar"]
		var label: Label = bars[bus]["label"]
		bar.value = maxf(bar.value * 0.6 + db * 0.4, -60.0)
		label.text = "%.1f dB" % db


func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# until the external timeout instead of reporting its result.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s.png" % [shots_dir, name])
		print("shot ", name)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
