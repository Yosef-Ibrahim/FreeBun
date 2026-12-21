extends Node

## Night 8 (The Greenhouse) verification probe. Loads the real main.tscn and
## drives the real UI and the real movement/grab actions.
##
## FB_PHASE=0  capture the map preview image for the picker card
## FB_PHASE=1  open the levels screen, scroll to the bottom, check the new
##             card renders whole (name, tagline, loot/monster/time, rule)
## FB_PHASE=2  click the new card in the picker (real mouse input) and then, in
##             the reloaded game, walk / grab / carry / deposit the deep crop
##             and check extraction, run summary and the ladder continuing.

const FLAG_ENTRY := "user://fb8_entry.flag"
const FLAG_NEXT := "user://fb8_next.flag"

var main
var shots_dir := "/tmp/fb8shots"
var fails: Array[String] = []
var phase := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	phase = int(OS.get_environment("FB_PHASE"))
	seed(int(OS.get_environment("FB_SEED")) if OS.get_environment("FB_SEED") != "" else 11)
	Settings.tutorial_seen = true
	if FileAccess.file_exists(FLAG_NEXT):
		await _after_next()
		_report()
		get_tree().quit(0 if fails.is_empty() else 1)
		return
	if FileAccess.file_exists(FLAG_ENTRY):
		await _after_entry()
		_report()
		get_tree().quit(0 if fails.is_empty() else 1)
		return
	match phase:
		0: await _preview()
		1: await _card()
		2: await _entry_from_menu()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

# ------------------------------------------------------------------ helpers

func _write_test_save(level_index: int, money := 500) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")

func _save_value(section: String, key: String, fallback: int) -> int:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") != OK:
		return fallback
	return int(cfg.get_value(section, key, fallback))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# until the external timeout instead of reporting its result.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, name, img.get_width(), img.get_height()])

func _ledger_text() -> String:
	var parts: Array[String] = [main.run_end.outcome_label.text, main.run_end.sub_label.text,
		main.run_end.remarks.text]
	for column in [main.run_end.col1, main.run_end.col2, main.run_end.col3]:
		for child in column.find_children("*", "Label", true, false):
			parts.append((child as Label).text)
	return " | ".join(parts)

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _boot(start_in_menu: bool) -> void:
	Settings.start_in_menu = start_in_menu
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(45)

func _nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var region: NavigationRegion3D = main.get_node_or_null("LevelRoot/Level/NavBaker/NavRegion")
	if region == null:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(region.get_navigation_map(), from, to, true)

func _walk_leg(target: Vector3, label: String, max_seconds := 30.0) -> bool:
	var player = main.player
	var start: Vector3 = player.global_position
	var path := _nav_path(start, target)
	print("LEG   %s from (%.1f,%.1f) to (%.1f,%.1f) pts=%d" % [
		label, start.x, start.z, target.x, target.z, path.size()])
	if path.is_empty():
		_ok(false, "%s has a navmesh path" % label, "no path")
		return false
	var frames_done := 0
	var idx := 0
	var arrived := false
	var stuck := 0
	var last_dist := _flat(start).distance_to(_flat(target))
	var limit := int(max_seconds * 60.0)
	while frames_done < limit:
		if get_tree().paused:
			print("INFO  %s: tree paused (the run ended)" % label)
			break
		var here: Vector3 = _flat(player.global_position)
		var to_wp: Vector3 = _flat(path[idx]) - here
		if to_wp.length() < 0.8:
			idx += 1
			if idx >= path.size():
				arrived = true
				break
			continue
		var dist := here.distance_to(_flat(target))
		if dist < last_dist - 0.03:
			stuck = 0
		else:
			stuck += 2
		last_dist = dist
		player.rotation.y = atan2(-to_wp.x, -to_wp.z)
		Input.action_press("move_forward")
		await _frames(2)
		frames_done += 2
		if stuck >= 40:
			print("INFO  %s stuck at (%.1f,%.1f)" % [label, here.x, here.z])
			break
	Input.action_release("move_forward")
	await _frames(6)
	print("LEG   %s done=%s at (%.1f,%.1f) in %.1fs" % [
		label, str(arrived), player.global_position.x, player.global_position.z, frames_done / 60.0])
	return arrived

func _loot_sorted() -> Array:
	var bodies: Array = []
	for body in get_tree().get_nodes_in_group("loot"):
		if is_instance_valid(body) and not bool(body.get("delivered")):
			bodies.append(body)
	bodies.sort_custom(func(a, b): return int(a.get_value()) > int(b.get_value()))
	return bodies

