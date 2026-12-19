extends CanvasLayer

signal shop_requested
signal map_requested
signal museum_requested
signal main_menu_requested
signal hub_requested
signal endless_requested

@onready var kicker: Label = $Panel/VBox/Kicker
@onready var title_label: Label = $Panel/VBox/Title
@onready var subtitle_label: Label = $Panel/VBox/Subtitle
@onready var earned_value: Label = $Panel/VBox/Stats/EarnedRow/Value
@onready var quota_value: Label = $Panel/VBox/Stats/QuotaRow/Value
@onready var wallet_value: Label = $Panel/VBox/Stats/WalletRow/Value
@onready var items_value: Label = $Panel/VBox/Stats/ItemsRow/Value
@onready var museum_value: Label = $Panel/VBox/Stats/MuseumRow/Value
@onready var note_label: Label = $Panel/VBox/Note
@onready var shop_button: Button = $Panel/VBox/Buttons/Shop
@onready var map_button: Button = $Panel/VBox/Buttons/Maps
@onready var museum_button: Button = $Panel/VBox/Buttons/Museum
@onready var hub_button: Button = $Panel/VBox/Buttons/Hub
@onready var retry_button: Button = $Panel/VBox/Buttons/Retry
@onready var menu_button: Button = $Panel/VBox/Buttons/MainMenu
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit

## Guards against double clicks / repeated signals while the screen closes.
var _locked := false
## The "just unlocked" card, built once and filled per run.
var _unlock_card: PanelContainer
## The crew card: who levelled this run and what the level handed them.
var _crew_card: PanelContainer
## The endless card: which cycle he reached and whether it beat the record.
var _endless_card: PanelContainer
## True while the screen is showing an endless run, so Retry means "go again".
var _endless_active := false

func _ready() -> void:
	shop_button.pressed.connect(_on_shop_pressed)
	map_button.pressed.connect(_on_map_pressed)
	museum_button.pressed.connect(_on_museum_pressed)
	hub_button.pressed.connect(_on_hub_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	visibility_changed.connect(func() -> void:
		if visible:
			unlock()
	)
	_build_unlock_card()
	_build_crew_card()
	_build_endless_card()
	visible = false

## The banner a clear deserves: what this night handed over, named.
func _build_unlock_card() -> void:
	_unlock_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.13, 0.05, 0.95)
	style.border_color = Color(1.0, 0.82, 0.36, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_unlock_card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.name = "Box"
	_unlock_card.add_child(box)
	var kicker := Label.new()
	kicker.name = "Kicker"
	kicker.text = "NEW UNLOCK"
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", Color(1.0, 0.82, 0.36))
	box.add_child(kicker)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	box.add_child(name_label)
	var text := Label.new()
	text.name = "Text"
	text.add_theme_font_size_override("font_size", 14)
	text.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(520, 0)
	box.add_child(text)
	_unlock_card.visible = false
	var vbox: VBoxContainer = $Panel/VBox
	vbox.add_child(_unlock_card)
	# Sits right under the stats, above the notes.
	vbox.move_child(_unlock_card, mini(5, vbox.get_child_count() - 1))

## Same shape as the unlock card, because a level is the same kind of reward: a
## thing the player earned tonight and can point at tomorrow.
func _build_crew_card() -> void:
	_crew_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.11, 0.16, 0.95)
	style.border_color = Color(0.45, 0.85, 1.0, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_crew_card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.name = "Box"
	_crew_card.add_child(box)
	var kicker := Label.new()
	kicker.name = "Kicker"
	kicker.text = "CREW LEVEL UP"
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	box.add_child(kicker)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.add_theme_constant_override("separation", 1)
	box.add_child(rows)
	_crew_card.visible = false
	var vbox: VBoxContainer = $Panel/VBox
	vbox.add_child(_crew_card)
	vbox.move_child(_crew_card, mini(6, vbox.get_child_count() - 1))

## Endless deserves its own card: the number he chases is the cycle, not the
## quota, and a new record has to be loud enough to read at a glance.
func _build_endless_card() -> void:
	_endless_card = PanelContainer.new()
	_endless_card.name = "EndlessCard"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.1, 0.09, 0.96)
	style.border_color = Color(0.45, 0.95, 0.75, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_endless_card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 2)
	_endless_card.add_child(box)
	var kicker := Label.new()
	kicker.name = "Kicker"
	kicker.text = "ENDLESS RUN"
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", Color(0.5, 0.95, 0.75))
	box.add_child(kicker)
	var headline := Label.new()
	headline.name = "Headline"
	headline.add_theme_font_size_override("font_size", 26)
	headline.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))
	box.add_child(headline)
	var detail := Label.new()
	detail.name = "Detail"
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Color(0.82, 0.9, 0.86))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(520, 0)
	box.add_child(detail)
	var record := Label.new()
	record.name = "Record"
	record.add_theme_font_size_override("font_size", 14)
	record.add_theme_color_override("font_color", Color(0.68, 0.78, 0.82))
	record.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record.custom_minimum_size = Vector2(520, 0)
	box.add_child(record)
	_endless_card.visible = false
	var vbox: VBoxContainer = $Panel/VBox
	vbox.add_child(_endless_card)
	vbox.move_child(_endless_card, mini(7, vbox.get_child_count() - 1))

