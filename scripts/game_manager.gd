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
	player.hidden_changed.connect(hud.set_hidden)
	player.talked.connect(_on_player_talked)
	zone.player_arrived.connect(_end_run)

	hud.set_money(money)
	hud.set_quota(quota)
	hud.set_hp(player.hp, player.max_hp)
	hud.set_objective("Bring loot to the green pad. Hide in crates [E]; [T] talking attracts the ears")
	hud.show_subtitle("Bolt: Grab the loot. If something honks, get in a crate.")

func _process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	hud.set_time(time_left)
	hud.set_run_progress(zone.get_total_value(), quota)

	var grabber = player.grabber
	if player.hidden:
		hud.set_carry("")
		hud.set_prompt("[E] Leave crate    [T] Talk (monsters may hear)")
	elif grabber.is_holding():
		var held = grabber.held
		hud.set_prompt("[LMB] Throw    [Q] Drop")
		if held != null:
			hud.set_carry("Carrying: %s  $%d" % [held.display_name, held.get_value()])
	else:
		hud.set_carry("")
		if player.aimed_hide_spot != null:
			hud.set_prompt("[E] Hide")
		elif grabber.aimed != null:
			hud.set_prompt("[E] Grab")
		else:
			hud.set_prompt("")

	if time_left <= 0.0:
		_end_run()

func _on_player_talked() -> void:
	hud.show_subtitle("You: (shouting) ...something heard that")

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
