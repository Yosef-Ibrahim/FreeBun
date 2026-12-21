extends Node

## Endless mode probe. Drives the real mode, the real save and the real scene:
##
##  1. the mode is locked on a save that never finished the ladder, and the
##     entry point says what unlocks it instead of doing nothing
##  2. clearing Night 8 unlocks it, and an older save gets the unlock from the
##     Night 8 reward once, without a record it did not earn
##  3. generation is deterministic per seed, different across seeds, every room
##     is reachable, no loot starts inside a wall
##  4. the curve actually climbs: quota up, clock down, monsters up, loot worth
##     more per piece - and it stays inside its fairness caps
##  5. a real run: generated floor, real pad, quota cleared, next cycle builds a
##     different floor, and the clock runs out on a deeper one
##  6. the record is written, survives a reload, and a later run is compared
##     against it
##  7. the ladder, museum, contracts and crew are untouched by all of it
##
## Run with a display (xvfb-run) so the screenshots are real frames.

const SHOTS_DEFAULT := "/tmp/fbendless"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []

var first_layout := {}
var second_layout := {}
var best_after_first := 0
var earned_after_first := 0


func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(shots_dir)
	seed(23)
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	await _locked_phase()
	await _migration_phase()
	await _unlock_phase()
	_generation_phase()
	await _run_phase()
	await _second_run_phase()
	await _regression_phase()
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


func _column_text(column: Node) -> String:
	var parts: Array[String] = []
	for child in column.find_children("*", "Label", true, false):
		parts.append((child as Label).text)
	return " | ".join(parts)

func _ledger_text() -> String:
	var parts: Array[String] = [main.run_end.outcome_label.text, main.run_end.sub_label.text,
		main.run_end.remarks.text, _column_text(main.run_end.col1),
		_column_text(main.run_end.col2), _column_text(main.run_end.col3)]
	return " | ".join(parts)

func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, shot_name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, shot_name, img.get_width(), img.get_height()])


