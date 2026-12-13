extends Node

## Builds shared interface tokens plus the current theme for menus and HUD.

const STEEL_DARK := Color(0.137, 0.157, 0.180)
const STEEL_MID := Color(0.227, 0.259, 0.290)
const CONCRETE := Color(0.424, 0.416, 0.384)
const RUST := Color(0.541, 0.337, 0.220)
const OXIDE_TEAL := Color(0.235, 0.478, 0.447)
const AMBER := Color(0.949, 0.663, 0.231)
const WARNING_YELLOW := Color(0.894, 0.761, 0.235)
const FADED_RED := Color(0.690, 0.290, 0.251)
const SCREEN_CYAN := Color(0.373, 0.827, 0.863)
const BONE := Color(0.910, 0.886, 0.824)
const ACCENT := AMBER
const ACCENT_SOFT := WARNING_YELLOW
const TEAL := OXIDE_TEAL
const TEXT := BONE
const MUTED := Color(0.62, 0.61, 0.58)
const BG := STEEL_DARK
const PANEL_BG := Color(0.137, 0.157, 0.180, 0.96)
const BORDER := Color(0.227, 0.259, 0.290, 0.92)
const INK := STEEL_DARK
const FONT_SCALE := {
	"caption": 12,
	"small": 14,
	"body": 16,
	"label": 18,
	"value": 22,
	"title": 32,
	"display": 40,
}
const PANEL_INSET := 12
const CONTROL_GAP := 8
const TIGHT_GAP := 4
const ROOMY_GAP := 12

var _theme: Theme

func _ready() -> void:
	_theme = _build(Settings.subtitle_size)
	get_tree().root.theme = _theme

func apply_subtitle_size(size: int) -> void:
	if _theme == null:
		return
	_theme.set_font_size("font_size", "InstrumentSubtitle", clampi(size, 14, 30))
	_theme.emit_changed()
	get_tree().root.theme = _theme

func shared_theme() -> Theme:
	return _theme

func apply_to(control: Control) -> void:
	control.theme = _theme

## Shared 3-way difficulty selector. Returns a row of toggle buttons so every
## screen that can change the mode looks and behaves the same.
func difficulty_selector(current: int, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CONTROL_GAP)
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

func _build(subtitle_size: int) -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SCALE["body"]
	_style_buttons(t)
	_style_panels(t)
	_style_labels(t)
	_style_inputs(t)
	_style_bars(t)
	_style_instrument_controls(t, subtitle_size)
	return t

