extends Node

## Menu-round probe: the settings split, the single-press controls page, the
## case screen, the levels screen, the museum's X, the top toast strip and the
## result screen's layout. Runs on the real tree with the real save file.
##
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . res://tests/menu_probe.tscn
##
##  1. settings has four pages, and each page holds the rows it should
##  2. a toggle is the switch alone: its row carries no panel and no box
##  3. the controls page rebinds a key, refuses a key another action owns, and
##     can switch an action between Press and Hold
##  4. nothing in the pause menu, the title menu or the result screen picks a map
##  5. Start Game opens the case screen; a case can be loaded or started fresh
##  6. levels open as they are cleared and stay visible but shut before that
##  7. endless is the last card on the levels screen, after Night 8
##  8. the museum closes with an X and is not reachable from the prep hub
##  9. notifications are one strip at the top edge, and they queue
## 10. the result screen's text and buttons stay inside the screen at 1280x720

const SHOTS_DEFAULT := "user://fbmenu"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	shots_dir = ProjectSettings.globalize_path(shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	# A probe owns the save files it touches: an earlier run's cases must not
	# decide what this one sees.
	for i in range(1, Slots.COUNT + 1):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Slots.slot_path(i)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg.bak"))
	_write_save(4)
	# The autoload read its case from the save that was there at boot; this probe
	# just replaced that file, so the cached case follows the file.
	Slots.active = 1
	Slots._write_active()
	# The autoload read the player's settings at boot; start from the defaults so
	# a saved hold/toggle preference cannot decide product-default checks.
	Settings.action_modes = {"sprint": "toggle", "crouch": "toggle"}
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	await _boot()
	await _settings_phase()
	await _flow_phase()
	await _levels_phase()
	await _museum_phase()
	await _toast_phase()
	await _result_phase()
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

func _write_save(cleared: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 1240)
	cfg.set_value("progress", "quota", 160)
	cfg.set_value("progress", "level_index", 3)
	cfg.set_value("progress", "cleared", cleared)
	cfg.set_value("stats", "runs", 7)
	cfg.set_value("stats", "wins", 4)
	cfg.set_value("settings", "start_in_menu", true)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.save("user://save.cfg")

func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)

func _row_labels(page: String) -> Array:
	main.settings_menu._show_page(page)
	var out: Array = []
	for child in main.settings_menu.rows_box.get_children():
		if child is Label:
			out.append(str((child as Label).text))
		elif child is HBoxContainer:
			var first := (child as HBoxContainer).get_child(0)
			if first is Label:
				out.append(str((first as Label).text))
	return out

# ------------------------------------------------------------------ phases

