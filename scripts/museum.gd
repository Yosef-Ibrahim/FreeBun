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

func open(data: Dictionary) -> void:
	_build(data)
	visible = true
	Sfx.play("ui_click", 0.9, -10.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func _build(data: Dictionary) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var items := 0
	var total := 0
	for key in data:
		items += int(data[key]["count"])
		total += int(data[key]["value"])
	summary_label.text = "Item types: %d   ·   Total finds: %d   ·   Lifetime value: $%d" % [
		data.size(), items, total]
	empty_label.visible = data.is_empty()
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
