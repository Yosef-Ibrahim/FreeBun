extends CanvasLayer

@onready var title_label: Label = $Panel/VBox/Title
@onready var subtitle_label: Label = $Panel/VBox/Subtitle
@onready var earned_value: Label = $Panel/VBox/Stats/EarnedRow/Value
@onready var quota_value: Label = $Panel/VBox/Stats/QuotaRow/Value
@onready var wallet_value: Label = $Panel/VBox/Stats/WalletRow/Value
@onready var items_value: Label = $Panel/VBox/Stats/ItemsRow/Value
@onready var retry_button: Button = $Panel/VBox/Buttons/Retry
@onready var quit_button: Button = $Panel/VBox/Buttons/Quit

func _ready() -> void:
	retry_button.pressed.connect(_on_retry_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	visible = false

func show_result(earned: int, quota: int, wallet: int, items: int, success: bool) -> void:
	if success:
		title_label.text = "EXTRACTED!"
		title_label.modulate = Color(0.45, 0.95, 0.55)
		subtitle_label.text = "Quota met. Nice work, scrap heap."
	else:
		title_label.text = "QUOTA FAILED"
		title_label.modulate = Color(1.0, 0.4, 0.4)
		subtitle_label.text = "You didn't reach the quota. Try again."
	earned_value.text = "$%d" % earned
	quota_value.text = "$%d" % quota
	wallet_value.text = "$%d" % wallet
	items_value.text = "%d" % items
	visible = true

func _on_retry_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_quit_pressed() -> void:
	get_tree().quit()