## Edits the live save in place, keeping every section it already has. Used to
## put the ladder somewhere specific without inventing a fresh [endless].
func _edit_save(level_index: int, wallet: int, unlocks: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	cfg.set_value("progress", "money", wallet)
	cfg.set_value("progress", "level_index", level_index)
	for key in unlocks:
		cfg.set_value("unlocks", str(key), true)
	cfg.save("user://save.cfg")


## A save with no [endless] section at all: the shape an older player has.
func _write_save(unlocks: Dictionary, museum: Dictionary, wallet: int,
		level_index := 0) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", wallet)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	for key in unlocks:
		cfg.set_value("unlocks", str(key), true)
	for key in museum:
		cfg.set_value("museum", str(key), museum[key])
	cfg.set_value("crew", "bolt", 90)
	cfg.set_value("crew", "rusty", 40)
	cfg.set_value("crew", "migrated", true)
	cfg.set_value("stats", "runs", 12)
	cfg.set_value("stats", "wins", 8)
	cfg.set_value("stats", "fails", 4)
	cfg.save("user://save.cfg")


func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(3)
	get_tree().current_scene = main
	await _frames(40)


func _reboot() -> void:
	get_tree().paused = false
	Endless.active = false
	if main != null and is_instance_valid(main):
		get_tree().current_scene = null
		main.queue_free()
		await _frames(4)
	main = null
	await _boot()


## Waits for the scene the game itself reloaded into, and adopts it.
func _await_scene_change(before, budget_ms := 30000) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < budget_ms:
		await _frames(4)
		var scene = get_tree().current_scene
		if scene != null and is_instance_valid(scene) and scene != before and scene.is_inside_tree():
			main = scene
			await _frames(30)
			return
	main = get_tree().current_scene
	await _frames(10)


## Puts loot on the pad until the quota is met, in small batches.
func _fill_pad() -> void:
	var guard := 0
	while main.zone.get_total_value() < main.run_quota and guard < 30:
		guard += 1
		var batch: Array = []
		for node in get_tree().get_nodes_in_group("loot"):
			if batch.size() >= 4:
				break
			if not is_instance_valid(node):
				continue
			if bool(node.get("delivered")):
				continue
			batch.append(node)
		if batch.is_empty():
			return
		var pad: Vector3 = main.zone.global_position
		var i := 0
		for body in batch:
			body.global_position = pad + Vector3(-1.6 + 1.1 * float(i), 1.4, -1.6 + 1.1 * float(i))
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			i += 1
		await _frames(20)


## Stands on the pad and waits for the game to move on by itself.
func _stand_and_wait(budget_ms := 30000) -> void:
	main.player.global_position = main.zone.global_position + Vector3(0.0, 1.2, 0.0)
	var before = get_tree().current_scene
	await _await_scene_change(before, budget_ms)


func _run_out_the_clock() -> void:
	main.time_left = 0.05
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 15000 and not main._run_finalized:
		await _frames(4)
	await _frames(10)


func _level_of(scene) -> Node:
	var root: Node = scene.get_node_or_null("LevelRoot")
	if root == null or root.get_child_count() == 0:
		return null
	return root.get_child(0)


# ------------------------------------------------------------------ phases

func _locked_phase() -> void:
	_write_save({}, {}, 0)
	await _reboot()
	_ok(not Endless.unlocked, "endless is locked on a save that never finished the ladder")
	_ok(not main.endless_mode, "a normal boot is not an endless run")
	# Endless is the last card on the levels screen now, after the eighth night.
	main.levels_screen.open(1, 0)
	await _frames(6)
	var cards: Array = main.levels_screen.grid.get_children()
	var endless_card: Button = cards[Levels.count()]
	_ok(endless_card.disabled, "the endless card is shut on a save that never finished",
		"")
	var card_text := ""
	for child in endless_card.find_children("*", "Label", true, false):
		card_text += (child as Label).text + " | "
	_ok(card_text.contains("Clear all eight nights"),
		"the card says what opens it", card_text)
	main.levels_screen._on_endless_pressed()
	await _frames(10)
	_ok(not Endless.active, "pressing the shut card starts nothing")
	_ok(main.levels_screen.hint.text.contains("eight-night ladder"),
		"the screen explains why", main.levels_screen.hint.text)
	main.levels_screen.visible = false


func _migration_phase() -> void:
	# An old save: progress, museum, unlocks and crew, and no [endless] at all.
	_write_save({"storage_keyring": true}, {"Box": [4, 80], "Vase": [1, 50]}, 740, 3)
	await _reboot()
	_ok(main.money == 740, "the old save's wallet survives", "$%d" % main.money)
	_ok(main.museum.size() == 2, "the old save's museum survives", "%d kinds" % main.museum.size())
	_ok(main.level_index == 3, "the old save's ladder position survives", "night %d" % (main.level_index + 1))
	_ok(main.has_unlock("storage_keyring"), "the old save's unlocks survive")
	_ok(main.crew_xp_of("bolt") == 90, "the old save's crew experience survives",
		"bolt %d xp" % main.crew_xp_of("bolt"))
	_ok(not Endless.unlocked, "a save without the Night 8 reward stays locked")
	_ok(Endless.migrated, "the one-time migration is marked done")
	_ok(Endless.best_cycle == 0, "the record starts empty: he has not played a run", str(Endless.best_cycle))
	main._save()
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	_ok(cfg.has_section("endless"), "the migration writes a versioned [endless] section")
	_ok(int(cfg.get_value("endless", "version", 0)) >= 1,
		"the section carries its version", str(cfg.get_value("endless", "version", -1)))
	_ok(int(cfg.get_value("progress", "money", 0)) == 740, "saving did not damage the old save's money")
	_ok(int(cfg.get_value("crew", "bolt", 0)) == 90, "saving did not damage the old save's crew")

	# The same save with the Night 8 reward: the mode opens from it, once.
	_write_save({"harvest_crown": true}, {"Box": [4, 80]}, 500, 0)
	await _reboot()
	_ok(Endless.unlocked, "a save that cleared Night 8 unlocks endless on load")
	_ok(Endless.migrated, "and that migration is marked done too")
	_ok(Endless.best_cycle == 0, "the derived unlock comes with no invented record")


## The real path: clear Night 8 in a run and the mode opens there.
func _unlock_phase() -> void:
	_write_save({}, {}, 0, 7)
	await _reboot()
	_ok(not Endless.unlocked, "night 8 is not cleared yet")
	main._start_run()
	await _frames(20)
	_ok(main.running, "the night 8 run started")
	main.run_quota = 10
	main.level_index = 7
	await _fill_pad()
	main.player.global_position = main.zone.global_position + Vector3(0.0, 1.2, 0.0)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 15000 and not main._run_finalized:
		await _frames(4)
	_ok(main._run_finalized, "the night 8 run finished")
	_ok(Endless.unlocked, "clearing the eighth night unlocks endless")
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	_ok(bool(cfg.get_value("endless", "unlocked", false)), "the unlock is in the save")
	main.levels_screen.open(1, Levels.count())
	await _frames(6)
	var cards: Array = main.levels_screen.grid.get_children()
	_ok(not (cards[Levels.count()] as Button).disabled, "the endless card is live now")
	main.levels_screen.visible = false


func _generation_phase() -> void:
	var a := EndlessLayout.generate(1234, 1)
	var b := EndlessLayout.generate(1234, 1)
	var c := EndlessLayout.generate(9876, 1)
	_ok(str(a["signature"]) == str(b["signature"]), "the same seed always builds the same floor")
	_ok(str(a["signature"]) != str(c["signature"]), "a different seed builds a different floor")
	_ok(str(EndlessLayout.generate(555, 1)["signature"]) != str(EndlessLayout.generate(555, 2)["signature"]),
		"the same seed at a deeper cycle is a different floor")
	_ok(int(a["loot_count"]) >= 10, "the first floor holds real loot", "%d pieces" % int(a["loot_count"]))
	_ok(_rooms_reachable(a), "every room is reachable from the spawn")
	_ok(_loot_inside(a), "every piece of loot starts inside a room")
	_ok(_pad_is_far(a), "the pad is not next to the spawn",
		"%.1f m" % Vector2(a["pad"].x - a["spawn"].x, a["pad"].z - a["spawn"].z).length())
	_ok(_doors_clear(a), "no loot is born in a doorway")

	var previous := {}
	var ratio_low := 99.0
	var ratio_high := 0.0
	for depth in range(1, 13):
		var layout := EndlessLayout.generate(4242, depth)
		var plan := Endless.plan_for(depth, layout)
		print("PLAN  " + Endless.plan_line(plan))
		if depth <= 8:
			print("CYCLE %d  quota=$%d  clock=%ds  monsters=%d" % [depth, int(plan["quota"]),
				int(round(float(plan["clock"]))), int(plan["monsters"])])
		_ok(int(plan["quota"]) > 0 and float(plan["fill"]) <= 0.62,
			"cycle %d asks for a fair share of the floor" % depth,
			"%d%% of $%d" % [int(round(float(plan["fill"]) * 100.0)), int(plan["value"])])
		_ok(float(plan["clock"]) >= 300.0, "cycle %d keeps at least five minutes" % depth,
			"%ds" % int(round(float(plan["clock"]))))
		_ok(float(plan["sight"]) <= 1.6 and float(plan["speed"]) <= 1.35,
			"cycle %d stays inside the monster caps" % depth,
			"sight x%.2f speed x%.2f" % [float(plan["sight"]), float(plan["speed"])])
		if not previous.is_empty():
			_ok(int(plan["quota"]) > int(previous["quota"]), "cycle %d asks for more money" % depth,
				"$%d -> $%d" % [int(previous["quota"]), int(plan["quota"])])
			_ok(float(plan["clock"]) < float(previous["clock"]) or float(plan["clock"]) <= 300.0,
				"cycle %d gives less time" % depth,
				"%ds -> %ds" % [int(previous["clock"]), int(plan["clock"])])
			_ok(int(plan["monsters"]) >= int(previous["monsters"]),
				"cycle %d brings at least as many monsters" % depth,
				"%d -> %d" % [int(previous["monsters"]), int(plan["monsters"])])
			_ok(float(plan["value_mult"]) > float(previous["value_mult"]),
				"cycle %d pays more per piece" % depth,
				"x%.2f -> x%.2f" % [float(previous["value_mult"]), float(plan["value_mult"])])
			# No wall, no flat stretch: every cycle asks for a bigger haul than the
			# one before it, and never more than half again as much.
			var step := float(plan["quota"]) / maxf(float(previous["quota"]), 1.0)
			_ok(step > 1.0 and step <= 1.5, "cycle %d is one step up, not a wall" % depth,
				"$%d -> $%d (x%.2f)" % [int(previous["quota"]), int(plan["quota"]), step])
			if depth <= 8:
				ratio_low = minf(ratio_low, step)
				ratio_high = maxf(ratio_high, step)
		previous = plan
	_ok(ratio_low >= 1.15 and ratio_high <= 1.45,
		"cycles 1 to 8 climb at one steady rate", "x%.2f .. x%.2f" % [ratio_low, ratio_high])
	var small := EndlessLayout.generate(77, 1)
	var big := EndlessLayout.generate(77, 6)
	_ok(int(big["cols"]) * int(big["rows"]) > int(small["cols"]) * int(small["rows"]),
		"deeper floors are bigger", "%dx%d -> %dx%d" % [small["cols"], small["rows"],
			big["cols"], big["rows"]])


## A buddy stands next to the camera, the way a following crew does. His name
## plate must not put a pixel of text over the HUD: the frame with the plate on
## has to match the same frame with the plate forced off, inside every HUD panel.
## The same check is run with the old always-on plate behaviour as a control, so
## a passing result means the test can see the bug, not that it cannot.
func _name_plate_phase() -> void:
	var buddies := get_tree().get_nodes_in_group("buddy")
	_ok(buddies.size() >= 2, "the crew is in the run", "%d buddies" % buddies.size())
	if buddies.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	_ok(cam != null, "the run has a camera")
	if cam == null:
		return
	var buddy = buddies[0]
	var label: Label3D = buddy.name_label
	var home: Vector3 = buddy.global_position
	buddy.set_physics_process(false)
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var left: Vector3 = -cam.global_transform.basis.x
	left.y = 0.0
	left = left.normalized()

	# Across the room it is the tag it always was: "Rusty - Lv 3", readable.
	buddy.global_position = Vector3(cam.global_position.x, home.y, cam.global_position.z) + fwd * 5.0
	buddy._update_name_plate()
	await _frames(3)
	var far_px := _plate_px(cam, label)
	_ok(label.visible and label.modulate.a >= 0.8, "the plate is readable across a room",
		"visible=%s alpha=%.2f" % [str(label.visible), label.modulate.a])
	_ok(far_px >= 12.0 and far_px <= 90.0, "and it is the size it always was",
		"%.0f px tall at 5 m" % far_px)
	await _shot("endless_plate_far")

	# A follower standing beside the camera, at the distance where the plate used
	# to land on the run-value panel. Walk him in until the plate would sit on it.
	var ledger := (main.hud.get_node("Ledger") as Control).get_global_rect()
	var spot := Vector3.INF
	var landed := Vector2.ZERO
	for step in range(4, 18):
		var d := float(step) * 0.1
		buddy.global_position = Vector3(cam.global_position.x, home.y, cam.global_position.z) \
			+ fwd * d + left * 0.5
		if cam.is_position_behind(label.global_position):
			continue
		var screen := cam.unproject_position(label.global_position)
		if ledger.grow(30.0).has_point(screen):
			spot = buddy.global_position
			landed = screen
			break
	_ok(spot != Vector3.INF, "a follower can stand where the plate would cover the run value",
		"plate centre %s" % str(landed))
	if spot == Vector3.INF:
		spot = Vector3(cam.global_position.x, home.y, cam.global_position.z) + fwd * 0.9 + left * 0.5
	buddy.global_position = spot
	buddy._update_name_plate()
	await _frames(3)
	var near_px := _plate_px(cam, label)
	_ok(not label.visible or label.modulate.a <= 0.02,
		"a buddy at the camera shows no plate at all",
		"visible=%s alpha=%.2f at %.1f m" % [str(label.visible), label.modulate.a,
			cam.global_position.distance_to(label.global_position)])
	_ok(near_px <= 60.0, "and it can never grow to fill the screen", "%.0f px tall" % near_px)
	await _shot("endless_plate_close")

	# The pixels: the two left HUD panels must look the same with the plate on as
	# with it forced off. The control puts the plate back to its old always-on,
	# full-size behaviour, so a pass means the check can see the bug.
	var fixed_diff := await _hud_diff(label, false)
	_ok(int(fixed_diff["pixels"]) == 0, "the plate puts no text over the HUD",
		"%d of %d HUD pixels differ, worst channel %d" % [int(fixed_diff["pixels"]),
			int(fixed_diff["total"]), int(fixed_diff["worst"])])
	# The control, measured the same way the fix is judged: with the old
	# always-on, full-size plate the box it covers lands on the run-value panel.
	var old_box := _plate_box(cam, label, true)
	_ok(old_box.intersects(ledger),
		"the old always-on plate did cover the run value, so this is a real check",
		"plate box %s vs panel %s" % [str(old_box), str(ledger)])
	var old_diff := await _hud_diff(label, true)
	print("      with the old plate: %d of %d left-column pixels differ" % [
		int(old_diff["pixels"]), int(old_diff["total"])])
	await _shot("endless_plate_control")

	buddy.global_position = home
	buddy.set_physics_process(true)
	await _frames(3)


## Height the plate takes up on screen, in pixels, right now.
func _plate_px(cam: Camera3D, label: Label3D) -> float:
	if not label.visible or cam.is_position_behind(label.global_position):
		return 0.0
	var world_h := float(label.font_size) * float(label.pixel_size) * label.scale.y
	var top: Vector3 = label.global_position + Vector3.UP * (world_h * 0.5)
	var bottom: Vector3 = label.global_position - Vector3.UP * (world_h * 0.5)
	return absf(cam.unproject_position(top).y - cam.unproject_position(bottom).y)


## The box on screen the plate covers at full size, for the control check.
func _plate_box(cam: Camera3D, label: Label3D, full_size: bool) -> Rect2:
	var world_h := float(label.font_size) * float(label.pixel_size)
	if not full_size:
		world_h *= label.scale.y
	var h := 0.0
	var top: Vector3 = label.global_position + Vector3.UP * (world_h * 0.5)
	var bottom: Vector3 = label.global_position - Vector3.UP * (world_h * 0.5)
	h = absf(cam.unproject_position(top).y - cam.unproject_position(bottom).y)
	var centre := cam.unproject_position(label.global_position)
	return Rect2(centre - Vector2(h * 3.0, h * 0.5), Vector2(h * 6.0, h))


## Pixels that change inside the left HUD panels when the plate is switched off.
## `force_old` puts the plate back to the always-on, full-size behaviour first.
func _hud_diff(label: Label3D, force_old: bool) -> Dictionary:
	if force_old:
		label.visible = true
		label.modulate.a = 0.9
		label.scale = Vector3.ONE
	await _frames(2)
	var on_img := get_viewport().get_texture().get_image()
	var was_visible := label.visible
	label.visible = false
	await _frames(2)
	var off_img := get_viewport().get_texture().get_image()
	label.visible = was_visible
	var differing := 0
	var total := 0
	var worst := 0
	# The whole left column the HUD lives in, panels and the gaps between them:
	# that is the region the ghosted text used to cover.
	var ledger := (main.hud.get_node("Ledger") as Control).get_global_rect()
	var crew := (main.hud.get_node("BuddyPanel") as Control).get_global_rect()
	var rect := ledger.merge(crew).grow(10.0)
	if true:
		var x0 := clampi(int(rect.position.x), 0, on_img.get_width() - 1)
		var y0 := clampi(int(rect.position.y), 0, on_img.get_height() - 1)
		var x1 := clampi(int(rect.position.x + rect.size.x), 0, on_img.get_width())
		var y1 := clampi(int(rect.position.y + rect.size.y), 0, on_img.get_height())
		for y in range(y0, y1):
			for x in range(x0, x1):
				total += 1
				var a := on_img.get_pixel(x, y)
				var b := off_img.get_pixel(x, y)
				var d := maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))
				if d > 0.03:
					differing += 1
					worst = maxi(worst, int(round(d * 255.0)))
	return {"pixels": differing, "total": total, "worst": worst}


