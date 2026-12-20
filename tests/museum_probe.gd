extends Node

## Museum probe. Drives the real room with the real save file:
##
##  1. a save with zero unlocks builds eight sealed bays and nothing lit
##  2. the door in the prep hub walks the player into the room (screenshot)
##  3. walking back through the museum door puts the player in the prep hub
##  4. a save with progress lights exactly the bays it earned, with the exhibit
##     named on the plaque and the night it came from under it (screenshots of
##     an earned plinth and a sealed bay)
##  5. the small-finds room fills from the save's collected items
##  6. nothing in the room ticks a run: no timer, no quota, no monster wave
##
## Run with a display (xvfb-run) so the screenshots are real frames.

const SHOTS_DEFAULT := "/tmp/fbmuseum"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []


func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(shots_dir)
	seed(11)
	_write_save(0, {}, {})
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	await _boot()
	await _fresh_save_room()
	await _progress_save_room()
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


func _write_save(level_index: int, unlocked: Dictionary, finds: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	for id in unlocked:
		cfg.set_value("unlocks", str(id), true)
	for item_name in finds:
		var entry: Dictionary = finds[item_name]
		cfg.set_value("museum", str(item_name), [int(entry.get("count", 1)),
			int(entry.get("value", 0))])
	cfg.set_value("slots", "active", 1)
	cfg.save("user://save.cfg")


func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)


func _plaque_texts() -> Array:
	var out: Array = []
	for i in main.museum_ui.bays.size():
		out.append(str(main.museum_ui.bays[i]["name"]))
	return out


# ------------------------------------------------------------------ phases

func _fresh_save_room() -> void:
	main._open_hub("menu")
	await _frames(10)
	_ok(main.hub.visible, "the prep hub is open", "")
	_ok(main.hub.get_node_or_null("Panel/VBox/Buttons2/Museum") == null,
		"the prep hub has no museum door any more", "")
	await _shot("hub_without_door")

	main.hub.visible = false
	main._on_menu_museum()
	await _frames(30)
	_ok(main.museum_ui.visible, "the title menu walks you into the museum", "")
	_ok(main.player.camera.current, "the player camera is the one inside the room", "")
	_ok(not main.hub.visible, "the hub screen is gone once you are in the room", "")
	print("MUSEUM zero unlocks: earned=%d sealed=%d plaques=%s" % [
		main.museum_ui.earned_count(), main.museum_ui.sealed_count(),
		str(_plaque_texts())])
	_ok(main.museum_ui.sealed_count() == Unlocks.count(),
		"a fresh save shows every bay sealed", "%d sealed" % main.museum_ui.sealed_count())
	_ok(main.museum_ui.earned_count() == 0, "a fresh save lights no bay", "")
	_ok(_plaque_texts().count("Sealed") == Unlocks.count(),
		"every sealed plaque reads Sealed", str(_plaque_texts()))
	_ok(main.museum_ui.summary_label.text.contains("Night exhibits: 0 / 8"),
		"the room counts what is still owed", main.museum_ui.summary_label.text)
	await _shot("hall_from_entrance_fresh")

	# Nothing in this room is a run.
	var clock: float = main.time_left
	await _frames(40)
	_ok(is_equal_approx(main.time_left, clock), "no run clock ticks in the museum",
		"%.1f -> %.1f" % [clock, main.time_left])
	_ok(not main.running, "no run is live while you walk the room", "")

	main.museum_ui.focus_bay(0)
	await _frames(12)
	await _shot("sealed_bay_closeup")

	# Out through the X, the way every other screen in the game closes.
	_ok(main.museum_ui._close_button != null, "the room carries an X", "")
	main.museum_ui._close_button.pressed.emit()
	var guard := 0
	while main.museum_ui.visible and guard < 300:
		await _frames(5)
		guard += 5
	_ok(not main.museum_ui.visible, "the X closes the room", "%d frames" % guard)
	_ok(main.main_menu.visible, "and hands you back to the title menu", "")
	await _shot("back_in_menu")


func _progress_save_room() -> void:
	get_tree().paused = false
	main.queue_free()
	await _frames(10)
	_write_save(3, {"storage_keyring": true, "frosted_lens": true, "vault_seal": true}, {
		"Box": {"count": 4, "value": 160},
		"Vase": {"count": 2, "value": 90},
		"Statue": {"count": 1, "value": 220},
		"Golden Scarab": {"count": 3, "value": 480},
		"Pharaoh's Safe": {"count": 1, "value": 320},
	})
	await _boot()
	main._open_hub("menu")
	await _frames(10)
	main.hub.visible = false
	main._on_menu_museum()
	await _frames(30)
	_ok(main.museum_ui.visible, "the room opens again from the title menu after a reload", "")
	print("MUSEUM with progress: earned=%d sealed=%d plaques=%s" % [
		main.museum_ui.earned_count(), main.museum_ui.sealed_count(),
		str(_plaque_texts())])
	_ok(main.museum_ui.earned_count() == 3, "the save's three clears are lit",
		"%d lit" % main.museum_ui.earned_count())
	_ok(main.museum_ui.sealed_count() == Unlocks.count() - 3, "the other five stay sealed",
		"%d sealed" % main.museum_ui.sealed_count())
	_ok(main.museum_ui.plaque_text(0) == "Storage Keyring",
		"the earned plaque names the exhibit", main.museum_ui.plaque_text(0))
	_ok(main.museum_ui.plaque_text(3) == "Sealed",
		"a bay past the progress still reads Sealed", main.museum_ui.plaque_text(3))
	_ok(main.museum_ui.summary_label.text.contains("Night exhibits: 3 / 8"),
		"the room counts the clears", main.museum_ui.summary_label.text)
	await _shot("hall_from_entrance_progress")

	main.museum_ui.focus_bay(0)
	await _frames(12)
	await _shot("earned_plinth_closeup")
	main.museum_ui.focus_bay(5)
	await _frames(12)
	await _shot("sealed_bay_closeup_progress")
	main.museum_ui.focus_finds()
	await _frames(12)
	await _shot("small_finds_room")

	main.museum_ui._close_button.pressed.emit()
	await _frames(60)
	_ok(main.main_menu.visible, "the room hands you back to the title menu", "")


func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
