extends Node

## Monster-tension probe.
##
## Part 1 (night 7) proves the value hunter's rule on the real scene: it ignores
## an empty-handed player, telegraphs before it moves when a statue is being
## carried, hunts while the statue is carried, and loses interest once the loot is
## banked.
##
## Part 2 proves the new cast senses different things. Each body is spawned into
## the real level and measured, not asserted from its exports:
##   listener  a standing player is never acquired, a walking one is, and it gives
##             up once the footsteps stop
##   brute     charges a noise behind a wall it cannot see, ignores a quiet one,
##             and hurts itself on the wall it ran into
##   swarm     one crawler's sight wakes the rest of the pack, hiding breaks it
##   mimic     never moves before it strikes, and never answers a regroup order
##
## Prints PASS/FAIL lines, the numbers each check used, and a state trace.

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
	await _senses()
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


# ------------------------------------------------------- the new cast

## Every check below spawns a real body from the real scene into the loaded
## level and drives it with real noise, real sight and real orders.
func _spawn(role_id: int, pos: Vector3, tension := 0.75):
	var m = load("res://scenes/monster/monster.tscn").instantiate()
	var level = main.zone.get_parent()
	level.add_child(m)
	m.global_position = pos
	m.set("display_name", "PROBE_%d" % role_id)
	m.set("body_color", Color(0.30, 0.20, 0.18))
	m.call("assign_role", role_id, tension)
	m.set("player", main.player)
	m.set("home", pos)
	m.set("collector_nest", pos)
	m.set("wander_target", pos)
	m.set("nav_ok", false)
	m.process_mode = Node.PROCESS_MODE_INHERIT
	return m

func _park_player(pos: Vector3) -> void:
	var player = main.player
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.hp = player.max_hp
	player.hidden = false
	player.crouching = false

func _park_buddies(pos: Vector3) -> void:
	for b in main.buddies:
		if is_instance_valid(b):
			b.global_position = pos
			b.velocity = Vector3.ZERO
			b.process_mode = Node.PROCESS_MODE_DISABLED

func _senses() -> void:
	print("\n--- the cast senses different things ---")
	# The end of part 1 can trip a pressure stage and drop the Collector into the
	# level; its steal noise would be measured as a "footstep". Keep only the
	# probe bodies: clear the room and disarm the wave director for this part.
	for m in get_tree().get_nodes_in_group("monster"):
		m.queue_free()
	main._monster_queue.clear()
	main._collector_spawned = true
	await _frames(6)
	await _listener_test()
	await _brute_test()
	await _swarm_test()
	await _mimic_test()

# --- listener: sound only --------------------------------------------------

func _listener_test() -> void:
	var ear = _spawn(1, Vector3(-8.0, 0.1, 9.0), 0.75)
	_park_player(Vector3(0.0, 0.1, 9.0))
	_park_buddies(Vector3(-20.0, 0.1, -15.0))
	var player = main.player
	await _frames(20)
	var start_d: float = ear.global_position.distance_to(player.global_position)

	# 1. A player who does not move makes no noise at all.
	var quiet_frames := 150
	for i in quiet_frames:
		await _frames(1)
	var quiet_state := int(ear.get("ear_state"))
	var quiet_d: float = ear.global_position.distance_to(player.global_position)
	print("LISTENER standing still 3 s: state=%s closed=%.2f m (from %.2f)" % [
		["IDLE", "TRACKING", "LOST"][quiet_state], start_d - quiet_d, start_d])
	_ok(quiet_state == 0, "the listener does not acquire a player who stands still",
		"state %s, moved %.2f m" % [["IDLE", "TRACKING", "LOST"][quiet_state], start_d - quiet_d])

	# 2. Footsteps do reach it, and it walks the noise down.
	var walked := 0
	var tracking_at := -1.0
	for i in 300:
		await _frames(1)
		walked += 1
		if walked % 12 == 0:
			NoiseBus.emit_noise(player.global_position, player.step_noise_walk, player)
		if int(ear.get("ear_state")) == 1 and tracking_at < 0.0:
			tracking_at = clock
	var heard_d: float = ear.global_position.distance_to(player.global_position)
	print("LISTENER walking 5 s:     state=%s closed=%.2f m, tracking at t=%.2f" % [
		["IDLE", "TRACKING", "LOST"][int(ear.get("ear_state"))], start_d - heard_d, tracking_at])
	_ok(tracking_at > 0.0, "a walking player is heard", "tracking from t=%.2f" % tracking_at)
	_ok(heard_d < start_d - 1.5, "and it closes on the sound",
		"%.2f m -> %.2f m" % [start_d, heard_d])

	# 3. Stop moving and it loses you: that is the counterplay.
	var forget: float = float(ear.get("quiet_forget"))
	var lost_at := -1.0
	for i in int(forget * 60.0) + 60:
		await _frames(1)
		if int(ear.get("ear_state")) == 2 and lost_at < 0.0:
			lost_at = clock
	print("LISTENER then standing still: state=%s lost after %.2f s (quiet_forget %.2f)" % [
		["IDLE", "TRACKING", "LOST"][int(ear.get("ear_state"))], lost_at - tracking_at if lost_at > 0.0 else -1.0, forget])
	_ok(lost_at > 0.0, "it gives up when the footsteps stop",
		"lost at t=%.2f, %.2f s after it locked on" % [lost_at, lost_at - tracking_at])
	ear.queue_free()