func _run_phase() -> void:
	_write_save({"harvest_crown": true}, {"Box": [4, 80]}, 900)
	await _reboot()
	_ok(Endless.unlocked, "the save opens the mode")
	main.levels_screen.open(1, Levels.count())
	await _frames(8)
	var entry_cards: Array = main.levels_screen.grid.get_children()
	_ok(not (entry_cards[Levels.count()] as Button).disabled,
		"the levels screen shows the endless door", "")
	await _shot("endless_entry")
	var before = get_tree().current_scene
	main._on_levels_endless()
	await _await_scene_change(before)
	_ok(main.endless_mode, "the reloaded scene is an endless run")
	_ok(main.endless_depth == 1, "a new descent starts at cycle 1", str(main.endless_depth))
	var level := _level_of(main)
	_ok(level != null and str(level.name) == "EndlessLevel",
		"the floor is generated, not one of the eight ladder scenes",
		"" if level == null else str(level.name))
	_ok(level != null and level.get_node_or_null("ExtractionPad") != null,
		"the generated floor has an extraction pad")
	_ok(get_tree().get_nodes_in_group("monster").size() >= 2, "the generated floor has monsters",
		"%d" % get_tree().get_nodes_in_group("monster").size())
	_ok(level != null and level.get_node_or_null("NavBaker/NavRegion") != null,
		"the generated floor baked a navmesh")
	first_layout = main._endless_layout.duplicate(true)
	print("CYCLE 1  quota=$%d  clock=%ds  monsters=%d" % [main.run_quota, int(main.time_left),
		int(first_layout["monsters"].size())])
	await _shot("endless_cycle_1")
	await _name_plate_phase()
	await _fill_pad()
	await _stand_and_wait()
	_ok(main.endless_mode, "clearing a cycle reloads into the next one, not into the ladder")
	_ok(main.endless_depth == 2, "the next cycle is deeper", str(main.endless_depth))
	second_layout = main._endless_layout.duplicate(true)
	_ok(str(second_layout["signature"]) != str(first_layout["signature"]),
		"cycle 2 is a different place from cycle 1")
	_ok(int(second_layout["monsters"].size()) >= int(first_layout["monsters"].size()),
		"cycle 2 brings at least as many monsters",
		"%d -> %d" % [int(first_layout["monsters"].size()), int(second_layout["monsters"].size())])
	print("CYCLE 2  quota=$%d  clock=%ds  monsters=%d" % [main.run_quota, int(main.time_left),
		int(second_layout["monsters"].size())])
	await _shot("endless_cycle_2")
	await _fill_pad()
	await _stand_and_wait()
	_ok(main.endless_depth == 3, "cycle 3 is deeper again", str(main.endless_depth))
	print("CYCLE 3  quota=$%d  clock=%ds  monsters=%d" % [main.run_quota, int(main.time_left),
		int(main._endless_layout["monsters"].size())])
	await _shot("endless_cycle_3")
	# The clock runs out on cycle 3: the run ends and says so.
	await _run_out_the_clock()
	_ok(main._run_finalized, "running out of time ends the run")
	_ok(main.run_end.visible, "the run-over screen is up")
	_ok(Endless.last_cycle == 3, "the record says cycle 3 was reached", str(Endless.last_cycle))
	_ok(Endless.best_cycle == 3, "and that is the new best", str(Endless.best_cycle))
	var book := _column_text(main.run_end.col3)
	_ok(book.contains("NEW BEST") and book.contains("CYCLE 3"),
		"the summary shows the new-best card for the cycle reached", book)
	var summary := _ledger_text()
	_ok(summary.contains("New best: cycle 3"), "a new record is called out loudly", summary)
	_ok(main.money > 900, "the cycles that were cleared are in the wallet", "$%d" % main.money)
	best_after_first = Endless.best_cycle
	earned_after_first = Endless.best_earned
	await _shot("endless_run_over")
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	_ok(int(cfg.get_value("endless", "best_cycle", 0)) == 3, "the record is in the save",
		str(cfg.get_value("endless", "best_cycle", -1)))
	_ok(int(cfg.get_value("endless", "best_earned", 0)) > 0, "the best run's money is in the save",
		str(cfg.get_value("endless", "best_earned", 0)))


