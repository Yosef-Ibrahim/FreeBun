extends CanvasLayer

## Settings, split into four pages: Audio, Video, Controls, Gameplay.
##
## One page at a time on purpose. Volume is not next to the field of view, and
## the game's own rules (difficulty, hints) are not in the same list as a slider:
## a player looking for a sound option never has to read past a video option.
##
## The rows carry no box. A setting is a label and its control on a plain line;
## the only thing that lights up on hover or focus is the control itself.
##
## The Controls page is where the keys live. Every action can be rebound (press
## the row's key button, then press the key you want) and the actions that used
## to demand a hold can be set to a single press instead.

signal back_requested
signal progress_reset

const PAGES := ["Audio", "Video", "Controls", "Gameplay"]

const PAGE_BLURB := {
	"Audio": "What you hear, and the buddy voice.",
	"Video": "What you see, how much of it, and how much it moves.",
	"Controls": "Every key, and whether an action is a press or a hold.",
	"Gameplay": "How hard the nights are and how much the game helps.",
}

@onready var rows_box: VBoxContainer = $Panel/VBox/Body/Content/Scroll/Pad/Rows
@onready var page_title: Label = $Panel/VBox/Body/Content/PageTitle
@onready var page_blurb: Label = $Panel/VBox/Body/Content/PageBlurb
@onready var page_scroll: ScrollContainer = $Panel/VBox/Body/Content/Scroll
@onready var rail: VBoxContainer = $Panel/VBox/Body/Rail
@onready var defaults_button: Button = $Panel/VBox/Buttons/Defaults
@onready var reset_save_button: Button = $Panel/VBox/Buttons/ResetSave
@onready var back_button: Button = $Panel/VBox/Buttons/Back
@onready var close_button: Button = $Panel/VBox/Header/Close

var page := "Audio"
var _capturing := ""
var _capture_button: Button
var _note_label: Label
var _confirm_reset := false
var _confirm_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for page_name in PAGES:
		var button: Button = rail.get_node(str(page_name))
		button.pressed.connect(_show_page.bind(str(page_name)))
	defaults_button.pressed.connect(_on_defaults_pressed)
	reset_save_button.pressed.connect(_on_reset_save_pressed)
	back_button.pressed.connect(_on_back_pressed)
	close_button.pressed.connect(_on_back_pressed)

func _process(delta: float) -> void:
	if _confirm_reset:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_confirm_reset = false
			reset_save_button.text = "Reset This Case"

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") and _capturing == "":
		get_viewport().set_input_as_handled()
		_on_back_pressed()

## Keys are caught here, not in a row: the next key pressed becomes the bind.
func _input(event: InputEvent) -> void:
	if not visible or _capturing == "":
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_ESCAPE:
		_stop_capture()
		_note("Binding cancelled.")
		return
	if key == KEY_DELETE or key == KEY_BACKSPACE:
		Settings.clear_bind(_capturing)
		_stop_capture()
		_build_page()
		_note("Key cleared.")
		return
	var action := _capturing
	if not Settings.set_bind(action, key):
		var holder := Settings.action_holding(key)
		_note("%s is already %s. Press another key, or Esc to cancel." % [
			Settings.key_text(key), holder.to_lower()])
		return
	_stop_capture()
	_build_page()
	_note("%s is now %s." % [_action_label(action), Settings.key_text(key)])
	Sfx.play("ui_select", 1.0, -10.0)

func open() -> void:
	_confirm_reset = false
	reset_save_button.text = "Reset This Case"
	_stop_capture()
	_build_page()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(rail.get_node(page) as Button).grab_focus()

func close() -> void:
	_stop_capture()
	visible = false

func _show_page(name: String) -> void:
	if not PAGES.has(name):
		return
	Sfx.play("ui_click", 1.0, -12.0)
	page = name
	_stop_capture()
	_build_page()
	page_scroll.scroll_vertical = 0
	(rail.get_node(name) as Button).grab_focus()

# ------------------------------------------------------------------ pages

func _build_page() -> void:
	for child in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()
	_note_label = null
	page_title.text = page.to_upper()
	page_blurb.text = str(PAGE_BLURB.get(page, ""))
	for page_name in PAGES:
		var button: Button = rail.get_node(str(page_name))
		var active: bool = str(page_name) == page
		button.add_theme_color_override("font_color",
			UITheme.BRASS_HI if active else UITheme.MUTED)
		button.add_theme_color_override("font_hover_color", UITheme.BONE)
		button.add_theme_color_override("font_pressed_color", UITheme.BRASS_HI)
		button.add_theme_stylebox_override("normal", _rail_style(active))
	match page:
		"Audio":
			_build_audio()
		"Video":
			_build_video()
		"Controls":
			_build_controls()
		"Gameplay":
			_build_gameplay()
	_add_note_line()

