extends CanvasLayer

## The case screen: the first thing Start Game opens.
##
## Three cases, each one a game in progress. Pick a case, then say whether you
## are carrying on with it (Load) or starting that case again from Night 1
## (New Game). Load is only offered for a case that holds something, and New
## Game asks once before it throws a case away.

signal case_chosen(index: int, fresh: bool)
signal back_requested

@onready var cases_box: VBoxContainer = $Panel/VBox/Cases
@onready var hint: Label = $Panel/VBox/Hint
@onready var new_button: Button = $Panel/VBox/Buttons/NewGame
@onready var load_button: Button = $Panel/VBox/Buttons/Load
@onready var back_button: Button = $Panel/VBox/Buttons/Back

var selected := 1
var _confirm_erase := false
var _summaries: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	new_button.pressed.connect(_on_new_pressed)
	load_button.pressed.connect(_on_load_pressed)
	back_button.pressed.connect(_on_back_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func open() -> void:
	_confirm_erase = false
	selected = clampi(Slots.active, 1, Slots.COUNT)
	_rebuild()
	visible = true
	Sfx.play("ui_open", 1.0, -10.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false

func _rebuild() -> void:
	for child in cases_box.get_children():
		cases_box.remove_child(child)
		child.queue_free()
	_summaries.clear()
	for i in range(1, Slots.COUNT + 1):
		_summaries[i] = Slots.summary(i)
		cases_box.add_child(_make_case(i, _summaries[i]))
	_refresh_buttons()

func _make_case(index: int, info: Dictionary) -> Button:
	var used := bool(info["used"])
	var chosen := index == selected
	var card := Button.new()
	card.text = ""
	card.custom_minimum_size = Vector2(0, 96)
	card.add_theme_stylebox_override("normal", _case_style(chosen, false, used))
	card.add_theme_stylebox_override("hover", _case_style(chosen, true, used))
	card.add_theme_stylebox_override("pressed", _case_style(true, true, used))
	card.pressed.connect(_on_case_pressed.bind(index))

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	row.offset_top = 12
	row.offset_bottom = -12
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var name_box := VBoxContainer.new()
	name_box.custom_minimum_size = Vector2(150, 0)
	name_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_box.add_theme_constant_override("separation", 2)
	name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_box)

	var title := Label.new()
	title.text = "CASE %d" % index
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color",
		UITheme.BRASS_HI if chosen else (UITheme.BONE if used else UITheme.DIM))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_box.add_child(title)

	var state := Label.new()
	state.text = "in use" if used else "empty"
	state.add_theme_font_size_override("font_size", 12)
	state.add_theme_color_override("font_color", UITheme.MUTED)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_box.add_child(state)

	var detail := Label.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color",
		UITheme.BONE if used else UITheme.DIM)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if used:
		var night := int(info["night"])
		var cleared := int(info["cleared"])
		var where := "Night %d  ·  %s" % [night, Levels.title(night - 1)]
		detail.text = "%s\n%s  ·  %d/%d nights cleared  ·  %d runs" % [
			where, _money(int(info["money"])), cleared, Levels.count(), int(info["runs"])]
	else:
		detail.text = "No game in this case yet. New Game starts one here."
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(detail)

	return card

func _case_style(chosen: bool, hover: bool, used: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.05 if hover else 0.025)
	if chosen:
		style.bg_color = Color(UITheme.BRASS.r, UITheme.BRASS.g, UITheme.BRASS.b, 0.12 if hover else 0.08)
	style.border_width_left = 4 if chosen else 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(UITheme.BRASS.r, UITheme.BRASS.g, UITheme.BRASS.b, 0.85) if chosen else UITheme.HAIRLINE
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	return style

func _on_case_pressed(index: int) -> void:
	Sfx.play("ui_click", 1.05, -12.0)
	selected = index
	_confirm_erase = false
	for child in cases_box.get_children():
		cases_box.remove_child(child)
		child.queue_free()
	for i in range(1, Slots.COUNT + 1):
		cases_box.add_child(_make_case(i, _summaries[i]))
	_refresh_buttons()

func _refresh_buttons() -> void:
	var info: Dictionary = _summaries.get(selected, {})
	var used := bool(info.get("used", false))
	load_button.disabled = not used
	if _confirm_erase:
		new_button.text = "Erase Case %d and start fresh?" % selected
		hint.text = "This clears the case for good. Click again to do it, or pick another case."
	else:
		new_button.text = "New Game"
		if used:
			hint.text = "Case %d holds Night %d. Load carries on there; New Game starts this case again from Night 1." % [
				selected, int(info.get("night", 1))]
		else:
			hint.text = "Case %d is empty. New Game starts it at Night 1." % selected

func _on_new_pressed() -> void:
	var info: Dictionary = _summaries.get(selected, {})
	if bool(info.get("used", false)) and not _confirm_erase:
		_confirm_erase = true
		Sfx.play("alert", 1.0, -10.0)
		_refresh_buttons()
		return
	Sfx.play("ui_select", 1.0, -8.0)
	case_chosen.emit(selected, true)

func _on_load_pressed() -> void:
	if load_button.disabled:
		return
	Sfx.play("ui_select", 1.0, -8.0)
	case_chosen.emit(selected, false)

func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	back_requested.emit()

static func _money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-$" if value < 0 else "$") + out
