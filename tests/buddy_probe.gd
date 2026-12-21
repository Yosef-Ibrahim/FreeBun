extends Node

## Crew progression probe. Drives the real save, the real buddies and the real
## run flow:
##
##  1. a fresh save puts both buddies at level 1, wearing nothing extra, with
##     exactly the stats the game shipped with
##  2. the command set still works at level 1 (fetch, stay, regroup)
##  3. experience is earned by play: a buddy that really fetches a box and
##     carries it to the pad banks exactly one delivery award
##  4. a level changes the measured stat, not a label: move speed, carry speed,
##     grip and reach are printed before and after, and the buddy really does
##     close a fixed gap faster at level 5 than at level 1
##  5. the look changes with the level: gear nodes appear on the body, and the
##     run, the HUD crew panel and the prep hub portraits are photographed at
##     level 1 and at level 5
##  6. the level survives a save and a scene reload
##  7. the run summary names the buddy that levelled and what it handed him
##  8. an old save (money, museum, unlocks, ladder position, no crew section at
##     all) loads without an error, keeps every number it had, and starts the
##     crew at a conservative earned level - once, never twice
##
## Run with a display (xvfb-run) so the screenshots are real frames.

const SHOTS_DEFAULT := "user://crew_shots"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []

## The level 1 numbers the game shipped with, per buddy id.
const BASE_STATS := {
	"bolt": {"move_speed": 4.2, "carry_speed": 3.0, "max_carry_force": 3000.0,
		"search_radius": 22.0, "pickup_reach": 1.8},
	"rusty": {"move_speed": 4.2, "carry_speed": 3.0, "max_energy": 100.0,
		"energy_gift": 25.0, "gift_cooldown": 14.0, "fear_radius": 9.0},
}

var l1_travel: Dictionary = {}
var l5_travel: Dictionary = {}


func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots_dir))
	seed(11)
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	_write_save({"level_index": 0, "money": 0, "wins": 0, "museum": {}, "unlocks": []})
	await _boot()
	main._start_run()
	await _frames(12)
	_calm_the_house()
	await _level_one_phase()
	await _earn_phase()
	await _crew_feel_phase()
	await _level_phase()
	await _reload_phase()
	await _summary_phase()
	await _migration_phase()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)


# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, shot_name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, shot_name, img.get_width(), img.get_height()])


