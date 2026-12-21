extends CanvasLayer

## The About sheet: what this build is, in words and in two identifiers.
##
## Reachable from the title menu and from the pause menu, so the version and the
## product key can be read back from anywhere without leaving what you were
## doing. The key is copyable here; the version is the quiet line under it.

signal back_requested

@onready var rows: VBoxContainer = $Panel/VBox/Rows
@onready var copy_button: Button = $Panel/VBox/Footer/CopyKey
@onready var close_button: Button = $Panel/VBox/Footer/Close

func _ready() -> void:
	visible = false
	close_button.pressed.connect(_on_close_pressed)
	copy_button.pressed.connect(_on_copy_pressed)
	_build_rows()

func _build_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	_row("VERSION", BuildInfo.stamp(), Color(0.906, 0.890, 0.855))
	_row("PRODUCT KEY", BuildInfo.key(), Color(0.878, 0.737, 0.486))
	_row("ENGINE", "Godot %s  ·  GL Compatibility" % BuildInfo.ENGINE, Color(0.72, 0.76, 0.82))
	if BuildInfo.is_dev():
		_row("BUILD", "Run from source, not an export", Color(0.72, 0.76, 0.82))

func _row(caption: String, value: String, color: Color) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var name_label := Label.new()
	name_label.text = caption
	name_label.theme_type_variation = "Micro"
	name_label.custom_minimum_size = Vector2(150, 0)
	line.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.theme_type_variation = "Mono"
	value_label.add_theme_color_override("font_color", color)
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(value_label)
	rows.add_child(line)

func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("ui_click", 1.0, -12.0)
	close_button.grab_focus()

func close() -> void:
	visible = false

func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(BuildInfo.key())
	Sfx.play("ui_click", 1.05, -12.0)
	copy_button.text = "Copied"
	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(copy_button):
		copy_button.text = "Copy Key"

func _on_close_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	visible = false
	back_requested.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
