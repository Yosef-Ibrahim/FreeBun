extends CanvasLayer

## The first night's controls, on screen at the moment each one matters.
##
## One prompt at a time, as the key itself: W A S D until the player walks, the
## mouse until they look, E until they pick something up, and so on. A prompt
## leaves the instant its action is done, the whole strip leaves when the last
## one is, and a profile that has done them all never sees it again.
##
## It never blocks anything: the strip sits under the crosshair, takes no input
## and pauses nothing. The keys it prints are the player's own binds, so a
## rebound control teaches the key they will actually press. It speaks the HUD's
## language - English - because it sits in the HUD; the hint cards are the
## bilingual ones and stay that way.

signal all_done

const ROWS := [
	{"id": "move", "keys": ["move_forward", "move_left", "move_back", "move_right"],
		"line": "Move"},
	{"id": "look", "keys": ["mouse"], "line": "Look around"},
	{"id": "grab", "keys": ["grab"], "line": "Pick up"},
	{"id": "lamp", "keys": ["flashlight"], "line": "Lamp"},
	{"id": "crouch", "keys": ["crouch"], "line": "Crouch"},
]

const CHIP_SECONDS := 0.45

var host
var _index := 0
var _holding := 0.0
var _done := false
var _looked := false
var _lamp_at_start := true
var _crouch_at_start := false

@onready var panel: PanelContainer = $Panel
@onready var chips: HBoxContainer = $Panel/Margin/Row/Chips
@onready var line: Label = $Panel/Margin/Row/Line

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_color_override("font_color", Color(UITheme.BONE.r, UITheme.BONE.g, UITheme.BONE.b, 0.92))
	line.add_theme_font_size_override("font_size", 14)

## Called once when the run starts, with the game manager as host.
func begin(manager) -> void:
	host = manager
	var player = _player()
	if player != null:
		_lamp_at_start = bool(player.get("flashlight_on"))
		_crouch_at_start = bool(player.get("crouching"))
	_show_current()

func is_active() -> bool:
	return panel.visible and not _done

func current_id() -> String:
	if _done or _index >= ROWS.size():
		return ""
	return str(ROWS[_index]["id"])

func _player():
	if host == null or not is_instance_valid(host):
		return null
	var player = host.get("player")
	return player if player != null and is_instance_valid(player) else null

func _process(delta: float) -> void:
	if _done or not panel.visible:
		return
	var player = _player()
	if player == null:
		return
	_holding += delta
	if _holding < CHIP_SECONDS:
		return
	if _current_done(player):
		_index += 1
		_holding = 0.0
		if _index >= ROWS.size():
			_finish()
		else:
			_show_current()

## The one test per prompt: the player did the thing, in their own game state.
func _current_done(player) -> bool:
	match current_id():
		"move":
			var flat := Vector2(player.velocity.x, player.velocity.z).length()
			return flat > 0.6
		"look":
			return _looked
		"grab":
			var grabber = player.get("grabber")
			return grabber != null and grabber.get("held") != null
		"lamp":
			return bool(player.get("flashlight_on")) != _lamp_at_start
		"crouch":
			return bool(player.get("crouching")) != _crouch_at_start
	return true

func _show_current() -> void:
	if _index >= ROWS.size():
		_finish()
		return
	var row: Dictionary = ROWS[_index]
	for node in chips.get_children():
		node.queue_free()
	for action in row["keys"]:
		chips.add_child(_chip(str(action)))
	line.text = str(row["line"])
	panel.visible = true
	panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.25)

## A key cap: the player's own bind for the action, or the word MOUSE.
func _chip(action: String) -> Control:
	var cap := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.13, 0.92)
	style.border_color = Color(UITheme.BRASS.r, UITheme.BRASS.g, UITheme.BRASS.b, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	cap.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = _key_text(action)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", UITheme.BONE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(label)
	return cap

func _key_text(action: String) -> String:
	if action == "mouse":
		return "MOUSE"
	if action == "crouch" and Settings.key_of(action) == 0:
		return "CTRL"
	var code := Settings.key_of(action)
	if code == 0:
		return action.to_upper()
	return OS.get_keycode_string(code).to_upper()

func _finish() -> void:
	_done = true
	panel.visible = false
	OnboardingState.mark_keys_done()
	all_done.emit()

func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseMotion:
		_looked = true
