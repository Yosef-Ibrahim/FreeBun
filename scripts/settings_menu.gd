extends CanvasLayer

## Full game settings screen (Audio, Controls, Display & Camera, Gameplay).
## Accessible from both MainMenu and PauseMenu.

signal back_requested
signal progress_reset

@onready var rows_box: VBoxContainer = $Panel/VBox/Scroll/Rows
@onready var defaults_button: Button = $Panel/VBox/Buttons/Defaults
@onready var reset_save_button: Button = $Panel/VBox/Buttons/ResetSave
@onready var back_button: Button = $Panel/VBox/Buttons/Back

var _controls: Dictionary = {}
var _confirm_reset := false
var _confirm_timer := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	defaults_button.pressed.connect(_on_defaults_pressed)
	reset_save_button.pressed.connect(_on_reset_save_pressed)
	back_button.pressed.connect(_on_back_pressed)

func _process(delta: float) -> void:
	if _confirm_reset:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_confirm_reset = false
			reset_save_button.text = "Reset Save Data"

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func open() -> void:
	_confirm_reset = false
	reset_save_button.text = "Reset Save Data"
	_sync_from_settings()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false

func _build_ui() -> void:
	_add_section("GAMEPLAY")
	_add_difficulty()
	_add_toggle("adaptive_assist", "Help Mode: tiny next-run assistance after 2 failures")
	_add_toggle("show_hints", "Controls & Objective Hints")

	_add_section("CONTROLS")
	_add_slider("mouse_sensitivity", "Mouse Sensitivity", 0.0005, 0.006, 0.00025, func(v: float) -> String: return "%.2fx" % (v / 0.002))
	_add_toggle("invert_y", "Invert Y-Axis")
	_add_toggle("sprint_toggle", "Toggle Sprint (instead of Hold)")

	_add_section("AUDIO")
	_add_slider("master_volume", "Master Volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_add_slider("music_volume", "Music Volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_add_slider("sfx_volume", "SFX Volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_add_slider("ambient_volume", "Ambience Volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))

	_add_section("VOICE & BUDDY CHAT")
	_add_toggle("voice_replies", "Spoken buddy replies (offline system voice)")
	_add_slider("voice_volume", "Voice Volume", 0.0, 1.0, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_add_toggle("voice_input", "Microphone button in buddy chat (push-to-talk)")
	_add_toggle("chat_text_only", "Text chat only (hide the microphone button)")
	_add_voice_note()

	_add_section("VIDEO")
	_add_slider("fov", "Field of View (FOV)", 60.0, 105.0, 1.0, func(v: float) -> String: return "%d deg" % int(round(v)))
	_add_toggle("fullscreen", "Fullscreen Window")
	_add_toggle("vsync", "VSync")
	_add_toggle("head_bob", "Head & Hand Bobbing")
	_add_toggle("screen_shake", "Screen Shake")

	_add_section("ACCESSIBILITY & HUD")
	_add_toggle("subtitles", "Buddy & Radio Subtitles")
	_add_slider("subtitle_size", "Subtitle Text Size", 14.0, 30.0, 1.0,
		func(v: float) -> String: return "%d px" % int(round(v)))
	_add_slider("ui_scale", "UI Scale", 0.8, 1.15, 0.05,
		func(v: float) -> String: return "%d%%" % int(round(v * 100.0)))
	_add_toggle("reduced_motion", "Reduced Motion (no bob / shake)")
	_add_toggle("show_fps", "Show FPS Counter")

func _add_difficulty() -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Difficulty (applies to the next run you start)"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.88, 0.91, 0.96))
	row.add_child(title)
	var blurb := Label.new()
	blurb.add_theme_font_size_override("font_size", 13)
	blurb.add_theme_color_override("font_color", Color(0.66, 0.72, 0.82))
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
	_controls["difficulty"] = {"type": "custom"}

func _add_voice_note() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var note := Label.new()
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.74, 0.68, 0.55))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Voice replies use the operating system's built-in speech. Nothing is recorded or uploaded. " \
		+ Voice.input_status()
	box.add_child(note)
	var test := Button.new()
	test.text = "Test Buddy Voice"
	test.custom_minimum_size = Vector2(180, 34)
	test.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		Voice.preview()
		note.text = "Voice replies use the operating system's built-in speech. Nothing is recorded or uploaded. " \
			+ Voice.input_status()
	)
	box.add_child(test)
	rows_box.add_child(box)

func _add_section(title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	rows_box.add_child(lbl)

func _add_slider(key: String, label_text: String, min_v: float, max_v: float, step_v: float, fmt: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var name_lbl := Label.new()
	name_lbl.custom_minimum_size = Vector2(240, 0)
	name_lbl.text = label_text
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color(0.88, 0.91, 0.96))
	row.add_child(name_lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0, 24)
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(84, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 15)
	val_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	row.add_child(val_lbl)

	slider.value_changed.connect(func(v: float) -> void:
		Settings.set(key, v)
		val_lbl.text = fmt.call(v)
		Settings.save()
		Settings.apply_all()
	)
	rows_box.add_child(row)
	_controls[key] = {"type": "slider", "node": slider, "label": val_lbl, "fmt": fmt}

func _add_toggle(key: String, label_text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text = label_text
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color(0.88, 0.91, 0.96))
	row.add_child(name_lbl)

	var btn := CheckButton.new()
	btn.toggled.connect(func(on: bool) -> void:
		Settings.set(key, on)
		Settings.save()
		Settings.apply_all()
		Sfx.play("ui_click", 1.05 if on else 0.9, -12.0)
	)
	row.add_child(btn)
	rows_box.add_child(row)
	_controls[key] = {"type": "toggle", "node": btn}

func _sync_from_settings() -> void:
	for key in _controls:
		var entry: Dictionary = _controls[key]
		var val = Settings.get(key)
		if entry["type"] == "slider":
			var slider: HSlider = entry["node"]
			var val_lbl: Label = entry["label"]
			var fmt: Callable = entry["fmt"]
			slider.set_value_no_signal(float(val))
			val_lbl.text = fmt.call(float(val))
		elif entry["type"] == "toggle":
			var btn: CheckButton = entry["node"]
			btn.set_pressed_no_signal(bool(val))

func _on_defaults_pressed() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	Settings.reset_defaults()
	_sync_from_settings()
	_rebuild_if_needed()

## Difficulty uses custom buttons, so a defaults reset rebuilds the whole list.
func _rebuild_if_needed() -> void:
	for key in ["difficulty"]:
		if _controls.has(key):
			_controls.erase(key)
			for child in rows_box.get_children():
				rows_box.remove_child(child)
				child.queue_free()
			_controls.clear()
			_build_ui()
			_sync_from_settings()
			return

func _on_reset_save_pressed() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_confirm_timer = 3.5
		reset_save_button.text = "Click Again to Confirm!"
		Sfx.play("alert", 1.0, -10.0)
		return
	_confirm_reset = false
	reset_save_button.text = "Progress Reset!"
	Settings.reset_save_progress()
	Sfx.play("break", 0.9, -10.0)
	progress_reset.emit()

func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	close()
	back_requested.emit()