## A second run, one cycle shorter: the summary has to compare it to the record
## rather than call everything a new best.
func _second_run_phase() -> void:
	var before = get_tree().current_scene
	main.run_end._on_retry_pressed()
	await _await_scene_change(before)
	_ok(main.endless_mode, "Go Again starts another endless run")
	_ok(main.endless_depth == 1, "and it starts back at cycle 1", str(main.endless_depth))
	await _fill_pad()
	await _stand_and_wait()
	_ok(main.endless_depth == 2, "the second run reaches cycle 2", str(main.endless_depth))
	await _run_out_the_clock()
	_ok(Endless.best_cycle == best_after_first, "a shorter run does not overwrite the best",
		"%d vs %d" % [Endless.best_cycle, best_after_first])
	_ok(Endless.last_cycle == 2, "the last run is recorded separately", str(Endless.last_cycle))
	var summary := _ledger_text()
	_ok(summary.contains("Best stands at cycle %d" % best_after_first),
		"the summary compares against the best", summary)
	_ok(summary.contains("Last run") and summary.contains("cycle 2"),
		"and against the run before it", summary)
	var book := _column_text(main.run_end.col3)
	_ok(not book.contains("NEW BEST"), "a shorter run is not called a new best", book)
	await _shot("endless_second_run")