# --- brute: blind, charges the last loud noise -----------------------------

func _brute_test() -> void:
	var brute = _spawn(5, Vector3(-8.0, 0.1, 12.0), 0.75)
	_park_player(Vector3(-8.0, 0.1, 16.0))
	await _frames(10)
	_ok(float(brute.get("sight_range")) == 0.0, "the brute is blind",
		"sight_range %.1f m, hearing %.1f m" % [float(brute.get("sight_range")), float(brute.get("hearing_range"))])
	# A quiet noise (a crouched step) is below its threshold.
	NoiseBus.emit_noise(Vector3(0.0, 0.1, 12.0), 10.0, main.player)
	await _frames(20)
	var quiet_state := int(brute.get("brute_state"))
	print("BRUTE quiet noise (10): state=%s" % ["IDLE", "WINDUP", "CHARGE", "RECOVER"][quiet_state])
	_ok(quiet_state == 0, "a quiet noise does not wake the brute",
		"state %s" % ["IDLE", "WINDUP", "CHARGE", "RECOVER"][quiet_state])

	# A loud noise on the far side of the room wall: it cannot see the source.
	var target := Vector3(0.0, 0.1, 12.0)
	var before: float = brute.global_position.distance_to(target)
	NoiseBus.emit_noise(target, 26.0, main.player)
	await _frames(6)
	var windup_state := int(brute.get("brute_state"))
	var windup_dir: Vector3 = brute.get("charge_dir")
	print("BRUTE loud noise (26) at (%.1f,%.1f): state=%s dir=(%.2f,%.2f)" % [
		target.x, target.z, ["IDLE", "WINDUP", "CHARGE", "RECOVER"][windup_state], windup_dir.x, windup_dir.z])
	_ok(windup_state == 1, "a loud noise starts the wind-up",
		"state %s" % ["IDLE", "WINDUP", "CHARGE", "RECOVER"][windup_state])
	var charged := false
	var closest := 999.0
	for i in 150:
		await _frames(1)
		if int(brute.get("brute_state")) == 2:
			charged = true
		closest = minf(closest, brute.global_position.distance_to(target))
	var after: float = brute.global_position.distance_to(target)
	print("BRUTE charge:            %.2f m -> %.2f m (closest %.2f), state=%s, tell=%s" % [
		before, after, closest, ["IDLE", "WINDUP", "CHARGE", "RECOVER"][int(brute.get("brute_state"))],
		str(brute.get("last_tell"))])
	_ok(charged, "then it charges", "state reached CHARGE")
	_ok(closest < before - 3.0, "and it lunges at the noise it cannot see",
		"closed %.2f m on the sound" % (before - closest))

	# Now the wall it did not see: a noise beyond a wall it is standing against.
	brute.set("brute_state", 0)
	brute.global_position = Vector3(0.0, 0.1, 15.6)
	await _frames(6)
	NoiseBus.emit_noise(Vector3(0.0, 0.1, 21.0), 26.0, main.player)
	await _frames(150)
	print("BRUTE charging a wall:   state=%s tell=%s daze=%.2f" % [
		["IDLE", "WINDUP", "CHARGE", "RECOVER"][int(brute.get("brute_state"))],
		str(brute.get("last_tell")), float(brute.get("daze_timer"))])
	_ok(int(brute.get("brute_state")) == 3 or str(brute.get("last_tell")) == "wall",
		"running into the wall costs it the turn", str(brute.get("last_tell")))
	brute.queue_free()

