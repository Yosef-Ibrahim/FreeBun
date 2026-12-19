extends Node

## Night 7 monster-tension probe.
##
## Proves the value hunter's rule on the real scene: it ignores an empty-handed
## player, telegraphs before it moves when a statue is being carried, hunts while
## the statue is carried, and loses interest once the loot is banked.
##
## Prints PASS/FAIL lines and a timestamped state trace.

var main
var hunter
var fails: Array[String] = []
var shots_dir := "/tmp/fbshots"
var clock := 0.0

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save(6)
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	await _pick_hunter()
	await _empty_handed()
	await _carrying()
	await _banked()
	await _night_scaling()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

func _write_test_save(level_index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		clock += 1.0 / 60.0

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _state() -> String:
	return ["IDLE", "ALERT", "HUNT", "LOST"][int(hunter.get("hunt_state"))]

func _trace(tag: String) -> void:
	print("STATE t=%5.2fs %-22s hunter=%-5s pos=(%.1f,%.1f) scent=%d thr=%d win=%.1fs speed=%.1f" % [
		clock, tag, _state(), hunter.global_position.x, hunter.global_position.z,
		int(hunter.get("scent_value")), int(hunter.get("scent_threshold")),
		float(hunter.get("reaction_window")), float(hunter.get("stalk_speed"))])

# --------------------------------------------------------------- setup

func _pick_hunter() -> void:
	for m in get_tree().get_nodes_in_group("monster"):
		if int(m.get("role")) == 3:
			hunter = m
			break
	_ok(hunter != null, "night 7 has a value hunter", str(hunter.get("display_name")) if hunter else "none")
	if hunter == null:
		return
	# One hunter, alone, so the trace is about the rule and not about a crowd.
	for m in get_tree().get_nodes_in_group("monster"):
		if m != hunter:
			m.queue_free()
	await _frames(6)
	# Park the crew far away with their hands empty, so "empty handed" means the
	# whole team: buddies carrying loot is a different test.
	for b in main.buddies:
		if not is_instance_valid(b):
			continue
		if b.has_method("release_all"):
			b.call("release_all")
		b.global_position = Vector3(-20.0, 0.1, -15.0)
		b.process_mode = Node.PROCESS_MODE_DISABLED
	hunter.call("_build_patrol_route")
	hunter.global_position = Vector3(-4.0, 0.1, 2.0)
	hunter.set("hunt_state", 0)
	var player = main.player
	player.global_position = Vector3(4.0, 0.1, 2.0)
	player.velocity = Vector3.ZERO
	await _frames(10)
	print("INFO  hunter=%s tension=%.2f scent_threshold=%d scent_range=%.1f reaction=%.2fs stalk=%.2f" % [
		str(hunter.get("display_name")), float(hunter.get("tension")),
		int(hunter.get("scent_threshold")), float(hunter.get("scent_range")),
		float(hunter.get("reaction_window")), float(hunter.get("stalk_speed"))])

func _loot_named(needle: String):
	for body in get_tree().get_nodes_in_group("loot"):
		if str(body.get("display_name")).contains(needle):
			return body
	return null

func _carry(body) -> void:
	var player = main.player
	body.global_position = player.global_position + Vector3(0.0, 1.3, -1.6)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	await _frames(4)
	body.call("add_carrier", player, player.get_node("Head/HoldPoint"), 12.0, 10.0, 4000.0)
	player.grabber.held = body

# ------------------------------------------------------------ empty hands

func _empty_handed() -> void:
	await _frames(260)
	_trace("empty handed, 2 s")
	_ok(_state() == "IDLE", "empty handed: the hunter stays idle", _state())

# ------------------------------------------------------------ carrying

func _carrying() -> void:
	var statue = _loot_named("Statue")
	if statue == null:
		_ok(false, "a statue exists to carry", "none")
		return
	await _carry(statue)
	var alerted_at := -1.0
	var hunting_at := -1.0
	var pos_at_alert := Vector3.ZERO
	var moved_in_alert := 0.0
	var frames := 0
	while frames < 60 * 12:
		await _frames(1)
		frames += 1
		var s := _state()
		if s == "ALERT" and alerted_at < 0.0:
			alerted_at = clock
			pos_at_alert = hunter.global_position
			_trace("carrying a statue")
		elif s == "ALERT":
			moved_in_alert = maxf(moved_in_alert, hunter.global_position.distance_to(pos_at_alert))
		if s == "HUNT" and hunting_at < 0.0:
			hunting_at = clock
			_trace("hunt begins")
			break
	_ok(alerted_at > 0.0, "carrying a statue wakes the hunter", "alert at t=%.2f" % alerted_at)
	_ok(hunting_at > alerted_at, "it telegraphs before it moves",
		"alert -> hunt in %.2fs (window %.1fs)" % [hunting_at - alerted_at, float(hunter.get("reaction_window"))])
	_ok(moved_in_alert < 0.6, "it holds still through the telegraph", "%.2f m" % moved_in_alert)
	await _shot("monster_hunter_alert")

	# It should actually close the distance once it is hunting, and the cost of
	# the carry should land: a hit knocks the loot out of your hands.
	#
	# Measured as an approach rather than as a fixed drop from wherever the hunt
	# began. A hunt can start with the hunter already on top of you, and then
	# "close another 1 m" is impossible while the job is still being done - that
	# run was scored a failure although the hunter was touching you. So the
	# baseline is the first distance from which a real approach is possible, and
	# reaching you counts as closing. Both halves stay meaningful: from a real
	# distance it has to close at least a metre, and either way it has to arrive
	# and cost health (asserted below).
	const APPROACH_FROM := 3.0
	const CONTACT := 2.2
	var hp_before: float = main.player.hp
	var before := -1.0
	var closest := 999.0
	for i in 260:
		await _frames(1)
		var d: float = hunter.global_position.distance_to(main.player.global_position)
		closest = minf(closest, d)
		if before < 0.0 and d > APPROACH_FROM:
			before = d
	var after: float = hunter.global_position.distance_to(main.player.global_position)
	_trace("2 s into the hunt")
	var closed := false
	var detail := ""
	if before > 0.0:
		closed = after < before - 1.0 or closest <= CONTACT
		detail = "%.2f m -> %.2f m (closest %.2f)" % [before, after, closest]
	else:
		closed = closest <= CONTACT
		detail = "already on you at the start, closest %.2f m" % closest
	_ok(closed, "the hunter closes in while you carry", detail)
	# Then wait for the hit itself. A hunt that began far across the room needs
	# the walk, and the two assertions below are about the hit landing, not
	# about it landing inside the two-second measurement window.
	var waited := 0
	while waited < 60 * 10 and main.player.grabber.held != null and main.player.hp >= hp_before:
		await _frames(1)
		waited += 1
	var dropped: bool = main.player.grabber.held == null
	_ok(dropped, "reaching you knocks the loot loose", "held=%s" % str(main.player.grabber.held != null))
	_ok(main.player.hp < hp_before, "and it costs you health",
		"%.0f -> %.0f hp" % [hp_before, main.player.hp])
	_trace("after the hit")

# --------------------------------------------------------------- banking

func _banked() -> void:
	var player = main.player
	var statue = _loot_named("Statue")
	if statue == null:
		_ok(false, "the statue is still in the level", "none")
		return
	if player.grabber.held == null:
		await _carry(statue)
		var waited := 0
		while waited < 60 * 8 and _state() == "IDLE":
			await _frames(1)
			waited += 1
		_trace("picked it back up")
	# Banking = handing it to the pad: it stops being carried and counts as
	# delivered, exactly what the extraction zone does.
	var held = player.grabber.held
	if held != null:
		held.call("remove_carrier", player)
		player.grabber.held = null
		held.global_position = main.zone.global_position + Vector3(0.0, 0.8, 0.0)
		held.set("delivered", true)
	var seen_lost := false
	var lost_at := -1.0
	var idle_at := -1.0
	var frames := 0
	while frames < 60 * 8:
		await _frames(1)
		frames += 1
		var s := _state()
		if s == "LOST" and not seen_lost:
			seen_lost = true
			lost_at = clock
			_trace("loot banked")
		if s == "IDLE" and seen_lost:
			idle_at = clock
			break
	_ok(seen_lost, "the hunter loses interest once the loot is banked", "lost at t=%.2f" % lost_at)
	_ok(idle_at > 0.0, "and goes back to wandering", "idle %.2fs after losing it" % (idle_at - lost_at))
	await _frames(60)
	_trace("2 s later")
	_ok(_state() == "IDLE", "it stays uninterested with empty hands", _state())
	await _shot("monster_hunter_calm")

# ------------------------------------------------------------ night scaling

## The same rule, measured at night 1 and night 7: earlier nights are forgiving.
func _night_scaling() -> void:
	var rows: Array = []
	for level_index in [0, 6]:
		var probe = load("res://scenes/monster/monster.tscn").instantiate()
		probe.set("player", main.player)
		add_child(probe)
		var tension := clampf(float(level_index) / 6.0, 0.0, 1.0)
		probe.call("assign_role", 3, tension)
		rows.append({
			"night": level_index + 1,
			"threshold": int(probe.get("scent_threshold")),
			"window": float(probe.get("reaction_window")),
			"speed": float(probe.get("stalk_speed")),
			"range": float(probe.get("scent_range")),
		})
		probe.queue_free()
	for r in rows:
		print("SCALE night %d: wakes at $%d, telegraph %.2fs, stalk %.2f m/s, smells %.1f m" % [
			int(r["night"]), int(r["threshold"]), float(r["window"]), float(r["speed"]), float(r["range"])])
	_ok(float(rows[0]["threshold"]) > float(rows[1]["threshold"]),
		"later nights wake on cheaper loot",
		"$%d -> $%d" % [int(rows[0]["threshold"]), int(rows[1]["threshold"])])
	_ok(float(rows[0]["window"]) > float(rows[1]["window"]),
		"later nights give a shorter reaction window",
		"%.2fs -> %.2fs" % [float(rows[0]["window"]), float(rows[1]["window"])])
	_ok(float(rows[0]["speed"]) < float(rows[1]["speed"]),
		"later nights stalk faster",
		"%.2f -> %.2f m/s" % [float(rows[0]["speed"]), float(rows[1]["speed"])])
	_ok(float(rows[1]["speed"]) < main.player.walk_speed,
		"the hunter never outruns a walking player", "%.2f < %.2f" % [
			float(rows[1]["speed"]), main.player.walk_speed])

func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# until the external timeout instead of reporting its result.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