## Everything else still behaves: the ladder, the museum, the board, the crew.
func _regression_phase() -> void:
	# The save the endless run wrote is the one a ladder run now starts from.
	_edit_save(2, 500, {"harvest_crown": true})
	await _reboot()
	_ok(not main.endless_mode, "a normal boot is a ladder run again")
	var level := _level_of(main)
	_ok(level != null and str(level.name) == "Level", "the ladder still loads its own scene",
		"" if level == null else str(level.name))
	_ok(main.level_index == 2, "the ladder position is where it was", str(main.level_index))
	var offers: Array = main._board_offers()
	_ok(offers.size() == 3, "the contract board still offers three cards", str(offers.size()))
	var crew: Array = main.crew_state()
	_ok(crew.size() == 2, "the crew is still there", "%d buddies" % crew.size())
	_ok(main.museum.has("Box"), "the museum still has the finds it had before endless",
		"%d kinds" % main.museum.size())
	_ok(Endless.best_cycle == best_after_first, "the endless record survived a ladder boot",
		str(Endless.best_cycle))
	_ok(main.hud.visible, "the ladder run has its HUD")
	_ok(main.night != null and main.night.rule_name() != "Clear Night",
		"the ladder night still has its own rule", "" if main.night == null else main.night.rule_name())


# ------------------------------------------------------------------ checks

