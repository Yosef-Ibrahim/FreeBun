extends CanvasLayer

signal shop_requested
signal map_requested
signal museum_requested
signal main_menu_requested

@onready var title_label: Label = $Panel/VBox/Title
@onready var subtitle_label: Label = $Panel/VBox/Subtitle
@onready var earned_value: Label = $Panel/VBox/Stats/EarnedRow/Value
@onready var quota_value: Label = $Panel/VBox/Stats/QuotaRow/Value
@onready var wallet_value: Label = $Panel/VBox/Stats/WalletRow/Value
@onready var items_value: Label = $Panel/VBox/Stats/ItemsRow/Value
@onready var shop_button: Button = $Panel/VBox/Buttons/Shop
@onready var map_button: Button = $Panel/VBox/Buttons/Maps
@onready var museum_button: Button = $Panel/VBox/Buttons/Museum
@onready var retry_button: Button = $Panel/VBox/Buttons/Retry
@onready var menu_button: Button = $Panel/VBox/Buttons/MainMenu
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit

func _ready() -> void:
	shop_button.pressed.connect(_on_shop_pressed)
	map_button.pressed.connect(_on_map_pressed)
	museum_button.pressed.connect(_on_museum_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	visible = false

func show_result(earned: int, quota: int, wallet: int, items: int, success: bool) -> void:
	if success:
		title_label.text = "EXTRACTED!"
		title_label.modulate = Color(0.45, 0.95, 0.55)
		subtitle_label.text = "Quota met. Spend the cash or push deeper."
	else:
		title_label.text = "QUOTA FAILED"
		title_label.modulate = Color(1.0, 0.4, 0.4)
		subtitle_label.text = "You didn't reach the quota. Try again."
	shop_button.visible = success
	retry_button.text = "Next Run" if success else "Retry"
	earned_value.text = "$%d" % earned
	quota_value.text = "$%d" % quota
	wallet_value.text = "$%d" % wallet
	items_value.text = "%d" % items
	visible = true

func _on_shop_pressed() -> void:
	Sfx.play("menu", 1.0, -10.0)
	shop_requested.emit()

func _on_map_pressed() -> void:
	Sfx.play("menu", 1.0, -10.0)
	map_requested.emit()

func _on_museum_pressed() -> void:
	Sfx.play("menu", 1.0, -10.0)
	museum_requested.emit()

func _on_retry_pressed() -> void:
	Sfx.play("menu", 1.1, -8.0)
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	visible = false
	main_menu_requested.emit()

func _on_quit_pressed() -> void:
	get_tree().quit()
