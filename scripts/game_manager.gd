extends Node3D

const SAVE_PATH := "user://save.cfg"
const DEFAULT_RUN_TIME := 480.0
const NAV_BAKER := preload("res://scripts/nav_baker.gd")
const CART_SCENE := preload("res://scenes/cart.tscn")
const MIMIC_SCENE := preload("res://scenes/loot/loot_mimic.tscn")
const COLLECTOR_SCENE := preload("res://scenes/monster/monster.tscn")
const WAVE_FIRST_DELAY := 45.0
const WAVE_MIN_INTERVAL := 65.0
const WAVE_MAX_INTERVAL := 95.0
const WAVE_INITIAL_ACTIVE := 1
const MONSTER_SPAWNS: Array[Vector3] = [
	Vector3(-13, 0.1, 7), Vector3(0, 0.1, 7), Vector3(13, 0.1, 7),
	Vector3(-13, 0.1, -3), Vector3(0, 0.1, -3), Vector3(13, 0.1, -3),
	Vector3(0, 0.1, -10), Vector3(-19, 0.1, 14), Vector3(19, 0.1, 14),
]
# One light nightly twist, picked from the calendar date so the whole day shares
# it. Values are additive/multiplicative tweaks, never hardcoded into systems.
const MODIFIERS := [
	{"id": "clear", "name": "Clear Night", "desc": "No modifiers tonight. Classic run.",
		"fog": 0.0, "ambient": 0.0, "first_delay": 0.0, "gap": 1.0, "sight": 1.0},
	{"id": "fog", "name": "Fog Rolls In", "desc": "Thick fog. Monsters spot you later, but you see less.",
		"fog": 0.012, "ambient": -0.1, "first_delay": 0.0, "gap": 1.0, "sight": 0.92},
	{"id": "rush", "name": "Rush Hour", "desc": "The first monster arrives early and waves come faster.",
		"fog": 0.0, "ambient": 0.0, "first_delay": -25.0, "gap": 0.68, "sight": 1.0},
	{"id": "blackout", "name": "Power Cut", "desc": "Backup lights are dead. Flashlight recommended.",
		"fog": 0.0, "ambient": -0.5, "first_delay": 0.0, "gap": 1.0, "sight": 1.0},
	{"id": "jumpy", "name": "Jumpy Monsters", "desc": "Nervous monsters see 25% farther.",
		"fog": 0.0, "ambient": 0.0, "first_delay": 0.0, "gap": 1.0, "sight": 1.25},
]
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
var museum: Dictionary = {}
var time_left := DEFAULT_RUN_TIME
var running := true
var in_menu := false
var modifier: Dictionary = {}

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
var museum_ui
var zone
var _map_source := "run_end"
var _shop_source := "run_end"
var _settings_source := "pause"
var _museum_source := "menu"
var _chase_check_timer := 0.0
var _menu_cam_angle := 0.0
var _wave_timer := 0.0
var _wave_first_delay := WAVE_FIRST_DELAY
var _wave_gap := 1.0
var _monster_sight_mult := 1.0
var _monster_queue: Array = []
var _monsters_active := 0
var monsters_total := 0
var _collector_spawned := false

func _ready() -> void:
	for id in Upgrades.DEFS:
		upgrades[id] = 0
	_load_save()
	modifier = _today_modifier()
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
	museum_ui = $Museum

	_spawn_level()
	_collect_world()
	_apply_upgrades()

	for m in monsters:
		m.player = player
	for b in buddies:
		b.player = player
		b.pad_position = zone.global_position
		b.comment.connect(hud.show_subtitle)
	_prepare_monster_waves()

	player.health_changed.connect(hud.set_hp)
	player.hidden_changed.connect(hud.set_hidden)
	player.crouch_changed.connect(hud.set_crouched)
	player.talked.connect(_on_player_talked)
	player.damaged.connect(_on_player_damaged)
	player.respawn_tick.connect(hud.set_respawn_countdown)
	player.flashlight_changed.connect(hud.set_flashlight)

	zone.player_arrived.connect(_on_player_arrived_pad)

	run_end.shop_requested.connect(_on_shop_requested)
	run_end.map_requested.connect(_on_run_end_map_requested)
	run_end.museum_requested.connect(_on_run_end_museum_requested)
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
	main_menu.museum_requested.connect(_on_menu_museum)
	main_menu.settings_requested.connect(_on_menu_settings)
	main_menu.quit_requested.connect(_on_pause_quit)

	museum_ui.back_requested.connect(_on_museum_back)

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
	var night := ""
	if not modifier.is_empty():
		night = "   Tonight: %s." % str(modifier["name"])
	hud.set_objective("MAP %d/%d - %s. Bring loot to the green pad.%s" % [
		level_index + 1, LEVEL_SCENES.size(), Levels.title(level_index), night
	])
	hud.show_subtitle("Buddies: [Z] Fetch aim  ·  [X] Stay  ·  [C] Distract  ·  [V] Regroup")

