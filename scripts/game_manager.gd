extends Node3D

const SAVE_PATH := "user://save.cfg"
const SAVE_VERSION := 3
const DEFAULT_RUN_TIME := 480.0
const BASE_QUOTA := 100
const NAV_BAKER := preload("res://scripts/nav_baker.gd")
const ENDLESS_LEVEL := preload("res://scripts/endless_level.gd")
const CART_SCENE := preload("res://scenes/cart.tscn")
const MIMIC_SCENE := preload("res://scenes/loot/loot_mimic.tscn")
const COLLECTOR_SCENE := preload("res://scenes/monster/monster.tscn")
const OPENING_VIDEO := preload("res://scenes/ui/opening_video.tscn")
const KEY_PROMPTS := preload("res://scenes/ui/key_prompts.tscn")
const FIRST_RUN_GUIDE := preload("res://scenes/ui/first_run_guide.tscn")
const WAVE_FIRST_DELAY := 45.0
const WAVE_MIN_INTERVAL := 65.0
const WAVE_MAX_INTERVAL := 95.0
const WAVE_INITIAL_ACTIVE := 1
## Paid once when the last night of the ladder is cleared.
const LADDER_CLEAR_BONUS := 250
const MONSTER_SPAWNS: Array[Vector3] = [
	Vector3(-13, 0.1, 7), Vector3(0, 0.1, 7), Vector3(13, 0.1, 7),
	Vector3(-13, 0.1, -3), Vector3(0, 0.1, -3), Vector3(13, 0.1, -3),
	Vector3(0, 0.1, -10), Vector3(-19, 0.1, 14), Vector3(19, 0.1, 14),
]
## Tonight's twist, drawn from `night_events.gd` and made to happen by
## `night_event_runner.gd`. One row a night, seeded from (night, attempt, day), so
## the same night replayed the same way is the same twist and a fresh attempt is
## not. The row is drawn once, on the frame the floor is built, and the title
## screen shows the same draw before the player presses Play.
const NIGHT_EVENT_RUNNER := preload("res://scripts/night_event_runner.gd")
const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://scenes/level/level_01.tscn"),
	preload("res://scenes/level/level_02.tscn"),
	preload("res://scenes/level/level_03.tscn"),
	preload("res://scenes/level/level_04.tscn"),
	preload("res://scenes/level/level_05.tscn"),
	preload("res://scenes/level/level_06.tscn"),
	preload("res://scenes/level/level_07.tscn"),
	preload("res://scenes/level/level_08.tscn"),
]

var money := 0
var quota := 100
var level_index := 0
## How many nights this case has finished. A level opens when the one before it
## has been cleared, so this is the whole unlock rule for the levels screen.
var cleared := 0
var upgrades: Dictionary = {}
var museum: Dictionary = {}
## Permanent night rewards (see unlocks.gd): unlock id -> true.
var unlocks: Dictionary = {}
## Earned crew experience, per buddy id. The level is derived from this, so a
## save can never hold a level and an experience total that disagree.
var crew_xp: Dictionary = {"bolt": 0, "rusty": 0}
## True once an old save has been handed its conservative retro grant.
var crew_migrated := false
## Levels earned during the run being played, for the run summary.
var _crew_levelups: Array = []
## What the last summary printed about the crew.
var last_crew: Dictionary = {}
## Hub supplies: consumables used in a run + one-run preparation items.
var inventory: Dictionary = Supplies.empty_inventory()
var time_left := DEFAULT_RUN_TIME
## The clock this run started with. The summary's "time inside" is the rest of
## it, and it is read here because time_left is wound down during the night.
var run_clock_total := DEFAULT_RUN_TIME
## Quota target for THIS run (base quota scaled by difficulty + assists).
var run_quota := BASE_QUOTA
var difficulty_mode := 1
var running := true
var in_menu := false
## Tonight's draw, from the pool in `night_events.gd`. Empty until the floor is
## built; "clear" (or an empty dict) means a quiet night.
var night_event: Dictionary = {}
## The node that makes tonight's draw happen. Created with the run, torn down
## with it, and never at scene load.
var night_event_runner
var run_stats: Dictionary = {
	"runs": 0, "wins": 0, "fails": 0, "fail_streak": 0, "win_streak": 0,
	"lifetime_earned": 0, "best_earned": 0,
}
var _run_plan: Dictionary = {}
var _run_finalized := false
var _tutorial_step := -1
var _tutorial_time := 0.0

var player
var buddies := []
var monsters := []
var menu_camera: Camera3D
var hud
var run_end
var shop
var levels_screen
## Older name for the levels screen. Kept so anything that still says
## `map_select` gets the screen it means.
var map_select
var slot_select
var pause_menu
var main_menu
var settings_menu
var museum_ui
var contract_board
var hub
var about
var chat_box
var _hub_source := "run_end"
var _chat_buddy := 0
var _chat_context := "run"
var zone
var _shop_source := "run_end"
var _settings_source := "pause"
var _museum_source := "menu"
## The board contract this run is playing (empty when none was taken).
var _run_contract: Dictionary = {}
## The contract's tail for the night chip, rebuilt only when the job moves -
## the per-frame path in _process must stay allocation-free.
var _contract_chip := ""
## What the last run actually paid and what the board contract settled as. Kept
## so the summary and the probes read the same numbers the wallet got.
var last_payout: Dictionary = {}
var last_contract: Dictionary = {}
## Loot census per level index, built once per level and reused.
var _census_cache: Dictionary = {}
## What the last generated floor held, for the probes and the summary.
var last_loot_report: Dictionary = {}
## Where the player was standing before they walked into the contract room.
var _board_return: Dictionary = {}
var _board_in := false
var _board_hub_source := "run_end"
## Where the player was standing before they walked into the museum.
var _museum_return: Dictionary = {}
var _museum_in := false
var _museum_hub_source := "menu"
var _chase_check_timer := 0.0
var _menu_cam_angle := 0.0
var _wave_timer := 0.0
var _wave_first_delay := WAVE_FIRST_DELAY
var _wave_gap := 1.0
var _monster_sight_mult := 1.0
var _monster_queue: Array = []
var _monsters_active := 0
## Tonight's cast, as assigned: kept for the HUD, the crew and the probes.
var _cast_roles: Array = []
var _cast_tension := 0.0
var monsters_total := 0
var _collector_spawned := false
## Per-night rule, pressure curve and haul chain (see night_director.gd).
var night: NightDirector
var _night_chip := ""

# --- endless mode ---------------------------------------------------------
## True for the whole life of a generated floor. The autoload carries it across
## the scene reload that starts a run and the reload between cycles; nothing
## about an endless run is written into the ladder's save keys.
var endless_mode := false
var endless_depth := 1
## The generated floor for this cycle, built in _spawn_level from this data.
var _endless_layout: Dictionary = {}
## This cycle's numbers: quota, clock, monster count and sharpness.
var endless_plan: Dictionary = {}
## Set while a cleared cycle is being banked, so the pad cannot fire twice.
var _cycle_closing := false
## True while the summary of an endless run is on screen, so every way back into
## a run from there starts a fresh descent instead of the ladder.
var _endless_summary := false

# --- onboarding ----------------------------------------------------------
## The opening story and the first night's hints. Both are instantiated the
## first time they are needed, never while the level is still assembling.
var opening_video
var first_run_guide
var key_prompts

func _ready() -> void:
	# First line of the log: the build, so a log pasted into a report names the
	# exact binary it came from without anyone having to remember.
	print(BuildInfo.log_header())
	for id in Upgrades.DEFS:
		upgrades[id] = 0
	_load_save()
	# Before anything in this build can write the save, so "no file yet" still
	# means "this player has never launched the game".
	OnboardingState.begin()
	# Endless mode survives the scene reload through the autoload, the same way
	# the ladder survives it through the save. The generated floor is built in
	# _spawn_level and only there, so a ladder run pays nothing for the mode.
	endless_mode = Endless.active
	if endless_mode:
		endless_depth = Endless.depth
		_endless_layout = Endless.layout_for(endless_depth)
	# The card taken at the board belongs to this run and to nothing after it.
	# An endless run never spends the ladder's board.
	_run_contract = {} if endless_mode else Contracts.take_for_run(level_index)
	difficulty_mode = clampi(Settings.difficulty, 0, Difficulty.count() - 1)
	_prepare_run_plan()

	player = $Player
	buddies = [$Buddy, $Buddy2]
	menu_camera = $MenuCamera
	hud = $HUD
	run_end = $RunEnd
	shop = $Shop
	levels_screen = $Levels
	map_select = levels_screen
	slot_select = $SlotSelect
	pause_menu = $PauseMenu
	main_menu = $MainMenu
	settings_menu = $SettingsMenu
	museum_ui = $Museum
	museum_ui.setup(player, buddies)
	contract_board = $ContractBoard
	contract_board.setup(player, buddies)
	hub = $Hub
	about = $About
	chat_box = $ChatBox

	_spawn_level()
	# The HUD needs the room to judge its own brightness: it reads the level's
	# lights, not a flag, so a blackout and a room that was never lit both count.
	hud.bind_level($LevelRoot.get_child(0) if $LevelRoot.get_child_count() > 0 else null, player)
	_collect_world()
	AudioDirector.attach_world(player, monsters, zone)
	_setup_night()
	_apply_upgrades()
	_apply_unlocks()
	_apply_supplies()
	player.damage_taken_multiplier = float(_run_plan.get("damage", 1.0))

	for m in monsters:
		m.player = player
	for b in buddies:
		b.player = player
		b.pad_position = zone.global_position
		b.comment.connect(hud.show_subtitle)
		_wire_buddy(b)
	_prepare_monster_waves()

	player.health_changed.connect(hud.set_hp)
	player.energy_changed.connect(hud.set_energy)
	hud.set_energy(player.energy, player.max_energy)
	player.hidden_changed.connect(hud.set_hidden)
	player.crouch_changed.connect(hud.set_crouched)
	player.talked.connect(_on_player_talked)
	player.damaged.connect(_on_player_damaged)
	player.respawn_tick.connect(hud.set_respawn_countdown)
	player.flashlight_changed.connect(hud.set_flashlight)

	zone.player_arrived.connect(_on_player_arrived_pad)

	run_end.shop_requested.connect(_on_shop_requested)
	run_end.museum_requested.connect(_on_run_end_museum_requested)
	run_end.main_menu_requested.connect(_on_return_to_main_menu)
	run_end.hub_requested.connect(_on_run_end_hub_requested)
	run_end.endless_requested.connect(_on_run_end_endless)

	hub.buy_requested.connect(_on_hub_buy)
	hub.start_requested.connect(_on_hub_start)
	hub.upgrades_requested.connect(_on_hub_upgrades)
	hub.settings_requested.connect(_on_hub_settings)
	hub.chat_requested.connect(func(index: int) -> void: _open_chat(index, "hub"))
	hub.back_requested.connect(_on_hub_back)
	hub.contracts_requested.connect(_on_hub_contracts)

	chat_box.command_submitted.connect(_on_chat_command)
	chat_box.closed.connect(_on_chat_closed)
	chat_box.mic_requested.connect(_on_chat_mic)

	shop.purchase_requested.connect(_on_shop_purchase)
	shop.start_requested.connect(_on_shop_start)
	shop.back_requested.connect(_on_shop_back)

	levels_screen.level_chosen.connect(_on_level_chosen)
	levels_screen.endless_chosen.connect(_on_levels_endless)
	levels_screen.back_requested.connect(_on_levels_back)
	slot_select.case_chosen.connect(_on_case_chosen)
	slot_select.back_requested.connect(_on_slot_back)

	pause_menu.restart_requested.connect(_on_pause_restart)
	pause_menu.settings_requested.connect(_on_pause_settings)
	pause_menu.main_menu_requested.connect(_on_return_to_main_menu)
	pause_menu.quit_requested.connect(_on_pause_quit)

	main_menu.play_requested.connect(_on_menu_play)
	main_menu.shop_requested.connect(_on_menu_shop)
	main_menu.museum_requested.connect(_on_menu_museum)
	main_menu.hub_requested.connect(func() -> void: _open_hub("menu"))
	main_menu.settings_requested.connect(_on_menu_settings)
	main_menu.quit_requested.connect(_on_pause_quit)
	main_menu.about_requested.connect(_on_about_requested)
	pause_menu.about_requested.connect(_on_about_requested)

	museum_ui.back_requested.connect(_on_museum_back)
	contract_board.back_requested.connect(_on_contract_board_back)

	settings_menu.back_requested.connect(_on_settings_back)
	settings_menu.progress_reset.connect(_on_progress_reset)

	_install_onboarding()

	hud.set_money(money)
	hud.set_quota(run_quota)
	hud.set_difficulty(Difficulty.name_of(difficulty_mode), bool(_run_plan.get("adapted", false)))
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
	AudioDirector.stop_run()
	Music.play_menu()
	main_menu.open(level_index, run_quota, money, _menu_info())

