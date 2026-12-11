extends CanvasLayer

@onready var damage_flash: ColorRect = $DamageFlash
@onready var money_label: Label = $TopLeft/VBox/Money
@onready var quota_label: Label = $TopLeft/VBox/Quota
@onready var run_bar: ProgressBar = $TopLeft/VBox/RunBar
@onready var run_label: Label = $TopLeft/VBox/RunLabel
@onready var timer_label: Label = $TimerPanel/Timer
@onready var pad_compass: Label = $PadCompass
@onready var objective_label: Label = $Objective
@onready var fps_label: Label = $FPSLabel
@onready var hp_bar: ProgressBar = $HPanel/VBox/HPBar
@onready var hp_label: Label = $HPanel/VBox/HPLabel
@onready var carry_panel: PanelContainer = $CarryPanel
@onready var carry_label: Label = $CarryPanel/CarryLabel
@onready var flashlight_label: Label = $FlashlightLabel
@onready var prompt_label: Label = $Prompt
@onready var subtitle_panel: PanelContainer = $SubtitlePanel
@onready var subtitle_label: Label = $SubtitlePanel/Subtitle
@onready var hidden_panel: PanelContainer = $HiddenPanel
@onready var crouch_panel: PanelContainer = $CrouchPanel
@onready var threat_label: Label = $ThreatPanel/Label
@onready var respawn_panel: PanelContainer = $RespawnPanel
@onready var respawn_label: Label = $RespawnPanel/Label

var subtitle_timer := 0.0
var objective_timer := 0.0
var flash_alpha := 0.0

func _ready() -> void:
	_apply_settings()
	Settings.settings_changed.connect(_apply_settings)

func _apply_settings() -> void:
	fps_label.visible = Settings.show_fps
	flashlight_label.visible = Settings.show_hints
	if not Settings.subtitles:
		subtitle_panel.visible = false
		subtitle_label.text = ""
	if not Settings.show_hints:
		objective_label.text = ""

func set_money(value: int) -> void:
	money_label.text = "MONEY  $%d" % value

func set_quota(value: int) -> void:
	quota_label.text = "QUOTA  $%d" % value

func set_run_progress(value: int, quota: int) -> void:
	run_bar.max_value = maxf(float(quota), 1.0)
	run_bar.value = clampf(float(value), 0.0, run_bar.max_value)
	if value >= quota:
		run_label.text = "READY TO EXTRACT!  $%d / $%d" % [value, quota]
		run_label.modulate = Color(0.45, 0.98, 0.55)
	else:
		run_label.text = "This run: $%d / $%d" % [value, quota]
		run_label.modulate = Color(0.85, 0.88, 0.94)

func set_time(time: float) -> void:
	var total := int(ceil(time))
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	timer_label.modulate = Color(1.0, 0.35, 0.35) if total <= 30 else Color(1.0, 1.0, 1.0)

func set_pad_compass(player_node: Node3D, pad_pos: Vector3) -> void:
	if player_node == null:
		return
	var to_pad := pad_pos - player_node.global_position
	to_pad.y = 0.0
	var dist := to_pad.length()
	if dist < 3.0:
		pad_compass.text = "ON EXTRACTION PAD"
		return
	var fwd := -player_node.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := player_node.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := to_pad.normalized()
	var f_dot := fwd.dot(dir)
	var r_dot := right.dot(dir)
	var arrow := "↑"
	if absf(r_dot) > absf(f_dot) * 1.4:
		arrow = "→" if r_dot > 0.0 else "←"
	elif f_dot < -0.5:
		arrow = "↓"
	elif r_dot > 0.35:
		arrow = "↗"
	elif r_dot < -0.35:
		arrow = "↖"
	pad_compass.text = "PAD: %dm %s" % [int(round(dist)), arrow]

func set_hp(hp: float, max_hp: float) -> void:
	hp_bar.max_value = maxf(max_hp, 1.0)
	hp_bar.value = clampf(hp, 0.0, max_hp)
	hp_label.text = "HP  %d / %d" % [maxi(int(ceil(hp)), 0), int(max_hp)]

func trigger_damage_flash() -> void:
	flash_alpha = 0.42

func set_respawn_countdown(seconds_left: float) -> void:
	if seconds_left > 0.05:
		respawn_panel.visible = true
		respawn_label.text = "REBOOTING... %.1fs" % seconds_left
	else:
		respawn_panel.visible = false

func set_flashlight(on: bool) -> void:
	flashlight_label.text = "[F] Light: %s  ·  [Esc] Pause" % ("ON" if on else "OFF")

func set_carry(text: String) -> void:
	carry_label.text = text
	carry_panel.visible = text != ""

func set_prompt(text: String) -> void:
	prompt_label.text = text

func set_hidden(is_hidden: bool) -> void:
	hidden_panel.visible = is_hidden
	if is_hidden:
		crouch_panel.visible = false

func set_crouched(is_crouching: bool) -> void:
	crouch_panel.visible = is_crouching and not hidden_panel.visible

func set_threat(active: int, total: int) -> void:
	threat_label.text = "MONSTERS  %d / %d" % [active, total]
	if active >= 3:
		threat_label.modulate = Color(1.0, 0.42, 0.38)
	elif active >= 2:
		threat_label.modulate = Color(1.0, 0.72, 0.32)
	else:
		threat_label.modulate = Color(0.62, 0.9, 0.68)

func set_objective(text: String) -> void:
	if not Settings.show_hints:
		objective_label.text = ""
		return
	objective_label.text = text
	objective_label.modulate.a = 1.0
	objective_timer = 8.0

func show_subtitle(text: String) -> void:
	if not Settings.subtitles:
		return
	subtitle_label.text = text
	subtitle_panel.visible = true
	subtitle_timer = 4.0

func _process(delta: float) -> void:
	if Settings.show_fps:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	if flash_alpha > 0.0:
		flash_alpha = maxf(flash_alpha - delta * 1.4, 0.0)
		damage_flash.color.a = flash_alpha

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
