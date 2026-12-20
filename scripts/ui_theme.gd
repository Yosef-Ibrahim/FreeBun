extends Node

## One shared UI theme for every menu and the HUD.
##
## Look: matte graphite surfaces, 1px hairlines, small radii, no glow. One
## brass accent carries money and the primary action; sage marks anything safe
## (extraction pad, energy), rust marks danger. Space Grotesk sets the words,
## JetBrains Mono sets every number the player reads at a glance.

const FONT_WORDS := "res://assets/fonts/SpaceGrotesk.ttf"
const FONT_NUMBERS := "res://assets/fonts/JetBrainsMono.ttf"

const INK := Color(0.043, 0.055, 0.063)
const SURFACE := Color(0.071, 0.090, 0.102)
const SURFACE_2 := Color(0.106, 0.133, 0.149)
const BONE := Color(0.906, 0.890, 0.855)
const MUTED := Color(0.565, 0.600, 0.627)
const DIM := Color(0.420, 0.455, 0.478)
const BRASS := Color(0.784, 0.627, 0.353)
const BRASS_HI := Color(0.878, 0.737, 0.486)
const SAGE := Color(0.396, 0.647, 0.549)
const RUST := Color(0.725, 0.361, 0.275)
const HAIRLINE := Color(1, 1, 1, 0.09)
const ON_ACCENT := Color(0.078, 0.071, 0.055)

## Names older scenes and scripts already read.
const ACCENT := BRASS
const ACCENT_SOFT := BRASS_HI
const TEAL := SAGE
const TEXT := BONE
const BG := INK
const PANEL_BG := Color(0.071, 0.090, 0.102, 0.94)
const BORDER := HAIRLINE

var _theme: Theme
var _hover_cooldown := 0.0
var _hover_mute := false
var _words_medium: FontVariation
var _words_bold: FontVariation
var _numbers_medium: FontVariation
var _numbers_bold: FontVariation

func _ready() -> void:
	_theme = build()
	get_tree().root.theme = _theme
	get_tree().node_added.connect(_adopt)
	for node in get_tree().root.find_children("*", "Control", true, false):
		_adopt(node)

## A CanvasLayer cuts Godot's theme-owner chain, and every screen in this game
## is a CanvasLayer, so the theme goes on each screen's top-level Controls too.
## Without this the whole UI silently falls back to the engine default theme.
func _adopt(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node as BaseButton)
	if not node is Control:
		return
	var control := node as Control
	if control.theme != null:
		return
	if control.get_parent() is CanvasLayer:
		control.theme = _theme

## Every button in the game gets the same hover tick, including the ones built
## at runtime (settings rows, map cards, shop rows). Clicks keep their explicit
## calls so a menu can still pick a different sound for a different action.
func _wire_button(button: BaseButton) -> void:
	if button.has_meta("fb_hover_sfx"):
		return
	button.set_meta("fb_hover_sfx", true)
	button.mouse_entered.connect(_on_button_hover)
	button.focus_entered.connect(_on_button_hover)

func _on_button_hover() -> void:
	if _hover_cooldown > 0.0 or _hover_mute:
		return
	_hover_cooldown = 0.04
	Sfx.play("ui_hover", randf_range(0.97, 1.03), -15.0)

func _process(delta: float) -> void:
	_hover_cooldown = maxf(_hover_cooldown - delta, 0.0)

func _face(path: String, weight: int) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = load(path)
	face.variation_opentype = {"wght": weight}
	return face

func build() -> Theme:
	_words_medium = _face(FONT_WORDS, 500)
	_words_bold = _face(FONT_WORDS, 700)
	_numbers_medium = _face(FONT_NUMBERS, 500)
	_numbers_bold = _face(FONT_NUMBERS, 700)

	var t := Theme.new()
	t.default_font = _words_medium
	t.default_font_size = 15
	_style_type(t)
	_style_buttons(t)
	_style_panels(t)
	_style_labels(t)
	_style_inputs(t)
	_style_bars(t)
	return t

## Shared 3-way difficulty selector. Returns a row of toggle buttons so every
## screen that can change the mode looks and behaves the same.
func difficulty_selector(current: int, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END
	var group := ButtonGroup.new()
	for i in Difficulty.count():
		var b := Button.new()
		b.text = Difficulty.name_of(i)
		b.tooltip_text = Difficulty.blurb_of(i)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func() -> void: on_pick.call(i))
		row.add_child(b)
	return row

func _flat(bg: Color, border := HAIRLINE, radius := 6, border_w := 1,
		margins := Vector4(16, 9, 16, 9)) -> StyleBoxFlat:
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
	return s

func _style_type(t: Theme) -> void:
	for type_name in ["Label", "Button", "LineEdit", "RichTextLabel", "CheckBox",
			"CheckButton", "OptionButton", "ProgressBar"]:
		t.set_font("font", type_name, _words_medium)

