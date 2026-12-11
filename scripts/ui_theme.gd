extends Node

## Builds one shared UI theme for every menu and the HUD: dark glass panels,
## rounded corners, amber primary actions and a teal secondary accent.

const ACCENT := Color(1.0, 0.78, 0.30)
const ACCENT_SOFT := Color(1.0, 0.86, 0.52)
const TEAL := Color(0.30, 0.86, 0.60)
const TEXT := Color(0.90, 0.93, 0.97)
const MUTED := Color(0.60, 0.66, 0.76)
const BG := Color(0.050, 0.062, 0.090)
const PANEL_BG := Color(0.055, 0.070, 0.100, 0.96)
const BORDER := Color(1.0, 1.0, 1.0, 0.09)
const INK := Color(0.07, 0.06, 0.03)

func _ready() -> void:
	var theme := _build()
	get_tree().root.theme = theme

## Shared 3-way difficulty selector. Returns a row of toggle buttons so every
## screen that can change the mode looks and behaves the same.
func difficulty_selector(current: int, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for i in Difficulty.count():
		var b := Button.new()
		b.text = Difficulty.name_of(i)
		b.tooltip_text = Difficulty.blurb_of(i)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(0, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: on_pick.call(i))
		row.add_child(b)
	return row

func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	_style_buttons(t)
	_style_panels(t)
	_style_labels(t)
	_style_inputs(t)
	_style_bars(t)
	return t

func _flat(bg: Color, border := BORDER, radius := 10, border_w := 1,
		shadow := 0, margins := Vector4(16, 9, 16, 9)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_right = radius
	s.corner_radius_bottom_left = radius
	s.content_margin_left = margins.x
	s.content_margin_top = margins.y
	s.content_margin_right = margins.z
	s.content_margin_bottom = margins.w
	if shadow > 0:
		s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0.0, 3.0)
	return s

func _style_buttons(t: Theme) -> void:
	t.set_stylebox("normal", "Button", _flat(Color(0.075, 0.092, 0.128, 0.98)))
	t.set_stylebox("hover", "Button", _flat(Color(0.115, 0.140, 0.190, 1.0),
		Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.75)))
	t.set_stylebox("pressed", "Button", _flat(Color(0.045, 0.055, 0.076, 1.0),
		Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.9)))
	t.set_stylebox("disabled", "Button", _flat(Color(0.055, 0.066, 0.086, 0.65),
		Color(1, 1, 1, 0.04)))
	var focus := _flat(Color(0, 0, 0, 0), Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.9), 10, 2)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.84))
	t.set_color("font_pressed_color", "Button", ACCENT_SOFT)
	t.set_color("font_disabled_color", "Button", Color(MUTED.r, MUTED.g, MUTED.b, 0.45))
	t.set_font_size("font_size", "Button", 17)

	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", _flat(Color(0.96, 0.71, 0.24),
		Color(1.0, 0.88, 0.55, 0.9), 10, 1, 8))
	t.set_stylebox("hover", "AccentButton", _flat(Color(1.0, 0.80, 0.36),
		Color(1.0, 0.94, 0.72, 1.0), 10, 1, 10))
	t.set_stylebox("pressed", "AccentButton", _flat(Color(0.82, 0.59, 0.18),
		Color(0.95, 0.76, 0.40, 1.0), 10, 1, 4))
	t.set_stylebox("disabled", "AccentButton", _flat(Color(0.22, 0.22, 0.24, 0.7)))
	t.set_color("font_color", "AccentButton", INK)
	t.set_color("font_hover_color", "AccentButton", INK)
	t.set_color("font_pressed_color", "AccentButton", INK)
	t.set_color("font_disabled_color", "AccentButton", Color(0.45, 0.45, 0.47))
	t.set_font_size("font_size", "AccentButton", 19)

func _style_panels(t: Theme) -> void:
	var panel := _flat(PANEL_BG, BORDER, 16, 1, 12, Vector4(24, 20, 24, 20))
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	var tip := _flat(Color(0.07, 0.085, 0.12, 0.98), BORDER, 8, 1, 0, Vector4(10, 6, 10, 6))
	t.set_stylebox("panel", "TooltipPanel", tip)

func _style_labels(t: Theme) -> void:
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_color("font_color", "RichTextLabel", TEXT)

func _style_inputs(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", _flat(Color(0.07, 0.085, 0.115, 1), BORDER, 8))
	var focus := _flat(Color(0.07, 0.085, 0.115, 1), Color(TEAL.r, TEAL.g, TEAL.b, 0.8), 8)
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED.r, MUTED.g, MUTED.b, 0.6))
	t.set_color("caret_color", "LineEdit", ACCENT)

	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", ACCENT_SOFT)
	t.set_color("font_pressed_color", "CheckBox", ACCENT)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", ACCENT_SOFT)
	t.set_font_size("font_size", "CheckBox", 16)
	t.set_font_size("font_size", "CheckButton", 16)

func _style_bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _flat(Color(0.08, 0.10, 0.14, 1),
		Color(1, 1, 1, 0.06), 5, 1, 0, Vector4(0, 0, 0, 0)))
	var fill := _flat(ACCENT, Color(0, 0, 0, 0), 5, 0, 0, Vector4(0, 0, 0, 0))
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_font_size("font_size", "ProgressBar", 12)

	var track := _flat(Color(0.08, 0.10, 0.14, 1), Color(1, 1, 1, 0.06), 4, 1, 0, Vector4(0, 3, 0, 3))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", _flat(TEAL, Color(0, 0, 0, 0), 4, 0, 0, Vector4(0, 3, 0, 3)))
	t.set_stylebox("grabber_area_highlight", "HSlider",
		_flat(TEAL.lightened(0.2), Color(0, 0, 0, 0), 4, 0, 0, Vector4(0, 3, 0, 3)))

	t.set_stylebox("scroll", "VScrollBar", _flat(Color(0.08, 0.10, 0.14, 0.9), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber", "VScrollBar", _flat(Color(0.25, 0.29, 0.37), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_highlight", "VScrollBar", _flat(Color(0.33, 0.38, 0.47), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_pressed", "VScrollBar", _flat(ACCENT, BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
