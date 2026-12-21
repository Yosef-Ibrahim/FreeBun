extends CanvasLayer

## Esc pause menu: resume, restart, full settings, main menu, quit.
##
## No map picker here: a night is chosen when a game starts, not in the middle
## of one.

signal resume_requested
signal restart_requested
signal settings_requested
signal main_menu_requested
signal quit_requested
signal about_requested

var can_open := true
var is_open := false

@onready var resume_button: Button = $Panel/VBox/Buttons/Resume
@onready var restart_button: Button = $Panel/VBox/Buttons/Restart
@onready var settings_button: Button = $Panel/VBox/Buttons/Settings
@onready var main_menu_button: Button = $Panel/VBox/Buttons/MainMenu
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit
@onready var music_slider: HSlider = $Panel/VBox/Settings/MusicRow/Slider
@onready var sfx_slider: HSlider = $Panel/VBox/Settings/SfxRow/Slider
## The quiet build line at the foot: version, and the way to the About page.
@onready var build_stamp: Button = $Panel/VBox/BuildStamp

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	build_stamp.text = BuildInfo.stamp()
	build_stamp.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.0, -12.0)
		about_requested.emit()
	)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if is_open:
		_on_resume_pressed()
		get_viewport().set_input_as_handled()
	elif can_open and not get_tree().paused:
		open()
		get_viewport().set_input_as_handled()

func open() -> void:
	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_sliders()
	Sfx.play("ui_click", 1.0, -10.0)

func close() -> void:
	is_open = false
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_sliders() -> void:
	music_slider.set_value_no_signal(Settings.music_volume)
	sfx_slider.set_value_no_signal(Settings.sfx_volume)

func _on_resume_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	close()
	resume_requested.emit()

func _on_restart_pressed() -> void:
	Sfx.play("ui_click", 1.05, -10.0)
	close()
	restart_requested.emit()

func _on_settings_pressed() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	settings_requested.emit()

func _on_main_menu_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	is_open = false
	visible = false
	main_menu_requested.emit()

func _on_quit_pressed() -> void:
	quit_requested.emit()

func _on_music_changed(value: float) -> void:
	Settings.music_volume = clampf(value, 0.0, 1.0)
	Settings.save()
	Settings.apply_all()

func _on_sfx_changed(value: float) -> void:
	Settings.sfx_volume = clampf(value, 0.0, 1.0)
	Settings.save()
	Settings.apply_all()