func _start_run() -> void:
	in_menu = false
	running = true
	_run_finalized = false
	pause_menu.can_open = true
	hud.visible = true
	main_menu.close()
	menu_camera.current = false
	player.camera.current = true
	player.set_controls_enabled(true)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Music.play_theme(level_index)
	# The room's own sound, and the floor under the player's boots, both come from
	# one profile per place so they can never disagree.
	var tone := RoomTone.profile_for_endless(int(endless_plan.get("palette", 0))) if endless_mode \
		else RoomTone.profile_for_level(level_index)
	AudioDirector.start_run(time_left, tone)
	if player != null and player.steps != null:
		player.steps.floor_set = str(tone.get("floor", "concrete"))
	var night_note := ""
	var event_id := str(night_event.get("id", NightEvents.CLEAR))
	if event_id != NightEvents.CLEAR and not night_event.is_empty():
		night_note = "   Tonight: %s." % str(night_event["name"])
	var adapt_note := ""
	if bool(_run_plan.get("adapted", false)):
		adapt_note = "  (help mode: a little extra time)"
	if endless_mode:
		hud.set_objective("CYCLE %d — %s   ·   %s   ·   Bring $%d to the green pad.   %d monsters, %d:%02d on the clock.%s" % [
			endless_depth, str(endless_plan.get("name", "")).to_upper(),
			Difficulty.name_of(difficulty_mode), run_quota,
			int(endless_plan.get("monsters", 0)), int(time_left) / 60, int(time_left) % 60,
			adapt_note
		])
		hud.show_subtitle("A floor you have never walked. The pad is the green light: haul, extract, go deeper.")
	else:
		hud.set_objective("NIGHT %d/%d - %s  ·  %s  ·  %s. Bring $%d to the green pad.%s%s" % [
			level_index + 1, LEVEL_SCENES.size(), Levels.title(level_index),
			Levels.rule_name(level_index), Difficulty.name_of(difficulty_mode),
			run_quota, night_note, adapt_note
		])
	if endless_mode:
		_refresh_chip()
	elif night != null:
		hud.show_subtitle("%s: %s" % [night.rule_name(), night.rule_text()])
		_refresh_chip()
		if not _run_contract.is_empty():
			# The objective line, the chip and this popup are the three places
			# the job shows during a run; nothing else is added to the HUD.
			hud.show_item("CONTRACT: %s  (+$%d when met)" % [
				str(_run_contract.get("title", "")), int(_run_contract.get("bonus", 0))])
		else:
			var job := Levels.contract(level_index)
			if not job.is_empty():
				hud.show_item("CONTRACT: %s  (+$%d)" % [str(job.get("text", "")), int(job.get("bonus", 0))])
	if event_id != NightEvents.CLEAR and not night_event.is_empty():
		# The twist is a plan, not a trap: it is said in the game's own voice
		# before anything happens, and it stays on the night chip all run.
		hud.show_night_event(str(night_event.get("name", "")), str(night_event.get("line", "")))
		Sfx.play("alert", 0.75, -12.0)
	else:
		hud.show_subtitle("A quiet night. Nothing extra in the building tonight.")
	hud.show_subtitle("Buddies: [Z] Fetch aim  ·  [X] Stay  ·  [C] Distract  ·  [V] Regroup")
	_begin_tutorial()
	_guide_on_run_start()

# ---------------------------------------------------------------- tutorial

func _begin_tutorial() -> void:
	# The first night is taught by `first_run_guide`; this three-step line is
	# only the replayable fallback for a save that has already played.
	if _guide_teaches():
		return
	_tutorial_step = -1
	_tutorial_time = 0.0
	if Settings.tutorial_seen or hud == null:
		return
	_tutorial_step = 0
	_show_tutorial_step()

func _show_tutorial_step() -> void:
	match _tutorial_step:
		0:
			hud.set_objective("TUTORIAL 1/3 — WASD to move, mouse to look. Shift sprints.", 20.0)
		1:
			hud.set_objective("TUTORIAL 2/3 — Aim at a box and press E to grab it. Q drops it.", 20.0)
		2:
			hud.set_objective("TUTORIAL 3/3 — Carry loot onto the green pad. The PAD arrow leads there.", 20.0)

func _update_tutorial(delta: float) -> void:
	if _tutorial_step < 0:
		return
	_tutorial_time += delta
	var grabber = player.grabber if player != null else null
	var advanced := false
	match _tutorial_step:
		0:
			advanced = Vector2(player.velocity.x, player.velocity.z).length() > 1.0
		1:
			advanced = grabber != null and grabber.is_holding()
		2:
			advanced = zone.player_inside or zone.get_total_value() > 0
	if advanced:
		_tutorial_step += 1
		if _tutorial_step > 2:
			_finish_tutorial()
		else:
			_show_tutorial_step()
	elif _tutorial_time > 75.0:
		_finish_tutorial()

func _finish_tutorial() -> void:
	_tutorial_step = -1
	Settings.tutorial_seen = true
	Settings.save()
	hud.show_subtitle("Tutorial done. Esc opens the pause menu, settings and help.")

func _spawn_level() -> void:
	if endless_mode:
		_spawn_endless_level()
		return
	var level_scene: PackedScene = LEVEL_SCENES[clampi(level_index, 0, LEVEL_SCENES.size() - 1)]
	var level := level_scene.instantiate()
	$LevelRoot.add_child(level)
	var cart := CART_SCENE.instantiate()
	level.add_child(cart)
	cart.global_position = Vector3(8.0, 0.05, 15.0)
	cart.apply_upgrades(int(upgrades.get("cart", 0)), int(upgrades.get("cage", 0)) > 0,
		int(upgrades.get("lamp", 0)) > 0)
	# The loot is built here, on the frame the run starts, from this run's seed:
	# the hand-placed bodies in the scene are only slots. Same seed, same floor.
	_forge_loot(level)
	# The draw happens here, once, on the frame the floor exists: the pool needs
	# to know what the night asks for and how much floor there is, and nothing
	# about the twist is allowed to cost the level-assembly frame a rebuild.
	_draw_night_event()
	var baker := NAV_BAKER.new()
	baker.name = "NavBaker"
	level.add_child(baker)
	_apply_night_event_to_level(level)
	_place_mimic(level)

## This run's loot seed. A new run (a new attempt, a new night, a new day) is a
## new arrangement; the same run rebuilt is the same floor. FB_LOOT_SEED is a
## test hook so the evidence harness can hold the seed still across two runs.
func _loot_seed(index: int) -> int:
	var forced := OS.get_environment("FB_LOOT_SEED")
	if forced != "":
		return int(forced) + index * 7919
	return LootForge.night_seed(index, int(run_stats.get("runs", 0)), _today_index())

## Rebuilds a night's loot from the seed and prints what the floor is worth, so a
## balance change is visible in the log rather than felt two nights later.
func _forge_loot(level: Node3D) -> void:
	var seed_value := _loot_seed(level_index)
	var report := LootForge.populate(level, level_index, seed_value)
	print("LOOT  night %d seed %d  %d pieces  floor $%d (baseline $%d)  anchors %d  off-anchor %d  %s" % [
		level_index + 1, seed_value, int(report.get("count", 0)), int(report.get("value", 0)),
		int(report.get("baseline", 0)), int(report.get("anchors", 0)),
		int(report.get("off_anchor", 0)), str(report.get("kinds", {}))])
	last_loot_report = report

## Builds the generated floor for this cycle. Everything here happens on the
## frame an endless run starts: no geometry exists at boot, in the menu, or in a
## ladder run.
func _spawn_endless_level() -> void:
	var level = ENDLESS_LEVEL.new()
	$LevelRoot.add_child(level)
	level.build(_endless_layout, endless_plan)
	var cart := CART_SCENE.instantiate()
	level.add_child(cart)
	var spawn: Vector3 = _endless_layout["spawn"]
	cart.global_position = spawn + Vector3(2.4, 0.05, -2.0)
	cart.apply_upgrades(int(upgrades.get("cart", 0)), int(upgrades.get("cage", 0)) > 0,
		int(upgrades.get("lamp", 0)) > 0)
	var baker := NAV_BAKER.new()
	baker.name = "NavBaker"
	level.add_child(baker)
	_draw_night_event()
	_apply_night_event_to_level(level)
	_place_mimic(level)
	# The player and the crew start on the generated spawn point, facing in.
	player.global_position = spawn
	player.rotation.y = float(_endless_layout.get("spawn_yaw", 0.0))
	player.velocity = Vector3.ZERO
	for i in buddies.size():
		var buddy = buddies[i]
		if not is_instance_valid(buddy):
			continue
		buddy.global_position = spawn + Vector3(-2.0 + 4.0 * float(i), 0.1, 1.8)
		buddy.velocity = Vector3.ZERO