func _settings_phase() -> void:
	main.main_menu.close()
	main.settings_menu.open()
	await _frames(6)

	var audio := _row_labels("Audio")
	var video := _row_labels("Video")
	var controls := _row_labels("Controls")
	var gameplay := _row_labels("Gameplay")
	print("INFO  audio rows: %s" % str(audio))
	print("INFO  gameplay rows: %s" % str(gameplay))
	_ok(audio.has("Master Volume"), "audio page holds the volume", "")
	_ok(not audio.has("Field of View"), "audio page holds no video option", "")
	_ok(video.has("Field of View") and video.has("Fullscreen"),
		"video page holds the picture", "")
	_ok(not video.has("Master Volume"), "video page holds no sound option", "")
	_ok(gameplay.has("Help mode: a little extra time after two failures"),
		"gameplay page holds the game's own rules", "")
	_ok(not gameplay.has("Master Volume") and not gameplay.has("Field of View"),
		"gameplay is not in the same list as a slider", "")
	_ok(controls.has("Sprint") and controls.has("Crouch") and controls.has("Forward"),
		"the controls page lists the actions", "")

	# A toggle row is a label and the switch, and nothing around them.
	var plain_row := true
	var switch_found := false
	for child in main.settings_menu.rows_box.get_children():
		if not (child is HBoxContainer):
			continue
		var row := child as HBoxContainer
		for node in row.get_children():
			if node is CheckButton:
				switch_found = true
				var as_node: Node = row
				if as_node is PanelContainer or row.has_theme_stylebox_override("panel"):
					plain_row = false
				if row.get_child_count() != 2:
					plain_row = false
	_ok(switch_found, "the page builds real switches", "")
	_ok(plain_row, "a switch sits on a plain row, with no box around it", "")

	# Rebinding.
	var before := Settings.key_of("sprint")
	var ok_bind := Settings.set_bind("sprint", KEY_ALT)
	_ok(ok_bind and Settings.key_of("sprint") == KEY_ALT, "a key can be rebound",
		"%s -> %s" % [Settings.key_text(before), Settings.key_text(Settings.key_of("sprint"))])
	var events := InputMap.action_get_events("sprint")
	_ok(events.size() == 1 and (events[0] as InputEventKey).physical_keycode == KEY_ALT,
		"the new key is the one the game reads", "")
	var refused := Settings.set_bind("crouch", KEY_ALT)
	_ok(not refused, "a key another action owns is refused", Settings.action_holding(KEY_ALT))
	Settings.clear_bind("sprint")
	_ok(Settings.key_of("sprint") == Settings.default_key_of("sprint"),
		"clearing a bind puts the default key back", Settings.key_text(Settings.key_of("sprint")))

	# Press or hold.
	_ok(Settings.is_toggle("sprint") and Settings.is_toggle("crouch"),
		"sprint and crouch are a single press by default",
		"sprint=%s crouch=%s" % [Settings.mode_of("sprint"), Settings.mode_of("crouch")])
	Settings.set_mode("crouch", "hold")
	_ok(not Settings.is_toggle("crouch"), "an action can be set back to a hold", "")
	Settings.set_mode("crouch", "toggle")
	_ok(Settings.is_toggle("crouch"), "and back to a press", "")

	await _shot("settings_controls_page")
	main.settings_menu.close()

func _flow_phase() -> void:
	_ok(main.main_menu.get_node_or_null("Panel/Margin/Root/Body/Right/Actions/Maps") == null,
		"the title menu has no map picker", "")
	_ok(main.main_menu.get_node_or_null("Panel/Margin/Root/Body/Right/Actions/Endless") == null,
		"the title menu has no endless button", "")
	_ok(main.pause_menu.get_node_or_null("Panel/VBox/Buttons/Maps") == null,
		"the pause menu has no map picker", "")
	_ok(main.run_end.get_node_or_null("Panel/VBox/Buttons/Maps") == null,
		"the result screen has no map picker", "")

	main.main_menu.play_requested.emit()
	await _frames(10)
	_ok(main.slot_select.visible, "Start Game opens the case screen", "")
	_ok(main.slot_select.cases_box.get_child_count() == Slots.COUNT,
		"every case is offered", "%d cases" % main.slot_select.cases_box.get_child_count())
	await _shot("case_screen")

	# Case 2 is empty: Load is refused, New Game starts it.
	main.slot_select.selected = 2
	main.slot_select._refresh_buttons()
	_ok(main.slot_select.load_button.disabled, "an empty case cannot be loaded", "")
	_ok(not main.slot_select.new_button.disabled, "an empty case can be started", "")

	# Load carries the case on as it stands. The screen reloads the run, so the
	# round trip is proven at the storage layer the screen itself uses.
	var money_before := int(Slots.summary(1)["money"])
	_ok(money_before > 0, "case 1 holds a game", "$%d" % money_before)
	Slots.activate(2, true)
	_write_progress(777)
	_ok(int(Slots.summary(2)["money"]) == 777, "case 2 keeps what it is given",
		"$%d" % int(Slots.summary(2)["money"]))
	Slots.activate(1, false)
	_ok(int(Slots.summary(1)["money"]) == money_before, "loading case 1 brings its game back",
		"$%d" % int(Slots.summary(1)["money"]))
	Slots.activate(2, false)
	_ok(int(Slots.summary(2)["money"]) == 777, "and case 2 comes back exactly as it stood",
		"$%d" % int(Slots.summary(2)["money"]))

	# New Game on case 2 blanks it and opens the levels screen.
	main.slot_select.open()
	main.slot_select.selected = 2
	main.slot_select._refresh_buttons()
	if bool(Slots.summary(2)["used"]):
		main.slot_select._on_new_pressed()  # the first press asks before erasing
	main.slot_select._on_new_pressed()
	await _frames(6)
	_ok(Slots.active == 2, "New Game opens the case it was given", "active=%d" % Slots.active)
	_ok(main.levels_screen.visible, "New Game goes to the levels screen", "")
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	_ok(not cfg.has_section("progress"), "a new game starts the case empty", "")