func _rich_loot() -> Node:
	# One pair of hands can only take a light body; a Statue needs two carriers.
	var bodies := _loot_sorted()
	for body in bodies:
		if int(body.get("required_carriers")) <= 1:
			return body
	return bodies[0] if not bodies.is_empty() else null

## Walk to a body, grab it with the real action, and carry it to the pad.
func _fetch_one(label: String) -> int:
	var player = main.player
	var target = _rich_loot()
	if target == null:
		return 0
	print("FETCH %s target=%s $%d required_carriers=%d at (%.1f,%.1f)" % [
		label, str(target.get("display_name")), int(target.get_value()),
		int(target.get("required_carriers")), target.global_position.x, target.global_position.z])
	var near := _flat(target.global_position)
	var away: Vector3 = (near - _flat(main.zone.global_position)).normalized()
	await _walk_leg(near + away * 1.3, "%s approach" % label, 40.0)
	var head: Node3D = player.get_node("Head")
	var grabber = player.get_node_or_null("Grabber")
	var carriers := 0
	for attempt in 3:
		var look: Vector3 = _flat(target.global_position) - _flat(player.global_position)
		player.rotation.y = atan2(-look.x, -look.z)
		await _frames(4)
		if grabber != null and grabber.get("ray") != null:
			var ray = grabber.get("ray")
			for step in range(0, 26):
				head.rotation.x = -0.04 * float(step)
				ray.force_raycast_update()
				if ray.get_collider() == target:
					break
			ray.force_raycast_update()
		Input.action_press("grab")
		await _frames(4)
		Input.action_release("grab")
		await _frames(16)
		carriers = int(target.get("carriers").size()) if target.get("carriers") != null else 0
		if carriers > 0:
			break
		if grabber != null:
			grabber.toggle()
			await _frames(16)
			carriers = int(target.get("carriers").size()) if target.get("carriers") != null else 0
		if carriers > 0:
			break
	print("FETCH %s carriers=%d holding=%s" % [label, carriers, str(target.get("carriers"))])
	# Walk THROUGH the pad: the held body hangs ~1.2 m ahead of the player, so
	# stopping at the centre would leave it outside the pad Area3D.
	var pad := _flat(main.zone.global_position)
	var dir: Vector3 = (pad - near).normalized()
	await _walk_leg(pad + dir * 2.0, "%s carry home" % label, 60.0)
	await _frames(20)
	print("PAD   player=(%.1f,%.1f) body=(%.1f,%.1f) body_y=%.2f pad=(%.1f,%.1f) d=%.2f over=%s" % [
		player.global_position.x, player.global_position.z,
		target.global_position.x, target.global_position.z, target.global_position.y,
		pad.x, pad.z, _flat(target.global_position).distance_to(pad),
		str(main.zone.get_overlapping_bodies().size())])
	if not main.run_end.visible:
		Input.action_press("drop")
		await _frames(4)
		Input.action_release("drop")
		await _frames(20)
		print("FETCH %s dropped on the pad, delivered=%s" % [label, str(target.get("delivered"))])
	await _frames(15)
	print("FETCH %s delivered=%s pad=$%d" % [label, str(target.get("delivered")),
		main.zone.get_total_value()])
	return main.zone.get_total_value()

# ------------------------------------------------------------------ phase 0