func _instrument_flat(bg: Color, border: Color, margins := Vector4(12, 8, 12, 8),
		left_rail := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.corner_radius_bottom_left = 4
	style.content_margin_left = margins.x
	style.content_margin_top = margins.y
	style.content_margin_right = margins.z
	style.content_margin_bottom = margins.w
	if left_rail.a > 0.0:
		style.border_color = left_rail
		style.border_width_left = 3
	return style

func _style_instrument_controls(t: Theme, subtitle_size: int) -> void:
	t.set_type_variation("InstrumentDisplay", "Label")
	t.set_font_size("font_size", "InstrumentDisplay", FONT_SCALE["display"])
	t.set_color("font_color", "InstrumentDisplay", BONE)

	t.set_type_variation("InstrumentTitle", "Label")
	t.set_font_size("font_size", "InstrumentTitle", FONT_SCALE["title"])
	t.set_color("font_color", "InstrumentTitle", BONE)

	t.set_type_variation("InstrumentValue", "Label")
	t.set_font_size("font_size", "InstrumentValue", FONT_SCALE["value"])
	t.set_color("font_color", "InstrumentValue", AMBER)

	t.set_type_variation("InstrumentBody", "Label")
	t.set_font_size("font_size", "InstrumentBody", FONT_SCALE["body"])
	t.set_color("font_color", "InstrumentBody", BONE)

	t.set_type_variation("InstrumentCaption", "Label")
	t.set_font_size("font_size", "InstrumentCaption", FONT_SCALE["caption"])
	t.set_color("font_color", "InstrumentCaption", Color(BONE.r, BONE.g, BONE.b, 0.68))

	t.set_type_variation("InstrumentNotice", "Label")
	t.set_font_size("font_size", "InstrumentNotice", FONT_SCALE["small"])
	t.set_color("font_color", "InstrumentNotice", BONE)

	t.set_type_variation("InstrumentSubtitle", "Label")
	t.set_font_size("font_size", "InstrumentSubtitle", clampi(subtitle_size, 14, 30))
	t.set_color("font_color", "InstrumentSubtitle", BONE)

	_set_label_variation(t, "InstrumentAmber", FONT_SCALE["body"], AMBER)
	_set_label_variation(t, "InstrumentTeal", FONT_SCALE["body"], OXIDE_TEAL.lightened(0.5))
	_set_label_variation(t, "InstrumentCyan", FONT_SCALE["body"], SCREEN_CYAN)
	_set_label_variation(t, "InstrumentWarning", FONT_SCALE["body"], WARNING_YELLOW)
	_set_label_variation(t, "InstrumentDanger", FONT_SCALE["body"], FADED_RED)
	_set_label_variation(t, "InstrumentBolt", FONT_SCALE["body"], SCREEN_CYAN)
	_set_label_variation(t, "InstrumentRusty", FONT_SCALE["body"], AMBER)

	t.set_type_variation("InstrumentPanel", "PanelContainer")
	t.set_stylebox("panel", "InstrumentPanel", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.92),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.92)))
	t.set_type_variation("InstrumentPanelRail", "InstrumentPanel")
	t.set_stylebox("panel", "InstrumentPanelRail", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.96),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.92),
		Vector4(PANEL_INSET, 8, PANEL_INSET, 8), OXIDE_TEAL))
	t.set_type_variation("InstrumentPanelAmber", "InstrumentPanel")
	t.set_stylebox("panel", "InstrumentPanelAmber", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.96),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.92),
		Vector4(PANEL_INSET, 8, PANEL_INSET, 8), AMBER))

	t.set_type_variation("InstrumentStack", "VBoxContainer")
	t.set_constant("separation", "InstrumentStack", CONTROL_GAP)
	t.set_type_variation("InstrumentTightStack", "VBoxContainer")
	t.set_constant("separation", "InstrumentTightStack", CONTROL_GAP / 2)
	t.set_type_variation("InstrumentCompactStack", "VBoxContainer")
	t.set_constant("separation", "InstrumentCompactStack", TIGHT_GAP)

	t.set_type_variation("InstrumentRow", "HBoxContainer")
	t.set_constant("separation", "InstrumentRow", CONTROL_GAP)
	t.set_type_variation("InstrumentCompactRow", "HBoxContainer")
	t.set_constant("separation", "InstrumentCompactRow", TIGHT_GAP)
	t.set_type_variation("InstrumentGrid", "GridContainer")
	t.set_constant("h_separation", "InstrumentGrid", ROOMY_GAP)
	t.set_constant("v_separation", "InstrumentGrid", ROOMY_GAP)
	t.set_type_variation("InstrumentGallery", "HFlowContainer")
	t.set_constant("h_separation", "InstrumentGallery", ROOMY_GAP)
	t.set_constant("v_separation", "InstrumentGallery", ROOMY_GAP)

	t.set_type_variation("InstrumentCard", "PanelContainer")
	t.set_stylebox("panel", "InstrumentCard", _instrument_flat(
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.62),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.9),
		Vector4(10, 8, 10, 8), OXIDE_TEAL))
	t.set_type_variation("InstrumentThumbnailFrame", "PanelContainer")
	t.set_stylebox("panel", "InstrumentThumbnailFrame", _instrument_flat(
		STEEL_DARK, STEEL_MID, Vector4(2, 2, 2, 2)))

	t.set_type_variation("InstrumentButton", "Button")
	t.set_stylebox("normal", "InstrumentButton", _instrument_flat(
		STEEL_DARK, Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.9),
		Vector4(14, 8, 14, 8)))
	t.set_stylebox("hover", "InstrumentButton", _instrument_flat(
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.85), OXIDE_TEAL,
		Vector4(14, 8, 14, 8)))
	t.set_stylebox("pressed", "InstrumentButton", _instrument_flat(
		OXIDE_TEAL, OXIDE_TEAL, Vector4(14, 8, 14, 8)))
	t.set_stylebox("disabled", "InstrumentButton", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.55),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.45),
		Vector4(14, 8, 14, 8)))
	t.set_color("font_color", "InstrumentButton", BONE)
	t.set_color("font_hover_color", "InstrumentButton", BONE)
	t.set_color("font_pressed_color", "InstrumentButton", BONE)
	t.set_color("font_disabled_color", "InstrumentButton", Color(BONE.r, BONE.g, BONE.b, 0.42))
	t.set_font_size("font_size", "InstrumentButton", FONT_SCALE["body"])
	t.set_type_variation("InstrumentMapCard", "InstrumentButton")
	t.set_stylebox("normal", "InstrumentMapCard", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.95),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.9),
		Vector4(8, 8, 8, 8)))
	t.set_stylebox("hover", "InstrumentMapCard", _instrument_flat(
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.95), OXIDE_TEAL,
		Vector4(8, 8, 8, 8)))
	t.set_stylebox("pressed", "InstrumentMapCard", _instrument_flat(
		OXIDE_TEAL, OXIDE_TEAL, Vector4(8, 8, 8, 8)))
	# Image well for a map card: dark plate with a steel edge, the picture sits on
	# top of it so a missing file still shows a readable name, not a hole.
	t.set_type_variation("InstrumentMapImage", "PanelContainer")
	t.set_stylebox("panel", "InstrumentMapImage", _instrument_flat(
		Color(STEEL_DARK.r, STEEL_DARK.g, STEEL_DARK.b, 0.95), STEEL_MID,
		Vector4(2, 2, 2, 2)))
	t.set_type_variation("InstrumentMapCardSelected", "InstrumentMapCard")
	t.set_stylebox("normal", "InstrumentMapCardSelected", _instrument_flat(
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.98), AMBER,
		Vector4(8, 8, 8, 8), AMBER))
	t.set_color("font_color", "InstrumentMapCardSelected", BONE)
	t.set_type_variation("InstrumentChatLog", "RichTextLabel")
	t.set_font_size("normal_font_size", "InstrumentChatLog", FONT_SCALE["body"])
	t.set_color("default_color", "InstrumentChatLog", BONE)

	t.set_type_variation("InstrumentPrimaryButton", "InstrumentButton")
	t.set_stylebox("normal", "InstrumentPrimaryButton", _instrument_flat(
		AMBER, AMBER, Vector4(14, 8, 14, 8)))
	t.set_stylebox("hover", "InstrumentPrimaryButton", _instrument_flat(
		WARNING_YELLOW, WARNING_YELLOW, Vector4(14, 8, 14, 8)))
	t.set_stylebox("pressed", "InstrumentPrimaryButton", _instrument_flat(
		RUST, RUST, Vector4(14, 8, 14, 8)))
	t.set_color("font_color", "InstrumentPrimaryButton", STEEL_DARK)
	t.set_color("font_hover_color", "InstrumentPrimaryButton", STEEL_DARK)
	t.set_color("font_pressed_color", "InstrumentPrimaryButton", BONE)

	t.set_type_variation("InstrumentBar", "ProgressBar")
	t.set_stylebox("background", "InstrumentBar", _instrument_flat(
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.72),
		Color(STEEL_MID.r, STEEL_MID.g, STEEL_MID.b, 0.9),
		Vector4(0, 0, 0, 0)))
	t.set_stylebox("fill", "InstrumentBar", _instrument_flat(
		AMBER, Color(0, 0, 0, 0), Vector4(0, 0, 0, 0)))
	t.set_color("font_color", "InstrumentBar", BONE)
	t.set_type_variation("InstrumentBarTeal", "InstrumentBar")
	t.set_stylebox("fill", "InstrumentBarTeal", _instrument_flat(
		OXIDE_TEAL, Color(0, 0, 0, 0), Vector4(0, 0, 0, 0)))
	t.set_type_variation("InstrumentBarCyan", "InstrumentBar")
	t.set_stylebox("fill", "InstrumentBarCyan", _instrument_flat(
		SCREEN_CYAN, Color(0, 0, 0, 0), Vector4(0, 0, 0, 0)))

