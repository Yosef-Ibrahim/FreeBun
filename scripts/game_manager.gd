extends Node3D

const SAVE_PATH := "user://save.cfg"
const DEFAULT_RUN_TIME := 480.0
const NAV_BAKER := preload("res://scripts/nav_baker.gd")
const CART_SCENE := preload("res://scenes/cart.tscn")
const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://scenes/level/level_01.tscn"),
	preload("res://scenes/level/level_02.tscn"),
	preload("res://scenes/level/level_03.tscn"),
	preload("res://scenes/level/level_04.tscn"),
	preload("res://scenes/level/level_05.tscn"),
	preload("res://scenes/level/level_06.tscn"),
]

var money := 0
var quota := 100
var level_index := 0
var upgrades: Dictionary = {}
var time_left := DEFAULT_RUN_TIME
var running := true
var in_menu := false

var player
var buddies := []
var monsters := []
var menu_camera: Camera3D
var hud
var run_end
var shop
var map_select
var pause_menu
var main_menu
var settings_menu
var zone
var _map_source := "run_end"
var _shop_source := "run_end"
var _settings_source := "pause"
var _chase_check_timer := 0.0
var _menu_cam_angle := 0.0

func _ready() -> void:
	for id in Upgrades.DEFS:
		upgrades[id] = 0
	_load_save()
	time_left = _run_time()

	player = $Player
	buddies = [$Buddy, $Buddy2]
	menu_camera = $MenuCamera
	hud = $HUD
	run_end = $RunEnd
	shop = $Shop
	map_select = $MapSelect
	pause_menu = $PauseMenu
	main_menu = $MainMenu
	settings_menu = $SettingsMenu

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
	player.damaged.connect(_on_player_damaged)
	player.respawn_tick.connect(hud.set_respawn_countdown)
	player.flashlight_changed.connect(hud.set_flashlight)

	zone.player_arrived.connect(_on_player_arrived_pad)

	run_end.shop_requested.connect(_on_shop_requested)
	run_end.map_requested.connect(_on_run_end_map_requested)
	run_end.main_menu_requested.connect(_on_return_to_main_menu)

	shop.purchase_requested.connect(_on_shop_purchase)
	shop.start_requested.connect(_on_shop_start)
	shop.back_requested.connect(_on_shop_back)

	map_select.map_chosen.connect(_on_map_chosen)
	map_select.back_requested.connect(_on_map_back)

	pause_menu.restart_requested.connect(_on_pause_restart)
	pause_menu.maps_requested.connect(_on_pause_maps)
	pause_menu.settings_requested.connect(_on_pause_settings)
	pause_menu.main_menu_requested.connect(_on_return_to_main_menu)
	pause_menu.quit_requested.connect(_on_pause_quit)

	main_menu.play_requested.connect(_on_menu_play)
	main_menu.maps_requested.connect(_on_menu_maps)
	main_menu.shop_requested.connect(_on_menu_shop)
	main_menu.settings_requested.connect(_on_menu_settings)
	main_menu.quit_requested.connect(_on_pause_quit)

	settings_menu.back_requested.connect(_on_settings_back)
	settings_menu.progress_reset.connect(_on_progress_reset)

	hud.set_money(money)
	hud.set_quota(quota)
	hud.set_hp(player.hp, player.max_hp)

	if Settings.start_in_menu:
		_enter_main_menu()
	else:
		_start_run()

func _enter_main_menu() -> void:
	in_menu = true
	running = false
	pause_menu.can_open = false
	hud.visible = false
	player.set_controls_enabled(false)
	menu_camera.current = true
	player.camera.current = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play_menu()
	main_menu.open(level_index, quota, money)

func _start_run() -> void:
	in_menu = false
	running = true
	pause_menu.can_open = true
	hud.visible = true
	main_menu.close()
	menu_camera.current = false
	player.camera.current = true
	player.set_controls_enabled(true)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Music.play_theme(level_index)
	hud.set_objective("MAP %d/%d - %s. Bring loot to the green pad." % [
		level_index + 1, LEVEL_SCENES.size(), Levels.title(level_index)
	])
	hud.show_subtitle("Bolt: Grab the loot, team-lift the heavy stuff, and tow the cart to the green pad.")