## The page you are on reads as the page you are on, without a second box
## around every row inside it.
func _rail_style(active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UITheme.BRASS.r, UITheme.BRASS.g, UITheme.BRASS.b, 0.10) if active \
		else Color(1, 1, 1, 0.02)
	style.border_width_left = 3 if active else 0
	style.border_color = UITheme.BRASS if active else Color(0, 0, 0, 0)
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 5
	style.content_margin_left = 14
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _build_audio() -> void:
	_add_section("LEVELS")
	_add_slider("master_volume", "Master Volume", 0.0, 1.0, 0.05, _pct)
	_add_slider("music_volume", "Music Volume", 0.0, 1.0, 0.05, _pct)
	_add_slider("sfx_volume", "Sound Effects", 0.0, 1.0, 0.05, _pct)
	_add_slider("ambient_volume", "Room Tone", 0.0, 1.0, 0.05, _pct)

	_add_section("BUDDY VOICE")
	_add_slider("voice_volume", "Voice Volume", 0.0, 1.0, 0.05, _pct)
	_add_toggle("voice_replies", "Spoken buddy replies")
	_add_toggle("voice_input", "Microphone button in buddy chat")
	_add_toggle("chat_text_only", "Text chat only (hide the microphone)")
	var row := _row("Test the buddy voice")
	var test := Button.new()
	test.text = "Play a line"
	test.custom_minimum_size = Vector2(150, 34)
	test.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		Voice.preview()
	)
	row.add_child(test)
	rows_box.add_child(row)
	_add_hint("Voice replies use the operating system's built-in speech. Nothing is recorded or uploaded. "
		+ Voice.input_status())

func _build_video() -> void:
	_add_section("PICTURE")
	_add_slider("fov", "Field of View", 60.0, 105.0, 1.0,
		func(v: float) -> String: return "%d deg" % int(round(v)))
	_add_toggle("fullscreen", "Fullscreen")
	_add_toggle("vsync", "VSync")
	_add_slider("ui_scale", "Menu & HUD Scale", 0.8, 1.15, 0.05, _pct)

	_add_section("MOTION")
	_add_toggle("head_bob", "Head & hand bobbing")
	_add_toggle("screen_shake", "Screen shake")
	_add_toggle("reduced_motion", "Reduced motion (no bob or shake)")

	_add_section("READING THE SCREEN")
	_add_toggle("subtitles", "Buddy & radio subtitles")
	_add_slider("subtitle_size", "Subtitle size", 14.0, 30.0, 1.0,
		func(v: float) -> String: return "%d px" % int(round(v)))
	_add_toggle("show_fps", "Show the frame counter")

func _build_controls() -> void:
	_add_section("LOOK")
	_add_slider("mouse_sensitivity", "Mouse sensitivity", 0.0005, 0.006, 0.00025,
		func(v: float) -> String: return "%.2fx" % (v / 0.002))
	_add_toggle("invert_y", "Invert the Y axis")

	for group in Settings.BIND_GROUPS:
		_add_section(str(group["title"]))
		for entry in group["rows"]:
			_add_bind_row(entry)

	var row := _row("Keys")
	var reset := Button.new()
	reset.text = "Reset all keys"
	reset.custom_minimum_size = Vector2(170, 34)
	reset.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.95, -10.0)
		Settings.reset_binds()
		_build_page()
		_note("Every key is back to its default, and sprint and crouch are a single press.")
	)
	row.add_child(reset)
	rows_box.add_child(row)
	_add_hint("Press a key row, then press the key you want. Esc cancels, Delete clears it. "
		+ "An action set to Press reacts to one tap; Hold keeps it down while you hold the key.")

func _build_gameplay() -> void:
	_add_section("DIFFICULTY")
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var blurb := Label.new()
	blurb.add_theme_font_size_override("font_size", 13)
	blurb.add_theme_color_override("font_color", UITheme.MUTED)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.text = Difficulty.blurb_of(Settings.difficulty)
	row.add_child(blurb)
	row.add_child(UITheme.difficulty_selector(Settings.difficulty, func(index: int) -> void:
		Settings.difficulty = clampi(index, 0, Difficulty.count() - 1)
		Settings.save()
		blurb.text = Difficulty.blurb_of(Settings.difficulty)
		Sfx.play("ui_click", 1.05, -12.0)
	))
	rows_box.add_child(row)
	_add_hint("Difficulty applies to the next run you start.")

	_add_section("HELP")
	_add_toggle("adaptive_assist", "Help mode: a little extra time after two failures")
	_add_toggle("show_hints", "Controls & objective hints")