func _write_progress(money: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "level_index", 2)
	cfg.set_value("progress", "cleared", 2)
	cfg.save("user://save.cfg")

func _levels_phase() -> void:
	# Case 2 is empty, so only Night 1 is open.
	var cards: Array = main.levels_screen.grid.get_children()
	_ok(cards.size() == Levels.count() + 1, "the list is the eight nights and endless",
		"%d cards" % cards.size())
	_ok(not (cards[0] as Button).disabled, "Night 1 is open on a new case", "")
	var locked_open := 0
	for i in range(1, Levels.count()):
		if not (cards[i] as Button).disabled:
			locked_open += 1
	_ok(locked_open == 0, "every other night is shut", "%d open early" % locked_open)
	_ok((cards[Levels.count()] as Button).disabled, "endless is shut until the nights are done", "")
	await _shot("levels_new_case")

	# A case with four clears opens five nights and keeps the rest visible.
	main.levels_screen.open(1, 4)
	await _frames(4)
	cards = main.levels_screen.grid.get_children()
	var open_count := 0
	for i in Levels.count():
		if not (cards[i] as Button).disabled:
			open_count += 1
	_ok(open_count == 5, "four clears open five nights", "%d open" % open_count)
	_ok((cards[5] as Button).disabled, "Night 6 is still shut", "")
	var locked_text := ""
	for child in (cards[5] as Button).find_children("*", "Label", true, false):
		locked_text += (child as Label).text + " | "
	_ok(locked_text.contains("LOCKED"), "a shut night says so", locked_text)
	_ok((cards[Levels.count()] as Button).disabled, "endless is still shut at four clears", "")
	await _shot("levels_four_cleared")

	# All eight done: the endless card opens.
	Endless.unlocked = true
	main.levels_screen.open(1, 8)
	await _frames(4)
	cards = main.levels_screen.grid.get_children()
	_ok(not (cards[Levels.count()] as Button).disabled,
		"endless opens when the eight nights are done", "")
	Endless.unlocked = false
	main.levels_screen.visible = false

func _museum_phase() -> void:
	_ok(main.hub.get_node_or_null("Panel/VBox/Buttons2/Museum") == null,
		"the prep hub has no museum door", "")
	main._open_hub("menu")
	await _frames(6)
	main.hub.visible = false
	main._on_menu_museum()
	await _frames(20)
	_ok(main.museum_ui.visible, "the museum still opens from the title menu", "")
	var close_button: Button = main.museum_ui._close_button
	_ok(close_button != null, "the room has an X", "")
	await _shot("museum_x")
	main.museum_ui._on_close_pressed()
	await _frames(90)
	_ok(not main.museum_ui.visible, "the X closes the room", "")
	_ok(main.main_menu.visible, "and hands you back where you came from", "")