func _spawn_level() -> void:
	var level_scene: PackedScene = LEVEL_SCENES[clampi(level_index, 0, LEVEL_SCENES.size() - 1)]
	var level := level_scene.instantiate()
	$LevelRoot.add_child(level)
	var cart := CART_SCENE.instantiate()
	level.add_child(cart)
	cart.global_position = Vector3(8.0, 0.05, 15.0)
	var baker := NAV_BAKER.new()
	baker.name = "NavBaker"
	level.add_child(baker)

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

func _run_time() -> float:
	return Levels.run_time(level_index)

func _process(delta: float) -> void:
	if in_menu:
		_menu_cam_angle += delta * 0.12
		menu_camera.position = Vector3(sin(_menu_cam_angle) * 4.5, 2.4, 15.8 + cos(_menu_cam_angle) * 0.8)
		menu_camera.look_at(Vector3(0.0, 1.0, 10.5), Vector3.UP)
		return
	if not running:
		return

	time_left = maxf(time_left - delta, 0.0)
	hud.set_time(time_left)
	var pad_value: int = zone.get_total_value()
	hud.set_run_progress(pad_value, quota)
	hud.set_pad_compass(player, zone.global_position)

	_chase_check_timer -= delta
	if _chase_check_timer <= 0.0:
		_chase_check_timer = 0.25
		var any_chasing := false
		for m in monsters:
			if is_instance_valid(m) and m.has_method("is_chasing") and m.is_chasing():
				any_chasing = true
				break
		Music.set_chase_intensity(any_chasing)

	var grabber = player.grabber
	if zone.player_inside:
		if pad_value >= quota:
			_end_run()
			return
		var need := quota - pad_value
		hud.set_carry(_carry_label(grabber))
		var pad_hint := ""
		if grabber.towing_cart != null:
			pad_hint = "  [E] Release cart."
		elif grabber.held != null and int(grabber.held.get("required_carriers")) > 1:
			pad_hint = "  %s." % _hold_hint(grabber)
		hud.set_prompt("On Extraction Pad — need $%d more!%s  [G] Extract early" % [need, pad_hint])
		if Input.is_action_just_pressed("extract"):
			_end_run()
			return
	elif player.hidden:
		hud.set_carry("")
		hud.set_prompt("[E] Leave crate    [T] Talk (monsters may hear)")
	elif grabber.is_holding():
		hud.set_carry(_carry_label(grabber))
		hud.set_prompt(_hold_hint(grabber))
	else:
		hud.set_carry("")
		if player.aimed_hide_spot != null:
			hud.set_prompt("[E] Hide")
		elif grabber.aimed != null and grabber.aimed.has_method("start_tow"):
			hud.set_prompt("[E] Tow cart")
		elif grabber.aimed != null and grabber.aimed.is_in_group("loot"):
			if int(grabber.aimed.get("required_carriers")) > 1:
				hud.set_prompt("[E] Grab heavy (needs a buddy)")
			else:
				hud.set_prompt("[E] Grab")
		else:
			hud.set_prompt("")

	if time_left <= 0.0:
		_end_run()

func _carry_label(grabber) -> String:
	if grabber.towing_cart != null:
		return "Towing cart"
	var held = grabber.held
	if held == null:
		return ""
	var required := int(held.get("required_carriers"))
	if required > 1:
		var have: int = (held.get("carriers") as Array).size()
		return "HEAVY: %s  $%d  (%d/%d carriers)" % [held.display_name, held.get_value(), have, required]
	return "Carrying: %s  $%d" % [held.display_name, held.get_value()]

func _hold_hint(grabber) -> String:
	if grabber.towing_cart != null:
		return "[E] Release cart"
	var held = grabber.held
	if held == null:
		return ""
	var required := int(held.get("required_carriers"))
	if required > 1:
		var missing := required - (held.get("carriers") as Array).size()
		if missing > 0:
			return "[E] Drop · needs %d more carrier" % missing
		return "[E] Drop · team lift ready"
	return "[LMB] Throw    [Q] Drop"

