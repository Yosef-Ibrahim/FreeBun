extends CanvasLayer

## The Free Museum: a calm little gallery between runs that tracks every type
## of loot you have ever successfully extracted.

signal back_requested

const SWATCHES := [
	Color(0.95, 0.74, 0.28),
	Color(0.30, 0.86, 0.60),
	Color(0.55, 0.72, 1.0),
	Color(0.93, 0.45, 0.45),
	Color(0.85, 0.60, 0.95),
	Color(0.62, 0.85, 0.35),
]

@onready var summary_label: Label = $Panel/VBox/Summary
@onready var empty_label: Label = $Panel/VBox/Empty
@onready var grid: HFlowContainer = $Panel/VBox/Scroll/Grid
@onready var back_button: Button = $Panel/VBox/Back

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	back_button.pressed.connect(_on_back_pressed)
	visible = false

func open(data: Dictionary, unlocked: Dictionary = {}) -> void:
	_build(data, unlocked)
	visible = true
	Sfx.play("ui_click", 0.9, -10.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func _build(data: Dictionary, unlocked: Dictionary = {}) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var items := 0
	var total := 0
	for key in data:
		items += int(data[key]["count"])
		total += int(data[key]["value"])
	var earned := 0
	for def in Unlocks.DEFS:
		if bool(unlocked.get(str(def["id"]), false)):
			earned += 1
	summary_label.text = "Night exhibits: %d / %d   ·   Item types: %d   ·   Total finds: %d   ·   Lifetime value: $%d" % [
		earned, Unlocks.count(), data.size(), items, total]
	empty_label.visible = data.is_empty() and earned == 0
	_build_exhibits(unlocked)
	if data.is_empty():
		return
	var names: Array = data.keys()
	names.sort()
	# Group by shelf so the museum reads like a collection, not a spreadsheet.
	var grouped: Dictionary = {}
	for key in names:
		var shelf := _shelf_for(str(key))
		if not grouped.has(shelf):
			grouped[shelf] = []
		grouped[shelf].append(key)
	for shelf in ["Small finds", "Valuables", "Heavy pieces", "Oddities", "Other"]:
		if not grouped.has(shelf):
			continue
		var header := Label.new()
		header.text = shelf.to_upper()
		header.custom_minimum_size = Vector2(226, 0)
		header.add_theme_font_size_override("font_size", 12)
		header.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
		grid.add_child(header)
		for key in grouped[shelf]:
			grid.add_child(_card(str(key), int(data[key]["count"]), int(data[key]["value"])))

## One plinth per night: the exhibit that night hands over, or the sealed card
## that says which night still has to be cleared to get it.
func _build_exhibits(unlocked: Dictionary) -> void:
	var header := Label.new()
	header.text = "NIGHT EXHIBITS"
	header.custom_minimum_size = Vector2(226, 0)
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
	grid.add_child(header)
	for def in Unlocks.DEFS:
		var got := bool(unlocked.get(str(def["id"]), false))
		grid.add_child(_exhibit_card(def, got))

func _exhibit_card(def: Dictionary, got: bool) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(226.0, 66.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.12, 0.06, 0.9) if got else Color(0.09, 0.10, 0.13, 0.9)
	style.border_color = Color(1.0, 0.82, 0.36, 0.6) if got else Color(1, 1, 1, 0.08)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(40.0, 40.0)
	swatch.color = Color(1.0, 0.82, 0.36) if got else Color(0.24, 0.26, 0.31)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	var title := Label.new()
	title.text = str(def.get("exhibit", "")) if got else "Sealed"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62) if got else Color(0.6, 0.64, 0.72))
	info.add_child(title)
	var detail := Label.new()
	detail.text = str(def.get("exhibit_note", ""))
	detail.add_theme_font_size_override("font_size", 12)
	detail.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86) if got else Color(0.48, 0.52, 0.6))
	info.add_child(detail)
	return card

func _shelf_for(item_name: String) -> String:
	match item_name.to_lower():
		"box", "vase":
			return "Small finds"
		"statue", "golden scarab":
			return "Valuables"
		"pharaoh's safe", "golden sarcophagus":
			return "Heavy pieces"
		"biting box", "tamed biting box":
			return "Oddities"
	return "Other"

func _card(item_name: String, count: int, value: int) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(226.0, 66.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(46.0, 46.0)
	swatch.color = SWATCHES[absi(item_name.hash()) % SWATCHES.size()]
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	var title := Label.new()
	title.text = item_name
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
	info.add_child(title)
	var detail := Label.new()
	detail.text = "x%d   ·   $%d" % [count, value]
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	info.add_child(detail)
	return card

func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	back_requested.emit()