func _apply_night_event_to_level(level: Node) -> void:
	# Tonight's draw and the difficulty compose multiplicatively; both are bounded.
	if endless_mode:
		# A generated floor has no ladder rule; its pacing is the cycle's plan,
		# with the night's own row composing on top exactly as it does elsewhere.
		_wave_first_delay = maxf(8.0, float(endless_plan.get("first_delay", WAVE_FIRST_DELAY))
			+ float(night_event.get("first_delay", 0.0)))
		_wave_gap = maxf(0.4, float(night_event.get("gap", 1.0))
			* float(endless_plan.get("wave_gap", 1.0)))
		_monster_sight_mult = float(night_event.get("sight", 1.0)) \
			* float(endless_plan.get("sight", 1.0))
	else:
		var night_rule := Levels.rule(level_index)
		_wave_first_delay = maxf(8.0, WAVE_FIRST_DELAY
			+ float(night_event.get("first_delay", 0.0))
			+ float(_run_plan.get("first_delay", 0.0))
			+ float(night_rule.get("first_delay", 0.0)))
		_wave_gap = maxf(0.4, float(night_event.get("gap", 1.0))
			* float(_run_plan.get("wave_gap", 1.0))
			* float(night_rule.get("wave", 1.0)))
		_monster_sight_mult = float(night_event.get("sight", 1.0)) * float(_run_plan.get("sight", 1.0))
	var fog_add := float(night_event.get("fog", 0.0))
	var ambient_add := float(night_event.get("ambient", 0.0))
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

## What the draw is allowed to know about this night before anything is built:
## the night number, its job, its rule, how much floor there is and who is on it.
## Every one of these is available at the title screen too, which is why the menu
## can say what tonight is and the run can never disagree with it.
func _night_event_context() -> Dictionary:
	var contract: Dictionary = _run_contract
	if contract.is_empty() and not endless_mode:
		contract = Levels.contract(level_index)
	var loot := 0
	if endless_mode:
		loot = int(endless_plan.get("loot", 0))
	else:
		loot = int(Levels.def_at(level_index).get("loot", 0))
	return {
		"night": endless_depth - 1 if endless_mode else level_index,
		"endless": endless_mode,
		"clock": _night_length(),
		"contract": contract,
		"rule": {} if endless_mode else Levels.rule(level_index),
		"loot": loot,
		"crew": buddies.size() > 0,
		"doorways": night_event_doorways().size(),
		"unlocks": unlocks,
	}

## The length a night will run for, before it starts. The draw uses it so the
## title screen and the run see the same clock.
func _night_length() -> float:
	if endless_mode:
		return float(endless_plan.get("clock", 300.0)) * float(_run_plan.get("time", 1.0))
	return _run_time()

## The night's twist, drawn once per attempt. FB_NIGHT_EVENT pins it for the
## evidence harness, the same way FB_LOOT_SEED pins the loot; the game never
## sets either.
func _draw_night_event() -> Dictionary:
	var forced := OS.get_environment("FB_NIGHT_EVENT")
	if forced != "":
		var pinned: Dictionary = NightEvents.by_id(forced)
		if not pinned.is_empty():
			night_event = pinned
			print("EVENT  pinned %s (%s)" % [str(night_event["id"]), str(night_event["name"])])
			return night_event
	var ctx := _night_event_context()
	var night_number := int(ctx["night"])
	var forced_seed := OS.get_environment("FB_NIGHT_EVENT_SEED")
	var row: Dictionary
	if forced_seed != "":
		row = NightEvents.draw_with_seed(int(forced_seed), night_number, ctx)
	else:
		row = NightEvents.draw(night_number, int(run_stats.get("runs", 0)), _today_index(), ctx)
	night_event = row
	print("EVENT  night %d attempt %d  %s (%s)  pool %d" % [
		night_number + 1, int(run_stats.get("runs", 0)), str(row.get("id", "")),
		str(row.get("name", "")), NightEvents.pool_for(night_number, ctx).size()])
	return night_event

## Tonight's row for the title screen: the same draw the next run will make.
func night_event_preview() -> Dictionary:
	var ctx := _night_event_context()
	return NightEvents.draw(int(ctx["night"]), int(run_stats.get("runs", 0)), _today_index(), ctx)

## The doorways this floor has, for the row that folds two of them together.
## The ladder's four-room skeleton is fixed; a generated floor carries its own.
func night_event_doorways() -> Array:
	var out: Array = []
	if endless_mode:
		for door in _endless_layout.get("doors", []):
			out.append(door.get("at", Vector3.ZERO))
		return out
	for key in NavRoute.DOORS:
		for point in NavRoute.DOORS[key]:
			out.append(point)
	return out

func _collect_world() -> void:
	var zones := get_tree().get_nodes_in_group("extraction")
	zone = zones[0] if zones.size() > 0 else null
	monsters = get_tree().get_nodes_in_group("monster")

# ---------------------------------------------------------------- night rules

## Builds the night director for the loaded map: its rule, the pressure curve
## and the haul chain. It also listens for deliveries so the alarm rule can ring.
func _setup_night() -> void:
	night = NightDirector.new()
	var pad: Vector3 = zone.global_position if zone != null else Vector3.ZERO
	night.start(level_index, run_quota, pad)
	if endless_mode:
		# Endless borrows the director for its pressure curve and haul chain, and
		# nothing else: a generated floor has no ladder rule and no night job.
		night.rule = {}
		night.contract = {}
		night.run_length = maxf(time_left, 1.0)
	# A card taken at the board is this run's job; the night's own contract
	# steps aside so nothing is counted or paid twice.
	elif not _run_contract.is_empty():
		night.contract = {}
		Contracts.begin(_run_contract)
	var level := $LevelRoot.get_child(0) if $LevelRoot.get_child_count() > 0 else null
	night.apply_to_level(level)
	night.stage_reached.connect(_on_night_stage)
	night.contract_changed.connect(func(progress: int, target: int) -> void:
		_refresh_chip()
		hud.show_item("Contract %d/%d" % [progress, target])
	)
	night.contract_complete.connect(func(text: String, bonus: int) -> void:
		hud.show_subtitle("CONTRACT DONE - %s.  +$%d." % [text, bonus])
		Sfx.play("deliver", 1.15, -5.0)
	)
	night.noise_pulse.connect(func(pos: Vector3, loudness: float) -> void:
		NoiseBus.emit_noise(pos, loudness)
	)
	if zone != null:
		zone.loot_entered.connect(_on_loot_reached_pad)
	# The runner is created with the run and builds its own nodes on its first
	# tick, one frame after the level has finished assembling.
	night_event_runner = NIGHT_EVENT_RUNNER.new()
	night_event_runner.name = "NightEvent"
	add_child(night_event_runner)
	night_event_runner.setup(self, night_event, _level_node())

## Half the quota: the house notices and lets one more monster in early.
## 85%: the final haul pays extra (handled inside the director).
func _on_night_stage(stage_number: int, title: String, line: String) -> void:
	hud.set_objective("%s — %s" % [title, line], 7.0)
	hud.show_subtitle(line)
	Sfx.play("alert", 1.0, -6.0)
	if stage_number == 1:
		_wave_gap = maxf(0.4, _wave_gap * 0.85)
		_release_one_monster()
	elif stage_number == 2:
		Sfx.play("deliver", 1.05, -8.0)

## One body reached the pad: count it once for the night contract.
func _on_loot_reached_pad(body: Node3D) -> void:
	if body == null or not is_instance_valid(body):
		return
	if bool(body.get("delivered")):
		return
	body.set("delivered", true)
	if night != null:
		night.apply_wilt(body)
		night.note_loot(body)
	Contracts.note_delivery(body)
	_refresh_chip()

## Pulls the next queued monster in right now (or the Collector if the queue is
## already empty), so the midpoint of a run always raises the temperature.
func _release_one_monster() -> void:
	if not _monster_queue.is_empty():
		var m = _monster_queue.pop_front()
		if not is_instance_valid(m):
			_release_one_monster()
			return
		_activate_monster(m, _monster_spawn_point())
		_monsters_active += 1
		monsters_total = maxi(monsters_total, _monsters_active)
		hud.set_threat(_monsters_active, monsters_total)
	elif not _collector_spawned:
		_collector_spawned = true
		_spawn_collector()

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

	var reach_level: int = int(upgrades.get("reach", 0))
	if reach_level > 0:
		var ray = player.get_node_or_null("Head/GrabRay")
		if ray != null:
			ray.target_position = Vector3(ray.target_position.x, ray.target_position.y,
				ray.target_position.z - 0.6 * reach_level)

	var buddy_level: int = int(upgrades["buddy"])
	if buddy_level > 0:
		var buddy_mult := 1.0 + 0.08 * buddy_level
		for b in buddies:
			b.move_speed *= buddy_mult
			b.carry_speed *= buddy_mult

# ---------------------------------------------------------------- crew levels

## Puts the saved level on a buddy and starts listening to what it does. The
## level is read from the experience ledger, never stored separately.
func _wire_buddy(buddy) -> void:
	if buddy == null or not is_instance_valid(buddy):
		return
	var id := str(buddy.get("buddy_id"))
	if not Crew.has(id):
		return
	if not buddy.xp_earned.is_connected(_on_buddy_xp):
		buddy.xp_earned.connect(_on_buddy_xp)
	var banked := int(crew_xp.get(id, 0))
	buddy.set_progress(Crew.level_for_xp(banked), banked)

func _buddy_by_id(id: String):
	for b in buddies:
		if is_instance_valid(b) and str(b.get("buddy_id")) == id:
			return b
	return null

func crew_xp_of(id: String) -> int:
	return int(crew_xp.get(id, 0))

func crew_level_of(id: String) -> int:
	return Crew.level_for_xp(crew_xp_of(id))

func _on_buddy_xp(id: String, amount: int, reason: String) -> void:
	add_crew_xp(id, amount, reason)

## The one place experience is banked. A level that is crossed here is announced
## by the buddy, shown on the HUD and carried to the run summary.
func add_crew_xp(id: String, amount: int, reason := "") -> void:
	if not Crew.has(id) or amount <= 0:
		return
	var before_level := Crew.level_for_xp(crew_xp_of(id))
	crew_xp[id] = crew_xp_of(id) + amount
	var after_level := Crew.level_for_xp(crew_xp_of(id))
	var levelled := after_level > before_level
	var buddy = _buddy_by_id(id)
	if buddy != null:
		# The body always carries the banked total, so the panel and the ledger
		# can never disagree; a level that was crossed also gets announced.
		buddy.set_progress(after_level, crew_xp_of(id), levelled)
	if not levelled:
		return
	var entry := {
		"id": id,
		"name": Crew.name_of(id),
		"from": before_level,
		"to": after_level,
		"gear": Crew.gear_line(after_level),
		"line": Crew.level_line(id, after_level),
	}
	_crew_levelups.append(entry)
	if hud != null:
		hud.show_item("%s reached level %d" % [Crew.name_of(id), after_level])
	_save()