## Writes a save in the shape the game shipped before this run: no [crew]
## section at all unless `crew` is passed.
func _write_save(opts: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", int(opts.get("version", 2)))
	cfg.set_value("progress", "money", int(opts.get("money", 0)))
	cfg.set_value("progress", "quota", int(opts.get("quota", 100)))
	cfg.set_value("progress", "level_index", int(opts.get("level_index", 0)))
	var upgrades: Dictionary = opts.get("upgrades", {})
	for id in upgrades:
		cfg.set_value("upgrades", str(id), int(upgrades[id]))
	var museum: Dictionary = opts.get("museum", {})
	for key in museum:
		cfg.set_value("museum", str(key), museum[key])
	for id in opts.get("unlocks", []):
		cfg.set_value("unlocks", str(id), true)
	var stats: Dictionary = opts.get("stats", {})
	stats["wins"] = int(opts.get("wins", 0))
	for key in stats:
		cfg.set_value("stats", str(key), int(stats[key]))
	var crew: Dictionary = opts.get("crew", {})
	for id in crew:
		cfg.set_value("crew", str(id), crew[id])
	cfg.save("user://save.cfg")


func _read_save() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	return cfg


func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(3)
	get_tree().current_scene = main
	await _frames(24)


## The game's own start path: unpause and reload the scene.
func _reload_run() -> void:
	var before = get_tree().current_scene
	if main.hub != null:
		main.hub.visible = false
	main._on_hub_start()
	var guard := 0
	while guard < 600:
		await _frames(2)
		guard += 2
		var scene = get_tree().current_scene
		if scene != null and is_instance_valid(scene) and scene != before and scene.is_inside_tree():
			break
	main = get_tree().current_scene
	await _frames(24)


## The house is not what this probe measures: keep monsters out of the room so
## a fetch job is a fetch job.
func _calm_the_house() -> void:
	for m in main.monsters:
		if is_instance_valid(m):
			m.process_mode = Node.PROCESS_MODE_DISABLED
			m.visible = false
	if main.night != null:
		main._wave_first_delay = 100000.0


func _buddy(id: String):
	return main._buddy_by_id(id)


## The loose box nearest the pad: a real job, and the shortest one on the map.
##
## "Loose" is the game's own word, not "not yet delivered": a box another buddy
## has already claimed is not free to fetch, and `command_fetch` refuses it. The
## helper used to hand back a claimed box (Rusty claims one in the first second
## of a run), so the probe was testing a refusal instead of a fetch.
func _loose_box():
	var best = null
	var best_d := 1e9
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node):
			continue
		if str(node.get("display_name")) != "Box":
			continue
		if bool(node.get("delivered")) or node.get("carrier") != null or node.get("claimed_by") != null:
			continue
		var d: float = node.global_position.distance_to(main.zone.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


## Stages a buddy for a photograph: standing still, facing the camera, in a lit
## spot, with the player two metres away looking at him.
func _pose_for_photo(id: String) -> void:
	var buddy = _buddy(id)
	if buddy == null:
		return
	# The other buddy stands out of frame, so the two name plates never overlap.
	for other in main.buddies:
		if is_instance_valid(other) and other != buddy:
			other._drop_for_command()
			other.state = 0
			other.global_position = Vector3(-7.0, 0.1, 15.0)
			other.velocity = Vector3.ZERO
			other.command_stay()
	# Put down anything he picked up on the way here, or he will walk off mid-shot.
	if buddy.held != null or buddy.target_loot != null:
		buddy._drop_for_command()
	buddy.state = 0
	buddy.route.clear()
	buddy.route_index = 0
	buddy.command_stay()
	buddy.global_position = Vector3(2.0, 0.1, 9.4)
	buddy.rotation.y = 0.0
	buddy.velocity = Vector3.ZERO
	main.player.global_position = Vector3(2.0, 0.1, 7.0)
	main.player.rotation.y = PI
	main.player.head.rotation = Vector3(-0.02, 0.0, 0.0)
	main.player.velocity = Vector3.ZERO
	main.player.set_controls_enabled(false)
	main.player.camera.current = true


## Frames needed to close a fixed gap, driving the buddy's real follow code.
## Best of three from open spots, so one wall in the way cannot fake a result.
func _measure_travel(buddy, span := 9.0, limit := 140) -> Dictionary:
	var best := {"frames": limit, "moved": 0.0}
	var starts := [Vector3(0.0, 0.1, 13.0), Vector3(-6.0, 0.1, 8.0)]
	for start in starts:
		buddy.global_position = start
		buddy.command_regroup()
		# The measurement is of the follow code. A buddy that spots a box on the
		# way is doing its job, but it is not closing this gap any more, and the
		# old numbers were really a fetch that had wandered off the test.
		buddy.scan_timer = 999.0
		buddy.assist_scan = 999.0
		main.player.global_position = (start as Vector3) + Vector3(0.0, 0.0, -span)
		main.player.velocity = Vector3.ZERO
		buddy.state = 0  # FOLLOW
		buddy.velocity = Vector3.ZERO
		buddy.route.clear()
		buddy.route_index = 0
		await _frames(6)
		var from: Vector3 = buddy.global_position
		var frames := 0
		while frames < limit:
			await _frames(1)
			frames += 1
			if buddy.global_position.distance_to(main.player.global_position) <= buddy.follow_distance + 0.4:
				break
		var moved: float = from.distance_to(buddy.global_position)
		if frames < int(best["frames"]) or (frames == int(best["frames"]) and moved > float(best["moved"])):
			best = {"frames": frames, "moved": moved}
	return best


func _open_hub_shot(shot_name: String) -> void:
	main._open_hub("run_end")
	await _frames(8)
	await _shot(shot_name)


func _close_hub() -> void:
	main.hub.visible = false
	main.hud.visible = true
	main.pause_menu.can_open = true
	main.player.camera.current = true
	main.menu_camera.current = false
	get_tree().paused = false
	main.player.set_controls_enabled(true)
	await _frames(4)


func _deliver_loot(body: Node3D, offset: Vector3) -> void:
	var pad: Vector3 = main.zone.global_position
	body.global_position = pad + Vector3(0.0, 1.4, 0.0) + offset
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	await _frames(12)


func _extract() -> void:
	main.player.global_position = main.zone.global_position + Vector3(0.0, 1.2, 0.0)
	var guard := 0
	while guard < 400 and not main._run_finalized:
		await _frames(4)
		guard += 4


# ------------------------------------------------------------------ phases

func _level_one_phase() -> void:
	# A missing method here means a script failed to load, which would quietly
	# stop the game's own _ready half way through.
	_ok(main.hud.has_method("set_energy") and main.hud.has_method("set_buddy_status"),
		"the HUD script loaded whole")
	var bolt = _buddy("bolt")
	var rusty = _buddy("rusty")
	_ok(bolt != null and rusty != null, "both buddies are in the scene",
		"%s / %s" % [str(bolt), str(rusty)])
	_ok(bolt.level == 1 and rusty.level == 1, "a fresh save starts the crew at level 1",
		"bolt %d, rusty %d" % [bolt.level, rusty.level])
	_ok(main.crew_xp_of("bolt") == 0 and main.crew_xp_of("rusty") == 0,
		"a fresh save banks no experience")
	_ok((bolt._gear as Array).is_empty() and (rusty._gear as Array).is_empty(),
		"level 1 wears no extra gear")

	var clean := true
	var detail: Array[String] = []
	for id in BASE_STATS:
		var buddy = _buddy(id)
		for key in BASE_STATS[id]:
			var want := float(BASE_STATS[id][key])
			var got := float(buddy.get(key))
			detail.append("%s %s %.2f" % [id, key, got])
			if not is_equal_approx(got, want):
				clean = false
	_ok(clean, "level 1 stats are exactly the shipped numbers", ", ".join(detail))

	# The command set has to keep working at level 1.
	var box = _loose_box()
	_ok(box != null, "there is a loose box to order a buddy to")
	if box != null:
		var took: bool = bolt.command_fetch(box)
		_ok(took, "fetch order still accepted at level 1")
		bolt.command_regroup()
	await _frames(4)
	_ok(bolt.status_text() != "", "the buddy still reports a state", str(bolt.status_text()))

	# The HUD crew line names the level.
	_ok(str(main.hud.bolt_label.text).contains("· L1"),
		"the crew panel names the level", str(main.hud.bolt_label.text))

	_calm_the_house()
	_pose_for_photo("bolt")
	await _frames(10)
	await _shot("run_bolt_lv1")
	_pose_for_photo("rusty")
	await _frames(10)
	await _shot("run_rusty_lv1")
	_pose_for_photo("bolt")
	await _frames(6)
	await _shot("hud_crew_lv1")
	await _open_hub_shot("hub_crew_lv1")
	await _close_hub()


func _earn_phase() -> void:
	var bolt = _buddy("bolt")
	var box = _loose_box()
	if box == null:
		_ok(false, "a delivery can be earned", "no loose box found")
		return
	# The probe stands the buddy beside the box it is ordering him to fetch, so
	# the walk is short; the pickup, the carry, the delivery and the award are
	# the game's own.
	bolt.global_position = box.global_position + Vector3(1.2, 0.1, 0.0)
	await _frames(4)
	var before: int = main.crew_xp_of("bolt")
	var accepted: bool = bolt.command_fetch(box)
	_ok(accepted, "the probe hands the buddy a real fetch job")
	# 60 s of game time, not 30: now that the helper skips a box another buddy
	# has claimed, the loose one it hands over can be on the far side of the
	# floor, and the buddy really does have to walk it there.
	var guard := 0
	while guard < 3600:
		await _frames(4)
		guard += 4
		if bool(box.get("delivered")) and bolt.held == null and bolt.state == 0:
			break
	await _frames(8)
	var delivered := bool(box.get("delivered")) and bolt.held == null
	var after: int = main.crew_xp_of("bolt")
	_ok(delivered, "the buddy really carried the box to the pad", "in %d frames" % guard)
	_ok(after - before == Crew.award("delivery"),
		"a delivery banks exactly its award", "%d -> %d xp (award %d)" % [
			before, after, Crew.award("delivery")])
	_ok(bolt.xp == after, "the body and the ledger agree", "%d / %d" % [bolt.xp, after])


## The crew has to be worth depending on, and the two things that used to be
## untrue about it are checked here with the same bodies the player gets:
##
##  - a buddy who picks a box up while standing on the furniture still delivers
##    it (this is the pose that froze him for the rest of the night)
##  - the panel says what he is doing, counts who is on the floor, and a panic
##    is something the player can see and come back from
func _crew_feel_phase() -> void:
	var bolt = _buddy("bolt")
	var bench_box = _bench_box()
	_ok(bench_box != null, "there is a box on the furniture to fetch",
		"none found" if bench_box == null else "box at %.1f m up" % bench_box.global_position.y)
	if bench_box != null:
		bolt._drop_for_command()
		bolt.command_stay()
		# Standing where the box is, which is on the bench: the stance that used
		# to leave him frozen in CARRY for the rest of the night.
		bolt.global_position = bench_box.global_position + Vector3(1.2, 0.0, 0.0)
		bolt.velocity = Vector3.ZERO
		main.player.global_position = bench_box.global_position + Vector3(2.6, 0.1, 0.0)
		await _frames(6)
		var took: bool = bolt.command_fetch(bench_box)
		_ok(took, "a box on a bench can still be ordered")
		var guard := 0
		while guard < 2400:
			await _frames(6)
			guard += 6
			if bool(bench_box.get("delivered")) and bolt.held == null:
				break
		_ok(bool(bench_box.get("delivered")),
			"a buddy standing on the furniture gets the box down and delivers it",
			"in %d frames, ended at %.1f m up" % [guard, bolt.global_position.y])
		_ok(bolt.global_position.y < 0.9, "he is back on the floor, not stuck on the prop",
			"%.2f m" % bolt.global_position.y)

	# The panel: a buddy who is out of the night has to read as out, and the crew
	# count has to say so, or the loss is invisible.
	var rusty = _buddy("rusty")
	var panic_l1 := 0.0
	rusty.panic(12.0)
	panic_l1 = rusty.panic_left
	main._update_buddy_hud()
	await _frames(4)
	var row: Dictionary = main.hud._crew_rows.get("rusty", {})
	var cap: Label = main.hud.get_node("BuddyPanel/VBox/CrewCap")
	_ok(str((row.get("why", null) as Label).text).contains("out of the night"),
		"the crew row says the buddy is out", str((row.get("why", null) as Label).text))
	_ok(str(cap.text).contains("1/2"), "the crew panel counts who is on the floor", str(cap.text))
	_ok(panic_l1 > 9.0 and panic_l1 < 13.0, "a level 1 buddy is out for the whole panic",
		"%.1f s of 12" % panic_l1)

	# ... and coming back is worth something: time on the clock, a second wind.
	rusty.panic_left = 0.05
	var guard2 := 0
	while guard2 < 240 and rusty.is_panicking():
		await _frames(4)
		guard2 += 4
	_ok(not rusty.is_panicking(), "the panic ends on its own")
	_ok(rusty.away_total > 0.0, "the night records the time he was gone",
		"%.1f s" % rusty.away_total)
	_ok(rusty.wind_left > 0.0, "he comes back with a second wind",
		"%.1f s of it" % rusty.wind_left)
	await _frames(4)
	main._update_buddy_hud()
	await _frames(2)
	_ok(str(cap.text).contains("2/2"), "the panel puts him back on the floor", str(cap.text))

func _bench_box():
	var best = null
	var best_d := 1e9
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node):
			continue
		if str(node.get("display_name")) != "Box":
			continue
		if bool(node.get("delivered")) or node.get("carrier") != null or node.get("claimed_by") != null:
			continue
		if node.global_position.y < 0.9:
			continue
		var d: float = node.global_position.distance_to(main.zone.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _level_phase() -> void:
	var bolt = _buddy("bolt")
	# Level 1 numbers first: this is the before picture.
	var before: Dictionary = {
		"move_speed": bolt.move_speed, "carry_speed": bolt.carry_speed,
		"max_carry_force": bolt.max_carry_force, "search_radius": bolt.search_radius,
		"pickup_reach": bolt.pickup_reach,
	}
	l1_travel = await _measure_travel(bolt)
	print("LEVEL 1 BOLT  move %.2f  carry %.2f  grip %.0f  eyes %.1f  reach %.2f  closed 9 m in %d frames (%.2f m)" % [
		before["move_speed"], before["carry_speed"], before["max_carry_force"],
		before["search_radius"], before["pickup_reach"], int(l1_travel["frames"]),
		float(l1_travel["moved"])])

	var need: int = Crew.xp_floor(Crew.MAX_LEVEL) - main.crew_xp_of("bolt")
	main.add_crew_xp("bolt", need, "probe")
	_ok(bolt.level == Crew.MAX_LEVEL, "enough experience takes Bolt to the cap",
		"level %d at %d xp" % [bolt.level, main.crew_xp_of("bolt")])

	var after: Dictionary = {
		"move_speed": bolt.move_speed, "carry_speed": bolt.carry_speed,
		"max_carry_force": bolt.max_carry_force, "search_radius": bolt.search_radius,
		"pickup_reach": bolt.pickup_reach,
	}
	print("LEVEL %d BOLT  move %.2f  carry %.2f  grip %.0f  eyes %.1f  reach %.2f" % [
		bolt.level, after["move_speed"], after["carry_speed"], after["max_carry_force"],
		after["search_radius"], after["pickup_reach"]])

	var want: Dictionary = Crew.deltas("bolt", Crew.MAX_LEVEL)
	var stats_ok := true
	for key in want:
		var expected := float(before[key]) + float(want[key])
		var got := float(after[key])
		if not is_equal_approx(got, expected):
			stats_ok = false
			print("      %s expected %.2f got %.2f" % [key, expected, got])
	_ok(stats_ok, "every stat moved by exactly the level's delta")
	_ok(after["move_speed"] >= float(before["move_speed"]) * 1.4,
		"the level is felt, not a nudge",
		"move %.2f -> %.2f m/s, carry %.2f -> %.2f m/s" % [
			before["move_speed"], after["move_speed"], before["carry_speed"], after["carry_speed"]])
	_ok((bolt._gear as Array).size() > 0, "the level is worn, not just printed",
		"%d gear pieces on the body" % (bolt._gear as Array).size())

	# A trained buddy is not braver in the abstract: the night keeps him for less
	# of it. Same panic, same night, shorter absence.
	bolt.panic(12.0)
	var panic_l5: float = bolt.panic_left
	_ok(panic_l5 < 12.0 * 0.85, "a level %d buddy is out for less of a panic" % bolt.level,
		"%.1f s at level %d against 12 s at level 1" % [panic_l5, bolt.level])
	bolt.panic_left = 0.05
	var guard_p := 0
	while guard_p < 240 and bolt.is_panicking():
		await _frames(4)
		guard_p += 4

	l5_travel = await _measure_travel(bolt)
	print("LEVEL %d BOLT  closed 9 m in %d frames (%.2f m)" % [
		bolt.level, int(l5_travel["frames"]), float(l5_travel["moved"])])
	_ok(float(l1_travel["moved"]) > 5.0 and float(l5_travel["moved"]) > 5.0,
		"both measurements really walked the gap",
		"%.2f m at level 1, %.2f m at level %d" % [
			float(l1_travel["moved"]), float(l5_travel["moved"]), bolt.level])
	_ok(int(l5_travel["frames"]) < int(l1_travel["frames"]) * 0.85,
		"the same 9 m gap closes faster at the cap",
		"%d frames at level 1, %d frames at level %d" % [
			int(l1_travel["frames"]), int(l5_travel["frames"]), bolt.level])

	# Rusty grows on his own curve: a bigger tank and steadier nerve.
	var rusty = _buddy("rusty")
	var rusty_before: Dictionary = {"max_energy": rusty.max_energy, "energy_gift": rusty.energy_gift,
		"fear_radius": rusty.fear_radius, "gift_cooldown": rusty.gift_cooldown}
	main.add_crew_xp("rusty", Crew.xp_floor(3) - main.crew_xp_of("rusty"), "probe")
	var rusty_after: Dictionary = {"max_energy": rusty.max_energy, "energy_gift": rusty.energy_gift,
		"fear_radius": rusty.fear_radius, "gift_cooldown": rusty.gift_cooldown}
	print("RUSTY LEVEL %d  energy %.0f -> %.0f  gift %.0f -> %.0f  fear %.1f -> %.1f  cooldown %.0f -> %.0f" % [
		rusty.level, rusty_before["max_energy"], rusty_after["max_energy"],
		rusty_before["energy_gift"], rusty_after["energy_gift"],
		rusty_before["fear_radius"], rusty_after["fear_radius"],
		rusty_before["gift_cooldown"], rusty_after["gift_cooldown"]])
	_ok(rusty.level == 3 and rusty_after["max_energy"] > rusty_before["max_energy"],
		"Rusty's own curve raises his tank", "%.0f -> %.0f" % [
			rusty_before["max_energy"], rusty_after["max_energy"]])
	_ok(rusty_after["fear_radius"] < rusty_before["fear_radius"],
		"Rusty holds his ground longer", "fear radius %.1f -> %.1f m" % [
			rusty_before["fear_radius"], rusty_after["fear_radius"]])
	_ok((rusty._gear as Array).size() > 0, "Rusty wears his own kit",
		"%d pieces" % (rusty._gear as Array).size())

	_ok(main._crew_levelups.size() >= 2, "both level-ups were recorded for the summary",
		"%d entries" % main._crew_levelups.size())

	# The after pictures, from the same spot as the before pictures.
	_pose_for_photo("bolt")
	await _frames(10)
	await _shot("run_bolt_lv5")
	_pose_for_photo("rusty")
	await _frames(10)
	await _shot("run_rusty_lv3")
	_pose_for_photo("bolt")
	await _frames(6)
	_ok(str(main.hud.bolt_label.text).contains("· L5"),
		"the crew panel follows the level", str(main.hud.bolt_label.text))
	await _shot("hud_crew_lv5")
	await _open_hub_shot("hub_crew_lv5")
	await _close_hub()


func _reload_phase() -> void:
	var bolt = _buddy("bolt")
	var xp_before: int = main.crew_xp_of("bolt")
	var move_before: float = bolt.move_speed
	main._save()
	var cfg := _read_save()
	_ok(cfg.has_section("crew"), "the save grew a crew section")
	_ok(int(cfg.get_value("crew", "bolt", -1)) == xp_before,
		"the save stores the experience", "%d" % int(cfg.get_value("crew", "bolt", -1)))
	_ok(bool(cfg.get_value("crew", "migrated", false)),
		"the save records that the crew section is established")

	await _reload_run()
	bolt = _buddy("bolt")
	_ok(main.crew_xp_of("bolt") == xp_before, "experience survives a scene reload",
		"%d" % main.crew_xp_of("bolt"))
	_ok(bolt.level == Crew.MAX_LEVEL, "the level survives a scene reload",
		"level %d" % bolt.level)
	_ok(is_equal_approx(bolt.move_speed, move_before),
		"the scaled stats are rebuilt, not lost", "%.2f m/s" % bolt.move_speed)
	_ok((bolt._gear as Array).size() > 0, "the earned kit is rebuilt with the body",
		"%d pieces" % (bolt._gear as Array).size())
	_calm_the_house()


func _summary_phase() -> void:
	# Put Rusty one job short of a level, then let a real job cross it.
	var rusty = _buddy("rusty")
	var edge: int = Crew.xp_floor(3) - Crew.award("delivery")
	main.crew_xp["rusty"] = edge
	rusty.set_progress(Crew.level_for_xp(edge), edge)
	_ok(rusty.level == 2, "Rusty sits one award short of level 3", "level %d at %d xp" % [
		rusty.level, edge])

	# Fill the quota the way a player does, so the summary is a real one.
	var banked := 0
	for node in get_tree().get_nodes_in_group("loot"):
		if main.zone.get_total_value() >= main.run_quota:
			break
		if not is_instance_valid(node) or bool(node.get("delivered")):
			continue
		await _deliver_loot(node, Vector3(-1.0 + 2.0 * float(banked), 0.0, 0.0))
		banked += 1

	main.add_crew_xp("rusty", Crew.award("delivery"), "delivery")
	_ok(rusty.level == 3, "the crossing award levels him during the run",
		"level %d at %d xp" % [rusty.level, main.crew_xp_of("rusty")])

	await _extract()
	_ok(main._run_finalized, "the run ended on the pad")
	await _frames(10)
	_ok(main.run_end.visible, "the run summary is up")
	var levels: Array = main.last_crew.get("levels", [])
	var names: Array = []
	for entry in levels:
		names.append("%s %d" % [str(entry.get("name", "")), int(entry.get("to", 0))])
	_ok(not levels.is_empty(), "the summary carries the level-up", ", ".join(names))
	var crew_text := ""
	for child in main.run_end.col3.find_children("*", "Label", true, false):
		crew_text += (child as Label).text + " | "
	_ok(crew_text.contains("CREW LEVEL UP"), "the summary shows the crew card", crew_text)
	# Everything on that screen has to agree: the crew panel is still visible
	# behind the summary, so it must not still say the old level.
	var card_level := 0
	for entry in levels:
		if str(entry.get("name", "")) == "Rusty":
			card_level = int(entry.get("to", 0))
	_ok(crew_text.contains("Rusty reached level %d" % card_level),
		"the card names the level Rusty just reached", crew_text)
	_ok(str(main.hud.rusty_label.text).contains("· L%d" % card_level),
		"the crew panel agrees with the level-up card",
		"panel: %s" % str(main.hud.rusty_label.text))
	_ok(str(main.hud.bolt_label.text).contains("· L%d" % main.crew_level_of("bolt")),
		"the panel agrees about the buddy who did not level",
		"panel: %s" % str(main.hud.bolt_label.text))
	await _shot("run_summary_levelup")


func _migration_phase() -> void:
	# An old save: money, museum, unlocks, ladder position, no crew section.
	_write_save({
		"level_index": 3, "money": 1240, "quota": 300, "wins": 4,
		"upgrades": {"speed": 2},
		"museum": {"Statue": [3, 260], "Vase": [2, 90]},
		"unlocks": ["storage_keyring", "frosted_lens"],
		"stats": {"runs": 9, "fails": 5, "win_streak": 2},
	})
	await _reload_run()
	_ok(main.money == 1240, "an old save keeps its wallet", "$%d" % main.money)
	_ok(main.level_index == 3, "an old save keeps its ladder position", "night %d" % (main.level_index + 1))
	_ok(main.museum.size() == 2, "an old save keeps its museum", "%d kinds" % main.museum.size())
	_ok(main.unlock_count() == 2, "an old save keeps its unlocks", "%d" % main.unlock_count())
	var expected: int = Crew.retro_xp({"wins": 4}, 2)
	_ok(main.crew_xp_of("bolt") == expected and main.crew_xp_of("rusty") == expected,
		"an old save starts the crew at the conservative retro grant",
		"%d xp each -> level %d (cap %d)" % [expected, Crew.level_for_xp(expected), Crew.RETRO_CAP])
	_ok(Crew.level_for_xp(expected) <= 2, "the retro grant never hands over an unearned level",
		"%d xp is level %d; the cap keeps an old save at level 2 or below" % [
			expected, Crew.level_for_xp(expected)])
	var bolt = _buddy("bolt")
	_ok(bolt.level == Crew.level_for_xp(expected), "the buddy loads at that level",
		"level %d" % bolt.level)
	_ok(main.crew_migrated, "the migration is marked done")

	# Loading it again must not pay twice.
	await _reload_run()
	_ok(main.crew_xp_of("bolt") == expected, "the grant is paid once, not every load",
		"%d xp" % main.crew_xp_of("bolt"))

	# A save that already has crew experience but no migration flag: the banked
	# number wins and is never topped up.
	_write_save({
		"level_index": 1, "money": 500, "wins": 6,
		"crew": {"bolt": 200},
	})
	await _reload_run()
	_ok(main.crew_xp_of("bolt") == 200, "a recorded experience total is never overwritten",
		"%d xp" % main.crew_xp_of("bolt"))
	_ok(main.money == 500 and main.level_index == 1,
		"that save keeps its wallet and ladder position too",
		"$%d, night %d" % [main.money, main.level_index + 1])


func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
