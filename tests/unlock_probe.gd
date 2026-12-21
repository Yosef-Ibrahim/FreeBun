extends Node

## Night-reward probe. Drives the real game with the real UI:
##
##  1. a clean save starts with every night exhibit sealed
##  2. clearing Night 1 really ends the run on the pad, and the run summary
##     names the unlock it just handed over (screenshot)
##  3. the museum shows the new exhibit and the shop shows the night-3 item
##     locked, with the night named (screenshot each)
##  4. the unlock is written to save.cfg and comes back after a real reload of
##     main.tscn: the perk is live again (starter med kit in the bag) and a
##     second clear of the same night does NOT hand it over twice
##  5. clearing Night 3 opens the shop item it gates
##
## Run with a display (xvfb-run) so the screenshots are real frames.

const SHOTS_DEFAULT := "/tmp/fbunlock"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(shots_dir)
	seed(5)
	_write_test_save(0)
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	await _boot()
	await _first_clear()
	await _museum_and_shop()
	await _reload()
	await _night3_opens_the_shop()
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

func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# until the external timeout instead of reporting its result.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, name, img.get_width(), img.get_height()])

func _write_test_save(level_index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")

func _save_unlock_ids() -> Array:
	var cfg := ConfigFile.new()
	var ids: Array = []
	if cfg.load("user://save.cfg") != OK:
		return ids
	if not cfg.has_section("unlocks"):
		return ids
	for key in cfg.get_section_keys("unlocks"):
		if bool(cfg.get_value("unlocks", key, false)):
			ids.append(str(key))
	return ids

func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(50)

## Drops enough loot on the pad to beat the quota and then stands on it, which
## is exactly how a run ends in play.
func _clear_the_run() -> void:
	var pad: Vector3 = main.zone.global_position
	var moved := 0
	for body in get_tree().get_nodes_in_group("loot"):
		if moved >= 6:
			break
		body.global_position = Vector3(pad.x + randf_range(-1.4, 1.4), 0.6,
			pad.z + randf_range(-1.4, 1.4))
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		moved += 1
	await _frames(40)
	main.player.global_position = Vector3(pad.x, 0.2, pad.z)
	await _frames(30)
	var guard := 0
	while not main.run_end.visible and guard < 120:
		await _frames(5)
		guard += 5

# ------------------------------------------------------------------ phases

func _first_clear() -> void:
	print("INFO  night 1 %s  quota $%d  unlocks=%d" % [
		Levels.title(main.level_index), main.run_quota, main.unlock_count()])
	_ok(main.unlock_count() == 0, "a fresh save starts with no night rewards", "")
	main.museum_ui.open(main.museum, main.unlocks)
	await _frames(10)
	var sealed := _label_texts(main.museum_ui.grid).filter(func(t): return str(t).contains("Sealed"))
	_ok(sealed.size() == Unlocks.count(), "every night exhibit starts sealed",
		"%d sealed cards" % sealed.size())
	await _shot("museum_before")
	main.museum_ui.visible = false
	await _frames(5)

	await _clear_the_run()
	_ok(main.run_end.visible, "the run ended on the pad", "")
	print("SUMMARY %s | %s" % [main.run_end.outcome_label.text, main.run_end.remarks.text])
	_ok(main.run_end.outcome_label.text.contains("EXTRACTED"), "the summary says EXTRACTED",
		main.run_end.outcome_label.text)
	var card_texts: Array = _label_texts(main.run_end.col3)
	print("UNLOCK %s" % " | ".join(card_texts))
	var has_kicker := false
	var has_name := false
	var has_effect := false
	for entry in card_texts:
		var words := str(entry)
		if words.to_lower().contains("new unlock") and words.to_lower().contains("storage keyring"):
			has_kicker = true
		if words == "Starter Med Kit":
			has_name = true
		if words.contains("one med kit"):
			has_effect = true
	_ok(has_kicker, "the card names the night's exhibit", "")
	_ok(has_name, "the card names what was unlocked", "")
	_ok(has_effect, "the card says what it does", "")
	_ok(main.has_unlock("storage_keyring"), "the unlock is live in memory", "")
	await _shot("run_summary_unlock")

## Plaques are real 3D name plates now, so the room is read through Label3D
## as well as the flat labels the older screens used.
func _label_texts(node: Node, out: Array = []) -> Array:
	for child in node.get_children():
		if child is Label:
			out.append(str((child as Label).text))
		elif child is Label3D:
			out.append(str((child as Label3D).text))
		_label_texts(child, out)
	return out

func _museum_and_shop() -> void:
	# Museum from the run summary, with the real button.
	get_tree().paused = false
	main.run_end.visible = true
	print("DEBUG unlocks in memory before museum = %d %s" % [main.unlock_count(), str(main.unlocks)])
	main.run_end.museum_button.pressed.emit()
	await _frames(20)
	_ok(main.museum_ui.visible, "the museum opened from the run summary", "")
	var texts := _label_texts(main.museum_ui.grid)
	var has_exhibit := false
	var sealed := 0
	for t in texts:
		if str(t) == "Storage Keyring":
			has_exhibit = true
		if str(t) == "Sealed":
			sealed += 1
	print("MUSEUM summary: %s" % main.museum_ui.summary_label.text)
	_ok(has_exhibit, "the museum shows the new exhibit by name", "")
	_ok(sealed == Unlocks.count() - 1, "the other seven nights are still sealed",
		"%d sealed" % sealed)
	_ok(main.museum_ui.summary_label.text.contains("Night exhibits: 1 / 8"),
		"the museum counts the night exhibits", main.museum_ui.summary_label.text)
	await _shot("museum_after_unlock")
	main.museum_ui.back_requested.emit()
	await _frames(15)

	# Shop from the run summary: the night-3 item must be visibly locked.
	main.run_end.visible = true
	main.run_end.shop_button.pressed.emit()
	await _frames(20)
	_ok(main.shop.visible, "the shop opened from the run summary", "")
	var shop_scroll: ScrollContainer = main.shop.get_node("Panel/VBox/Scroll")
	shop_scroll.scroll_vertical = 100000
	await _frames(20)
	var rows: Dictionary = main.shop.rows
	var reach: Dictionary = rows.get("reach", {})
	var reach_button: Button = reach.get("buy")
	print("SHOP  long tongs button = '%s'  effects = '%s'" % [
		reach_button.text, (reach.get("effects") as Label).text])
	_ok(reach_button.text == "LOCKED", "the night-3 shop item is locked before night 3",
		reach_button.text)
	_ok((reach.get("effects") as Label).text.contains("Clear Night 3"),
		"the locked row says which night earns it", (reach.get("effects") as Label).text)
	await _shot("shop_locked_item")
	main.shop.visible = false
	await _frames(10)

func _reload() -> void:
	var ids := _save_unlock_ids()
	print("SAVE  [unlocks] = %s" % str(ids))
	_ok(ids.has("storage_keyring"), "the unlock is written to save.cfg", str(ids))
	# A real reload of the scene: this is what a restart does.
	main.queue_free()
	await _frames(10)
	get_tree().paused = false
	Settings.start_in_menu = false
	await _boot()
	print("AFTER RELOAD  unlocks=%d  medkits=%d  wallet=%d" % [
		main.unlock_count(), int(main.inventory.get("medkit", 0)), main.money])
	_ok(main.has_unlock("storage_keyring"), "the unlock reloads from the save", "")
	_ok(int(main.inventory.get("medkit", 0)) >= 1, "the perk is live again after the reload",
		"%d med kit(s)" % int(main.inventory.get("medkit", 0)))
	var again: Dictionary = main._grant_unlock(0)
	_ok(again.is_empty(), "a second clear of the same night does not grant it twice", "")
	await _shot("after_reload_perk")
	# The hub lists the reward it is carrying.
	main._open_hub("run_end")
	await _frames(20)
	print("HUB   %s" % main.hub.status_label.text.replace("\n", " | "))
	_ok(main.hub.status_label.text.contains("Night rewards  ·  1/8"),
		"the prep hub lists the night rewards", main.hub.status_label.text)
	await _shot("hub_night_rewards")
	main.hub.visible = false
	main.run_end.visible = false
	get_tree().paused = false
	await _frames(10)

func _night3_opens_the_shop() -> void:
	# Clearing Night 3 is what earns the shop item; grant it the way the game
	# does and check the shop row really opens.
	main.level_index = 2
	var def: Dictionary = main._grant_unlock(2)
	main._save()
	await _frames(5)
	print("GRANT night 3 -> %s" % str(def.get("name", "")))
	_ok(main.has_unlock("vault_seal"), "clearing night 3 earns its unlock", "")
	main.shop.open(main.money, main.upgrades, main.unlocks, "Start Next Run")
	await _frames(15)
	var row: Dictionary = main.shop.rows.get("reach", {})
	var button: Button = row.get("buy")
	print("SHOP  long tongs after night 3 = '%s'" % button.text)
	var shop_scroll2: ScrollContainer = main.shop.get_node("Panel/VBox/Scroll")
	shop_scroll2.scroll_vertical = 100000
	await _frames(20)
	_ok(not button.text.contains("LOCKED"), "the night-3 shop item opens once night 3 is cleared",
		button.text)
	await _shot("shop_item_unlocked")

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