func _style_buttons(t: Theme) -> void:
	t.set_stylebox("normal", "Button", _flat(Color(1, 1, 1, 0.035)))
	t.set_stylebox("hover", "Button", _flat(Color(1, 1, 1, 0.075), Color(BRASS.r, BRASS.g, BRASS.b, 0.55)))
	t.set_stylebox("pressed", "Button", _flat(Color(BRASS.r, BRASS.g, BRASS.b, 0.16), Color(BRASS.r, BRASS.g, BRASS.b, 0.8)))
	t.set_stylebox("disabled", "Button", _flat(Color(1, 1, 1, 0.015), Color(1, 1, 1, 0.04)))
	var focus := _flat(Color(0, 0, 0, 0), Color(BRASS.r, BRASS.g, BRASS.b, 0.9), 6, 1)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", BONE)
	t.set_color("font_focus_color", "Button", BONE)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1, 1))
	t.set_color("font_pressed_color", "Button", BRASS_HI)
	t.set_color("font_disabled_color", "Button", Color(MUTED.r, MUTED.g, MUTED.b, 0.45))
	t.set_font_size("font_size", "Button", 15)

	# Primary action: the only filled brass surface on a screen.
	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", _flat(BRASS, Color(BRASS_HI.r, BRASS_HI.g, BRASS_HI.b, 0.9), 6, 1, Vector4(22, 12, 22, 12)))
	t.set_stylebox("hover", "AccentButton", _flat(BRASS_HI, Color(1, 0.94, 0.80, 1.0), 6, 1, Vector4(22, 12, 22, 12)))
	t.set_stylebox("pressed", "AccentButton", _flat(Color(0.66, 0.52, 0.28), Color(0.72, 0.57, 0.31, 1.0), 6, 1, Vector4(22, 12, 22, 12)))
	t.set_stylebox("disabled", "AccentButton", _flat(Color(0.24, 0.25, 0.25, 0.85)))
	var accent_focus := _flat(Color(0, 0, 0, 0), Color(1, 0.94, 0.80, 0.9), 6, 2)
	accent_focus.draw_center = false
	accent_focus.expand_margin_left = 3
	accent_focus.expand_margin_top = 3
	accent_focus.expand_margin_right = 3
	accent_focus.expand_margin_bottom = 3
	t.set_stylebox("focus", "AccentButton", accent_focus)
	t.set_color("font_color", "AccentButton", ON_ACCENT)
	t.set_color("font_focus_color", "AccentButton", ON_ACCENT)
	t.set_color("font_hover_color", "AccentButton", ON_ACCENT)
	t.set_color("font_pressed_color", "AccentButton", ON_ACCENT)
	t.set_color("font_disabled_color", "AccentButton", Color(0.45, 0.45, 0.45))
	t.set_font("font", "AccentButton", _words_bold)
	t.set_font_size("font_size", "AccentButton", 17)

	# Secondary, low-weight action (quit, back, skip).
	t.set_type_variation("GhostButton", "Button")
	t.set_stylebox("normal", "GhostButton", _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, 0, Vector4(14, 8, 14, 8)))
	t.set_stylebox("hover", "GhostButton", _flat(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.08), 6, 1, Vector4(14, 8, 14, 8)))
	t.set_stylebox("pressed", "GhostButton", _flat(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.1), 6, 1, Vector4(14, 8, 14, 8)))
	t.set_color("font_color", "GhostButton", MUTED)
	t.set_color("font_focus_color", "GhostButton", BONE)
	t.set_color("font_hover_color", "GhostButton", BONE)
	t.set_color("font_pressed_color", "GhostButton", BONE)
	t.set_font_size("font_size", "GhostButton", 14)

func _style_panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", _flat(PANEL_BG, HAIRLINE, 8, 1, Vector4(24, 20, 24, 20)))
	t.set_stylebox("panel", "Panel", _flat(PANEL_BG, HAIRLINE, 8, 1, Vector4(24, 20, 24, 20)))

	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", _flat(Color(SURFACE_2.r, SURFACE_2.g, SURFACE_2.b, 0.92), HAIRLINE, 6, 1, Vector4(18, 14, 18, 14)))

	t.set_type_variation("Chip", "PanelContainer")
	t.set_stylebox("panel", "Chip", _flat(Color(SURFACE.r, SURFACE.g, SURFACE.b, 0.88), HAIRLINE, 4, 1, Vector4(12, 5, 12, 5)))

	t.set_stylebox("panel", "TooltipPanel", _flat(Color(SURFACE.r, SURFACE.g, SURFACE.b, 0.98), HAIRLINE, 4, 1, Vector4(10, 6, 10, 6)))

func _label_variation(t: Theme, type_name: String, font: Font, size: int, color: Color) -> void:
	t.set_type_variation(type_name, "Label")
	t.set_font("font", type_name, font)
	t.set_font_size("font_size", type_name, size)
	t.set_color("font_color", type_name, color)

