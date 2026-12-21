extends CanvasLayer

## Title menu shown on startup (and via "Main Menu" in Pause / Run End).
## Start Game opens the case screen, which is where a game actually begins:
## picking a map is not something this screen does any more.

signal play_requested
signal shop_requested
signal museum_requested
signal hub_requested
signal settings_requested
signal quit_requested
signal about_requested
## The opening story, asked for on purpose from the help sheet.
signal story_requested

var _last: Dictionary = {}
## The footer hint as authored, restored every time the menu reopens.
var _default_hint := ""

@onready var main_panel: PanelContainer = $Panel
@onready var help_panel: PanelContainer = $HelpPanel
@onready var map_name: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/MapRow/MapName
@onready var map_meta: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/MapMeta
@onready var diff_chip: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/MapRow/DiffChip
@onready var quota_value: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/StatsRow/QuotaBox/Quota
@onready var wallet_value: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/StatsRow/WalletBox/Wallet
@onready var record_value: Label = $Panel/Margin/Root/Body/Left/StatusCard/VBox/StatsRow/RecordBox/Record
@onready var play_button: Button = $Panel/Margin/Root/Body/Left/Play
@onready var shop_button: Button = $Panel/Margin/Root/Body/Right/Actions/Shop
@onready var museum_button: Button = $Panel/Margin/Root/Body/Right/Actions/Museum
@onready var hub_button: Button = $Panel/Margin/Root/Body/Right/Actions/Hub
@onready var hint_label: Label = $Panel/Margin/Root/Footer/Hint
@onready var tonight_label: Label = $Panel/Margin/Root/Body/Left/TonightLabel
@onready var settings_button: Button = $Panel/Margin/Root/Body/Right/Actions/Settings
@onready var help_button: Button = $Panel/Margin/Root/Body/Right/Actions/Help
@onready var quit_button: Button = $Panel/Margin/Root/Body/Right/Quit
@onready var about_button: Button = $Panel/Margin/Root/Body/Right/Actions/About
## The quiet line under the menu: this build's version, commit and date.
@onready var build_label: Label = $Panel/Margin/Root/Footer/Build
@onready var close_help_button: Button = $HelpPanel/Margin/VBox/Footer/CloseHelp
## The help sheet's footer: the two extra buttons are added here at runtime, so
## nothing a player reads can ever end up under a button.
@onready var help_footer: HBoxContainer = $HelpPanel/Margin/VBox/Footer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_default_hint = hint_label.text
	_build_difficulty_row()
	play_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.1, -8.0)
		play_requested.emit()
	)
	shop_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		shop_requested.emit()
	)
	museum_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		museum_requested.emit()
	)
	hub_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		hub_requested.emit()
	)
	settings_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -10.0)
		settings_requested.emit()
	)
	help_button.pressed.connect(_on_help_pressed)
	close_help_button.pressed.connect(_on_close_help_pressed)
	_add_replay_tutorial_button()
	_add_story_button()
	quit_button.pressed.connect(func() -> void:
		quit_requested.emit()
	)
	about_button.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -12.0)
		about_requested.emit()
	)
	build_label.text = BuildInfo.stamp()
	build_label.tooltip_text = "Product key %s - on the About page" % BuildInfo.key()

func _build_difficulty_row() -> void:
	var row := $Panel/Margin/Root/Header/DiffBox/DifficultyRow
	row.add_child(UITheme.difficulty_selector(Settings.difficulty, _on_difficulty_picked))

func _on_difficulty_picked(index: int) -> void:
	Sfx.play("ui_click", 1.05, -12.0)
	Settings.difficulty = clampi(index, 0, Difficulty.count() - 1)
	Settings.save()
	if not _last.is_empty():
		open(int(_last["level"]), int(_last["quota"]), int(_last["wallet"]), _last.get("info", {}))

func open(level_index: int, quota: int, wallet: int, info: Dictionary = {}) -> void:
	_last = {"level": level_index, "quota": quota, "wallet": wallet, "info": info}
	var def: Dictionary = Levels.def_at(level_index)
	var runs := 0
	var wins := 0
	var types := 0
	var finds := 0
	if not info.is_empty():
		runs = int(info.get("runs", 0))
		wins = int(info.get("wins", 0))
		types = int(info.get("types", 0))
		finds = int(info.get("finds", 0))
	map_name.text = str(def["name"])
	map_meta.text = "%s  ·  %s difficulty" % [
		str(def["difficulty"]), Difficulty.name_of(Settings.difficulty).to_lower()]
	diff_chip.text = Difficulty.name_of(Settings.difficulty).to_upper()
	quota_value.text = _money(quota)
	wallet_value.text = _money(wallet)
	record_value.text = "%d runs · %d clears · %d finds" % [runs, wins, finds]
	# Tonight's twist is drawn before the run, in the game's own voice: the player
	# knows what they are walking into when they press Play.
	var tonight := str(info.get("tonight", ""))
	var tonight_id := str(info.get("tonight_id", ""))
	if tonight_id == "" or tonight_id == "clear":
		tonight_label.text = "TONIGHT'S RUN  ·  QUIET NIGHT"
		tonight_label.tooltip_text = "Nothing extra in the building tonight."
	else:
		tonight_label.text = "TONIGHT'S RUN  ·  %s" % tonight.to_upper()
		tonight_label.tooltip_text = str(info.get("tonight_line", ""))
		tonight_label.add_theme_color_override("font_color", UITheme.BRASS_HI)
	hint_label.text = _default_hint
	record_value.tooltip_text = "%d loot types collected" % types
	main_panel.visible = true
	help_panel.visible = false
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play_button.grab_focus()

func close() -> void:
	visible = false

## Says why the endless door will not open, in the footer where hints live.
func show_locked_note(text: String) -> void:
	hint_label.text = text

## 1240 -> "$1,240". Every money figure in the UI goes through this.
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

func _unhandled_input(event: InputEvent) -> void:
	if visible and help_panel.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_close_help_pressed()

func _add_replay_tutorial_button() -> void:
	var replay := Button.new()
	replay.text = "Replay Tutorial on the Next Run"
	replay.theme_type_variation = "GhostButton"
	replay.custom_minimum_size = Vector2(0, 40)
	replay.add_theme_font_size_override("font_size", 14)
	replay.pressed.connect(func() -> void:
		Settings.tutorial_seen = false
		Settings.save()
		replay.text = "Tutorial will show on the next run"
		Sfx.play("ui_click", 1.05, -10.0)
	)
	var box := help_footer
	box.add_child(replay)
	box.move_child(replay, close_help_button.get_index())

func _on_help_pressed() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	main_panel.visible = false
	help_panel.visible = true

## The opening is replayable on purpose, from the same sheet that explains the
## game, so the reason the player is here is never only in their memory.
func _add_story_button() -> void:
	var watch := Button.new()
	watch.text = "Watch the Opening Again"
	watch.theme_type_variation = "GhostButton"
	watch.custom_minimum_size = Vector2(0, 40)
	watch.add_theme_font_size_override("font_size", 14)
	watch.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.05, -10.0)
		help_panel.visible = false
		main_panel.visible = true
		story_requested.emit()
	)
	var box := help_footer
	box.add_child(watch)
	box.move_child(watch, close_help_button.get_index())

func _on_close_help_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	help_panel.visible = false
	main_panel.visible = true