func _spawn_level() -> void:
	var level_scene: PackedScene = LEVEL_SCENES[clampi(level_index, 0, LEVEL_SCENES.size() - 1)]
	var level := level_scene.instantiate()
	$LevelRoot.add_child(level)
	var cart := CART_SCENE.instantiate()
	level.add_child(cart)
	cart.global_position = Vector3(8.0, 0.05, 15.0)
	cart.apply_upgrades(int(upgrades.get("cart", 0)), int(upgrades.get("cage", 0)) > 0,
		int(upgrades.get("lamp", 0)) > 0)
	var baker := NAV_BAKER.new()
	baker.name = "NavBaker"
	level.add_child(baker)
	_apply_modifier_to_level(level)
	_place_mimic(level)

func _apply_modifier_to_level(level: Node) -> void:
	_wave_first_delay = maxf(10.0, WAVE_FIRST_DELAY + float(modifier.get("first_delay", 0.0)))
	_wave_gap = float(modifier.get("gap", 1.0))
	_monster_sight_mult = float(modifier.get("sight", 1.0))
	var fog_add := float(modifier.get("fog", 0.0))
	var ambient_add := float(modifier.get("ambient", 0.0))
	if is_zero_approx(fog_add) and is_zero_approx(ambient_add):
		return
	for env_node in level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = env_node.get("environment")
		if env == null:
			continue
		if not is_zero_approx(fog_add):
			env.fog_enabled = true
			env.fog_density = maxf(env.fog_density + fog_add, 0.002)
		if not is_zero_approx(ambient_add):
			env.ambient_light_energy = maxf(env.ambient_light_energy + ambient_add, 0.15)

# One plain box per level is actually a mimic: it bites the first player who
# grabs it, then settles down as a (slightly cheaper) tamed curiosity.
func _place_mimic(level: Node) -> void:
	var boxes: Array = []
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node) or not level.is_ancestor_of(node):
			continue
		if str(node.get("display_name")) != "Box":
			continue
		if int(node.get("required_carriers")) > 1:
			continue
		boxes.append(node)
	if boxes.is_empty():
		return
	var old: Node3D = boxes[randi() % boxes.size()]
	var xform := old.global_transform
	old.get_parent().remove_child(old)
	old.queue_free()
	var mimic := MIMIC_SCENE.instantiate()
	level.add_child(mimic)
	(mimic as Node3D).global_transform = xform

func _today_modifier() -> Dictionary:
	var date := Time.get_date_dict_from_system()
	var day_index: int = int(date["year"]) * 372 + int(date["month"]) * 31 + int(date["day"])
	return MODIFIERS[posmod(day_index, MODIFIERS.size())]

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

# ---------------------------------------------------------------- monster waves

# The map starts calm: one monster (or none) is out, the rest crawl in from
# far-away doors every minute or so, so the pressure builds during the run.
func _prepare_monster_waves() -> void:
	monsters_total = monsters.size()
	_monsters_active = 0
	_monster_queue.clear()
	_collector_spawned = false
	for i in monsters.size():
		var m = monsters[i]
		if i < WAVE_INITIAL_ACTIVE:
			_monsters_active += 1
			if m.has_method("is_chasing"):
				m.visible = true
			m.sight_range *= _monster_sight_mult
		else:
			_deactivate_monster(m)
			_monster_queue.append(m)
	_wave_timer = _wave_first_delay
	if hud != null and hud.has_method("set_threat"):
		hud.set_threat(_monsters_active, monsters_total)