func _show_endless(endless: Dictionary) -> void:
	_endless_active = not endless.is_empty()
	if endless.is_empty():
		_endless_card.visible = false
		return
	var box: VBoxContainer = _endless_card.get_node("Box")
	var reached := int(endless.get("reached", 1))
	var cleared := int(endless.get("cleared", 0))
	var earned := int(endless.get("earned", 0))
	var new_best := bool(endless.get("new_best", false))
	(box.get_node("Kicker") as Label).text = "NEW BEST" if new_best else "ENDLESS RUN"
	(box.get_node("Headline") as Label).text = "CYCLE %d%s" % [
		reached, "  —  NEW BEST" if new_best else ""]
	(box.get_node("Headline") as Label).add_theme_color_override("font_color",
		Color(1.0, 0.9, 0.45) if new_best else Color(0.92, 1.0, 0.94))
	(box.get_node("Detail") as Label).text = "%d cycle%s cleared this run  ·  $%d banked  ·  %d run%s played" % [
		cleared, "" if cleared == 1 else "s", earned,
		int(endless.get("runs", 0)), "" if int(endless.get("runs", 0)) == 1 else "s"]
	var best_line := "Best: cycle %d · $%d" % [int(endless.get("best_cycle", 0)),
		int(endless.get("best_earned", 0))]
	var last_line := "Last run: cycle %d · $%d" % [int(endless.get("last_cycle", 0)),
		int(endless.get("last_earned", 0))]
	(box.get_node("Record") as Label).text = "%s      %s" % [best_line, last_line]
	var style: StyleBoxFlat = _endless_card.get_theme_stylebox("panel")
	style.border_color = Color(1.0, 0.82, 0.36, 0.9) if new_best else Color(0.45, 0.95, 0.75, 0.75)
	style.bg_color = Color(0.14, 0.11, 0.03, 0.96) if new_best else Color(0.04, 0.1, 0.09, 0.96)
	_endless_card.visible = true

func _show_crew(result: Dictionary) -> void:
	var crew: Dictionary = result.get("crew", {})
	var levels: Array = crew.get("levels", [])
	var rows: VBoxContainer = _crew_card.get_node("Box/Rows")
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	if levels.is_empty():
		_crew_card.visible = false
		return
	for entry in levels:
		var line := Label.new()
		line.text = "%s reached level %d — %s" % [
			str(entry.get("name", "Buddy")), int(entry.get("to", 1)),
			str(entry.get("line", ""))]
		line.add_theme_font_size_override("font_size", 15)
		line.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(520, 0)
		rows.add_child(line)
	_crew_card.visible = true

func _show_unlock(result: Dictionary) -> void:
	var def: Dictionary = result.get("unlock", {})
	if def.is_empty():
		_unlock_card.visible = false
		return
	var box: VBoxContainer = _unlock_card.get_node("Box")
	var kind := str(def.get("kind", "prep"))
	var kind_word := "PREP HUB" if kind == "prep" else ("SHOP" if kind == "shop" else "NIGHT WEATHER")
	(box.get_node("Kicker") as Label).text = "NEW UNLOCK  ·  %s  ·  EXHIBIT: %s" % [
		kind_word, str(def.get("exhibit", "")).to_upper()]
	(box.get_node("Name") as Label).text = str(def.get("name", ""))
	(box.get_node("Text") as Label).text = str(def.get("text", ""))
	_unlock_card.visible = true

