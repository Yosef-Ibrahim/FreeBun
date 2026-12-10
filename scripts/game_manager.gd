extends Node3D

const SAVE_PATH := "user://save.cfg"
const RUN_TIME := 360.0

var money := 0
var quota := 100
var time_left := RUN_TIME
var running := true

var player
var buddies := []
var monsters := []
var hud
var run_end
var zone

func _ready() -> void:
	_load_save()

	player = $Player
	buddies = [$Buddy, $Buddy2]
	monsters = [$Monster, $Monster2]
	hud = $HUD
	run_end = $RunEnd
	zone = $Level/ExtractionPad

	for m in monsters:
		m.player = player
	for b in buddies:
		b.player = player
		b.comment.connect(hud.show_subtitle)

	player.health_changed.connect(hud.set_hp)
	zone.player_arrived.connect(_end_run)

	hud.set_money(money)
	hud.set_quota(quota)
	hud.set_hp(player.hp, player.max_hp)
	hud.set_objective("Collect valuables and bring them to the green pad")
	hud.show_subtitle("Bolt: Grab the loot. I'll grab the cheap stuff.")

func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	hud.set_time(time_left)
	hud.set_run_progress(zone.get_total_value(), quota)

	var grabber = player.grabber
	if grabber.is_holding():
		var held = grabber.held
		hud.set_prompt("[LMB] Throw    [Q] Drop")
		if held != null:
			hud.set_carry("Carrying: %s  $%d" % [held.display_name, held.get_value()])
	else:
		hud.set_carry("")
		if grabber.aimed != null:
			hud.set_prompt("[E] Grab")
		else:
			hud.set_prompt("")

	if time_left <= 0.0:
		_end_run()

func _end_run() -> void:
	if not running:
		return
	running = false
	var earned: int = zone.get_total_value()
	var items: int = zone.get_loot_count()
	var current_quota := quota
	var success := earned >= current_quota
	if success:
		money += earned
		quota = int(round(current_quota * 1.3))
	_save()
	run_end.show_result(earned, current_quota, money, items, success)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		money = int(cfg.get_value("progress", "money", 0))
		quota = int(cfg.get_value("progress", "quota", 100))

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", quota)
	cfg.save(SAVE_PATH)
