extends Node3D

const SAVE_PATH := "user://save.cfg"
const RUN_TIME := 360.0
const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://scenes/level/level_01.tscn"),
	preload("res://scenes/level/level_02.tscn"),
	preload("res://scenes/level/level_03.tscn"),
]

var money := 0
var quota := 100
var level_index := 0
var upgrades: Dictionary = {}
var time_left := RUN_TIME
var running := true

var player
var buddies := []
var monsters := []
var hud
var run_end
var shop
var zone

func _ready() -> void:
	for id in Upgrades.DEFS:
		upgrades[id] = 0
	_load_save()

	player = $Player
	buddies = [$Buddy, $Buddy2]
	hud = $HUD
	run_end = $RunEnd
	shop = $Shop

	_spawn_level()
	_collect_world()
	_apply_upgrades()

	for m in monsters:
		m.player = player
	for b in buddies:
		b.player = player
		b.pad_position = zone.global_position
		b.comment.connect(hud.show_subtitle)

	player.health_changed.connect(hud.set_hp)
	player.hidden_changed.connect(hud.set_hidden)
	player.talked.connect(_on_player_talked)
	zone.player_arrived.connect(_end_run)
	run_end.shop_requested.connect(_on_shop_requested)
	shop.purchase_requested.connect(_on_shop_purchase)
	shop.start_requested.connect(_on_shop_start)
	shop.back_requested.connect(_on_shop_back)

	hud.set_money(money)
	hud.set_quota(quota)
	hud.set_hp(player.hp, player.max_hp)
	hud.set_objective("LEVEL %d/%d - Bring loot to the green pad. Hide [E]; [T] makes noise" % [level_index + 1, LEVEL_SCENES.size()])
	hud.show_subtitle("Bolt: Grab the loot. If something honks, get in a crate.")

func _spawn_level() -> void:
	var level_scene: PackedScene = LEVEL_SCENES[clampi(level_index, 0, LEVEL_SCENES.size() - 1)]
	$LevelRoot.add_child(level_scene.instantiate())

func _collect_world() -> void:
	var zones := get_tree().get_nodes_in_group("extraction")
	zone = zones[0] if zones.size() > 0 else null
	monsters = get_tree().get_nodes_in_group("monster")

func _apply_upgrades() -> void:
	var speed_level: int = int(upgrades["speed"])
	if speed_level > 0:
		var speed_mult := 1.0 + 0.08 * speed_level
		player.walk_speed *= speed_mult
		player.sprint_speed *= speed_mult

	var vitality_level: int = int(upgrades["vitality"])
	if vitality_level > 0:
		player.max_hp += 20.0 * vitality_level
	player.hp = player.max_hp

	var grip_level: int = int(upgrades["grip"])
	if grip_level > 0:
		var grip_mult := 1.0 + 0.10 * grip_level
		player.grabber.hold_follow *= grip_mult
		player.grabber.max_force *= grip_mult

	var buddy_level: int = int(upgrades["buddy"])
	if buddy_level > 0:
		var buddy_mult := 1.0 + 0.08 * buddy_level
		for b in buddies:
			b.move_speed *= buddy_mult
			b.carry_speed *= buddy_mult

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
		level_index = (level_index + 1) % LEVEL_SCENES.size()
	_save()
	run_end.show_result(earned, current_quota, money, items, success)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

func _on_shop_requested() -> void:
	run_end.visible = false
	shop.open(money, upgrades)

func _on_shop_purchase(id: String) -> void:
	if not Upgrades.DEFS.has(id):
		return
	var level: int = int(upgrades.get(id, 0))
	var def: Dictionary = Upgrades.DEFS[id]
	if level >= int(def["max_level"]):
		return
	var cost := Upgrades.cost_for(id, level)
	if money < cost:
		return
	money -= cost
	upgrades[id] = level + 1
	_save()
	hud.set_money(money)
	shop.open(money, upgrades)
	Sfx.play("deliver", 1.25, -10.0)

func _on_shop_back() -> void:
	shop.visible = false
	run_end.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_shop_start() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		money = int(cfg.get_value("progress", "money", 0))
		quota = int(cfg.get_value("progress", "quota", 100))
		level_index = clampi(int(cfg.get_value("progress", "level_index", 0)), 0, LEVEL_SCENES.size() - 1)
		for id in Upgrades.DEFS:
			upgrades[id] = int(cfg.get_value("upgrades", id, 0))

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", quota)
	cfg.set_value("progress", "level_index", level_index)
	for id in upgrades:
		cfg.set_value("upgrades", id, upgrades[id])
	cfg.save(SAVE_PATH)
