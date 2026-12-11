extends CanvasLayer

## Title / pre-run menu shown on startup (and via "Main Menu" in Pause / Run End).
## Lets the player choose any map, visit the upgrade shop, or edit settings
## before starting their first run.

signal play_requested
signal maps_requested
signal shop_requested
signal museum_requested
signal settings_requested
signal quit_requested

@onready var main_panel: PanelContainer = $Panel
@onready var help_panel: PanelContainer = $HelpPanel
@onready var info_label: Label = $Panel/VBox/StatusCard/Info
@onready var play_button: Button = $Panel/VBox/Buttons/Play
@onready var maps_button: Button = $Panel/VBox/Buttons/Maps
@onready var shop_button: Button = $Panel/VBox/Buttons/Shop
@onready var museum_button: Button = $Panel/VBox/Buttons/Museum
@onready var settings_button: Button = $Panel/VBox/Buttons/Settings
@onready var help_button: Button = $Panel/VBox/Buttons/Help
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit
@onready var close_help_button: Button = $HelpPanel/VBox/CloseHelp

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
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
	settings_button.pressed.connect(func() -> void:
		Sfx.play("menu", 1.0, -10.0)
		settings_requested.emit()
	)
	help_button.pressed.connect(_on_help_pressed)
	close_help_button.pressed.connect(_on_close_help_pressed)
	quit_button.pressed.connect(func() -> void:
		quit_requested.emit()
	)

func open(level_index: int, quota: int, wallet: int) -> void:
	var def: Dictionary = Levels.def_at(level_index)
	info_label.text = "Selected Map: %s (%s)\nQuota: $%d   ·   Wallet: $%d" % [
		str(def["name"]), str(def["difficulty"]), quota, wallet
	]
	main_panel.visible = true
	help_panel.visible = false
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and help_panel.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_close_help_pressed()

func _on_help_pressed() -> void:
	Sfx.play("menu", 1.0, -10.0)
	main_panel.visible = false
	help_panel.visible = true

func _on_close_help_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	help_panel.visible = false
	main_panel.visible = true
