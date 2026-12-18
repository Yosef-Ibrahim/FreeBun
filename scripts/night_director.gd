class_name NightDirector

## One night of the ladder. Three things live here and nowhere else:
##
## 1. The map's RULE: a small, readable twist that changes how the night plays
##    (brittle loot, a delivery alarm, steam vents, faster monsters). Data lives
##    in `Levels.DEFS[i]["rule"]`; this class only applies it.
## 2. The PRESSURE curve inside a run: at half the quota the house notices and
##    lets another monster in; at 85% the final haul pays extra.
## 3. The HAUL CHAIN: delivering again within a few seconds pays a growing cash
##    bonus, so a fast second trip is always worth it.
##
## The director owns no nodes. game_manager calls `tick()` once a frame and
## `payout()` once at the end of the run, and reacts to the signals.

signal stage_reached(stage: int, title: String, line: String)
signal chain_changed(chain: int, bonus_percent: int)
signal delivery_paid(chain: int, bonus: int, note: String)
signal noise_pulse(position: Vector3, loudness: float)
signal contract_changed(progress: int, target: int)
signal contract_complete(text: String, bonus: int)

## Fraction of the run quota that triggers each stage.
const STAGE_NOTICE_AT := 0.5
const STAGE_FINAL_AT := 0.85
## A delivery inside this window continues the chain.
const CHAIN_WINDOW := 18.0
const CHAIN_MAX := 5
const CHAIN_STEP := 0.05
const FINAL_HAUL_STEP := 0.20
const STREAK_STEP := 0.05
const STREAK_MAX := 0.25
const STEAM_INTERVAL := 40.0

var level_index := 0
var rule: Dictionary = {}
var quota := 100
var pad_position := Vector3.ZERO
## Optional bonus job for the night (see Levels.DEFS[i]["contract"]).
var contract: Dictionary = {}
var contract_progress := 0
var contract_done := false
var stage := 0
var chain := 0
var bonus_cash := 0
## Text for the HUD delivery popup, set by the most recent delivery.
var last_note := ""

var _chain_timer := 0.0
var _chain_percent := 0
var _steam_timer := STEAM_INTERVAL
var _last_value := 0
## Seconds since the night began, and its scheduled length. The "wilt" rule
## needs both: it is the only rule whose price depends on when you deliver.
var elapsed := 0.0
var run_length := 480.0

func start(index: int, run_quota: int, pad: Vector3 = Vector3.ZERO) -> void:
	level_index = index
	rule = Levels.rule(index)
	pad_position = pad
	contract = Levels.contract(index)
	contract_progress = 0
	contract_done = false
	quota = maxi(run_quota, 1)
	stage = 0
	chain = 0
	bonus_cash = 0
	last_note = ""
	_chain_timer = 0.0
	_chain_percent = 0
	_steam_timer = STEAM_INTERVAL
	_last_value = 0
	elapsed = 0.0
	run_length = maxf(Levels.run_time(index), 1.0)

func rule_name() -> String:
	return str(rule.get("name", "Clear Night"))

func rule_text() -> String:
	return str(rule.get("text", ""))

func is_final_haul() -> bool:
	return stage >= 2

## Applies the map rule to the freshly spawned level: loot fragility and
## monster pace are the only things a rule is allowed to touch.
func apply_to_level(level: Node) -> void:
	if level == null:
		return
	var break_mult := float(rule.get("break", 1.0))
	if not is_equal_approx(break_mult, 1.0):
		for node in level.find_children("*", "RigidBody3D", true, false):
			if not node.is_in_group("loot"):
				continue
			var current = node.get("break_speed")
			if current == null:
				continue
			node.set("break_speed", maxf(float(current) * break_mult, 1.5))
	var speed_mult := float(rule.get("monster_speed", 1.0))
	if not is_equal_approx(speed_mult, 1.0):
		for node in level.find_children("*", "CharacterBody3D", true, false):
			if not node.is_in_group("monster"):
				continue
			node.set("move_speed", float(node.get("move_speed")) * speed_mult)
			node.set("wander_speed", float(node.get("wander_speed")) * speed_mult)

## Night rule "wilt": the price of a delivery falls as the night runs out.
## 1.0 at the start, 1.0 - wilt at the final second. Every other rule returns 1.
func wilt_multiplier() -> float:
	var wilt := float(rule.get("wilt", 0.0))
	if wilt <= 0.0:
		return 1.0
	var t := clampf(elapsed / run_length, 0.0, 1.0)
	return clampf(1.0 - wilt * t, 0.05, 1.0)