## The crew rows the prep hub and the probes read: one dictionary per buddy.
func crew_state() -> Array:
	var out: Array = []
	for id in Crew.ROSTER:
		var banked := crew_xp_of(id)
		var level := Crew.level_for_xp(banked)
		out.append({
			"id": id,
			"name": Crew.name_of(id),
			"role": str(Crew.DEFS[id].get("role", "")),
			"level": level,
			"xp": banked,
			"text": Crew.hud_text(banked),
			"next": Crew.next_text(banked),
			"line": Crew.level_line(id, mini(level + 1, Crew.MAX_LEVEL)),
			"gear": Crew.gear_line(level),
		})
	return out

# ---------------------------------------------------------------- night rewards

func has_unlock(id: String) -> bool:
	return bool(unlocks.get(id, false))

func unlock_count() -> int:
	return unlocks.size()

## Permanent perks from cleared nights. Runs right after the shop upgrades so a
## perk stacks on top of what the player bought, never instead of it.
func _apply_unlocks() -> void:
	if has_unlock("frosted_lens"):
		var level := $LevelRoot.get_child(0) if $LevelRoot.get_child_count() > 0 else null
		if level != null:
			for node in level.find_children("*", "RigidBody3D", true, false):
				if not node.is_in_group("loot"):
					continue
				var current = node.get("break_speed")
				if current != null:
					node.set("break_speed", float(current) * 1.12)
	if has_unlock("boiler_valve"):
		player.max_hp += 15.0
		player.hp = player.max_hp
	if has_unlock("windup_bunny"):
		for b in buddies:
			if is_instance_valid(b):
				b.regen_mult *= 1.3
	if has_unlock("diving_bell"):
		player.walk_speed *= 1.06
		player.sprint_speed *= 1.06

## Grants the reward for a night the first time it is cleared. Returns the def
## that was just unlocked, or an empty dict when the night was already done.
func _grant_unlock(night_index: int) -> Dictionary:
	var def := Unlocks.def_for_night(night_index)
	if def.is_empty():
		return {}
	var id := str(def.get("id", ""))
	if id == "" or has_unlock(id):
		return {}
	unlocks[id] = true
	return def

## The perk lines the prep hub lists, one per cleared night.
func unlock_lines() -> Array:
	var lines: Array = []
	for def in Unlocks.DEFS:
		if has_unlock(str(def["id"])):
			lines.append("%s — %s" % [str(def["name"]), str(def["text"])])
	return lines

## Preparation items are used up when a run starts (they last one run only).
func _apply_supplies() -> void:
	if has_unlock("storage_keyring") and int(inventory.get("medkit", 0)) <= 0:
		inventory["medkit"] = 1
	var patch := int(inventory.get("patch", 0))
	if patch > 0:
		player.max_hp += 20.0 * patch
		player.hp = player.max_hp
		inventory["patch"] = 0
	if int(inventory.get("boost", 0)) > 0:
		player.walk_speed *= 1.10
		player.sprint_speed *= 1.10
		inventory["boost"] = 0
	if int(inventory.get("sparkplug", 0)) > 0:
		for b in buddies:
			if is_instance_valid(b):
				b.regen_mult *= 1.6
		inventory["sparkplug"] = 0
	_save()

func _run_time() -> float:
	var plan_mult := float(_run_plan.get("time", 1.0))
	return Levels.run_time(level_index) * plan_mult

# ---------------------------------------------------------------- monster waves

# The map starts calm: one monster (or none) is out, the rest crawl in from
# far-away doors every minute or so, so the pressure builds during the run.
func _prepare_monster_waves() -> void:
	_assign_monster_roles()
	monsters_total = monsters.size()
	_monsters_active = 0
	_monster_queue.clear()
	_collector_spawned = false
	var opening := WAVE_INITIAL_ACTIVE
	if endless_mode:
		opening = mini(monsters.size(), maxi(1, int(endless_plan.get("monsters", 2)) / 2))
	else:
		opening = maxi(opening, NightCast.initial_active(level_index))
	for i in monsters.size():
		var m = monsters[i]
		if i < opening:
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

## Tonight's cast, from the ladder table in `night_cast.gd`. Every night hands
## the room a different set of senses instead of the same two jobs with a bigger
## number on them; the level keeps its own spawn points for the bodies it owns and
## anything past that is spawned from the same scene at run start.
##
## This runs once per run, from `_prepare_monster_waves`, and never from a scene
## load: a role change can rebuild a silhouette, and a rebuild while the level is
## still being assembled is exactly what starved the chase probe before.
func _assign_monster_roles() -> void:
	var tension := clampf(float(level_index) / float(maxi(LEVEL_SCENES.size() - 2, 1)), 0.0, 1.0)
	if endless_mode:
		# A generated floor has no night number: depth is the pressure.
		tension = clampf(float(endless_depth - 1) / 10.0, 0.0, 1.0)
	tension = clampf(tension + 0.08 * float(maxi(difficulty_mode - 1, 0)), 0.0, 1.0)
	var cast: Array = NightCast.cast_for_depth(endless_depth, maxi(monsters.size(), 2))
	if not endless_mode:
		cast = NightCast.cast_for(level_index)
	_cast_tension = tension
	_cast_roles = cast
	var live: Array = []
	for m in monsters:
		if is_instance_valid(m):
			live.append(m)
	for i in mini(live.size(), cast.size()):
		_dress_monster(live[i], cast[i], tension)
	# A cast bigger than the level's own roster brings the extra bodies in.
	for i in range(live.size(), cast.size()):
		var level := _level_node()
		if level == null:
			break
		var extra = COLLECTOR_SCENE.instantiate()
		level.add_child(extra)
		monsters.append(extra)
		live.append(extra)
		_dress_monster(extra, cast[i], tension)

## Give one body its night job: role, name, colour, and the signals the HUD and
## the crew need from it.
func _dress_monster(m, entry: Dictionary, tension: float) -> void:
	if m == null or not is_instance_valid(m):
		return
	var role_id := int(entry.get("role", 0))
	m.set("display_name", str(entry.get("name", "MONSTER")))
	m.set("body_color", entry.get("color", Color(0.4, 0.2, 0.2)))
	m.set("look", int(entry.get("look", 0)))
	m.call("assign_role", role_id, tension)
	if role_id == NightCast.STALKER:
		if not m.interest_started.is_connected(_on_monster_interest_started):
			m.interest_started.connect(_on_monster_interest_started)
		if not m.interest_lost.is_connected(_on_monster_interest_lost):
			m.interest_lost.connect(_on_monster_interest_lost)
	if not m.tell.is_connected(_on_monster_tell):
		m.tell.connect(_on_monster_tell)

func _level_node() -> Node:
	if zone != null and is_instance_valid(zone) and zone.get_parent() != null:
		return zone.get_parent()
	return $LevelRoot.get_child(0) if $LevelRoot.get_child_count() > 0 else null

## The tells the player should hear about without being told what to do: the
## brute winding up, the mimic calling out, a listener giving up on you.
func _on_monster_tell(monster, kind: String) -> void:
	if monster == null or not is_instance_valid(monster):
		return
	match kind:
		"windup":
			AudioDirector.duck(2.2)
			if hud != null:
				hud.show_subtitle("Something enormous shifts its weight.")
		"charge":
			AudioDirector.duck(1.4)
			_shake_camera(0.35)
		"wall":
			if hud != null:
				hud.show_subtitle("%s hits the wall and stays down." % str(monster.get("display_name")))
		"call":
			if hud != null:
				hud.show_subtitle("A crew voice calls out from a room you did not clear.")
		"reveal":
			AudioDirector.duck(2.6)
			_shake_camera(0.5)
			if hud != null:
				hud.show_subtitle("That was not one of yours.")
			for b in buddies:
				if is_instance_valid(b) and b.has_method("shout"):
					b.call("shout", "That's not us! That was never us!")
					break
		"lost":
			if hud != null and int(monster.get("role")) == NightCast.LISTENER:
				hud.show_subtitle("%s stops listening." % str(monster.get("display_name")))
		_:
			pass

func _shake_camera(amount: float) -> void:
	if player != null and is_instance_valid(player) and player.has_method("shake"):
		player.call("shake", amount)

func _on_monster_interest_started(monster, what: String) -> void:
	if hud != null:
		hud.show_subtitle("%s smells the %s you are carrying." % [
			str(monster.get("display_name")), what])
	var line := "Boss! That thing just turned toward the loot. Drop it or move!"
	if buddies.size() > 0 and is_instance_valid(buddies[0]):
		buddies[0].call("shout", line)

func _on_monster_interest_lost(monster) -> void:
	if hud != null:
		hud.show_subtitle("%s lost the scent." % str(monster.get("display_name")))

func _deactivate_monster(m) -> void:
	if m == null:
		return
	m.visible = false
	m.process_mode = Node.PROCESS_MODE_DISABLED
	m.collision_layer = 0
	if m.hitbox != null:
		m.hitbox.monitoring = false
	m.global_position = Vector3(0.0, -80.0, 0.0)

## One run's plan: mode multipliers + bounded assistance for THIS run only.
func _prepare_run_plan() -> void:
	_run_plan = Difficulty.run_plan(difficulty_mode, Settings.adaptive_assist,
		int(run_stats.get("fail_streak", 0)), int(run_stats.get("win_streak", 0)))
	if endless_mode:
		# One plan per cycle, sized from the floor that was just generated, so
		# the quota printed at the start is the quota the pad is measured against.
		endless_plan = Endless.plan_for(endless_depth, _endless_layout)
		run_quota = maxi(50, int(round(float(endless_plan["quota"])
			* float(_run_plan.get("quota", 1.0)))))
		time_left = float(endless_plan["clock"]) * float(_run_plan.get("time", 1.0))
	else:
		run_quota = maxi(10, int(round(float(quota)
			* float(_run_plan.get("quota", 1.0)) * Levels.rule_quota(level_index))))
		time_left = _run_time()
	run_clock_total = time_left
	_run_finalized = false
	if player != null:
		player.damage_taken_multiplier = float(_run_plan.get("damage", 1.0))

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
		if not is_instance_valid(m):
			continue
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

	time_left = maxf(time_left - delta * _event_time_rate(), 0.0)
	AudioDirector.set_time_left(time_left)
	hud.set_time(time_left)
	hud.set_supplies(int(inventory.get("medkit", 0)), int(inventory.get("battery", 0)))
	var pad_value: int = zone.get_total_value()
	hud.set_run_progress(pad_value, run_quota)
	if night_event_runner != null:
		night_event_runner.tick(delta)
	if night != null:
		night.tick(delta, pad_value, player.global_position)
		var chip: String = _night_chip_text()
		if chip != _night_chip:
			_night_chip = chip
			hud.set_night(_night_chip)
	hud.on_pad_value_changed(pad_value, night.last_note if night != null else "")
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
		_update_buddy_hud()

	_update_monster_waves(delta)
	_update_tutorial(delta)

	if Input.is_action_just_pressed("chat"):
		_open_chat(0, "run")
		return
	if Input.is_action_just_pressed("voice_talk"):
		_voice_push()
		return

	_handle_buddy_orders()

	var grabber = player.grabber
	var pad_shut: bool = night_event_runner != null and not night_event_runner.can_extract()
	if zone.player_inside:
		if pad_value >= run_quota and not pad_shut:
			if endless_mode:
				_end_endless_cycle()
			else:
				_end_run()
			return
		var need := run_quota - pad_value
		hud.set_carry(_carry_label(grabber))
		if pad_shut:
			# The pad is dead: it takes nothing and ends nothing until it comes
			# back. Standing on it with the quota in hand is a wait, not a win.
			hud.set_prompt("THE PAD IS SHUT — %d.  It takes nothing until it opens." % int(ceil(night_event_runner.pad_seconds_left())))
		else:
			var pad_hint := ""
			if grabber.towing_cart != null:
				pad_hint = "  [E] Release cart."
			elif grabber.held != null and int(grabber.held.get("required_carriers")) > 1:
				pad_hint = "  %s." % _hold_hint(grabber)
			if endless_mode:
				hud.set_prompt("On Extraction Pad — need $%d more!%s  [G] Bank and end the run" % [need, pad_hint])
			else:
				hud.set_prompt("On Extraction Pad — need $%d more!%s  [G] Extract early" % [need, pad_hint])
			if Input.is_action_just_pressed("extract"):
				if endless_mode:
					_end_endless_run(true)
				else:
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
			hud.set_prompt(_energy_hint() if player.energy_ratio() < 0.5 else "")

	if time_left <= 0.0:
		if endless_mode:
			_end_endless_run(false)
		else:
			_end_run()