# ------------------------------------------------------------------ rows

func _row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text = label_text
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", UITheme.BONE)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.custom_minimum_size = Vector2(120, 0)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_lbl)
	return row

func _add_section(title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UITheme.BRASS)
	rows_box.add_child(lbl)

func _add_hint(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UITheme.DIM)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows_box.add_child(lbl)

## The one line that answers what just happened (a rebind, a taken key).
func _add_note_line() -> void:
	_note_label = Label.new()
	_note_label.add_theme_font_size_override("font_size", 13)
	_note_label.add_theme_color_override("font_color", UITheme.BRASS_HI)
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows_box.add_child(_note_label)

func _note(text: String) -> void:
	if _note_label != null and is_instance_valid(_note_label):
		_note_label.text = text

func _pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))

func _add_slider(key: String, label_text: String, min_v: float, max_v: float, step_v: float, fmt: Callable) -> void:
	var row := _row(label_text)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(140, 22)
	slider.value = float(Settings.get(key))
	row.add_child(slider)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 14)
	val_lbl.add_theme_color_override("font_color", UITheme.BRASS_HI)
	val_lbl.text = fmt.call(float(Settings.get(key)))
	row.add_child(val_lbl)
	slider.value_changed.connect(func(v: float) -> void:
		Settings.set(key, v)
		val_lbl.text = fmt.call(v)
		Settings.save()
		Settings.apply_all()
	)
	rows_box.add_child(row)

## A toggle is the switch and nothing else: the row it sits on is invisible.
func _add_toggle(key: String, label_text: String) -> void:
	var row := _row(label_text)
	var btn := CheckButton.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL
	btn.button_pressed = bool(Settings.get(key))
	btn.custom_minimum_size = Vector2(52, 30)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.toggled.connect(func(on: bool) -> void:
		Settings.set(key, on)
		Settings.save()
		Settings.apply_all()
		Sfx.play("ui_click", 1.05 if on else 0.9, -12.0)
	)
	row.add_child(btn)
	rows_box.add_child(row)

## One action: its key, and for the actions that can be either, Press or Hold.
func _add_bind_row(entry: Dictionary) -> void:
	var action := str(entry["action"])
	var row := _row(str(entry["label"]))

	if bool(entry.get("mode", false)):
		var modes := HBoxContainer.new()
		modes.add_theme_constant_override("separation", 4)
		var group := ButtonGroup.new()
		for mode in ["toggle", "hold"]:
			var b := Button.new()
			b.text = "Press" if mode == "toggle" else "Hold"
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = Settings.mode_of(action) == mode
			b.custom_minimum_size = Vector2(66, 30)
			b.add_theme_font_size_override("font_size", 13)
			b.pressed.connect(func() -> void:
				Sfx.play("ui_click", 1.05, -12.0)
				Settings.set_mode(action, mode)
			)
			modes.add_child(b)
		row.add_child(modes)

	var key_button := Button.new()
	key_button.custom_minimum_size = Vector2(132, 30)
	key_button.add_theme_font_size_override("font_size", 14)
	key_button.text = Settings.key_text(Settings.key_of(action))
	key_button.pressed.connect(func() -> void: _begin_capture(action, key_button))
	row.add_child(key_button)
	rows_box.add_child(row)

func _begin_capture(action: String, button: Button) -> void:
	_stop_capture()
	_capturing = action
	_capture_button = button
	button.text = "Press a key..."
	Sfx.play("ui_click", 1.0, -12.0)
	_note("Listening for the new key for %s." % _action_label(action))

func _stop_capture() -> void:
	if _capture_button != null and is_instance_valid(_capture_button):
		_capture_button.text = Settings.key_text(Settings.key_of(_capturing)) if _capturing != "" else _capture_button.text
	_capturing = ""
	_capture_button = null

func _action_label(action: String) -> String:
	for group in Settings.BIND_GROUPS:
		for row in group["rows"]:
			if str(row["action"]) == action:
				return str(row["label"])
	return action

# ------------------------------------------------------------------ buttons

func _on_defaults_pressed() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	Settings.reset_defaults()
	_build_page()
	_note("Every setting is back to its default.")

func _on_reset_save_pressed() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_confirm_timer = 3.5
		reset_save_button.text = "Click Again to Confirm!"
		Sfx.play("alert", 1.0, -10.0)
		return
	_confirm_reset = false
	reset_save_button.text = "Case Reset!"
	Settings.reset_save_progress()
	Sfx.play("break", 0.9, -10.0)
	progress_reset.emit()

func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	close()
	back_requested.emit()
