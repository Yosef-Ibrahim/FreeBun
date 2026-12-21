extends Node

## Feel-round probe: the five changes, measured rather than asserted.
##
##  1. the HUD recedes in the dark and comes back when something needs it
##  2. Bolt and Rusty are muted, rim-lit, smaller-eyed and tilted, and their
##     glint only exists in the dark
##  3. the room layer is running, on the Ambient bus, and the floor changes the
##     player's step samples
##  4. every monster's approach is audible further out than it can be seen or
##     crossed in the time a player needs
##  5. the opening story plays on every launch and one key gets past it
##
##   godot --headless --path . res://tests/feel_probe.tscn
##
## Headless is enough: every check reads state, not pixels. The frames are taken
## by `tests/feel_shots.tscn`.

const MONSTER_SCENE := preload("res://scenes/monster/monster.tscn")

var main
var fails: Array[String] = []
var test_light: OmniLight3D

func _ready() -> void:
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	_write_save()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _seconds(0.6)
	await _buddy_look_phase()
	await _hud_phase()
	await _room_phase()
	await _approach_phase()
	await _story_phase()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _seconds(s: float) -> void:
	await _frames(int(ceil(s * 60.0)))

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])
		if main != null and main.hud != null:
			print("      hud alpha=%.3f attention=%.2f light=%.2f near=%s low=%s time=%.0f" % [
				main.hud.hud_alpha(), main.hud._attention, main.hud.light_level(),
				str(main.hud._monster_near), str(main.hud._low_time), main.time_left])

func _write_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.save("user://save.cfg")

func _buddy(id: String):
	return main._buddy_by_id(id)

func _parts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(node)
	return out

func _group_parts(root: Node, group: String) -> Array:
	var out: Array = []
	for node in _parts(root):
		if (node as Node).is_in_group(group):
			out.append(node)
	return out

## A lamp over the player, so "a lit room" does not depend on where the level's
## own fixtures happen to be.
func _set_lit(on: bool) -> void:
	if on:
		if test_light == null or not is_instance_valid(test_light):
			test_light = OmniLight3D.new()
			test_light.light_energy = 3.2
			test_light.omni_range = 16.0
			# Under the level, so the HUD's gauge - which is bound to the level
			# and re-scans it - actually counts it.
			main.get_node("LevelRoot").get_child(0).add_child(test_light)
		test_light.global_position = main.player.global_position + Vector3(0, 2.6, 0)
		test_light.light_energy = 3.2
	elif test_light != null and is_instance_valid(test_light):
		test_light.light_energy = 0.0

## The lights-out twist, exactly as `night_event_runner` does it: every fixture
## the level owns goes to zero and the ambient drops to the blackout floor.
func _blackout(on: bool) -> void:
	for node in main.get_node("LevelRoot").find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			continue
		if on:
			(node as Light3D).set_meta("feel_probe_energy", (node as Light3D).light_energy)
			(node as Light3D).light_energy = 0.0
		elif (node as Light3D).has_meta("feel_probe_energy"):
			(node as Light3D).light_energy = float((node as Light3D).get_meta("feel_probe_energy"))
	for node in main.get_node("LevelRoot").find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env != null:
			env.ambient_light_energy = 0.22 if on else 1.15

# ------------------------------------------------------- 2. the buddies

## Every monster off the map for a while, so a quiet HUD frame is genuinely
## quiet: this is the state a player is in between waves.
func _park_monsters() -> void:
	for m in main.monsters:
		if is_instance_valid(m):
			m.process_mode = Node.PROCESS_MODE_DISABLED
			m.visible = false