# Z/X/C/V give the buddies simple orders: fetch the aimed item, guard a spot,
# distract a monster, or regroup. Commands are ignored while they already carry.
func _handle_buddy_orders() -> void:
	if not player.alive or player.hidden:
		return
	if Input.is_action_just_pressed("use_item"):
		_use_item()
	if Input.is_action_just_pressed("buddy_energy"):
		_request_energy()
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

## H: the closest buddy that can help gives a spark. Otherwise the HUD says
## why the closest buddy could not.
func _request_energy() -> void:
	if player.energy_ratio() >= 0.95:
		hud.show_energy_note("Your energy is already full.")
		return
	var candidates: Array = []
	for b in _buddies_by_distance(player.global_position):
		if is_instance_valid(b):
			candidates.append(b)
	for b in candidates:
		if b.give_energy(player):
			hud.show_energy_note("%s hands you %d energy." % [b.buddy_name, int(b.energy_gift)])
			return
	hud.show_energy_note(_energy_refusal(candidates[0] if not candidates.is_empty() else null))

## Why a buddy said no, most useful reason first.
func _energy_refusal(buddy) -> String:
	if buddy == null:
		return "No buddy nearby to help."
	if buddy.global_position.distance_to(player.global_position) > buddy.gift_range:
		return "Get closer to %s (within %dm)." % [buddy.buddy_name, int(buddy.gift_range)]
	if buddy.is_busy():
		return "%s is busy (%s)." % [buddy.buddy_name, str(buddy.status_text()).to_lower()]
	if buddy.gift_timer > 0.0:
		return "%s needs %ds before another spark." % [buddy.buddy_name, int(ceil(buddy.gift_timer))]
	return "%s is low on charge (%d%%)." % [buddy.buddy_name, buddy.energy_percent()]

## R: use the most useful supply (med kit first when hurt, then battery).
func _use_item() -> void:
	var healed := 0.0
	if player.hp < player.max_hp and int(inventory.get("medkit", 0)) > 0:
		healed = player.heal(40.0)
		if healed > 0.0:
			inventory["medkit"] = int(inventory["medkit"]) - 1
			_save()
			hud.show_item("Med Kit used: +%d HP" % int(round(healed)))
			Sfx.play("buy", 1.1, -9.0)
			return
	if player.energy_ratio() < 0.9 and int(inventory.get("battery", 0)) > 0:
		var gained: float = player.add_energy(50.0)
		if gained > 0.5:
			inventory["battery"] = int(inventory["battery"]) - 1
			_save()
			hud.show_item("Battery used: +%d energy" % int(round(gained)))
			Sfx.play("pickup", 1.2, -9.0)
			return
	hud.show_item("No supplies needed right now. Buy more in the Hub.")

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

func _energy_hint() -> String:
	for b in buddies:
		if is_instance_valid(b) and b.can_give_energy(player):
			return "[H] %s can give you a spark" % b.buddy_name
	if int(inventory.get("medkit", 0)) + int(inventory.get("battery", 0)) > 0:
		return "Low energy: [R] use a supply"
	return "Low energy: get close to a buddy and press [H]"

func _update_buddy_hud() -> void:
	var on_floor := 0
	for b in buddies:
		if not is_instance_valid(b):
			continue
		var bid := str(b.get("buddy_id"))
		var away := float(b.get("panic_left")) if bool(b.call("is_panicking")) else 0.0
		if away <= 0.0:
			on_floor += 1
		hud.set_crew_row(bid, {
			"name": str(b.buddy_name),
			"level": Crew.level_for_xp(crew_xp_of(bid)),
			"xp": crew_xp_of(bid),
			"energy": int(b.energy_percent()),
			"key": str(b.call("status_key")),
			"detail": str(b.call("status_detail")),
			"meters": float(b.call("status_meters")),
			"job": float(b.call("job_progress")),
			"away": away,
		})
	hud.set_crew_count(on_floor, buddies.size())

## Night chip: the night, its rule, live pressure, and the job in hand.
func _refresh_chip() -> void:
	if hud == null or night == null:
		return
	_contract_chip = Contracts.chip_suffix()
	_night_chip = night.chip_text(LEVEL_SCENES.size()) + _event_chip() + _contract_chip
	hud.set_night(_night_chip)

## How fast the night's clock is running right now. One row speeds it up for a
## stretch; every other row (and every quiet night) is exactly 1.
func _event_time_rate() -> float:
	if night_event_runner == null or not is_instance_valid(night_event_runner):
		return 1.0
	return night_event_runner.time_rate()

## Tonight's twist, on the chip beside the night's own rule, so a player who
## looked away during the opening card can still read what tonight is.
func _event_chip() -> String:
	var id := str(night_event.get("id", NightEvents.CLEAR))
	if night_event.is_empty() or id == NightEvents.CLEAR:
		return ""
	return "  ·  " + str(night_event.get("name", "")).to_upper()

## Total number of finds in the museum (every delivered item, not just types).
func _museum_finds() -> int:
	var total := 0
	for key in museum:
		total += int(museum[key].get("count", 0))
	return total

func _menu_info() -> Dictionary:
	var preview := night_event_preview()
	return {
		"runs": int(run_stats.get("runs", 0)),
		"wins": int(run_stats.get("wins", 0)),
		"types": museum.size(),
		"finds": _museum_finds(),
		"tonight": str(preview.get("name", "")),
		"tonight_id": str(preview.get("id", NightEvents.CLEAR)),
		"tonight_line": str(preview.get("line", "")),
	}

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

# ---------------------------------------------------------------- hub

func _on_run_end_hub_requested() -> void:
	_endless_summary = false
	_open_hub("run_end")

func _open_hub(source: String) -> void:
	_hub_source = source
	run_end.visible = false
	shop.visible = false
	settings_menu.close()
	main_menu.close()
	hud.visible = false
	pause_menu.can_open = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play_menu()
	hub.open(_hub_state())

func _hub_state() -> Dictionary:
	var buddy_state: Array = []
	for b in buddies:
		if is_instance_valid(b):
			var bid := str(b.get("buddy_id"))
			buddy_state.append({"id": bid, "name": str(b.buddy_name),
				"energy": int(b.energy_percent()),
				"status": str(b.status_text()),
				"level": Crew.level_for_xp(crew_xp_of(bid)),
				"xp": crew_xp_of(bid),
				"xp_text": Crew.hud_text(crew_xp_of(bid)),
				"next": Crew.next_text(crew_xp_of(bid))})
	return {
		"map": Levels.title(level_index),
		"difficulty": Difficulty.name_of(difficulty_mode),
		"wallet": money,
		"hp": int(round(player.hp)), "max_hp": int(round(player.max_hp)),
		"energy": int(round(player.energy)), "max_energy": int(round(player.max_energy)),
		"quota": run_quota,
		"inventory": inventory,
		"perks": unlock_lines(),
		"unlocks": unlock_count(),
		"unlock_total": Unlocks.count(),
		"buddies": buddy_state,
		"crew": crew_state(),
	}

func _on_hub_buy(id: String) -> void:
	if not Supplies.has(id):
		return
	var owned := int(inventory.get(id, 0))
	if owned >= Supplies.max_stack(id):
		return
	var price := Supplies.price_of(id)
	if money < price:
		return
	money -= price
	inventory[id] = owned + 1
	_save()
	hud.set_money(money)
	Sfx.play("buy", 1.05, -8.0)
	hub.refresh(_hub_state())

func _on_hub_start() -> void:
	if chat_box.visible:
		return
	Settings.start_in_menu = false
	hub.visible = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_hub_upgrades() -> void:
	_shop_source = "hub"
	shop.open(money, upgrades, unlocks, "Start Next Run")

func _on_hub_settings() -> void:
	_settings_source = "hub"
	settings_menu.open()

func _on_hub_back() -> void:
	_endless_summary = false
	Endless.finish_run()
	hub.visible = false
	if _hub_source == "menu":
		_on_return_to_main_menu()
		return
	run_end.visible = true
	run_end.unlock()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------- buddy chat

func _buddy_name(index: int) -> String:
	if index >= 0 and index < buddies.size() and is_instance_valid(buddies[index]):
		return str(buddies[index].buddy_name)
	return "Buddy"

func _open_chat(index: int, context: String) -> void:
	_chat_context = context
	_chat_buddy = clampi(index, 0, maxi(buddies.size() - 1, 0))
	hub.visible = false
	var name := _buddy_name(_chat_buddy)
	var intro := _strip_name(BuddyDialogue.reply(_chat_buddy, "hello", {}), name)
	chat_box.open(_chat_buddy, name, intro)
	if context == "run":
		get_tree().paused = true

func _on_chat_closed() -> void:
	if _chat_context == "hub":
		_open_hub(_hub_source)
	else:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Push-to-talk. With no local recognizer this always falls back to typing and
## says why - it never pretends to have heard something.
func _voice_push() -> void:
	var heard := Voice.listen_once(2.5)
	_open_chat(0, "run")
	if heard.is_empty():
		chat_box.say("System", Voice.input_status(), -1)
		return
	chat_box.say("You", heard, -1)
	_on_chat_command(heard)