func _style_labels(t: Theme) -> void:
	t.set_color("font_color", "Label", BONE)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_color("font_color", "RichTextLabel", BONE)

	_label_variation(t, "Display", _words_bold, 44, BONE)
	_label_variation(t, "H1", _words_bold, 26, BONE)
	_label_variation(t, "H2", _words_bold, 17, BONE)
	_label_variation(t, "Micro", _words_medium, 12, Color(0.66, 0.69, 0.72))
	_label_variation(t, "Muted", _words_medium, 13, MUTED)
	_label_variation(t, "Value", _numbers_bold, 30, BONE)
	_label_variation(t, "ValueSmall", _numbers_bold, 18, BONE)
	_label_variation(t, "Mono", _numbers_medium, 14, MUTED)
	_label_variation(t, "MonoSmall", _numbers_medium, 12, Color(0.62, 0.65, 0.68))

func _style_inputs(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", _flat(Color(1, 1, 1, 0.04), HAIRLINE, 4, 1, Vector4(12, 8, 12, 8)))
	var focus := _flat(Color(1, 1, 1, 0.05), Color(BRASS.r, BRASS.g, BRASS.b, 0.7), 4, 1, Vector4(12, 8, 12, 8))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", BONE)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED.r, MUTED.g, MUTED.b, 0.55))
	t.set_color("caret_color", "LineEdit", BRASS)

	t.set_color("font_color", "CheckBox", BONE)
	t.set_color("font_hover_color", "CheckBox", BRASS_HI)
	t.set_color("font_pressed_color", "CheckBox", BRASS)
	t.set_color("font_color", "CheckButton", BONE)
	t.set_color("font_hover_color", "CheckButton", BRASS_HI)
	t.set_font_size("font_size", "CheckBox", 15)
	t.set_font_size("font_size", "CheckButton", 15)

	# The switch IS the control: no card, no row box. Its own hover and focus
	# ring are the only thing that lights up when the pointer reaches it.
	t.set_stylebox("normal", "CheckButton", _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5, 0, Vector4(6, 3, 6, 3)))
	t.set_stylebox("hover", "CheckButton", _flat(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.10), 5, 1, Vector4(6, 3, 6, 3)))
	t.set_stylebox("pressed", "CheckButton", _flat(Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.12), 5, 1, Vector4(6, 3, 6, 3)))
	t.set_stylebox("hover_pressed", "CheckButton", _flat(Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.12), 5, 1, Vector4(6, 3, 6, 3)))
	var switch_focus := _flat(Color(0, 0, 0, 0), Color(BRASS.r, BRASS.g, BRASS.b, 0.9), 5, 1, Vector4(6, 3, 6, 3))
	switch_focus.draw_center = false
	t.set_stylebox("focus", "CheckButton", switch_focus)

func _bar(t: Theme, type_name: String, fill: Color) -> void:
	t.set_type_variation(type_name, "ProgressBar")
	t.set_stylebox("background", type_name, _flat(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 3, 0, Vector4(0, 0, 0, 0)))
	t.set_stylebox("fill", type_name, _flat(fill, Color(0, 0, 0, 0), 3, 0, Vector4(0, 0, 0, 0)))

func _style_bars(t: Theme) -> void:
	t.set_stylebox("background", "ProgressBar", _flat(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 3, 0, Vector4(0, 0, 0, 0)))
	t.set_stylebox("fill", "ProgressBar", _flat(BRASS, Color(0, 0, 0, 0), 3, 0, Vector4(0, 0, 0, 0)))
	t.set_color("font_color", "ProgressBar", BONE)
	t.set_font_size("font_size", "ProgressBar", 12)
	_bar(t, "BrassBar", BRASS)
	_bar(t, "SageBar", SAGE)
	_bar(t, "RustBar", RUST)
	_bar(t, "BoneBar", BONE)

	var track := _flat(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 3, 0, Vector4(0, 3, 0, 3))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", _flat(BRASS, Color(0, 0, 0, 0), 3, 0, Vector4(0, 3, 0, 3)))
	t.set_stylebox("grabber_area_highlight", "HSlider",
		_flat(BRASS_HI, Color(0, 0, 0, 0), 3, 0, Vector4(0, 3, 0, 3)))

	t.set_stylebox("scroll", "VScrollBar", _flat(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 4, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber", "VScrollBar", _flat(Color(1, 1, 1, 0.16), Color(0, 0, 0, 0), 4, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_highlight", "VScrollBar", _flat(Color(1, 1, 1, 0.26), Color(0, 0, 0, 0), 4, 0, Vector4(3, 3, 3, 3)))
	t.set_stylebox("grabber_pressed", "VScrollBar", _flat(BRASS, Color(0, 0, 0, 0), 4, 0, Vector4(3, 3, 3, 3)))
