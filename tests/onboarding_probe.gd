extends Node

## The opening story, the How to play page and the "shown once" promise.
##
## FB_MODE=story     fresh profile: the six cards in order, then the first run
## FB_MODE=launch2   the NEXT launch of the same profile: straight to the menu
## FB_MODE=migration an old save with real progress: nothing reset, nothing taught
##
## FB_SHOTS=dir  where the frames go (default /tmp/fbshots)

const SAVE := "user://save.cfg"

var main
var shots_dir := "/tmp/fbshots"
var mode := "story"
var fails: Array[String] = []

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	mode = OS.get_environment("FB_MODE") if OS.get_environment("FB_MODE") != "" else "story"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	match mode:
		"story":
			await _story()
		"launch2":
			await _second_launch()
		"migration":
			await _migration()
		"layout":
			await _layout()
		_:
			fails.append("unknown mode %s" % mode)
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

# ---------------------------------------------------------------- story launch

func _story() -> void:
	_remove_save()
	Settings.start_in_menu = true
	Settings.tutorial_seen = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	_ok(main.in_menu, "a first launch lands in the menu behind the story")
	_ok(main.opening_story != null and is_instance_valid(main.opening_story),
		"the opening story opens on the very first launch")
	if main.opening_story == null:
		return
	var story = main.opening_story
	_ok(story.card_count() == 6, "six cards", "got %d" % story.card_count())
	_ok(story.start_on_finish, "the first launch hands the game over on the last card")
	var order: Array = []
	for i in story.card_count():
		_ok(story.card_index == i, "card %d is on screen" % (i + 1))
		order.append(str(story.current().get("kicker", "")))
		await _frames(2)
		await _shot("story_%d" % (i + 1))
		if i < story.card_count() - 1:
			story.next_card()
			await _frames(2)
	print("CARDS %s" % " -> ".join(order))
	_ok(order.size() == 6 and order[5] == "THE HALL", "the story closes on the hall",
		str(order))
	# The last card hands over the game.
	story.next_card()
	await _frames(4)
	_ok(OnboardingState.intro_seen(), "the story is marked seen when it ends")
	_ok(not main.in_menu, "the last card starts the run instead of leaving a menu")
	_ok(main.running, "the run the last card handed over is live")
	await _shot("story_after")
	# It is not shown again inside the same profile.
	main.opening_story = null
	main.call("_play_opening", true)
	await _frames(2)
	_ok(main.opening_story != null, "the menu can replay it on purpose")

func _second_launch() -> void:
	Settings.start_in_menu = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(8)
	_ok(OnboardingState.intro_seen(), "the save still remembers the story was shown")
	_ok(main.opening_story == null, "the second launch does not show the story")
	_ok(main.in_menu, "the second launch goes straight to the menu")
	_ok(main.main_menu.visible, "the main menu is up")
	await _shot("launch2_menu")
	# How to play: a page a player opens on purpose.
	main.main_menu.call("_on_help_pressed")
	await _frames(3)
	_ok(main.main_menu.help_panel.visible, "How to play opens from the menu")
	await _shot("how_to_play")
	var replay := _find_button(main.main_menu.help_panel, "Watch the Opening Again")
	_ok(replay != null, "the How to play page can replay the opening")
	if replay != null:
		replay.pressed.emit()
		await _frames(3)
		_ok(main.opening_story != null and is_instance_valid(main.opening_story),
			"replaying from the menu opens the story again")
		_ok(not main.opening_story.start_on_finish,
			"a replay goes back to the menu, not into a run")
		await _shot("story_replay")
		main.opening_story.close(false)
		await _frames(2)
		_ok(main.main_menu.visible, "closing a replay leaves the menu where it was")

# ------------------------------------------------------- how to play layout
# The help sheet has to be readable on purpose: a real scrolling body, and a
# footer whose buttons never sit on the text. This scrolls to the end and
# screenshots the last section so "reachable" is a picture, not a claim.
func _help_sheet() -> void:
	Settings.start_in_menu = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	if main.opening_story != null and is_instance_valid(main.opening_story):
		main.opening_story.close(false)
		await _frames(2)
	main.main_menu.call("_on_help_pressed")
	await _frames(3)
	var panel: PanelContainer = main.main_menu.help_panel
	_ok(panel.visible, "How to play opens from the menu")
	var scroll: ScrollContainer = panel.get_node("Margin/VBox/Scroll")
	var body: Label = panel.get_node("Margin/VBox/Scroll/Pad/Body")
	var footer: HBoxContainer = panel.get_node("Margin/VBox/Footer")
	_ok(footer.get_rect().position.y >= scroll.get_rect().end.y - 1.0,
		"the footer sits below the scrolling body, never on it",
		"footer %d vs body end %d" % [int(footer.get_rect().position.y), int(scroll.get_rect().end.y)])
	var reachable := scroll.get_v_scroll_bar().max_value - scroll.size.y
	_ok(reachable > 0.0, "the body really scrolls", "%.0f px to scroll" % reachable)
	await _shot("help_top")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames(3)
	await _shot("help_bottom")
	_ok(scroll.scroll_vertical > 0, "the sheet scrolled to its end", str(scroll.scroll_vertical))
	_ok(body.text.contains("THE BOARD AND THE HALL"), "the last section is the hall and the board")
	var replay := _find_button(panel, "Watch the Opening Again")
	_ok(replay != null, "the footer carries the story replay")