func _on_chat_mic() -> void:
	var heard := Voice.listen_once(2.5)
	chat_box.refresh_voice_state()
	if heard.is_empty():
		chat_box.say("System", Voice.input_status(), -1)
		return
	chat_box.say("You", heard, -1)
	_on_chat_command(heard)

func _on_chat_command(text: String) -> void:
	var parsed := BuddyDialogue.parse(text)
	var intent := str(parsed["intent"])
	var index := int(parsed["buddy"])
	if index < 0:
		index = _chat_buddy
	index = clampi(index, 0, maxi(buddies.size() - 1, 0))
	if buddies.is_empty() or not is_instance_valid(buddies[index]):
		chat_box.say("System", "That buddy is not here right now.", -1)
		return
	var buddy = buddies[index]
	var name: String = str(buddy.buddy_name)
	var line := _apply_chat_intent(buddy, index, intent)
	var body := _strip_name(line, name)
	chat_box.say(name, body, index)
	if _chat_context == "run" and hud.visible:
		hud.show_subtitle("%s: %s" % [name, body])
	Voice.speak(body, index)

func _apply_chat_intent(buddy, index: int, intent: String) -> String:
	var distance: float = player.global_position.distance_to(buddy.global_position)
	match intent:
		"follow", "regroup":
			buddy.command_regroup()
		"stay":
			buddy.command_stay()
		"fetch":
			var loot = _fetch_target()
			if loot == null:
				return "%s: Point at something loose and I'll grab it." % buddy.buddy_name
			if not buddy.command_fetch(loot):
				return "%s: I'm already carrying something!" % buddy.buddy_name
		"distract":
			var monster = _nearest_active_monster(45.0)
			if monster == null:
				return "%s: Nothing close enough to bother." % buddy.buddy_name
			if not buddy.command_distract(monster):
				return "%s: I'm busy! Distract it yourself." % buddy.buddy_name
		"energy":
			var full: bool = player.energy_ratio() >= 0.95
			var can: bool = buddy.can_give_energy(player)
			if can:
				buddy.give_energy(player)
			return BuddyDialogue.reply(index, "energy", {
				"busy": buddy.is_busy(),
				"distance": distance,
				"range": buddy.gift_range,
				"energy_full": full,
				"cooldown": buddy.gift_timer > 0.0,
				"can_give": can,
			})
	return BuddyDialogue.reply(index, intent, {})

func _strip_name(line: String, buddy_name: String) -> String:
	var prefix := buddy_name + ": "
	if line.begins_with(prefix):
		return line.substr(prefix.length())
	return line

func _on_player_arrived_pad() -> void:
	if not running or _run_finalized:
		return
	if zone.get_total_value() >= run_quota \
			and (night_event_runner == null or night_event_runner.can_extract()):
		# The pad Area3D fires before _process sees the player standing on it,
		# so both paths have to know which mode is running.
		if endless_mode:
			_end_endless_cycle()
		else:
			_end_run()

func _on_player_damaged(_amount: float) -> void:
	hud.trigger_damage_flash()
	Contracts.note_damage()
	_refresh_chip()

func _on_player_talked() -> void:
	hud.show_subtitle("You: (shouting) ...something heard that")

# ---------------------------------------------------------------- endless run

## The HUD chip during an endless run: cycle, floor name, pressure and chain.
## The ladder's chip comes from the director; a generated floor has no night
## number, so it gets its own line built from the same live state.
func _night_chip_text() -> String:
	if not endless_mode:
		return night.chip_text(LEVEL_SCENES.size()) + _event_chip() + _contract_chip
	var text := "CYCLE %d  ·  %s" % [endless_depth, str(endless_plan.get("name", "")).to_upper()]
	if night != null:
		if night.stage >= 2:
			text += "  ·  FINAL HAUL"
		elif night.stage == 1:
			text += "  ·  HOUSE AWAKE"
		if night.chain > 1:
			text += "  ·  CHAIN %d" % night.chain
	return text + _event_chip()

## Cash for a banked cycle: the director's haul chain and final-haul bonus, plus
## the shop's Bun Idol if it was bought. No ladder streak: a streak is a ladder
## thing and endless has a record instead.
func _endless_payout(earned: int) -> Dictionary:
	var paid: Dictionary = night.payout(earned, 0) if night != null else {
		"base": earned, "total": earned, "rule": 0, "chain": 0, "streak": 0,
		"rule_percent": 0, "streak_percent": 0}
	var total := int(paid.get("total", earned))
	var idol_level := int(upgrades.get("idol", 0))
	if idol_level > 0:
		var idol := int(round(float(total) * 0.10 * float(idol_level)))
		paid["idol"] = idol
		total += idol
	paid["total"] = total
	return paid

## The cycle's quota reached the pad: bank it, say so, then generate the next
## floor. This is the "go deeper" path, so it never ends the run.
func _end_endless_cycle() -> void:
	if _cycle_closing or _run_finalized or not running:
		return
	_cycle_closing = true
	running = false
	Music.set_chase_intensity(false)
	var earned: int = zone.get_total_value() if zone != null else 0
	var paid := _endless_payout(earned)
	money += int(paid.get("total", earned))
	var delivered := _record_museum()
	Endless.note_cycle(int(paid.get("total", earned)))
	for b in buddies:
		if is_instance_valid(b):
			add_crew_xp(str(b.get("buddy_id")), Crew.award("run_won"), "run_won")
	last_payout = paid.duplicate(true)
	if night_event_runner != null and is_instance_valid(night_event_runner):
		night_event_runner.teardown()
	_release_claims()
	_save()
	hud.set_money(money)
	hud.set_objective("CYCLE %d CLEARED — +$%d banked. Going deeper..." % [
		endless_depth, int(paid.get("total", earned))], 6.0)
	hud.show_item("CYCLE %d CLEARED   +$%d   (%d items)" % [
		endless_depth, int(paid.get("total", earned)), delivered])
	Sfx.play("deliver", 1.15, -5.0)
	player.set_controls_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(2.6).timeout
	Endless.next_cycle()
	get_tree().paused = false
	get_tree().reload_current_scene()

## The run over: the quota was missed, the clock ran out, or he banked what was
## on the pad with G. The record is written here and nowhere else.
func _end_endless_run(banked: bool) -> void:
	if not running or _run_finalized:
		return
	_run_finalized = true
	running = false
	Music.set_chase_intensity(false)
	var earned := 0
	var paid: Dictionary = {}
	var delivered := 0
	if banked:
		earned = zone.get_total_value() if zone != null else 0
		paid = _endless_payout(earned)
		money += int(paid.get("total", earned))
		delivered = _record_museum()
	AudioDirector.end_run(banked)
	var run_total := Endless.run_earned + int(paid.get("total", earned))
	var reason := "run_won" if banked else "run_lost"
	for b in buddies:
		if is_instance_valid(b):
			add_crew_xp(str(b.get("buddy_id")), Crew.award(reason), reason)
	last_crew = {
		"levels": _crew_levelups.duplicate(true),
		"xp": crew_xp.duplicate(true),
		"rows": crew_state(),
	}
	_crew_levelups.clear()
	var record := Endless.record_run(endless_depth, run_total)
	_endless_summary = true
	last_payout = paid.duplicate(true)
	if night_event_runner != null and is_instance_valid(night_event_runner):
		night_event_runner.teardown()
	_release_claims()
	_update_buddy_hud()
	_save()
	run_end.show_result({
		"earned": run_total,
		"quota": run_quota,
		"time": clampf(run_clock_total - time_left, 0.0, run_clock_total),
		"career": {
			"runs": int(run_stats.get("runs", 0)),
			"wins": int(run_stats.get("wins", 0)),
			"lifetime": int(run_stats.get("lifetime_earned", 0)),
		},
		"wallet": money,
		"items": delivered,
		"success": banked,
		"difficulty": Difficulty.name_of(difficulty_mode),
		"museum_new": 0,
		"next_note": "",
		"paid": paid,
		"ladder_cleared": false,
		"unlock": {},
		"unlock_count": unlock_count(),
		"unlock_total": Unlocks.count(),
		"night_name": "",
		"next_night": "",
		"next_title": "",
		"next_quota": 0,
		"contract": {},
		"crew": last_crew,
		"endless": record,
	})
	pause_menu.can_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