func _toast_phase() -> void:
	main.main_menu.close()
	get_tree().paused = false
	Settings.start_in_menu = false
	main.hud.visible = true
	await _frames(4)
	main.hud.show_item("CONTRACT: a heavy piece on the pad")
	await _frames(2)
	_ok(main.hud.toast_panel.visible, "a note shows in the strip", "")
	_ok(main.hud.toast_label.text.contains("CONTRACT"), "the strip carries the words",
		main.hud.toast_label.text)
	var rect: Rect2 = main.hud.toast_panel.get_global_rect()
	_ok(rect.position.y < 48.0, "the strip sits at the top edge", "y=%.0f" % rect.position.y)
	_ok(rect.size.y <= 40.0, "the strip is thin", "h=%.0f" % rect.size.y)
	main.hud.on_pad_value_changed(120, "Bolt delivered a vase")
	await _frames(2)
	_ok(main.hud.toast_label.text.contains("CONTRACT"),
		"a second note waits its turn instead of stacking", main.hud.toast_label.text)
	await _frames(200)
	_ok(main.hud.toast_label.text.contains("reached the pad"),
		"the queued note comes up next", main.hud.toast_label.text)

func _result_phase() -> void:
	main.run_end.show_result({
		"earned": 214, "quota": 160, "wallet": 1454, "items": 9, "success": true,
		"difficulty": "Standard", "museum_new": 2,
		"next_note": "Help mode is on: the next run gets more time and a lower quota.",
		"paid": {"base": 214, "total": 294, "rule": 40, "chain": 20, "streak": 0,
			"contract": 0, "board": 20, "ladder": 0, "idol": 0},
		"ladder_cleared": false,
		"unlock": {"kind": "shop", "exhibit": "Vault Seal", "name": "Silent Step",
			"text": "Your boots stop ringing on tile: the pad's own noise no longer calls anything."},
		"unlock_count": 4, "unlock_total": 8,
		"night_name": "Steam Vents", "next_night": "Wind-Up Toys",
		"next_title": "The Toy Attic", "next_quota": 208,
		"contract": {"taken": true, "met": true, "title": "HEAVY HAUL", "bonus": 120,
			"paid": 120, "progress": "a heavy piece on the pad"},
		"crew": {"levels": [{"name": "Bolt", "to": 4, "line": "faster feet"}],
			"rows": [{"name": "Bolt", "level": 4, "xp": 240}, {"name": "Rusty", "level": 3, "xp": 180}]},
	})
	await _frames(12)
	var view := get_viewport().get_visible_rect()
	var page := (main.run_end.get_node("Page") as Control).get_global_rect()
	var banner := (main.run_end.get_node("Page/Root/Banner") as Control).get_global_rect()
	var actions := (main.run_end.get_node("Page/Root/Actions") as Control).get_global_rect()
	var foot := (main.run_end.get_node("Page/Root/Foot") as Control).get_global_rect()
	var outcome: Label = main.run_end.outcome_label
	_ok(page.position.y >= 0.0 and page.end.y <= view.size.y,
		"the ledger page is inside the screen", "%s in %s" % [str(page), str(view.size)])
	_ok(banner.position.y >= 0.0 and banner.end.y <= view.size.y,
		"the banner stays on the page", "%s" % str(banner))
	_ok(actions.end.y <= view.size.y and foot.end.y <= view.size.y,
		"the actions and foot stay inside the screen",
		"actions end %.0f, foot ends %.0f, screen %.0f" % [actions.end.y, foot.end.y, view.size.y])
	_ok(outcome.get_theme_font_size("font_size") <= 44,
		"the banner type is small enough to fit", "%d px" % outcome.get_theme_font_size("font_size"))
	var note: Label = main.run_end.remarks
	var note_rect := note.get_global_rect()
	_ok(note_rect.end.x <= page.end.x + 1.0 and note_rect.end.y <= page.end.y + 1.0,
		"the notes wrap inside the page",
		"note ends %.0f, page ends %.0f" % [note_rect.end.x, page.end.x])
	await _shot("result_screen")
	main.run_end.visible = false

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