func _layout() -> void:
	# The tightest beat is the longest one; show every card and measure the rects
	# against the whole HUD at both window sizes.
	Settings.start_in_menu = true
	Settings.tutorial_seen = false
	Settings.show_hints = true
	_remove_save()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	if main.opening_story != null and is_instance_valid(main.opening_story):
		main.opening_story.close(false)
		await _frames(2)
	main.call("_on_menu_play")
	await _frames(4)
	var guide = main.first_run_guide
	_ok(guide != null and is_instance_valid(guide), "the guide is up for the layout check")
	if guide == null:
		return
	for size in [Vector2i(1280, 720), Vector2i(1024, 600)]:
		_resize(size)
		await _frames(4)
		for row in GuideBeats.BEATS:
			var id := str(row["key"])
			guide.force(id)
			await _frames(2)
			_check_clear(guide.card.get_global_rect(), id, size)
			if id == "noise" or id == "return":
				await _shot("layout_%s_%dx%d" % [id, size.x, size.y])
			guide._show_time = guide.CARD_SECONDS
			await _frames(2)
			guide._gap = 0.0
			await _frames(1)
		await _shot("layout_full_%dx%d" % [size.x, size.y])
	_resize(Vector2i(1280, 720))
	await _frames(2)
	await _help_sheet()

func _resize(size: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	get_window().size = size

## Every HUD element the hint may never cover, by node path.
const HUD_KEEP_CLEAR := [
	"TopLeft", "TimeStack", "ThreatPanel", "DifficultyChip", "NightPanel",
	"DeliveryPopup", "ItemPopup", "EnergyNote", "HiddenPanel", "RespawnPanel",
	"BuddyPanel", "HPanel", "CarryPanel", "CrouchPanel", "Prompt", "SubtitlePanel",
]

func _check_clear(card_rect: Rect2, id: String, size: Vector2i) -> void:
	var clashes: Array[String] = []
	for path in HUD_KEEP_CLEAR:
		var node = main.hud.get_node_or_null(path)
		if node == null or not node is Control:
			continue
		var rect: Rect2 = (node as Control).get_global_rect()
		if rect.size == Vector2.ZERO:
			continue
		if card_rect.intersects(rect):
			clashes.append(path)
	_ok(clashes.is_empty(), "hint '%s' clears the HUD at %dx%d" % [id, size.x, size.y],
		("overlaps " + ", ".join(clashes)) if not clashes.is_empty() else "")

# ------------------------------------------------------------ old save migration

func _migration() -> void:
	_remove_save()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 1240)
	cfg.set_value("progress", "quota", 300)
	cfg.set_value("progress", "level_index", 3)
	cfg.set_value("stats", "runs", 12)
	cfg.set_value("stats", "wins", 4)
	cfg.set_value("stats", "fails", 8)
	cfg.set_value("museum", "Vase", [7, 350])
	cfg.set_value("unlocks", "first_clear_1", true)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.save(SAVE)
	Settings.start_in_menu = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	_ok(main.money == 1240, "an old save keeps its wallet", "$%d" % main.money)
	_ok(main.level_index == 3, "an old save keeps its night", "night %d" % (main.level_index + 1))
	_ok(main.museum.has("Vase"), "an old save keeps its museum")
	_ok(int(main.run_stats.get("wins", 0)) == 4, "an old save keeps its record")
	var seen := OnboardingState.seen_beats()
	_ok(seen.size() == OnboardingState.BEAT_IDS.size(),
		"an old save is taught nothing on the nights it already reached", str(seen))
	_ok(not OnboardingState.is_fresh(), "an old save is not a first night")
	_ok(main.opening_story != null, "an old save still gets the opening once")
	# The first run of that save must not teach either.
	if main.opening_story != null:
		main.opening_story.close(false)
	await _frames(2)
	main.call("_on_menu_play")
	await _frames(4)
	_ok(main.first_run_guide == null, "no hints are built for a save that has played")
	await _shot("migration_run")

# ------------------------------------------------------------------- helpers

func _remove_save() -> void:
	for path in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _find_button(root: Node, text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		if node is Button and (node as Button).text == text:
			return node
	return null

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _report() -> void:
	print("RESULT %s (%d failures)" % ["OK" if fails.is_empty() else "FAILED", fails.size()])
	for f in fails:
		print("  failed: %s" % f)