## Ends the run exactly once. Rewards follow the success rules; delivered items
## are recorded in the museum on BOTH outcomes (partial progression), but money,
## quota growth and level advance only happen on success.
func _end_run() -> void:
	if not running or _run_finalized:
		return
	_run_finalized = true
	running = false
	Music.set_chase_intensity(false)
	var earned: int = zone.get_total_value() if zone != null else 0
	var current_quota := run_quota
	var cleared_night := level_index
	var success := earned >= current_quota
	AudioDirector.end_run(success)
	var ladder_cleared := success and level_index == LEVEL_SCENES.size() - 1
	if ladder_cleared:
		# The eight-night ladder is finished: endless mode opens here.
		Endless.unlock()
	var paid: Dictionary = night.payout(earned, int(run_stats.get("win_streak", 0))) \
		if night != null else {"base": earned, "total": earned, "rule": 0, "chain": 0,
			"streak": 0, "rule_percent": 0, "streak_percent": 0}
	# The board contract settles here, before the idol and the ladder, so every
	# multiplier downstream sees the same money the summary prints.
	var board: Dictionary = Contracts.settle(success, time_left,
		night.run_length if night != null else DEFAULT_RUN_TIME)
	last_contract = board
	if int(board.get("paid", 0)) > 0:
		paid["board"] = int(board["paid"])
		paid["total"] = int(paid.get("total", earned)) + int(board["paid"])
	var idol_level: int = int(upgrades.get("idol", 0))
	if success and idol_level > 0:
		var idol_bonus := int(round(float(paid.get("total", earned)) * 0.10 * float(idol_level)))
		paid["idol"] = idol_bonus
		paid["total"] = int(paid.get("total", earned)) + idol_bonus
	if ladder_cleared:
		paid["ladder"] = LADDER_CLEAR_BONUS
		paid["total"] = int(paid.get("total", earned)) + LADDER_CLEAR_BONUS
	var known_kinds := museum.size()
	var delivered := _record_museum()
	var new_kinds := museum.size() - known_kinds
	# A first clear of this night is worth something the player can point at.
	var unlocked: Dictionary = _grant_unlock(cleared_night) if success else {}

	if success:
		money += int(paid.get("total", earned))
		quota = maxi(BASE_QUOTA, int(round(float(quota) * 1.3)))
		# This night is done, so the next one opens on the levels screen.
		cleared = clampi(maxi(cleared, cleared_night + 1), 0, LEVEL_SCENES.size())
		level_index = (level_index + 1) % LEVEL_SCENES.size()
		run_stats["wins"] = int(run_stats.get("wins", 0)) + 1
		run_stats["win_streak"] = int(run_stats.get("win_streak", 0)) + 1
		run_stats["fail_streak"] = 0
		run_stats["lifetime_earned"] = int(run_stats.get("lifetime_earned", 0)) + earned
		run_stats["best_earned"] = maxi(int(run_stats.get("best_earned", 0)), earned)
		Sfx.play("deliver", 1.1, -6.0)
	else:
		run_stats["fails"] = int(run_stats.get("fails", 0)) + 1
		run_stats["fail_streak"] = int(run_stats.get("fail_streak", 0)) + 1
		run_stats["win_streak"] = 0
		Sfx.play("alert", 0.9, -6.0)
	run_stats["runs"] = int(run_stats.get("runs", 0)) + 1
	# A night of work is worth experience on its own, win or lose; the jobs the
	# crew actually did were already banked as they happened.
	var run_reason := "run_won" if success else "run_lost"
	for b in buddies:
		if is_instance_valid(b):
			add_crew_xp(str(b.get("buddy_id")), Crew.award(run_reason), run_reason)
	last_crew = {
		"levels": _crew_levelups.duplicate(true),
		"xp": crew_xp.duplicate(true),
		"rows": crew_state(),
	}
	_crew_levelups.clear()

	last_payout = paid.duplicate(true)
	if night_event_runner != null and is_instance_valid(night_event_runner):
		night_event_runner.teardown()
	_release_claims()
	# The run is over, so the per-frame crew refresh has stopped: bring the
	# panel up to date here, or it would keep showing the level the buddy had
	# before this run's experience landed, right next to a card saying otherwise.
	_update_buddy_hud()
	_save()
	# The night that was actually played. level_index has already moved on for a
	# win, so it cannot answer this: cleared_night is the one that was walked.
	var career := {
		"runs": int(run_stats.get("runs", 0)),
		"wins": int(run_stats.get("wins", 0)),
		"lifetime": int(run_stats.get("lifetime_earned", 0)),
	}
	var played := {
		"index": cleared_night,
		"number": cleared_night + 1,
		"of": LEVEL_SCENES.size(),
		"title": Levels.title(cleared_night),
		"rule": Levels.rule_name(cleared_night),
	}
	run_end.show_result({
		"earned": earned,
		"quota": current_quota,
		"time": clampf(run_clock_total - time_left, 0.0, run_clock_total),
		"night_played": played,
		"career": career,
		"wallet": money,
		"items": delivered,
		"success": success,
		"difficulty": Difficulty.name_of(difficulty_mode),
		"museum_new": new_kinds,
		"next_note": _next_run_note(),
		"paid": paid,
		"ladder_cleared": ladder_cleared,
		"unlock": unlocked,
		"unlock_count": unlock_count(),
		"unlock_total": Unlocks.count(),
		"night_name": Levels.rule_name(level_index),
		"next_night": Levels.rule_name(level_index),
		"next_title": Levels.title(level_index),
		"next_quota": quota,
		"contract": board,
		"crew": last_crew,
	})
	pause_menu.can_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

## Registers every loot body that really sits on the pad. Returns the count.
func _record_museum() -> int:
	if zone == null:
		return 0
	var counted := 0
	for body in zone.get_overlapping_bodies():
		if body == null or not is_instance_valid(body) or not body.has_method("get_value"):
			continue
		if not zone.overlaps_body(body):
			continue
		var key := str(body.get("display_name"))
		var entry: Dictionary = museum.get(key, {"count": 0, "value": 0})
		entry["count"] = int(entry["count"]) + 1
		entry["value"] = int(entry["value"]) + maxi(0, int(body.get_value()))
		museum[key] = entry
		counted += 1
	return counted

## Text for the run-end screen about the NEXT run (assistance is next-run only).
func _next_run_note() -> String:
	if endless_mode:
		return "Endless: every cycle you clear is banked. The floor is new each time."
	var plan := Difficulty.run_plan(difficulty_mode, Settings.adaptive_assist,
		int(run_stats.get("fail_streak", 0)), int(run_stats.get("win_streak", 0)))
	if bool(plan.get("adapted", false)):
		return "Help mode is on: the next run gets more time and a lower quota."
	if not Settings.adaptive_assist:
		return "Help mode is off. Difficulty stays exactly as you picked it."
	return ""

func _release_claims() -> void:
	for b in buddies:
		if is_instance_valid(b) and b.has_method("release_all"):
			b.release_all()
	for node in get_tree().get_nodes_in_group("loot"):
		if is_instance_valid(node) and node.get("claimed_by") != null:
			node.set("claimed_by", null)

# ---------------------------------------------------------------- menu / shop / map / settings

## Start Game opens the case screen. Nothing about a run is decided here: which
## case, and whether it is a new game or a loaded one, comes next.
func _on_menu_play() -> void:
	main_menu.close()
	slot_select.open()

func _on_slot_back() -> void:
	slot_select.close()
	main_menu.open(level_index, run_quota, money, _menu_info())

## A case was picked. Load carries on exactly where that case stands; New Game
## opens the levels screen, which is where the night is chosen.
func _on_case_chosen(index: int, fresh: bool) -> void:
	slot_select.close()
	if fresh:
		Slots.activate(index, true)
		# The endless record belongs to the case, so it goes with the old one.
		_endless_summary = false
		Endless.finish_run()
		var cfg := ConfigFile.new()
		if cfg.load(SAVE_PATH) == OK:
			Endless.load_from(cfg)
		levels_screen.open(Slots.active, 0)
		return
	if not Slots.activate(index, false):
		main_menu.open(level_index, run_quota, money, _menu_info())
		return
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_level_chosen(index: int) -> void:
	levels_screen.visible = false
	_start_case_at(index)

func _on_levels_back() -> void:
	levels_screen.visible = false
	slot_select.open()

func _on_levels_endless() -> void:
	if not Endless.unlocked:
		levels_screen.hint.text = Endless.locked_hint()
		return
	levels_screen.visible = false
	_start_endless_run()

## Writes the chosen night into the open case and boots into it. The case was
## made empty a moment ago by New Game, so this is the first thing in it.
func _start_case_at(index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "level_index", clampi(index, 0, LEVEL_SCENES.size() - 1))
	cfg.save(SAVE_PATH)
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_shop() -> void:
	_shop_source = "menu"
	main_menu.close()
	shop.open(money, upgrades, unlocks, "Start Run")

## Starts (or restarts) an endless run at cycle 1 and reloads into it.
func _start_endless_run() -> void:
	_endless_summary = false
	Endless.begin_run()
	Settings.start_in_menu = false
	get_tree().paused = false
	_save()
	get_tree().reload_current_scene()

## The summary's "go again": a fresh descent from cycle 1.
func _on_run_end_endless() -> void:
	run_end.visible = false
	_start_endless_run()

func _on_menu_museum() -> void:
	_museum_source = "menu"
	main_menu.close()
	_enter_museum()

func _on_run_end_museum_requested() -> void:
	_museum_source = "run_end"
	run_end.visible = false
	shop.visible = false
	_enter_museum()

# ---------------------------------------------------------------- contract board

func _on_hub_contracts() -> void:
	_board_hub_source = _hub_source
	_enter_contract_board()

## Walking into the contract room: the real player, the real camera, no run.
func _enter_contract_board() -> void:
	if _board_in:
		return
	settings_menu.close()
	shop.visible = false
	_board_in = true
	_board_return = {
		"pos": player.global_position,
		"yaw": player.rotation.y,
		"can_open": pause_menu.can_open,
		"hud": hud.visible,
		"controls": player.controls_enabled,
	}
	# A run can end with the player down; the board is no place to be a corpse.
	if not player.alive:
		player._reset_camera()
		player.alive = true
		player.hp = player.max_hp
		player.health_changed.emit(player.hp, player.max_hp)
	for b in buddies:
		if is_instance_valid(b):
			b.visible = false
	get_tree().paused = false
	pause_menu.can_open = false
	hud.visible = false
	menu_camera.current = false
	AudioDirector.stop_run()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	contract_board.open(_board_offers(), "Night %d · %s — three jobs, take one" % [
		level_index + 1, Levels.title(level_index)])


## The three cards for the run that is about to start. Deterministic for a
## given night and run count, and never one the map cannot support.
func _board_offers() -> Array:
	return Contracts.ensure_offers(level_index, _level_census(level_index),
		int(run_stats.get("runs", 0)), _today_index())

func _today_index() -> int:
	var date := Time.get_date_dict_from_system()
	return int(date["year"]) * 372 + int(date["month"]) * 31 + int(date["day"])

func _on_contract_board_back() -> void:
	contract_board.close()
	_board_in = false
	var back := _board_return
	_board_return = {}
	if not back.is_empty():
		player.global_position = back.get("pos", player.global_position)
		player.rotation.y = float(back.get("yaw", 0.0))
		player.velocity = Vector3.ZERO
		hud.visible = bool(back.get("hud", true))
		pause_menu.can_open = bool(back.get("can_open", false))
		player.set_controls_enabled(bool(back.get("controls", true)))
	for b in buddies:
		if is_instance_valid(b):
			b.visible = true
	player.camera.current = false
	menu_camera.current = true
	_open_hub(_board_hub_source)

## Counts what a night's level actually holds, so an offer can never ask for
## more statues (or heavy pieces) than the map has. Built once per level.
func _level_census(index: int) -> Dictionary:
	if _census_cache.has(index):
		return _census_cache[index]
	var scene: PackedScene = LEVEL_SCENES[clampi(index, 0, LEVEL_SCENES.size() - 1)]
	var level := scene.instantiate()
	var slots := LootForge.slots_of(level)
	level.free()
	# The floor a run will actually hold: the generated plan for this night's
	# seed, not the scene's placeholder bodies.
	var census := LootForge.census(LootForge.plan(index, _loot_seed(index), slots))
	_census_cache[index] = census
	return census

## Walking into the museum: the real player, the real camera, and no run
## underneath it. Everything the room needs to be a place rather than a screen
## is set up here, and `_museum_return` is how we walk back out.
func _enter_museum() -> void:
	if _museum_in:
		return
	settings_menu.close()
	shop.visible = false
	_museum_in = true
	_museum_return = {
		"pos": player.global_position,
		"yaw": player.rotation.y,
		"can_open": pause_menu.can_open,
		"hud": hud.visible,
		"controls": player.controls_enabled,
	}
	# A run can end with the player down; the museum is no place to be a corpse.
	if not player.alive:
		player._reset_camera()
		player.alive = true
		player.hp = player.max_hp
		player.health_changed.emit(player.hp, player.max_hp)
	for b in buddies:
		if is_instance_valid(b):
			b.visible = false
	get_tree().paused = false
	pause_menu.can_open = false
	hud.visible = false
	menu_camera.current = false
	AudioDirector.stop_run()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	museum_ui.open(museum, unlocks)