func _on_player_arrived_pad() -> void:
	if not running:
		return
	if zone.get_total_value() >= quota:
		_end_run()

func _on_player_damaged(_amount: float) -> void:
	hud.trigger_damage_flash()

func _on_player_talked() -> void:
	hud.show_subtitle("You: (shouting) ...something heard that")

func _end_run() -> void:
	if not running:
		return
	running = false
	Music.set_chase_intensity(false)
	var earned: int = zone.get_total_value()
	var items: int = zone.get_loot_count()
	var current_quota := quota
	var success := earned >= current_quota
	if success:
		money += earned
		quota = int(round(current_quota * 1.3))
		level_index = (level_index + 1) % LEVEL_SCENES.size()
		Sfx.play("deliver", 1.1, -6.0)
	else:
		Sfx.play("alert", 0.9, -6.0)
	_save()
	run_end.show_result(earned, current_quota, money, items, success)
	pause_menu.can_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

# ---------------------------------------------------------------- menu / shop / map / settings

func _on_menu_play() -> void:
	Settings.start_in_menu = false
	_start_run()

func _on_menu_maps() -> void:
	_map_source = "menu"
	main_menu.close()
	map_select.open(level_index)

func _on_menu_shop() -> void:
	_shop_source = "menu"
	main_menu.close()
	shop.open(money, upgrades, "Start Run")

func _on_menu_settings() -> void:
	_settings_source = "menu"
	main_menu.close()
	settings_menu.open()

func _on_return_to_main_menu() -> void:
	Settings.start_in_menu = true
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_shop_requested() -> void:
	_shop_source = "run_end"
	run_end.visible = false
	shop.open(money, upgrades, "Start Next Run")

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
	var btn_label := "Start Run" if _shop_source == "menu" else "Start Next Run"
	shop.open(money, upgrades, btn_label)
	Sfx.play("buy", 1.05, -8.0)

func _on_shop_back() -> void:
	shop.visible = false
	if _shop_source == "menu":
		main_menu.open(level_index, quota, money)
	else:
		run_end.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_shop_start() -> void:
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_run_end_map_requested() -> void:
	_map_source = "run_end"
	run_end.visible = false
	shop.visible = false
	map_select.open(level_index)

func _on_map_chosen(index: int) -> void:
	level_index = clampi(index, 0, LEVEL_SCENES.size() - 1)
	time_left = _run_time()
	Settings.start_in_menu = false
	_save()
	map_select.visible = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_map_back() -> void:
	map_select.visible = false
	match _map_source:
		"menu":
			main_menu.open(level_index, quota, money)
		"pause":
			pause_menu.can_open = true
			pause_menu.is_open = true
			pause_menu.visible = true
		_:
			run_end.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_pause_restart() -> void:
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_pause_maps() -> void:
	_map_source = "pause"
	pause_menu.is_open = false
	pause_menu.can_open = false
	map_select.open(level_index)

func _on_pause_settings() -> void:
	_settings_source = "pause"
	pause_menu.is_open = false
	pause_menu.can_open = false
	settings_menu.open()

func _on_settings_back() -> void:
	if _settings_source == "menu":
		main_menu.open(level_index, quota, money)
	else:
		pause_menu.can_open = true
		pause_menu.is_open = true
		pause_menu.visible = true
		pause_menu._refresh_sliders()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_progress_reset() -> void:
	Settings.start_in_menu = true
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_pause_quit() -> void:
	get_tree().quit()

# ---------------------------------------------------------------- save / load

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		money = int(cfg.get_value("progress", "money", 0))
		quota = int(cfg.get_value("progress", "quota", 100))
		level_index = clampi(int(cfg.get_value("progress", "level_index", 0)), 0,
			LEVEL_SCENES.size() - 1)
		for id in Upgrades.DEFS:
			upgrades[id] = int(cfg.get_value("upgrades", id, 0))

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", quota)
	cfg.set_value("progress", "level_index", level_index)
	for id in upgrades:
		cfg.set_value("upgrades", id, upgrades[id])
	cfg.save(SAVE_PATH)