## Applies the night's wilt to a body the moment it lands on the pad, so a late
## delivery is really worth less on the pad and in the run total.
func apply_wilt(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	var mult := wilt_multiplier()
	if mult >= 0.999:
		return
	var integrity = body.get("integrity")
	if integrity == null:
		return
	var before := int(body.get_value())
	body.set("integrity", maxf(float(integrity) * mult, 0.05))
	print("WILT  %s t=%.1fs/%0.0fs mult=%.2f $%d -> $%d" % [
		str(body.get("display_name")), elapsed, run_length, mult, before,
		int(body.get_value())])

## Called once per frame from game_manager. Returns the value that arrived on
## the pad since the last call (0 when nothing was delivered).
func tick(delta: float, pad_value: int, player_position: Vector3) -> int:
	elapsed += delta
	var gained := 0
	if pad_value > _last_value:
		gained = pad_value - _last_value
		_last_value = pad_value
		_note_delivery(gained)

	if _chain_timer > 0.0:
		_chain_timer = maxf(_chain_timer - delta, 0.0)
		if _chain_timer <= 0.0 and chain > 0:
			chain = 0
			_chain_percent = 0
			chain_changed.emit(0, 0)

	var ratio := float(pad_value) / float(maxi(quota, 1))
	if stage == 0 and ratio >= STAGE_NOTICE_AT:
		stage = 1
		stage_reached.emit(1, "THE HOUSE NOTICES",
			"Half the quota is on the pad. Something else just woke up.")
	elif stage == 1 and ratio >= STAGE_FINAL_AT:
		stage = 2
		stage_reached.emit(2, "FINAL HAUL",
			"One last push pays +%d%% per delivery." % int(round(FINAL_HAUL_STEP * 100.0)))

	if str(rule.get("id", "")) == "steam":
		_steam_timer -= delta
		if _steam_timer <= 0.0:
			_steam_timer = STEAM_INTERVAL
			var offset := Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-9.0, 9.0))
			noise_pulse.emit(player_position + offset, 30.0)
	return gained

func _note_delivery(gained: int) -> void:
	if gained <= 0:
		return
	chain = mini(chain + 1, CHAIN_MAX) if _chain_timer > 0.0 else 1
	_chain_timer = CHAIN_WINDOW
	var percent := 0.0
	if chain > 1:
		percent += CHAIN_STEP * float(chain - 1)
	if stage >= 2:
		percent += FINAL_HAUL_STEP
	_chain_percent = int(round(percent * 100.0))
	var bonus := int(round(float(gained) * percent))
	bonus_cash += bonus
	var alarm := float(rule.get("noise", 0.0))
	if alarm > 0.0:
		noise_pulse.emit(pad_position, alarm)
	last_note = ""
	if bonus > 0:
		last_note = "+$%d chain" % bonus
	chain_changed.emit(chain, _chain_percent)
	delivery_paid.emit(chain, bonus, last_note)

## A loot body reached the pad. Counts toward the night contract when it
## matches, and pays out the moment the job is done.
func note_loot(body: Node) -> void:
	if contract_done or contract.is_empty() or body == null:
		return
	var kind := str(contract.get("kind", "items"))
	var display := str(body.get("display_name"))
	var hit := false
	match kind:
		"boxes":
			hit = display == "Box" or display == "Biting Box"
		"statue":
			hit = display.contains("Statue")
		"scarab":
			hit = display.contains("Scarab")
		"heavy":
			hit = int(body.get("required_carriers")) > 1
		_:
			hit = true
	if not hit:
		return
	contract_progress += 1
	var target := maxi(int(contract.get("count", 1)), 1)
	contract_changed.emit(contract_progress, target)
	if contract_progress >= target:
		contract_done = true
		contract_complete.emit(str(contract.get("text", "")), int(contract.get("bonus", 0)))

## Cash for the run. `win_streak` is the streak BEFORE this run, so a hot
## streak pays now and grows for the next one.
func payout(pad_value: int, win_streak: int) -> Dictionary:
	var base := maxi(pad_value, 0)
	var rule_percent := float(rule.get("payout", 1.0)) - 1.0
	var rule_bonus := int(round(float(base) * rule_percent))
	var streak_percent := minf(STREAK_STEP * float(maxi(win_streak, 0)), STREAK_MAX)
	var streak_bonus := int(round(float(base) * streak_percent))
	var contract_bonus := int(contract.get("bonus", 0)) if contract_done else 0
	var total := base + rule_bonus + bonus_cash + streak_bonus + contract_bonus
	return {
		"base": base,
		"rule": rule_bonus,
		"contract": contract_bonus,
		"contract_text": str(contract.get("text", "")),
		"contract_done": contract_done,
		"rule_percent": int(round(rule_percent * 100.0)),
		"chain": bonus_cash,
		"streak": streak_bonus,
		"streak_percent": int(round(streak_percent * 100.0)),
		"total": total,
	}

## The always-visible line: night number, map rule, and live pressure.
func chip_text(total_nights: int) -> String:
	var text := "NIGHT %d/%d  ·  %s" % [level_index + 1, total_nights, rule_name().to_upper()]
	if stage >= 2:
		text += "  ·  FINAL HAUL"
	elif stage == 1:
		text += "  ·  HOUSE AWAKE"
	if chain > 1:
		text += "  ·  CHAIN %d" % chain
	if not contract.is_empty():
		if contract_done:
			text += "  ·  CONTRACT DONE"
		else:
			text += "  ·  CONTRACT %d/%d" % [contract_progress, int(contract.get("count", 1))]
	return text

func chain_percent() -> int:
	return _chain_percent