## `result` comes from game_manager._end_run(): only real, calculated values.
func show_result(result: Dictionary) -> void:
	_locked = false
	_set_buttons_disabled(false)
	var success := bool(result.get("success", false))
	var difficulty := str(result.get("difficulty", "Standard"))
	var new_exhibits := int(result.get("museum_new", 0))
	var items := int(result.get("items", 0))

	kicker.text = "RUN SUMMARY  ·  %s" % difficulty.to_upper()
	if success:
		title_label.text = "EXTRACTED!"
		title_label.modulate = Color(0.45, 0.95, 0.55)
		subtitle_label.text = "Quota met. This map is cleared and the next one is waiting."
	else:
		title_label.text = "QUOTA MISSED"
		title_label.modulate = Color(1.0, 0.42, 0.42)
		if items > 0:
			subtitle_label.text = "Not enough value. The %d item%s you reached the pad with still count as museum exhibits." % [
				items, "" if items == 1 else "s"
			]
		else:
			subtitle_label.text = "Not enough value reached the pad. Nothing was added to the museum."

	($Panel/VBox/Stats/EarnedRow/Name as Label).text = "Delivered value"
	($Panel/VBox/Stats/QuotaRow/Name as Label).text = "Quota target"
	earned_value.text = "$%d" % int(result.get("earned", 0))
	quota_value.text = "$%d" % int(result.get("quota", 0))
	wallet_value.text = "$%d" % int(result.get("wallet", 0))
	items_value.text = "%d" % items
	museum_value.text = ("+%d new" % new_exhibits) if new_exhibits > 0 else "no new items"
	museum_value.modulate = Color(0.62, 0.9, 0.68) if new_exhibits > 0 else Color(0.68, 0.72, 0.8)

	_show_unlock(result)
	_show_crew(result)
	_show_endless(result.get("endless", {}))
	if _endless_active:
		_show_endless_result(result)
		return

	var notes: Array[String] = []
	# The board contract first: it is the one thing he chose before the run.
	var contract: Dictionary = result.get("contract", {})
	if bool(contract.get("taken", false)):
		var job_title := str(contract.get("title", "Contract"))
		var job_bonus := int(contract.get("bonus", 0))
		var job_paid := int(contract.get("paid", 0))
		if bool(contract.get("met", false)):
			if job_paid > 0:
				notes.append("Contract met: %s - +$%d paid." % [job_title, job_paid])
			else:
				notes.append("Contract met: %s - but the run failed, so its $%d was lost." % [
					job_title, job_bonus])
		else:
			notes.append("Contract missed: %s (%s). The $%d stays on the board." % [
				job_title, str(contract.get("progress", "")), job_bonus])
	var paid: Dictionary = result.get("paid", {})
	var extra := int(paid.get("rule", 0)) + int(paid.get("chain", 0)) + int(paid.get("streak", 0)) \
		+ int(paid.get("contract", 0)) + int(paid.get("board", 0)) \
		+ int(paid.get("ladder", 0)) + int(paid.get("idol", 0))
	if success and extra > 0:
		var parts: Array[String] = []
		if int(paid.get("rule", 0)) > 0:
			parts.append("night rule +$%d" % int(paid["rule"]))
		if int(paid.get("chain", 0)) > 0:
			parts.append("haul chain +$%d" % int(paid["chain"]))
		if int(paid.get("streak", 0)) > 0:
			parts.append("win streak +$%d" % int(paid["streak"]))
		if int(paid.get("contract", 0)) > 0:
			parts.append("contract +$%d" % int(paid["contract"]))
		if int(paid.get("board", 0)) > 0:
			parts.append("board contract +$%d" % int(paid["board"]))
		if int(paid.get("idol", 0)) > 0:
			parts.append("Bun Idol +$%d" % int(paid["idol"]))
		notes.append("Bonus on top: $%d total (%s)." % [extra, ", ".join(parts)])
	elif not success and extra > 0:
		notes.append("You were $%d short, and $%d in bonus went with it." % [
			maxi(int(result.get("quota", 0)) - int(result.get("earned", 0)), 0), extra
		])
	if success:
		notes.append("Saved: money, museum, unlocks, quota growth and the next map.")
	else:
		notes.append("Kept: museum exhibits. Not kept: money, quota progress, map advance.")
	var next_title := str(result.get("next_title", ""))
	var next_night := str(result.get("next_night", ""))
	if bool(result.get("ladder_cleared", false)):
		notes.append("LADDER CLEARED - all %d nights done. +$%d, and the ladder restarts at The Storage with a bigger quota." % [Levels.count(), int(paid.get("ladder", 0))])
	elif next_title != "" and next_night != "":
		notes.append("Next up: %s - %s. Quota $%d." % [
			next_title, next_night, int(result.get("next_quota", 0))
		])
	var crew_rows: Array = result.get("crew", {}).get("rows", [])
	if not crew_rows.is_empty():
		var crew_parts: Array[String] = []
		for row in crew_rows:
			crew_parts.append("%s Lv %d · %s" % [str(row.get("name", "")),
				int(row.get("level", 1)), Crew.xp_text(int(row.get("xp", 0)))])
		notes.append("Crew: %s." % " · ".join(crew_parts))
	var next_note := str(result.get("next_note", ""))
	if next_note != "":
		notes.append(next_note)
	note_label.text = "  ".join(notes)

	shop_button.visible = success
	map_button.visible = true
	retry_button.text = "Next Run" if success else "Retry"
	visible = true
	retry_button.grab_focus()