func _preview() -> void:
	_write_test_save(7)
	await _boot(false)
	var player = main.player
	print("INFO  level_index=%d title=%s rule=%s quota=%d loot=%d" % [
		main.level_index, Levels.title(main.level_index), main.night.rule_name(),
		main.run_quota, _loot_sorted().size()])
	player.global_position = Vector3(-2.0, 0.1, 15.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = -0.62
	player.get_node("Head").rotation.x = -0.05
	await _frames(30)
	await _shot("level08_preview")
	var src := "%s/level08_preview.png" % shots_dir
	var dst := ProjectSettings.globalize_path("res://assets/previews/map_8.png")
	var img := Image.load_from_file(src)
	if img != null:
		img.resize(632, 356, Image.INTERPOLATE_LANCZOS)
		var err := img.save_png(dst)
		print("INFO  preview saved to %s err=%d" % [dst, err])
	_ok(FileAccess.file_exists("res://assets/previews/map_8.png"), "map_8 preview written", dst)

# ------------------------------------------------------------------ phase 1

func _open_picker() -> void:
	# The levels screen is where a game starts now: it lists the eight nights
	# and, after them, endless. Every night is open in this save.
	main.main_menu.close()
	main.levels_screen.open(1, Levels.count())
	await _frames(20)
	print("INFO  picker visible=%s cards=%d" % [
		str(main.map_select.visible), main.map_select.grid.get_child_count()])

func _scroll_bottom() -> ScrollContainer:
	var scroll: ScrollContainer = main.map_select.get_node("Panel/VBox/Scroll")
	scroll.scroll_vertical = 100000
	await _frames(20)
	var bar := scroll.get_v_scroll_bar()
	print("INFO  scrolled to %d of %d (page %d)" % [
		scroll.scroll_vertical, int(bar.max_value), int(bar.page)])
	return scroll

func _thumbs(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is TextureRect:
			out.append(child)
		_thumbs(child, out)
	return out

func _labels_under(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Label:
			out.append(child)
		_labels_under(child, out)
	return out

func _close_intro() -> void:
	if main.opening_video != null and is_instance_valid(main.opening_video):
		main.opening_video.call("_close")
	await _frames(10)

func _card() -> void:
	_write_test_save(7)
	await _boot(true)
	await _frames(30)
	await _close_intro()
	_ok(main.main_menu.visible, "main menu is up", "")
	await _open_picker()
	var scroll := await _scroll_bottom()
	await _shot("map_card_08")
	var grid: GridContainer = main.map_select.grid
	_ok(grid.get_child_count() == Levels.count() + 1,
		"picker shows every night, then endless",
		"%d cards for %d nights" % [grid.get_child_count(), Levels.count()])
	var card: Button = grid.get_child(Levels.count() - 1)
	var texts: Array = []
	for lbl in _labels_under(card, []):
		texts.append(str(lbl.text))
	var joined := " | ".join(texts)
	print("CARD  %s" % joined)
	_ok(joined.contains("The Greenhouse"), "card shows its own name", "")
	_ok(joined.contains("Glass and vines"), "card shows its description", "")
	_ok(joined.contains("17 loot") and joined.contains("5 monsters"), "card shows the loot/monster line", "")
	_ok(joined.contains("Time 10:00"), "card shows its time", "")
	_ok(joined.contains("Rule: Wilting Harvest"), "card shows its rule line", "")
	# Not clipped: the card sits inside the scroll viewport, and every label
	# sits inside the card.
	var view := scroll.get_global_rect()
	var rect := card.get_global_rect()
	_ok(view.encloses(rect), "card is fully inside the scrolled viewport",
		"card %s view %s" % [str(rect), str(view)])
	var clipped: Array = []
	for lbl in _labels_under(card, []):
		var lr: Rect2 = lbl.get_global_rect()
		if not rect.grow(-2.0).encloses(lr):
			clipped.append("%s %s" % [str(lbl.text).left(18), str(lr)])
	_ok(clipped.is_empty(), "no label is clipped by the card", " ".join(clipped))
	# The thumbnail must be a real picture of the room, not an empty frame.
	var thumbs: Array = []
	_thumbs(card, thumbs)
	_ok(thumbs.size() == 1, "the card has a preview frame", "%d thumb(s)" % thumbs.size())
	if thumbs.size() == 1:
		var tex = thumbs[0].texture
		_ok(tex != null, "the preview texture loaded", str(tex))
		if tex != null:
			var img: Image = tex.get_image()
			var lo := 1.0
			var hi := 0.0
			var samples := 0
			if img != null:
				for y in range(0, img.get_height(), 7):
					for x in range(0, img.get_width(), 7):
						var luma := img.get_pixel(x, y).get_luminance()
						lo = minf(lo, luma)
						hi = maxf(hi, luma)
						samples += 1
			_ok(img != null and samples > 100 and hi - lo > 0.05,
				"the preview shows the room, not a flat or black frame",
				"%dx%d luma %.3f..%.3f over %d samples" % [
					img.get_width() if img != null else -1,
					img.get_height() if img != null else -1, lo, hi, samples])
			print("THUMB texture=%s luma=%.3f..%.3f" % [str(tex.get_path()), lo, hi])
	var bar := scroll.get_v_scroll_bar()
	_ok(scroll.scroll_vertical + int(bar.page) >= int(bar.max_value) - 4,
		"list is scrolled to the bottom", "%d+%d vs %d" % [
			scroll.scroll_vertical, int(bar.page), int(bar.max_value)])

# ------------------------------------------------------------------ phase 2

func _entry_from_menu() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_ENTRY))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_NEXT))
	_write_test_save(7)
	await _boot(true)
	await _frames(30)
	await _close_intro()
	await _open_picker()
	var scroll := await _scroll_bottom()
	var grid: GridContainer = main.map_select.grid
	var card: Button = grid.get_child(Levels.count() - 1)
	var rect := card.get_global_rect()
	var centre := rect.position + rect.size * 0.5
	print("INFO  clicking the last card at %s" % str(centre))
	var flag := FileAccess.open(FLAG_ENTRY, FileAccess.WRITE)
	flag.store_string("1")
	flag.close()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = centre
	press.global_position = centre
	Input.parse_input_event(press)
	await _frames(4)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = centre
	release.global_position = centre
	Input.parse_input_event(release)
	await _frames(60)
	print("INFO  after the click: level_index=%d in_menu=%s" % [
		main.level_index, str(main.main_menu.visible)])

