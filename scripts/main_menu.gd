extends CanvasLayer

## Title / pre-run menu shown on startup (and via "Main Menu" in Pause / Run End).
## Lets the player choose any map, visit the upgrade shop, or edit settings
## before starting their first run.

signal play_requested
signal maps_requested
signal shop_requested
signal museum_requested
signal hub_requested
signal settings_requested
signal quit_requested

var _last: Dictionary = {}

@onready var main_panel: PanelContainer = $Panel
@onready var help_panel: PanelContainer = $HelpPanel
@onready var info_label: Label = $Panel/VBox/StatusCard/Info
@onready var play_button: Button = $Panel/VBox/Buttons/Play
@onready var maps_button: Button = $Panel/VBox/Buttons/Maps
@onready var shop_button: Button = $Panel/VBox/Buttons/Shop
@onready var museum_button: Button = $Panel/VBox/Buttons/Museum
@onready var hub_button: Button = $Panel/VBox/Buttons/Hub
@onready var settings_button: Button = $Panel/VBox/Buttons/Settings
@onready var help_button: Button = $Panel/VBox/Buttons/Help
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit
@onready var close_help_button: Button = $HelpPanel/VBox/CloseHelp

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var shared_theme := UITheme.shared_theme()
	main_panel.theme = shared_theme
	help_panel.theme = shared_theme
	_build_difficulty_row()
	play_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.1, -8.0)
		play_requested.emit()
	)
	maps_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		maps_requested.emit()
	)
	shop_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		shop_requested.emit()
	)
	museum_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		museum_requested.emit()
	)
	hub_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		hub_requested.emit()
	)
	settings_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		settings_requested.emit()
	)
	help_button.pressed.connect(_on_help_pressed)
	close_help_button.pressed.connect(_on_close_help_pressed)
	_add_replay_tutorial_button()
	quit_button.pressed.connect(func() -> void:
		quit_requested.emit()
	)

func _build_difficulty_row() -> void:
	var box := VBoxContainer.new()
	box.name = "DifficultyBox"
	box.add_theme_constant_override("separation", int(UITheme.CONTROL_GAP / 2))
	var title := Label.new()
	title.text = "DIFFICULTY"
	title.theme_type_variation = "InstrumentCaption"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var selector := UITheme.difficulty_selector(Settings.difficulty, _on_difficulty_picked)
	for control in selector.get_children():
		if control is Button:
			control.theme_type_variation = "InstrumentButton"
	box.add_child(selector)
	$Panel/VBox.add_child(box)
	$Panel/VBox.move_child(box, 3)

func _on_difficulty_picked(index: int) -> void:
	Sfx.play("menu", 1.05, -12.0)
	Settings.difficulty = clampi(index, 0, Difficulty.count() - 1)
	Settings.save()
	if not _last.is_empty():
		open(int(_last["level"]), int(_last["quota"]), int(_last["wallet"]), _last.get("info", {}))

func open(level_index: int, quota: int, wallet: int, info: Dictionary = {}) -> void:
	_last = {"level": level_index, "quota": quota, "wallet": wallet, "info": info}
	var def: Dictionary = Levels.def_at(level_index)
	var progress := ""
	if not info.is_empty():
		progress = "   ·   Runs: %d   ·   Clears: %d   ·   Item types: %d   ·   Total finds: %d" % [
			int(info.get("runs", 0)), int(info.get("wins", 0)),
			int(info.get("types", 0)), int(info.get("finds", 0))]
	info_label.text = "Selected Map: %s (%s)   ·   Difficulty: %s\nQuota: $%d   ·   Wallet: $%d%s" % [
		str(def["name"]), str(def["difficulty"]), Difficulty.name_of(Settings.difficulty),
		quota, wallet, progress
	]
	main_panel.visible = true
	help_panel.visible = false
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play_button.grab_focus()

func close() -> void:
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and help_panel.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_close_help_pressed()

func _add_replay_tutorial_button() -> void:
	var replay := Button.new()
	replay.text = "Replay Tutorial on the Next Run"
	replay.custom_minimum_size = Vector2(0, 38)
	replay.theme_type_variation = "InstrumentButton"
	replay.pressed.connect(func() -> void:
		Settings.tutorial_seen = false
		Settings.save()
		replay.text = "Tutorial will show on the next run"
		Sfx.play("menu", 1.05, -10.0)
	)
	var box := $HelpPanel/VBox
	box.add_child(replay)
	box.move_child(replay, close_help_button.get_index())

func _on_help_pressed() -> void:
	Sfx.play("menu", 1.0, -10.0)
	main_panel.visible = false
	help_panel.visible = true

func _on_close_help_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	help_panel.visible = false
	main_panel.visible = true
