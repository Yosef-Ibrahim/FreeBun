extends CanvasLayer

## Typed conversation with Bolt or Rusty. Works in the hub and mid-run (the run
## pauses while the box is open, so typing is never punished by a monster).

signal command_submitted(text: String)
signal mic_requested
signal closed

@onready var title_label: Label = $Panel/VBox/Title
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var log_label: RichTextLabel = $Panel/VBox/Log
@onready var mic_status: Label = $Panel/VBox/MicStatus
@onready var input_line: LineEdit = $Panel/VBox/InputRow/Input
@onready var mic_button: Button = $Panel/VBox/InputRow/Mic
@onready var send_button: Button = $Panel/VBox/InputRow/Send
@onready var close_button: Button = $Panel/VBox/Close

var buddy_index := 0
## Plain log kept for debugging and for the headless QA harness.
var lines: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	UITheme.apply_to($Panel)
	send_button.pressed.connect(_submit)
	input_line.text_submitted.connect(func(_text: String) -> void: _submit())
	mic_button.pressed.connect(func() -> void: mic_requested.emit())
	close_button.pressed.connect(_close)
	refresh_voice_state()

func open(index: int, buddy_name: String, intro := "") -> void:
	buddy_index = index
	title_label.text = "TALK TO %s" % buddy_name.to_upper()
	hint_label.text = BuddyDialogue.hint_text()
	refresh_voice_state()
	if intro != "":
		say(buddy_name, intro, index)
	visible = true
	input_line.text = ""
	input_line.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func wait_open(index: int, buddy_name: String, message: String) -> void:
	open(index, buddy_name)
	say("System", message, -1)

func close() -> void:
	_close()

func refresh_voice_state() -> void:
	mic_status.text = Voice.input_status()
	mic_button.visible = not Settings.chat_text_only
	mic_button.disabled = not Settings.voice_input

func say(speaker: String, text: String, index := -1) -> void:
	var color := "#" + UITheme.BONE.to_html(false)
	if index == 0:
		color = "#" + UITheme.SCREEN_CYAN.to_html(false)
	elif index == 1:
		color = "#" + UITheme.AMBER.to_html(false)
	elif index == -1:
		color = "#" + UITheme.MUTED.to_html(false)
	lines.append("%s: %s" % [speaker, text])
	log_label.append_text("[color=%s][b]%s[/b][/color]  %s\n" % [color, speaker, text])
	# The log is a RichTextLabel; append_text keeps it scrolling at the bottom.

func _submit() -> void:
	var text := input_line.text.strip_edges()
	if text.is_empty():
		return
	say("You", text, -1)
	input_line.text = ""
	command_submitted.emit(text)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	visible = false
	closed.emit()