## The endless summary: the cycle he reached, what he banked, whether it beat
## the record, and the way back in. No ladder text, because none of it applies.
func _show_endless_result(result: Dictionary) -> void:
	var endless: Dictionary = result.get("endless", {})
	var reached := int(endless.get("reached", 1))
	var banked := bool(result.get("success", false))
	kicker.text = "ENDLESS RUN  ·  %s" % str(result.get("difficulty", "Standard")).to_upper()
	if banked:
		title_label.text = "BANKED"
		title_label.modulate = Color(0.45, 0.95, 0.55)
		subtitle_label.text = "You cashed out on cycle %d. The next descent starts at cycle 1." % reached
	else:
		title_label.text = "RUN OVER"
		title_label.modulate = Color(1.0, 0.42, 0.42)
		subtitle_label.text = "The run ended on cycle %d. Everything you banked before it is in your wallet." % reached
	earned_value.text = "$%d" % int(result.get("earned", 0))
	($Panel/VBox/Stats/EarnedRow/Name as Label).text = "Banked this run"
	($Panel/VBox/Stats/QuotaRow/Name as Label).text = "Cycle reached"
	quota_value.text = "%d" % reached
	wallet_value.text = "$%d" % int(result.get("wallet", 0))
	items_value.text = "%d" % int(result.get("items", 0))
	museum_value.text = "+%d new" % int(result.get("museum_new", 0))
	var notes: Array[String] = []
	if bool(endless.get("new_best", false)):
		notes.append("NEW BEST — cycle %d, $%d banked in one run. That is the number to beat." % [
			int(endless.get("best_cycle", 0)), int(endless.get("best_earned", 0))])
	else:
		notes.append("Best stands at cycle %d · $%d. You reached cycle %d." % [
			int(endless.get("best_cycle", 0)), int(endless.get("best_earned", 0)), reached])
	notes.append("Last run: cycle %d · $%d.  Every cleared cycle is banked straight into your wallet; the cycle you lose pays nothing." % [
		int(endless.get("last_cycle", 0)), int(endless.get("last_earned", 0))])
	var crew_rows: Array = result.get("crew", {}).get("rows", [])
	if not crew_rows.is_empty():
		var crew_parts: Array[String] = []
		for row in crew_rows:
			crew_parts.append("%s Lv %d · %s" % [str(row.get("name", "")),
				int(row.get("level", 1)), Crew.xp_text(int(row.get("xp", 0)))])
		notes.append("Crew: %s." % " · ".join(crew_parts))
	notes.append("Go Again starts a new descent from cycle 1 on a floor you have never walked.")
	note_label.text = "  ".join(notes)
	shop_button.visible = true
	map_button.visible = false
	retry_button.text = "Go Again"
	visible = true
	retry_button.grab_focus()

## Re-enables the buttons when the screen is shown again (after Shop / Museum).
func unlock() -> void:
	_locked = false
	_set_buttons_disabled(false)

func _set_buttons_disabled(disabled: bool) -> void:
	for button in [shop_button, map_button, museum_button, hub_button, retry_button, menu_button, quit_button]:
		button.disabled = disabled

func _lock() -> bool:
	if _locked:
		return false
	_locked = true
	_set_buttons_disabled(true)
	return true

func _on_shop_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.0, -10.0)
	shop_requested.emit()

func _on_map_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.0, -10.0)
	map_requested.emit()

func _on_museum_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.0, -10.0)
	museum_requested.emit()

func _on_hub_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.05, -10.0)
	hub_requested.emit()

func _on_retry_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.1, -8.0)
	if _endless_active:
		# A new descent, not a reload of the last cycle.
		endless_requested.emit()
		return
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 0.95, -10.0)
	visible = false
	main_menu_requested.emit()

func _on_quit_pressed() -> void:
	if not _lock():
		return
	get_tree().quit()
