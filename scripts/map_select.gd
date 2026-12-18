extends CanvasLayer

## Map picker. Shows one card with a 3D preview image per level and lets the
## player load any map from MainMenu, PauseMenu (anytime), or RunEnd.

signal map_chosen(index: int)
signal back_requested

var current_index := 0

@onready var grid: GridContainer = $Panel/VBox/Scroll/Grid
@onready var hint: Label = $Panel/VBox/Hint
@onready var back_button: Button = $Panel/VBox/Buttons/Back
var _diff_row: HBoxContainer
var _diff_title: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	back_button.pressed.connect(_on_back_pressed)
	_build_difficulty_row()
	visible = false

func _build_difficulty_row() -> void:
	var box := VBoxContainer.new()
	box.name = "DifficultyBox"
	box.add_theme_constant_override("separation", 4)
	_diff_title = Label.new()
	_diff_title.add_theme_font_size_override("font_size", 13)
	_diff_title.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
	box.add_child(_diff_title)
	_diff_row = UITheme.difficulty_selector(Settings.difficulty, _on_difficulty_picked)
	box.add_child(_diff_row)
	$Panel/VBox.add_child(box)
	$Panel/VBox.move_child(box, 1)

func _on_difficulty_picked(index: int) -> void:
	Sfx.play("ui_click", 1.05, -12.0)
	Settings.difficulty = clampi(index, 0, Difficulty.count() - 1)
	Settings.save()
	_update_difficulty_text()

func _update_difficulty_text() -> void:
	var plan := Difficulty.run_plan(Settings.difficulty, Settings.adaptive_assist, 0, 0)
	_diff_title.text = "DIFFICULTY  ·  %s   (time x%.2f, quota x%.2f)%s" % [
		Difficulty.name_of(Settings.difficulty), float(plan["time"]), float(plan["quota"]),
		"   ·   help mode on" if Settings.adaptive_assist else ""]

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func open(level_index: int) -> void:
	current_index = level_index
	_update_difficulty_text()
	_rebuild()
	hint.text = "Pick a difficulty above, then click a map card to start there. Esc goes back."
	visible = true
	Sfx.play("ui_open", 1.0, -10.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _rebuild() -> void:
	for child in grid.get_children():
		child.queue_free()
	for i in Levels.count():
		grid.add_child(_make_card(i))

func _make_card(index: int) -> Button:
	var def: Dictionary = Levels.def_at(index)
	var color: Color = def["color"]
	var selected := index == current_index

	var card := Button.new()
	card.custom_minimum_size = Vector2(416, 148)
	card.text = ""
	card.add_theme_stylebox_override("normal", _card_style(color, false, selected))
	card.add_theme_stylebox_override("hover", _card_style(color, true, selected))
	card.add_theme_stylebox_override("pressed", _card_style(color, true, true))
	card.pressed.connect(_on_card_pressed.bind(index))

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_top = 10
	row.offset_right = -12
	row.offset_bottom = -10
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var thumb_frame := PanelContainer.new()
	thumb_frame.custom_minimum_size = Vector2(158, 89)
	thumb_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.04, 0.05, 0.07, 1)
	frame_style.border_width_left = 2
	frame_style.border_width_top = 2
	frame_style.border_width_right = 2
	frame_style.border_width_bottom = 2
	frame_style.border_color = color if selected else color.darkened(0.35)
	frame_style.corner_radius_top_left = 8
	frame_style.corner_radius_top_right = 8
	frame_style.corner_radius_bottom_right = 8
	frame_style.corner_radius_bottom_left = 8
	thumb_frame.add_theme_stylebox_override("panel", frame_style)
	row.add_child(thumb_frame)

	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var preview_path := str(def.get("preview", ""))
	if preview_path != "" and ResourceLoader.exists(preview_path):
		preview.texture = load(preview_path)
	thumb_frame.add_child(preview)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 5)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)

	var title_lbl := Label.new()
	title_lbl.text = "%s%s" % ["▶ " if selected else "", str(def["name"])]
	title_lbl.add_theme_font_size_override("font_size", 19)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72) if selected else Color(0.96, 0.97, 1.0))
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(title_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = str(def["tagline"])
	tag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_lbl.add_theme_color_override("font_color", Color(0.76, 0.81, 0.88))
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(tag_lbl)

	var meta_lbl := Label.new()
	meta_lbl.text = "%d loot  ·  %d monsters\nTime %s  ·  %s\nRule: %s" % [
		int(def["loot"]), int(def["monsters"]),
		_fmt_time(float(def.get("time", 480))), str(def["difficulty"]),
		Levels.rule_name(index),
	]
	meta_lbl.add_theme_font_size_override("font_size", 13)
	meta_lbl.add_theme_color_override("font_color", color.lightened(0.25))
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(meta_lbl)

	return card

func _fmt_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [int(float(total) / 60.0), total % 60]

func _card_style(color: Color, hover: bool, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.78 if not hover else 0.62)
	style.border_width_left = 6 if selected else 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = color if selected else color.darkened(0.35)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	return style

func _on_card_pressed(index: int) -> void:
	Sfx.play("ui_select", 1.0, -8.0)
	current_index = index
	_rebuild()
	map_chosen.emit(index)

func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	back_requested.emit()