func _after_entry() -> void:
	await _boot(false)
	await _frames(30)
	print("INFO  entered level_index=%d title=%s rule=%s quota=%d" % [
		main.level_index, Levels.title(main.level_index), main.night.rule_name(),
		main.run_quota])
	_ok(main.level_index == 7, "the picker click started night 8", "level_index=%d" % main.level_index)
	_ok(Levels.title(main.level_index) == "The Greenhouse", "the loaded map is The Greenhouse",
		Levels.title(main.level_index))
	_ok(main.night.rule_name() == "Wilting Harvest", "the night rule is live",
		main.night.rule_name())
	_ok(not main.main_menu.visible, "the menu is gone and the run is live", "")
	var wallet_at_start := _save_value("progress", "money", -1)
	var wf := FileAccess.open(FLAG_NEXT, FileAccess.WRITE)
	wf.store_string(str(wallet_at_start))
	wf.close()
	print("INFO  wallet at the start of the run: $%d" % wallet_at_start)
	await _shot("entry_from_menu")

	# --- real grab, real carry, real deposit (as many trips as the quota needs)
	var pad_value := 0
	var trips := 0
	for trip in 3:
		if main.run_end.visible:
			break
		trips += 1
		pad_value = await _fetch_one("trip%d" % trips)
		if trip == 0:
			await _shot("carrying")
		if main.run_end.visible:
			break
	_ok(pad_value > 0, "the pad counted real deliveries", "$%d after %d trip(s), quota $%d" % [
		pad_value, trips, main.run_quota])
	_ok(main.run_end.visible or pad_value >= main.run_quota,
		"the deliveries reached the run quota", "$%d / $%d" % [pad_value, main.run_quota])
	await _shot("deposited")

	# --- extraction, run summary, ladder
	_ok(main.run_end.visible, "the run ended and the summary opened", "")
	if main.run_end.visible:
		var summary := _ledger_text()
		print("SUMMARY %s" % summary)
		_ok(main.run_end.outcome_label.text.contains("EXTRACTED"), "the summary says EXTRACTED",
			main.run_end.outcome_label.text)
		_ok(summary.contains("LADDER CLEARED") or summary.contains("Next night"),
			"the summary names the ladder transition", summary)
	await _shot("run_summary")
	# Ladder continuation: press Next Run for real.
	var money_before := 0
	var rf := FileAccess.open(FLAG_NEXT, FileAccess.READ)
	if rf != null:
		money_before = int(rf.get_as_text())
		rf.close()
	get_tree().paused = false
	await _frames(5)
	var btn: Button = main.run_end.retry_button
	var centre := btn.get_global_rect().position + btn.get_global_rect().size * 0.5
	print("INFO  pressing '%s' at %s (money before $%d)" % [btn.text, str(centre), money_before])
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = centre
		ev.global_position = centre
		Input.parse_input_event(ev)
		await _frames(4)
	await _frames(60)

func _after_next() -> void:
	var money_before := 0
	var f := FileAccess.open(FLAG_NEXT, FileAccess.READ)
	if f != null:
		money_before = int(f.get_as_text())
		f.close()
	await _boot(false)
	await _frames(30)
	var money_after := _save_value("progress", "money", -1)
	var quota_after := _save_value("progress", "quota", -1)
	print("INFO  after Next Run: level_index=%d title=%s money $%d -> $%d quota %d" % [
		main.level_index, Levels.title(main.level_index), money_before, money_after, quota_after])
	_ok(main.level_index == 0, "the ladder wrapped to the first night after the last one",
		"level_index=%d (%s)" % [main.level_index, Levels.title(main.level_index)])
	_ok(money_after > money_before, "the cleared night paid out", "$%d -> $%d" % [
		money_before, money_after])
	_ok(quota_after > 100, "the ladder raised the quota for the next lap", "%d" % quota_after)
	await _shot("ladder_continued")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_ENTRY))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG_NEXT))

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