func _set_label_variation(t: Theme, variation: StringName, size: int,
		color: Color) -> void:
	t.set_type_variation(variation, "Label")
	t.set_font_size("font_size", variation, size)
	t.set_color("font_color", variation, color)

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
	t.set_font_size("font_size", "Button", FONT_SCALE["body"])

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
	t.set_font_size("font_size", "AccentButton", FONT_SCALE["value"])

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
	t.set_font_size("font_size", "CheckBox", FONT_SCALE["body"])
	t.set_font_size("font_size", "CheckButton", FONT_SCALE["body"])

func _style_bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _flat(Color(0.08, 0.10, 0.14, 1),
		Color(1, 1, 1, 0.06), 5, 1, 0, Vector4(0, 0, 0, 0)))
	var fill := _flat(ACCENT, Color(0, 0, 0, 0), 5, 0, 0, Vector4(0, 0, 0, 0))
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_font_size("font_size", "ProgressBar", FONT_SCALE["caption"])

	var track := _flat(Color(0.08, 0.10, 0.14, 1), Color(1, 1, 1, 0.06), 4, 1, 0, Vector4(0, 3, 0, 3))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", _flat(TEAL, Color(0, 0, 0, 0), 4, 0, 0, Vector4(0, 3, 0, 3)))
	t.set_stylebox("grabber_area_highlight", "HSlider",
		_flat(TEAL.lightened(0.2), Color(0, 0, 0, 0), 4, 0, 0, Vector4(0, 3, 0, 3)))

	t.set_stylebox("scroll", "VScrollBar", _flat(Color(0.08, 0.10, 0.14, 0.9), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber", "VScrollBar", _flat(Color(0.25, 0.29, 0.37), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_highlight", "VScrollBar", _flat(Color(0.33, 0.38, 0.47), BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_pressed", "VScrollBar", _flat(ACCENT, BORDER, 6, 0, 0, Vector4(3, 3, 3, 3)))