func _deactivate_monster(m) -> void:
	if m == null:
		return
	m.visible = false
	m.process_mode = Node.PROCESS_MODE_DISABLED
	m.collision_layer = 0
	if m.hitbox != null:
		m.hitbox.monitoring = false
	m.global_position = Vector3(0.0, -80.0, 0.0)

func _activate_monster(m, spawn: Vector3) -> void:
	m.global_position = spawn
	m.home = spawn
	m.collector_nest = spawn
	m.wander_target = spawn
	m.nav_ok = false
	m.visible = true
	m.process_mode = Node.PROCESS_MODE_INHERIT
	m.collision_layer = 8
	if m.hitbox != null:
		m.hitbox.monitoring = true
	m.player = player
	m.sight_range *= _monster_sight_mult

func _update_monster_waves(delta: float) -> void:
	if _monster_queue.is_empty():
		return
	_wave_timer -= delta
	if _wave_timer > 0.0:
		return
	var count := 1
	if _monster_queue.size() >= 2 and (_monsters_active >= 3 or randf() < 0.3):
		count = 2
	count = mini(count, _monster_queue.size())
	for i in count:
		var m = _monster_queue.pop_front()
		_activate_monster(m, _monster_spawn_point())
		_monsters_active += 1
	if not _collector_spawned:
		_collector_spawned = true
		_spawn_collector()
	_wave_timer = randf_range(WAVE_MIN_INTERVAL, WAVE_MAX_INTERVAL) * _wave_gap
	hud.set_threat(_monsters_active, monsters_total)
	Sfx.play("alert", 0.85, -9.0)
	if _monster_queue.is_empty():
		hud.show_subtitle("That is all of them... the whole place is crawling now.")
	else:
		hud.show_subtitle("Something skittered in from the dark.  (%d monster%s loose)" % [
			_monsters_active, "" if _monsters_active == 1 else "s"
		])

func _monster_spawn_point() -> Vector3:
	var map := get_world_3d().navigation_map
	for i in 16:
		var p := NavigationServer3D.map_get_random_point(map, 1, true)
		if p == Vector3.ZERO:
			break
		p.y = 0.1
		if p.distance_to(player.global_position) > 26.0:
			return p
	var best: Vector3 = MONSTER_SPAWNS[0]
	var best_dist := -1.0
	for candidate in MONSTER_SPAWNS:
		var d := candidate.distance_to(player.global_position)
		if d > best_dist:
			best_dist = d
			best = candidate
	return Vector3(best.x, 0.1, best.z)

# The Collector sneaks in with the first wave and drags loose loot into a nest
# near its spawn. It is slow, ignores the player, and can be caged out of carts.
func _spawn_collector() -> void:
	var level: Node = zone.get_parent() if zone != null else $LevelRoot.get_child(0)
	if level == null or not is_instance_valid(level):
		return
	var m = COLLECTOR_SCENE.instantiate()
	m.set("role", 2)  # Monster.Role.COLLECTOR
	m.set("display_name", "THE COLLECTOR")
	m.set("body_color", Color(0.93, 0.72, 0.18))
	m.set("sight_range", 9.0)
	m.set("move_speed", 3.1)
	m.set("wander_speed", 1.5)
	level.add_child(m)
	_activate_monster(m, _monster_spawn_point())
	monsters.append(m)
	monsters_total += 1
	_monsters_active += 1
	hud.set_threat(_monsters_active, monsters_total)
	hud.show_subtitle("Something with pockets crawled in. Guard the shiny stuff.")
	Sfx.play("alert", 1.2, -7.0)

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

	_update_monster_waves(delta)

	_handle_buddy_orders()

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