func _on_museum_back() -> void:
	if not _museum_in:
		museum_ui.visible = false
		return
	museum_ui.close()
	_museum_in = false
	var back := _museum_return
	_museum_return = {}
	if not back.is_empty():
		player.global_position = back.get("pos", player.global_position)
		player.rotation.y = float(back.get("yaw", 0.0))
		player.velocity = Vector3.ZERO
		hud.visible = bool(back.get("hud", true))
		pause_menu.can_open = bool(back.get("can_open", false))
		player.set_controls_enabled(bool(back.get("controls", true)))
	for b in buddies:
		if is_instance_valid(b):
			b.visible = true
	if _museum_source == "menu":
		player.camera.current = false
		menu_camera.current = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Music.play_menu()
		main_menu.open(level_index, run_quota, money, _menu_info())
	elif _museum_source == "hub":
		player.camera.current = false
		menu_camera.current = true
		_open_hub(_museum_hub_source)
	else:
		player.camera.current = true
		menu_camera.current = false
		get_tree().paused = true
		Music.play_menu()
		run_end.visible = true
		run_end.unlock()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_menu_settings() -> void:
	_settings_source = "menu"
	main_menu.close()
	settings_menu.open()

func _on_return_to_main_menu() -> void:
	_endless_summary = false
	Endless.finish_run()
	Settings.start_in_menu = true
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_shop_requested() -> void:
	_shop_source = "run_end"
	run_end.visible = false
	shop.open(money, upgrades, unlocks, "Start Next Run")

func _on_shop_purchase(id: String) -> void:
	if not Upgrades.DEFS.has(id):
		return
	var level: int = int(upgrades.get(id, 0))
	var def: Dictionary = Upgrades.DEFS[id]
	var need := str(def.get("requires", ""))
	if need != "" and not has_unlock(need):
		return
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
	shop.open(money, upgrades, unlocks, btn_label)
	Sfx.play("buy", 1.05, -8.0)

func _on_shop_back() -> void:
	shop.visible = false
	if _shop_source == "menu":
		main_menu.open(level_index, run_quota, money, _menu_info())
	elif _shop_source == "hub":
		_open_hub(_hub_source)
		return
	else:
		run_end.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_shop_start() -> void:
	if _endless_summary:
		# Bought something between descents: go again from cycle 1.
		_start_endless_run()
		return
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_pause_restart() -> void:
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_pause_settings() -> void:
	_settings_source = "pause"
	pause_menu.is_open = false
	pause_menu.can_open = false
	settings_menu.open()

func _on_settings_back() -> void:
	if _settings_source == "menu":
		main_menu.open(level_index, run_quota, money, _menu_info())
	elif _settings_source == "hub":
		_open_hub(_hub_source)
		return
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

## The About sheet is a read-only page: it opens over whatever is up and closes
## back to it, and it never touches the run.
func _on_about_requested() -> void:
	about.open()

func _on_pause_quit() -> void:
	get_tree().quit()

# ---------------------------------------------------------------- save / load

func _load_save() -> void:
	# Never wipe progress on a missing or broken file: start from safe defaults.
	money = 0
	quota = BASE_QUOTA
	level_index = 0
	museum.clear()
	unlocks.clear()
	inventory = Supplies.empty_inventory()
	_reset_run_stats()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var saved_key := str(cfg.get_value("meta", "build_key", ""))
	if saved_key != "" and saved_key != BuildInfo.key():
		print("FreeBun: this save was written by build %s, running %s." % [
			saved_key, BuildInfo.key()])
	money = maxi(0, int(cfg.get_value("progress", "money", 0)))
	quota = maxi(BASE_QUOTA, int(cfg.get_value("progress", "quota", BASE_QUOTA)))
	level_index = clampi(int(cfg.get_value("progress", "level_index", 0)), 0,
		LEVEL_SCENES.size() - 1)
	# A save from before levels unlocked has no `cleared` key. Its ladder
	# position is the only honest evidence of how far it got.
	cleared = clampi(int(cfg.get_value("progress", "cleared", level_index)), 0,
		LEVEL_SCENES.size())
	for id in Upgrades.DEFS:
		var max_level: int = int(Upgrades.DEFS[id]["max_level"])
		upgrades[id] = clampi(int(cfg.get_value("upgrades", id, 0)), 0, max_level)
	if cfg.has_section("museum"):
		for key in cfg.get_section_keys("museum"):
			var pair = cfg.get_value("museum", key, [0, 0])
			if not (pair is Array) or (pair as Array).size() < 2:
				continue
			var count := maxi(0, int(pair[0]))
			var value := maxi(0, int(pair[1]))
			if count <= 0:
				continue
			museum[str(key)] = {"count": count, "value": value}
	if cfg.has_section("unlocks"):
		for key in cfg.get_section_keys("unlocks"):
			if bool(cfg.get_value("unlocks", key, false)):
				unlocks[str(key)] = true
	if cfg.has_section("stats"):
		for key in run_stats:
			run_stats[key] = maxi(0, int(cfg.get_value("stats", key, 0)))
	if cfg.has_section("items"):
		var raw := {}
		for id in Supplies.DEFS:
			raw[id] = int(cfg.get_value("items", id, 0))
		inventory = Supplies.sanitize(raw)
	# Crew levels: the save stores experience only, so a level can never drift
	# away from the work that earned it.
	for id in Crew.ROSTER:
		crew_xp[id] = Crew.sanitize(cfg.get_value("crew", id, 0))
	crew_migrated = bool(cfg.get_value("crew", "migrated", false))
	if not crew_migrated:
		_migrate_crew()
	Endless.load_from(cfg)
	# A save from before the mode has no [endless] section. The Night 8 reward
	# is the only honest evidence the ladder was finished, so the unlock is
	# derived from it once and the record is left empty.
	Endless.migrate(has_unlock("harvest_crown"))

## An older save has money, museum, unlocks and a ladder position but no crew
## section at all. Give it a conservative grant for the nights it already
## cleared - never a level it did not earn on screen - and mark it done so it
## can never be paid twice.
func _migrate_crew() -> void:
	var grant := Crew.retro_xp(run_stats, museum.size())
	for id in Crew.ROSTER:
		if crew_xp_of(id) <= 0 and grant > 0:
			crew_xp[id] = grant
	crew_migrated = true

func _reset_run_stats() -> void:
	run_stats = {
		"runs": 0, "wins": 0, "fails": 0, "fail_streak": 0, "win_streak": 0,
		"lifetime_earned": 0, "best_earned": 0,
	}

func _save() -> void:
	_backup_save()
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)  # keep the [settings]/[audio] keys Settings wrote
	cfg.set_value("meta", "version", SAVE_VERSION)
	# Which build wrote this file: a save that travels in a bug report names the
	# binary it came out of, the same way the log header does.
	cfg.set_value("meta", "build", BuildInfo.stamp())
	cfg.set_value("meta", "build_key", BuildInfo.key())
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "quota", quota)
	cfg.set_value("progress", "level_index", level_index)
	cfg.set_value("progress", "cleared", cleared)
	for id in Upgrades.DEFS:
		cfg.set_value("upgrades", id, clampi(int(upgrades.get(id, 0)), 0,
			int(Upgrades.DEFS[id]["max_level"])))
	for key in museum:
		var entry: Dictionary = museum[key]
		cfg.set_value("museum", key, [maxi(0, int(entry["count"])),
			maxi(0, int(entry["value"]))])
	for key in unlocks:
		cfg.set_value("unlocks", str(key), true)
	for key in run_stats:
		cfg.set_value("stats", key, maxi(0, int(run_stats[key])))
	for id in Supplies.DEFS:
		cfg.set_value("items", id, clampi(int(inventory.get(id, 0)), 0, Supplies.max_stack(id)))
	for id in Crew.ROSTER:
		cfg.set_value("crew", id, maxi(0, crew_xp_of(id)))
	cfg.set_value("crew", "migrated", crew_migrated)
	Endless.write_to(cfg)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("FreeBun: could not write save (error %d)." % err)

## Keep one known-good copy so a crash mid-write cannot destroy progress.
func _backup_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var check := ConfigFile.new()
	if check.load(SAVE_PATH) != OK:
		return
	var src := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if src == null:
		return
	var data := src.get_buffer(src.get_length())
	src.close()
	var dst := FileAccess.open(SAVE_PATH + ".bak", FileAccess.WRITE)
	if dst == null:
		return
	dst.store_buffer(data)
	dst.close()

# ------------------------------------- onboarding: the film and the first night
# The opening is a film now: it plays on the first launch of a profile, once,
# and it ends on the title menu. The first night's hints are still taught by
# `first_run_guide.tscn` (the words) and `key_prompts.tscn` (the keys, on
# screen at the moment each one matters). Both are built the first time they
# are needed and never during a scene load, and neither touches progress: their
# memory lives in the save's own `[intro]`/`[guide]` sections through
# `OnboardingState`, which is the only thing that reads or writes those keys.
#
# `[intro] video` decides whether the film plays. It is its own key, so a save
# that watched the old six cards still sees the film once - the film is new
# content, not a repeat.

func _install_onboarding() -> void:
	if Settings.start_in_menu and not OnboardingState.video_seen():
		# Deferred so it lands after _ready has opened the menu: the film is the
		# only thing on screen, and the menu waits behind it.
		call_deferred("_play_opening")
	if OnboardingState.is_fresh() and not endless_mode and level_index == 0:
		# A brand new profile's first night: boxes where the player is walking,
		# and a listener awake first so the first lesson is "be quiet".
		FirstNightStaging.stage(self)

func _play_opening() -> void:
	if opening_video != null and is_instance_valid(opening_video):
		return
	opening_video = OPENING_VIDEO.instantiate()
	add_child(opening_video)
	opening_video.finished.connect(_on_opening_finished)
	# Nothing behind the film: the title menu waits until it is over.
	main_menu.visible = false
	hud.visible = false

## The film ends in exactly one place, whatever ended it: the title menu.
func _on_opening_finished() -> void:
	OnboardingState.mark_video_seen()
	opening_video = null
	# A launch that has just shown the film lands on the menu. The film is not a
	# way into a run, and nothing in the game leads back into the film.
	Settings.start_in_menu = true
	_enter_main_menu()

## True when this run is the one the hints are for. The three-step line tutorial
## steps aside for it: the guide is the same lesson, said when it matters.
func _guide_teaches() -> bool:
	if endless_mode or not Settings.show_hints:
		return false
	if Settings.tutorial_seen:
		return false
	return not OnboardingState.guide_done()

func _guide_on_run_start() -> void:
	if not _guide_teaches():
		return
	if first_run_guide == null or not is_instance_valid(first_run_guide):
		first_run_guide = FIRST_RUN_GUIDE.instantiate()
		add_child(first_run_guide)
	first_run_guide.setup(self)
	first_run_guide.begin_run()
	# The keys are taught separately from the hint cards: one prompt at a time,
	# on screen, until the player has actually done it.
	if not OnboardingState.keys_done():
		if key_prompts == null or not is_instance_valid(key_prompts):
			key_prompts = KEY_PROMPTS.instantiate()
			add_child(key_prompts)
		key_prompts.begin(self)
