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
	UITheme.apply_to($Panel)
	back_button.pressed.connect(_on_back_pressed)
	_build_difficulty_row()
	get_viewport().size_changed.connect(_update_columns)
	visible = false

func _build_difficulty_row() -> void:
	var box := VBoxContainer.new()
	box.name = "DifficultyBox"
	box.theme_type_variation = "InstrumentTightStack"
	_diff_title = Label.new()
	_diff_title.theme_type_variation = "InstrumentCaption"
	box.add_child(_diff_title)
	_diff_row = UITheme.difficulty_selector(Settings.difficulty, _on_difficulty_picked)
	box.add_child(_diff_row)
	$Panel/VBox.add_child(box)
	$Panel/VBox.move_child(box, 1)

func _on_difficulty_picked(index: int) -> void:
	Sfx.play("menu", 1.05, -12.0)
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
	_update_columns()
	_rebuild()
	hint.text = "Pick a difficulty above, then click a map card to start there. Esc goes back."
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _rebuild() -> void:
	for child in grid.get_children():
		child.queue_free()
	for i in Levels.count():
		grid.add_child(_make_card(i))

## One card: a 16:9 picture across the top, then the name, the tagline and one
## meta line. The picture comes from `Levels.DEFS["preview"]`; if the file is
## missing the plate shows the map name instead of an empty box.
func _make_card(index: int) -> Button:
	var def: Dictionary = Levels.def_at(index)
	var selected := index == current_index

	var card := Button.new()
	card.custom_minimum_size = Vector2(250, 206)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.text = ""
	card.clip_contents = true
	card.theme_type_variation = "InstrumentMapCardSelected" if selected else "InstrumentMapCard"
	card.pressed.connect(_on_card_pressed.bind(index))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(stack)

	stack.add_child(_make_picture(def, selected))

	var title_lbl := Label.new()
	title_lbl.text = str(def["name"])
	title_lbl.theme_type_variation = "InstrumentValue" if selected else "InstrumentBody"
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(title_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = str(def["tagline"])
	tag_lbl.clip_text = true
	tag_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tag_lbl.theme_type_variation = "InstrumentNotice"
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(tag_lbl)

	var meta_lbl := Label.new()
	meta_lbl.text = "%d loot  ·  %d monsters  ·  %s" % [
		int(def["loot"]), int(def["monsters"]), _fmt_time(float(def.get("time", 480))),
	]
	meta_lbl.theme_type_variation = "InstrumentCaption"
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(meta_lbl)

	return card

## The 16:9 picture well. A selected card also gets a faint amber wash, so the
## choice reads at a glance without hiding the room.
func _make_picture(def: Dictionary, selected: bool) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = "InstrumentMapImage"
	frame.custom_minimum_size = Vector2(0, 118)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var preview_path := str(def.get("preview", ""))
	if preview_path != "" and ResourceLoader.exists(preview_path):
		var preview := TextureRect.new()
		preview.texture = load(preview_path)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(preview)
	else:
		var fallback := Label.new()
		fallback.text = str(def["name"])
		fallback.theme_type_variation = "InstrumentNotice"
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(fallback)

	if selected:
		var wash := ColorRect.new()
		wash.color = Color(UITheme.AMBER.r, UITheme.AMBER.g, UITheme.AMBER.b, 0.16)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(wash)
	return frame

## Three columns when the window is wide, two when it is not, so no card is cut.
func _update_columns() -> void:
	var width := get_viewport().get_visible_rect().size.x
	grid.columns = 3 if width >= 1180.0 else 2

func _fmt_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [int(float(total) / 60.0), total % 60]

func _on_card_pressed(index: int) -> void:
	Sfx.play("menu", 1.1, -8.0)
	current_index = index
	_rebuild()
	map_chosen.emit(index)

func _on_back_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	back_requested.emit()