func _buddy_look_phase() -> void:
	_set_lit(true)
	main.hud.bind_level(main.get_node("LevelRoot").get_child(0), main.player)
	await _seconds(2.4)
	for id in ["bolt", "rusty"]:
		var buddy = _buddy(id)
		_ok(buddy != null, "%s is in the room" % id)
		if buddy == null:
			continue
		var parts := _parts(buddy.mesh)
		_ok(parts.size() > 20, "%s still has his whole body" % id, "%d parts" % parts.size())
		# Muted: nothing saturated is allowed to also be bright.
		var loud := ""
		for part in parts:
			var mat := (part as MeshInstance3D).material_override as StandardMaterial3D
			if mat == null:
				continue
			var c := mat.albedo_color
			if c.s > 0.45 and c.v > 0.62:
				loud = "%s s=%.2f v=%.2f" % [(part as Node).name, c.s, c.v]
				break
		_ok(loud == "", "%s wears nothing bright and saturated" % id, loud)
		var shell := (parts[0] as MeshInstance3D).material_override as StandardMaterial3D
		_ok(shell.albedo_color.v < 0.5, "%s's body colour is dusty, not bright" % id,
			"v=%.2f" % shell.albedo_color.v)
		# Rim on every body part, so the dark reads them as shapes.
		var no_rim := 0
		for part in parts:
			if (part as Node).is_in_group("buddy_glint") or (part as Node).is_in_group("buddy_eye"):
				continue
			var mat := (part as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null and not mat.rim_enabled:
				no_rim += 1
		_ok(no_rim == 0, "%s's body carries a rim light and no bright albedo" % id,
			"%d parts without rim" % no_rim)
		# Smaller eyes than the toy build shipped (0.032 / 0.062).
		var biggest := 0.0
		for part in _group_parts(buddy.mesh, "buddy_eye"):
			var mesh := (part as MeshInstance3D).mesh as SphereMesh
			if mesh != null:
				biggest = maxf(biggest, mesh.radius)
		_ok(biggest > 0.0 and biggest <= 0.032, "%s's eyes are small" % id, "r=%.3f" % biggest)
		# Glint off in the light.
		var glints := _group_parts(buddy.mesh, "buddy_glint")
		_ok(glints.size() >= 2, "%s has a glint per eye" % id, "%d" % glints.size())
		var glint_on := 0.0
		for part in glints:
			var mat := (part as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null:
				glint_on = maxf(glint_on, mat.emission_energy_multiplier)
		_ok(glint_on <= 0.02, "%s's eyes do not glint in the light" % id, "%.2f" % glint_on)
		# The tired tilt.
		_ok(buddy.head_tilt_x >= 0.05 and absf(buddy.head_tilt_z) >= 0.03,
			"%s's head hangs off straight" % id,
			"x=%.2f z=%.2f" % [buddy.head_tilt_x, buddy.head_tilt_z])
		_ok(buddy.body_tilt >= 0.03, "%s's body never stands square" % id,
			"tilt=%.3f" % buddy.body_tilt)
		# The walk sway rides on top of the tilt but never cancels it: sample a
		# second of frames and check he is never square to the floor.
		var lowest := 999.0
		for i in 60:
			await get_tree().physics_frame
			lowest = minf(lowest, buddy.mesh.rotation.z)
		_ok(lowest > 0.002, "%s's body tilt survives the walk animation" % id,
			"lowest z=%.3f, tilt %.3f" % [lowest, buddy.body_tilt])
	# And the glint in the dark.
	_blackout(true)
	_set_lit(false)
	await _seconds(2.4)
	for id in ["bolt", "rusty"]:
		var buddy = _buddy(id)
		if buddy == null:
			continue
		var glint_on := 0.0
		for part in _group_parts(buddy.mesh, "buddy_glint"):
			var mat := (part as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null:
				glint_on = maxf(glint_on, mat.emission_energy_multiplier)
		_ok(glint_on > 0.2, "%s's glint comes up in the dark" % id, "%.2f" % glint_on)

# ------------------------------------------------------------ 1. the HUD

func _hud_phase() -> void:
	var hud = main.hud
	_ok(hud.has_method("hud_alpha"), "the HUD has a dark state at all")
	# A quiet moment: nothing hunting, no lesson card, no bark, no stage notice.
	# The lights-out frame the player actually gets is the one with nothing else
	# happening in it.
	_park_monsters()
	for buddy in main.buddies:
		if is_instance_valid(buddy):
			buddy.command_stay()
	hud.set_objective("")
	_quiet()
	await _seconds(1.4)
	var dark_light: float = hud.light_level()
	_ok(dark_light < 0.30, "the lights-out room reads as dark", "light %.2f" % dark_light)
	_ok(hud.hud_alpha() <= 0.12, "the HUD has receded to near-invisible",
		"alpha %.3f" % hud.hud_alpha())

	# 1. damage
	hud.trigger_damage_flash()
	await _seconds(0.5)
	_ok(hud.hud_alpha() > 0.8, "taking damage brings the HUD back",
		"alpha %.2f" % hud.hud_alpha())
	await _quiet_wait(1.4)
	_ok(hud.hud_alpha() < 0.15, "and it recedes again on its own",
		"alpha %.3f" % hud.hud_alpha())

	# 2. any key press
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	hud._input(key)
	await _seconds(0.4)
	_ok(hud.hud_alpha() > 0.7, "any key press brings the HUD back",
		"alpha %.2f" % hud.hud_alpha())
	_quiet()
	await _seconds(1.4)

	# 3. a delivery landing on the pad
	hud.on_pad_value_changed(120)
	await _seconds(0.4)
	_ok(hud.hud_alpha() > 0.7, "a delivery brings the HUD back", "alpha %.2f" % hud.hud_alpha())
	_quiet()
	await _seconds(1.4)

	# 4. the pad shutting
	hud.set_event_note("PAD SHUT 12")
	await _seconds(0.4)
	_ok(hud.hud_alpha() > 0.7, "the pad shutting brings the HUD back",
		"alpha %.2f" % hud.hud_alpha())
	hud.set_event_note("")
	_quiet()
	await _seconds(1.4)

	# 5. the clock running out: held up while it lasts, not a one-off nudge
	main.time_left = 30.0
	await _seconds(1.4)
	_ok(hud.hud_alpha() > 0.9, "the last minute keeps the HUD up",
		"alpha %.2f" % hud.hud_alpha())
	main.time_left = 300.0
	await _quiet_wait(1.6)
	_ok(hud.hud_alpha() < 0.15, "and it lets go once the clock is safe",
		"alpha %.3f" % hud.hud_alpha())

	# 6. a monster closing in
	var monster = main.monsters[0]
	monster.process_mode = Node.PROCESS_MODE_INHERIT
	monster.visible = true
	monster.global_position = main.player.global_position + Vector3(0, 0, -6.0)
	await _seconds(0.6)
	_ok(hud.hud_alpha() > 0.7, "a monster closing in brings the HUD back",
		"alpha %.2f" % hud.hud_alpha())
	monster.process_mode = Node.PROCESS_MODE_DISABLED
	monster.visible = false
	await _quiet_wait(1.4)
	_ok(hud.hud_alpha() < 0.15, "and it goes quiet again when the monster does",
		"alpha %.3f" % hud.hud_alpha())

	# 7. a bark is readable in the dark without dragging the panels back
	hud.show_subtitle("Rusty: keep it down.")
	await _seconds(0.3)
	_ok(hud.hud_alpha() < 0.15, "a bark does not light the whole HUD",
		"alpha %.2f" % hud.hud_alpha())
	_ok(hud.subtitle_panel.modulate.a >= 0.65 and hud.subtitle_panel.visible,
		"but the line itself stays readable in the dark",
		"alpha %.2f" % hud.subtitle_panel.modulate.a)
	await _seconds(4.2)

	# 8. in a lit room the HUD is simply there
	_set_lit(true)
	main.hud.bind_level(main.get_node("LevelRoot").get_child(0), main.player)
	await _seconds(2.4)
	_quiet()
	await _seconds(1.0)
	_ok(hud.light_level() >= 0.30, "a lit room reads as lit", "light %.2f" % hud.light_level())
	_ok(hud.hud_alpha() > 0.9, "in the light the HUD is fully there",
		"alpha %.2f" % hud.hud_alpha())

## Zero the attention clock: the probe's way of saying "nothing is happening
## right now". The game's own notices (a stage line, a delivery) keep the HUD up
## on purpose, so the fade is measured from a quiet clock rather than by waiting
## for a moment that may never come.
func _quiet() -> void:
	main.hud._attention = 0.0

## A quiet window: the attention clock is held at zero while the fade does its
## work, so the measurement is of the fade itself and not of whether a delivery
## happened to land during the wait.
func _quiet_wait(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		main.hud._attention = 0.0
		await get_tree().physics_frame

# ------------------------------------------------------- 3. the room layer

func _room_phase() -> void:
	var room = AudioDirector.room
	_ok(room != null, "the audio director owns a room layer")
	if room == null:
		return
	var state: Dictionary = room.state()
	_ok(bool(state.get("running", false)), "the room layer is running with the run")
	_ok(bool(state.get("hum_playing", false)), "the room's hum is playing")
	_ok(room.get_parent() == AudioDirector, "it lives under the audio director, on the Ambient bus")
	_ok(room._hum.bus == "Ambient", "the bed is on the Ambient bus", room._hum.bus)
	_ok(float(room._hum.volume_db) <= -18.0, "the bed is quiet enough to sit under a bark",
		"%.1f dB" % room._hum.volume_db)
	_ok(room._hum.stream != null and room._hum.stream is AudioStreamWAV
		and (room._hum.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"the hum is a seamless loop")
	# The scheduler really fires: wind the clock to the next creak.
	room._timers["creak"] = 0.02
	room._timers["metal"] = 0.02
	await _seconds(0.2)
	_ok(room.fired.size() >= 1, "the room makes a noise on its own", "%d fired" % room.fired.size())
	# It ducks under a monster cue, so it can never mask one.
	AudioDirector._duck_timer = 0.0
	AudioDirector._duck_amount = 0.0
	AudioDirector._apply_duck()
	var ambient := AudioServer.get_bus_index("Ambient")
	var before := AudioServer.get_bus_volume_db(ambient)
	AudioDirector.duck(1.6)
	var during := AudioServer.get_bus_volume_db(ambient)
	_ok(during < before - 4.0, "a monster cue ducks the room layer",
		"%.1f -> %.1f dB" % [before, during])
	await _seconds(2.0)
	# The floor under the boots.
	var steps = main.player.steps
	_ok(steps.floor_set == str(RoomTone.floor_for_level(main.level_index)),
		"the player walks on this place's floor", steps.floor_set)
	var expected := {
		0: "concrete", 1: "metal", 2: "stone", 3: "metal",
		4: "wood", 5: "stone", 6: "water", 7: "water",
	}
	var wrong := ""
	for index in expected:
		var floor_name: String = RoomTone.floor_for_level(index)
		if floor_name != str(expected[index]):
			wrong = "night %d is %s" % [index + 1, floor_name]
	_ok(wrong == "", "every night has its own floor", wrong)
	# A different floor really plays a different sample.
	var played := []
	for floor_name in ["metal", "water", "wood", "stone"]:
		_ok(Sfx.stream("step_%s_1" % floor_name) != null,
			"there are samples for a %s floor" % floor_name)
		steps.floor_set = floor_name
		steps._accum = 999.0
		var before_next: int = steps._next
		steps.update(0.016, 6.0, true, false, 0.0)
		var used: AudioStream = steps._players[before_next].stream
		played.append(used.resource_path if used != null else "")
	var distinct := {}
	for path in played:
		distinct[path] = true
	_ok(distinct.size() == played.size(), "four floors, four different step sounds",
		str(played))
	steps.floor_set = str(RoomTone.floor_for_level(main.level_index))

# --------------------------------------------------- 4. the approach sound

func _approach_phase() -> void:
	# Every role the game can put in a room, built from its own scene so the
	# numbers are the numbers the game ships.
	var holder := Node3D.new()
	add_child(holder)
	var roles := {
		0: "WATCHER", 1: "LISTENER", 3: "STALKER", 4: "PATROLLER",
		5: "BRUTE", 6: "SWARM", 7: "MIMIC",
	}
	for role in roles:
		var monster = MONSTER_SCENE.instantiate()
		monster.role = role
		monster.display_name = str(roles[role])
		holder.add_child(monster)
		await _frames(3)
		var voice = monster.voice
		var audible: float = voice.approach_audible_distance()
		var sight: float = monster.sight_range
		var reach_speed: float = maxf(monster.move_speed, maxf(monster.charge_speed, monster.stalk_speed))
		var reaction: float = audible / maxf(reach_speed, 0.1)
		_ok(audible >= 30.0, "%s is heard from across the room" % roles[role],
			"%.1f m" % audible)
		_ok(audible > sight + 8.0, "%s is heard before it can see you" % roles[role],
			"heard %.0f m, sees %.0f m" % [audible, sight])
		_ok(reaction >= 4.0, "%s gives you time to back off" % roles[role],
			"%.1f s at %.1f m/s" % [reaction, reach_speed])
		_ok(voice.approach_playing(), "%s's approach is playing while it is in the room" % roles[role])
		monster.visible = false
		await _frames(2)
		_ok(not voice.approach_playing(),
			"%s's approach stops when the body is out of the room" % roles[role])
		monster.queue_free()
		await _frames(2)
	holder.queue_free()
	await _frames(2)

# ------------------------------------------------------- 5. the film

func _story_phase() -> void:
	# A profile that has already seen the film: a launch must not show it again.
	OnboardingState.mark_video_seen()
	_ok(OnboardingState.video_seen(), "this profile has already seen the film")
	main.main_menu.visible = true
	Settings.start_in_menu = true
	main._install_onboarding()
	await _frames(6)
	_ok(main.opening_video == null, "a launch after the film goes straight to the menu")
	_ok(main.main_menu.visible, "the menu is the screen after the film")
	# A profile that has not: the film plays, over nothing, and one key ends it
	# on the menu.
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	cfg.set_value("intro", "video", false)
	cfg.save("user://save.cfg")
	main._install_onboarding()
	await _frames(6)
	var film = main.opening_video
	_ok(film != null, "a profile that has not seen it gets the film on launch")
	if film == null:
		return
	_ok(main.main_menu.visible == false, "nothing sits behind the film: no extra screen")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	film._unhandled_input(esc)
	await _frames(6)
	_ok(main.opening_video == null, "one key closes the whole film")
	_ok(main.in_menu and main.main_menu.visible, "and it lands on the menu, not in a run")
	_ok(not main.running, "the film never starts a run")

func _report() -> void:
	print("RESULT %s (%d failures)" % ["OK" if fails.is_empty() else "FAILED", fails.size()])