# --- swarm: short sight, shared alarm -------------------------------------

func _swarm_test() -> void:
	var near = _spawn(6, Vector3(0.0, 0.1, 3.0), 0.75)
	var far = _spawn(6, Vector3(14.0, 0.1, -10.0), 0.75)
	_park_player(Vector3(0.0, 0.1, 8.0))
	await _frames(30)
	var far_alarm: float = float(far.get("swarm_alarm_timer"))
	var near_sees: bool = bool(near.call("is_chasing"))
	print("SWARM one sees you:      near chasing=%s, far alarm=%.2f s, far dist=%.1f m" % [
		str(near_sees), far_alarm, far.global_position.distance_to(main.player.global_position)])
	_ok(near_sees, "a crawler in the open sees you", str(near_sees))
	_ok(far_alarm > 0.0, "and the rest of the pack is told", "alarm %.2f s" % far_alarm)

	# Break the sightline: hide. Nothing in the pack should keep hunting.
	main.player.hidden = true
	await _frames(int(float(near.get("lose_sight_after")) * 60.0) + 30)
	var still_hunting: bool = bool(near.call("is_chasing"))
	print("SWARM after hiding:      near chasing=%s" % str(still_hunting))
	_ok(not still_hunting, "hiding breaks the pack's pursuit", str(still_hunting))
	main.player.hidden = false
	near.queue_free()
	far.queue_free()

# --- mimic: the crew silhouette that never answers ------------------------

func _mimic_test() -> void:
	var double = _spawn(7, Vector3(0.0, 0.1, 3.0), 0.75)
	_park_player(Vector3(0.0, 0.1, 12.0))
	await _frames(20)
	var start: Vector3 = double.global_position
	# The crew is told to regroup. Real buddies walk over; this one does not.
	var buddy = main.buddies[0]
	if is_instance_valid(buddy):
		buddy.process_mode = Node.PROCESS_MODE_INHERIT
		buddy.global_position = Vector3(12.0, 0.1, 12.0)
		buddy.call("command_regroup")
	var buddy_from: Vector3 = buddy.global_position if is_instance_valid(buddy) else Vector3.ZERO
	await _frames(150)
	var moved: float = double.global_position.distance_to(start)
	var buddy_moved: float = buddy_from.distance_to(buddy.global_position) if is_instance_valid(buddy) else 0.0
	print("MIMIC regroup order:     double moved %.2f m, real buddy moved %.2f m (state %d)" % [
		moved, buddy_moved, int(buddy.get("state")) if is_instance_valid(buddy) else -1])
	_ok(moved < 0.25, "the double does not answer a regroup order", "moved %.2f m" % moved)
	_ok(not main.buddies.has(double), "and it is not on the crew panel",
		"%d crew, double listed: %s" % [main.buddies.size(), str(main.buddies.has(double))])

	# And walking up to it is the mistake.
	var hp_before: float = main.player.hp
	main.player.global_position = double.global_position + Vector3(0.0, 0.1, 1.2)
	await _frames(20)
	print("MIMIC walking into it:   hp %.0f -> %.0f, revealed=%s" % [
		hp_before, main.player.hp, str(double.call("is_revealed"))])
	_ok(main.player.hp < hp_before, "walking into the double costs health",
		"%.0f -> %.0f hp" % [hp_before, main.player.hp])
	_ok(bool(double.call("is_revealed")), "and it stops pretending", str(double.call("is_revealed")))
	double.queue_free()

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