# Z/X/C/V give the buddies simple orders: fetch the aimed item, guard a spot,
# distract a monster, or regroup. Commands are ignored while they already carry.
func _handle_buddy_orders() -> void:
	if not player.alive or player.hidden:
		return
	if Input.is_action_just_pressed("buddy_regroup"):
		for b in buddies:
			b.command_regroup()
		hud.show_subtitle("Buddies regroup on you.")
	elif Input.is_action_just_pressed("buddy_stay"):
		for b in buddies:
			b.command_stay()
		hud.show_subtitle("Bolt: Guarding!   Rusty: Guarding-ish!")
	elif Input.is_action_just_pressed("buddy_distract"):
		var monster = _nearest_active_monster(45.0)
		if monster == null:
			hud.show_subtitle("No monster close enough to distract.")
			return
		var sent := false
		for b in buddies:
			if b.command_distract(monster):
				sent = true
		if sent:
			hud.show_subtitle("Buddies: HEY UGLY! Over here!")
	elif Input.is_action_just_pressed("buddy_fetch"):
		var loot = _fetch_target()
		if loot == null:
			hud.show_subtitle("Aim at a loose item to send a buddy.")
			return
		var ordered := false
		for buddy in _buddies_by_distance(loot.global_position):
			if buddy.command_fetch(loot):
				hud.show_subtitle("%s: On it - %s!" % [buddy.buddy_name, str(loot.get("display_name"))])
				ordered = true
				break
		if not ordered:
			hud.show_subtitle("Both buddies are busy delivering.")

func _fetch_target():
	var grabber = player.grabber
	var aimed = grabber.aimed if grabber != null else null
	if aimed != null and is_instance_valid(aimed) and aimed.is_in_group("loot"):
		if not bool(aimed.get("delivered")) and aimed.get("carrier") == null \
				and int(aimed.get("required_carriers")) <= 1 \
				and aimed.get("claimed_by") == null:
			return aimed
	var best = null
	var best_d := 20.0 * 20.0
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node) or bool(node.get("delivered")):
			continue
		if node.get("carrier") != null or node.get("claimed_by") != null:
			continue
		if int(node.get("required_carriers")) > 1:
			continue
		var d: float = player.global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _buddies_by_distance(point: Vector3) -> Array:
	var sorted: Array = []
	for b in buddies:
		if is_instance_valid(b):
			sorted.append(b)
	sorted.sort_custom(func(a, b) -> bool:
		return a.global_position.distance_squared_to(point) < b.global_position.distance_squared_to(point)
	)
	return sorted

func _nearest_buddy(point: Vector3):
	var best = null
	var best_d := INF
	for b in buddies:
		if not is_instance_valid(b):
			continue
		var d: float = b.global_position.distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = b
	return best

func _nearest_active_monster(radius: float):
	var best = null
	var best_d := radius * radius
	for m in monsters:
		if not is_instance_valid(m) or not bool(m.get("visible")):
			continue
		if m.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		# The Collector ignores lures and a dazed monster is not worth distracting.
		if int(m.get("role")) == 2:
			continue
		var daze = m.get("daze_timer")
		if daze != null and float(daze) > 0.0:
			continue
		var d: float = player.global_position.distance_squared_to(m.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best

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
		_record_museum()
		Sfx.play("deliver", 1.1, -6.0)
	else:
		Sfx.play("alert", 0.9, -6.0)
	_save()
	run_end.show_result(earned, current_quota, money, items, success)
	pause_menu.can_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

func _record_museum() -> void:
	if zone == null:
		return
	for body in zone.get_overlapping_bodies():
		if not body.has_method("get_value"):
			continue
		var key := str(body.get("display_name"))
		var entry: Dictionary = museum.get(key, {"count": 0, "value": 0})
		entry["count"] = int(entry["count"]) + 1
		entry["value"] = int(entry["value"]) + int(body.get_value())
		museum[key] = entry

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

func _on_menu_museum() -> void:
	_museum_source = "menu"
	main_menu.close()
	museum_ui.open(museum)

func _on_run_end_museum_requested() -> void:
	_museum_source = "run_end"
	run_end.visible = false
	shop.visible = false
	museum_ui.open(museum)

func _on_museum_back() -> void:
	museum_ui.visible = false
	if _museum_source == "menu":
		main_menu.open(level_index, quota, money)
	else:
		run_end.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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
		if cfg.has_section("museum"):
			for key in cfg.get_section_keys("museum"):
				var pair = cfg.get_value("museum", key, [0, 0])
				if pair is Array and pair.size() >= 2:
					museum[str(key)] = {"count": int(pair[0]), "value": int(pair[1])}

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", quota)
	cfg.set_value("progress", "level_index", level_index)
	for id in upgrades:
		cfg.set_value("upgrades", id, upgrades[id])
	for key in museum:
		var entry: Dictionary = museum[key]
		cfg.set_value("museum", key, [int(entry["count"]), int(entry["value"])])
	cfg.save(SAVE_PATH)
