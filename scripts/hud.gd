extends CanvasLayer

@onready var money_label: Label = $TopLeft/VBox/Money
@onready var quota_label: Label = $TopLeft/VBox/Quota
@onready var run_bar: ProgressBar = $TopLeft/VBox/RunBar
@onready var run_label: Label = $TopLeft/VBox/RunLabel
@onready var timer_label: Label = $TimerPanel/Timer
@onready var objective_label: Label = $Objective
@onready var hp_bar: ProgressBar = $HPanel/VBox/HPBar
@onready var hp_label: Label = $HPanel/VBox/HPLabel
@onready var carry_panel: PanelContainer = $CarryPanel
@onready var carry_label: Label = $CarryPanel/CarryLabel
@onready var prompt_label: Label = $Prompt
@onready var subtitle_panel: PanelContainer = $SubtitlePanel
@onready var subtitle_label: Label = $SubtitlePanel/Subtitle
@onready var hidden_panel: PanelContainer = $HiddenPanel

var subtitle_timer := 0.0
var objective_timer := 0.0

func set_money(value: int) -> void:
	money_label.text = "MONEY  $%d" % value

func set_quota(value: int) -> void:
	quota_label.text = "QUOTA  $%d" % value

func set_run_progress(value: int, quota: int) -> void:
	run_bar.max_value = maxf(float(quota), 1.0)
	run_bar.value = clampf(float(value), 0.0, run_bar.max_value)
	run_label.text = "This run: $%d / $%d" % [value, quota]

func set_time(time: float) -> void:
	var total := int(ceil(time))
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	timer_label.modulate = Color(1.0, 0.35, 0.35) if total <= 30 else Color(1.0, 1.0, 1.0)

func set_hp(hp: float, max_hp: float) -> void:
	hp_bar.max_value = maxf(max_hp, 1.0)
	hp_bar.value = clampf(hp, 0.0, max_hp)
	hp_label.text = "HP  %d / %d" % [maxi(int(ceil(hp)), 0), int(max_hp)]

func set_carry(text: String) -> void:
	carry_label.text = text
	carry_panel.visible = text != ""

func set_prompt(text: String) -> void:
	prompt_label.text = text

func set_hidden(is_hidden: bool) -> void:
	hidden_panel.visible = is_hidden

func set_objective(text: String) -> void:
	objective_label.text = text
	objective_label.modulate.a = 1.0
	objective_timer = 8.0

func show_subtitle(text: String) -> void:
	subtitle_label.text = text
	subtitle_panel.visible = true
	subtitle_timer = 4.0

func _process(delta: float) -> void:
	if subtitle_timer > 0.0:
		subtitle_timer -= delta
		if subtitle_timer <= 0.0:
			subtitle_label.text = ""
			subtitle_panel.visible = false

	if objective_timer > 0.0:
		objective_timer -= delta
		if objective_timer < 2.0:
			objective_label.modulate.a = maxf(objective_timer / 2.0, 0.0)
		if objective_timer <= 0.0:
			objective_label.text = ""
