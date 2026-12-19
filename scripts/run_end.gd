extends CanvasLayer

signal shop_requested
signal map_requested
signal museum_requested
signal main_menu_requested
signal hub_requested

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

	earned_value.text = "$%d" % int(result.get("earned", 0))
	quota_value.text = "$%d" % int(result.get("quota", 0))
	wallet_value.text = "$%d" % int(result.get("wallet", 0))
	items_value.text = "%d" % items
	museum_value.text = ("+%d new" % new_exhibits) if new_exhibits > 0 else "no new items"
	museum_value.modulate = Color(0.62, 0.9, 0.68) if new_exhibits > 0 else Color(0.68, 0.72, 0.8)

	_show_unlock(result)

	var notes: Array[String] = []
	var paid: Dictionary = result.get("paid", {})
	var extra := int(paid.get("rule", 0)) + int(paid.get("chain", 0)) + int(paid.get("streak", 0)) \
		+ int(paid.get("contract", 0)) + int(paid.get("ladder", 0)) + int(paid.get("idol", 0))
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
	var next_note := str(result.get("next_note", ""))
	if next_note != "":
		notes.append(next_note)
	note_label.text = "  ".join(notes)

	shop_button.visible = success
	retry_button.text = "Next Run" if success else "Retry"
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