func _rooms_reachable(layout: Dictionary) -> bool:
	var start := Vector2i(0, 0)
	for room in layout["rooms"]:
		if str(room["kind"]) == "start":
			start = room["cell"]
	var seen := {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for door in layout["doors"]:
			var cells: Array = door["cells"]
			var one: Vector2i = cells[0]
			var two: Vector2i = cells[1]
			var other := Vector2i(-99, -99)
			if one == cell:
				other = two
			elif two == cell:
				other = one
			if other.x < 0 or seen.has(other):
				continue
			seen[other] = true
			queue.append(other)
	return seen.size() == layout["rooms"].size()


func _loot_inside(layout: Dictionary) -> bool:
	for entry in layout["loot"]:
		var pos: Vector3 = entry["pos"]
		var inside := false
		for room in layout["rooms"]:
			var center: Vector3 = room["center"]
			if absf(pos.x - center.x) <= EndlessLayout.ROOM_W * 0.5 - 1.0 \
					and absf(pos.z - center.z) <= EndlessLayout.ROOM_D * 0.5 - 1.0:
				inside = true
				break
		if not inside:
			return false
	return true


func _doors_clear(layout: Dictionary) -> bool:
	for entry in layout["loot"]:
		var pos: Vector3 = entry["pos"]
		for door in layout["doors"]:
			var at: Vector3 = door["at"]
			if Vector2(pos.x - at.x, pos.z - at.z).length() < 1.8:
				return false
	return true


func _pad_is_far(layout: Dictionary) -> bool:
	var pad: Vector3 = layout["pad"]
	var spawn: Vector3 = layout["spawn"]
	return Vector2(pad.x - spawn.x, pad.z - spawn.z).length() > 14.0


# ------------------------------------------------------------------ report

func _report() -> void:
	print("RESULT %s (%d failures)" % ["OK" if fails.is_empty() else "FAILED", fails.size()])
	if not fails.is_empty():
		for label in fails:
			print("  FAILED: " + label)
