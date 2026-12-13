extends CanvasLayer

signal shop_requested
signal map_requested
signal museum_requested
signal main_menu_requested
signal hub_requested

@onready var kicker: Label = $Panel/VBox/Kicker
@onready var title_label: Label = $Panel/VBox/Title
@onready var subtitle_label: Label = $Panel/VBox/Subtitle
@onready var earned_value: Label = $Panel/VBox/Stats/EarnedRow/Value
@onready var quota_value: Label = $Panel/VBox/Stats/QuotaRow/Value
@onready var wallet_value: Label = $Panel/VBox/Stats/WalletRow/Value
@onready var items_value: Label = $Panel/VBox/Stats/ItemsRow/Value
@onready var museum_value: Label = $Panel/VBox/Stats/MuseumRow/Value
@onready var note_label: Label = $Panel/VBox/Note
@onready var shop_button: Button = $Panel/VBox/Buttons/Shop
@onready var map_button: Button = $Panel/VBox/Buttons/Maps
@onready var museum_button: Button = $Panel/VBox/Buttons/Museum
@onready var hub_button: Button = $Panel/VBox/Buttons/Hub
@onready var retry_button: Button = $Panel/VBox/Buttons/Retry
@onready var menu_button: Button = $Panel/VBox/Buttons/MainMenu
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit

## Guards against double clicks / repeated signals while the screen closes.
var _locked := false

func _ready() -> void:
	UITheme.apply_to($Panel)
	shop_button.pressed.connect(_on_shop_pressed)
	map_button.pressed.connect(_on_map_pressed)
	museum_button.pressed.connect(_on_museum_pressed)
	hub_button.pressed.connect(_on_hub_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	visibility_changed.connect(func() -> void:
		if visible:
			unlock()
	)
	visible = false

## `result` comes from game_manager._end_run(): only real, calculated values.
func show_result(result: Dictionary) -> void:
	_locked = false
	_set_buttons_disabled(false)
	var success := bool(result.get("success", false))
	var difficulty := str(result.get("difficulty", "Standard"))
	var new_exhibits := int(result.get("museum_new", 0))
	var items := int(result.get("items", 0))

	kicker.text = "RUN SUMMARY  ·  %s" % difficulty.to_upper()
	if success:
		title_label.text = "EXTRACTED!"
		title_label.modulate = UITheme.OXIDE_TEAL.lightened(0.5)
		subtitle_label.text = "Quota met. This map is cleared and the next one is waiting."
	else:
		title_label.text = "QUOTA MISSED"
		title_label.modulate = UITheme.FADED_RED.lightened(0.45)
		if items > 0:
			subtitle_label.text = "Not enough value. The %d item%s you reached the pad with still count as museum exhibits." % [
				items, "" if items == 1 else "s"
			]
		else:
			subtitle_label.text = "Not enough value reached the pad. Nothing was added to the museum."

	earned_value.text = "$%d" % int(result.get("earned", 0))
	quota_value.text = "$%d" % int(result.get("quota", 0))
	wallet_value.text = "$%d" % int(result.get("wallet", 0))
	items_value.text = "%d" % items
	museum_value.text = ("+%d new" % new_exhibits) if new_exhibits > 0 else "no new items"
	museum_value.modulate = UITheme.OXIDE_TEAL.lightened(0.5) if new_exhibits > 0 else UITheme.BONE

	var notes: Array[String] = []
	if success:
		notes.append("Saved: money, museum, quota growth and the next map.")
	else:
		notes.append("Kept: museum exhibits. Not kept: money, quota progress, map advance.")
	var next_note := str(result.get("next_note", ""))
	if next_note != "":
		notes.append(next_note)
	note_label.text = "  ".join(notes)

	shop_button.visible = success
	retry_button.text = "Next Run" if success else "Retry"
	visible = true
	retry_button.grab_focus()

## Re-enables the buttons when the screen is shown again (after Shop / Museum).
func unlock() -> void:
	_locked = false
	_set_buttons_disabled(false)

func _set_buttons_disabled(disabled: bool) -> void:
	for button in [shop_button, map_button, museum_button, hub_button, retry_button, menu_button, quit_button]:
		button.disabled = disabled

func _lock() -> bool:
	if _locked:
		return false
	_locked = true
	_set_buttons_disabled(true)
	return true

func _on_shop_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 1.0, -10.0)
	shop_requested.emit()

func _on_map_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 1.0, -10.0)
	map_requested.emit()

func _on_museum_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 1.0, -10.0)
	museum_requested.emit()

func _on_hub_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 1.05, -10.0)
	hub_requested.emit()

func _on_retry_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 1.1, -8.0)
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	if not _lock():
		return
	Sfx.play("menu", 0.95, -10.0)
	visible = false
	main_menu_requested.emit()

func _on_quit_pressed() -> void:
	if not _lock():
		return
	get_tree().quit()
