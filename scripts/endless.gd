extends Node

## Endless mode: the mode that opens after the eight-night ladder is finished.
##
## This autoload owns three things and nothing else:
##
## 1. THE RECORD - deepest cycle, best run, last run - and the unlock flag. All
##    of it lives in save.cfg under `[endless]`, written by game_manager._save()
##    through `write_to()` and read back through `load_from()`.
## 2. THE RUN IN PROGRESS - which cycle he is on, the seed for this descent, and
##    what this run has banked. Runtime only; a crash mid-run loses the run, not
##    the record.
## 3. THE CURVE - `plan_for()` is the one place a cycle's quota, clock, monster
##    count and monster sharpness are decided. The level builder reads the plan
##    and so does the HUD, so the numbers on screen are the numbers in play.
##
## It builds no nodes and touches no scene. `endless_level.gd` is the only thing
## that builds geometry, and it is only ever called from an endless run start.

const SECTION := "endless"
## Bumped only when the meaning of a stored key changes. A save from a version
## this code does not know is read defensively, never wiped.
const SECTION_VERSION := 1

## --- the quota curve ------------------------------------------------------
## Cycle 1 asks for QUOTA_BASE; every cycle after it asks QUOTA_GROWTH times the
## one before. One rate, all the way down, so the next cycle is always a step and
## never a wall. The floor only caps it: a cycle can never ask for more than
## QUOTA_MAX_SHARE of the loot the floor actually holds.
const QUOTA_BASE := 176
const QUOTA_GROWTH := 1.34
const QUOTA_MAX_SHARE := 0.62

## --- saved ---------------------------------------------------------------
var unlocked := false
var best_cycle := 0
var best_earned := 0
var runs := 0
var last_cycle := 0
var last_earned := 0
var section_version := 0
var migrated := false

## --- this run (never saved) ----------------------------------------------
var active := false
var depth := 1
var run_seed := 0
var cleared := 0
var run_earned := 0

# ---------------------------------------------------------------- the curve

## Everything a cycle is played at, decided here from the depth alone plus what
## the generated floor is worth. Nothing is recomputed later in the run: the
## quota printed on the objective line is the quota the pad is measured against.
func plan_for(depth_value: int, layout: Dictionary) -> Dictionary:
	var d := maxi(depth_value, 1)
	var total_value := maxi(int(layout.get("total_value", 0)), 1)
	# The money a cycle asks for climbs one steady step at a time. It used to be
	# a share of whatever the floor happened to be worth, and because the draw
	# swings a lot between cycles ($480 of loot on one floor, $1100 on the next)
	# the quota jumped 4x from cycle 1 to cycle 2 and then barely moved: a wall,
	# then a flat stretch. Depth alone sets the curve now; the floor only caps it,
	# so a thin draw can never make a cycle impossible.
	var curve := maxi(50, int(round(QUOTA_BASE * pow(QUOTA_GROWTH, float(d - 1)))))
	var quota := mini(curve, maxi(50, int(round(float(total_value) * QUOTA_MAX_SHARE))))
	var fill := clampf(float(quota) / float(total_value), 0.0, 1.0)
	var clock := maxf(300.0, 430.0 - 12.0 * float(d - 1))
	var monsters := clampi(2 + int((d - 1) / 2), 2, 8)
	var sight := minf(1.0 + 0.05 * float(d - 1), 1.6)
	var speed := minf(1.0 + 0.03 * float(d - 1), 1.35)
	var wave_gap := maxf(0.55, pow(0.95, float(d - 1)))
	var first_delay := maxf(10.0, 45.0 - 3.0 * float(d - 1))
	return {
		"depth": d,
		"name": str(layout.get("name", "The Descent")),
		"quota": quota,
		"fill": fill,
		"clock": clock,
		"monsters": monsters,
		"loot": int(layout.get("loot_count", 0)),
		"value": total_value,
		"value_mult": float(layout.get("value_mult", 1.0)),
		"sight": sight,
		"speed": speed,
		"wave_gap": wave_gap,
		"first_delay": first_delay,
	}

## The one line the probe prints per cycle, and the one the HUD carries.
func plan_line(plan: Dictionary) -> String:
	return "CYCLE %d  %s  quota=$%d  clock=%ds  monsters=%d  loot=%d  floor=$%d  share=%d%%  value x%.2f  sight x%.2f  speed x%.2f  waves x%.2f" % [
		int(plan["depth"]), str(plan["name"]), int(plan["quota"]),
		int(round(float(plan["clock"]))), int(plan["monsters"]), int(plan["loot"]),
		int(plan["value"]), int(round(float(plan["fill"]) * 100.0)), float(plan["value_mult"]), float(plan["sight"]),
		float(plan["speed"]), float(plan["wave_gap"]),
	]

# ---------------------------------------------------------------- the run

func begin_run(seed_value := 0) -> void:
	active = true
	depth = 1
	cleared = 0
	run_earned = 0
	run_seed = seed_value if seed_value != 0 else int(Time.get_unix_time_from_system()) + randi()

func layout_seed(depth_value: int) -> int:
	return run_seed + maxi(depth_value, 1) * 7919

func layout_for(depth_value: int) -> Dictionary:
	return EndlessLayout.generate(layout_seed(depth_value), maxi(depth_value, 1))

func next_cycle() -> void:
	depth += 1

func finish_run() -> void:
	active = false

## A cycle was cleared: its money is already in the wallet, this only keeps the
## count the summary and the record read.
func note_cycle(earned: int) -> void:
	cleared += 1
	run_earned += maxi(earned, 0)

## Writes the run's result into the record. Returns the comparison the summary
## prints, including whether this run beat the old record.
func record_run(reached: int, earned: int) -> Dictionary:
	var previous_cycle := best_cycle
	var previous_earned := best_earned
	var beat_cycle := reached > previous_cycle
	var beat_earned := earned > previous_earned
	if beat_cycle:
		best_cycle = reached
	if beat_earned:
		best_earned = earned
	last_cycle = reached
	last_earned = earned
	runs += 1
	active = false
	return {
		"reached": reached,
		"cleared": cleared,
		"earned": earned,
		"best_cycle": best_cycle,
		"best_earned": best_earned,
		"previous_best_cycle": previous_cycle,
		"previous_best_earned": previous_earned,
		"new_best_cycle": beat_cycle,
		"new_best_earned": beat_earned,
		"new_best": beat_cycle or beat_earned,
		"last_cycle": last_cycle,
		"last_earned": last_earned,
		"runs": runs,
	}

## Clearing night 8 is what opens the mode, so the flag is set at the moment the
## ladder is cleared rather than inferred later.
func unlock() -> void:
	unlocked = true

# ---------------------------------------------------------------- text

func best_text() -> String:
	if best_cycle <= 0:
		return "no record yet"
	if best_earned <= 0:
		return "best: cycle %d" % best_cycle
	return "best: cycle %d · $%s" % [best_cycle, _money(best_earned)]

## What the entry buttons say. A locked mode says what unlocks it instead of
## hiding, so the player knows there is something after the ladder.
func entry_text() -> String:
	if not unlocked:
		return "Endless · clear Night 8"
	return "Endless  ·  %s" % best_text()

func locked_hint() -> String:
	return "Endless mode opens when the eight-night ladder is finished."

static func _money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-$" if value < 0 else "$") + out

# ---------------------------------------------------------------- save

## Reads the section defensively: a missing key is a default, never a guess, and
## a value that is not a number is dropped instead of written back.
func load_from(cfg: ConfigFile) -> void:
	unlocked = false
	best_cycle = 0
	best_earned = 0
	runs = 0
	last_cycle = 0
	last_earned = 0
	section_version = 0
	migrated = false
	if not cfg.has_section(SECTION):
		return
	section_version = _int_of(cfg.get_value(SECTION, "version", 0))
	unlocked = bool(cfg.get_value(SECTION, "unlocked", false))
	best_cycle = maxi(0, _int_of(cfg.get_value(SECTION, "best_cycle", 0)))
	best_earned = maxi(0, _int_of(cfg.get_value(SECTION, "best_earned", 0)))
	runs = maxi(0, _int_of(cfg.get_value(SECTION, "runs", 0)))
	last_cycle = maxi(0, _int_of(cfg.get_value(SECTION, "last_cycle", 0)))
	last_earned = maxi(0, _int_of(cfg.get_value(SECTION, "last_earned", 0)))
	migrated = bool(cfg.get_value(SECTION, "migrated", false))

## One-time migration for a save that predates the mode. The only honest
## evidence that a player finished the ladder is the Night 8 reward, so that is
## what the unlock is derived from; the record stays empty because he has not
## played a single endless run yet.
func migrate(ladder_finished: bool) -> void:
	if migrated:
		return
	if ladder_finished:
		unlocked = true
	migrated = true
	section_version = SECTION_VERSION

func write_to(cfg: ConfigFile) -> void:
	cfg.set_value(SECTION, "version", SECTION_VERSION)
	cfg.set_value(SECTION, "unlocked", unlocked)
	cfg.set_value(SECTION, "best_cycle", maxi(0, best_cycle))
	cfg.set_value(SECTION, "best_earned", maxi(0, best_earned))
	cfg.set_value(SECTION, "runs", maxi(0, runs))
	cfg.set_value(SECTION, "last_cycle", maxi(0, last_cycle))
	cfg.set_value(SECTION, "last_earned", maxi(0, last_earned))
	cfg.set_value(SECTION, "migrated", migrated)

static func _int_of(raw) -> int:
	if raw is int:
		return raw
	if raw is float:
		return int(raw)
	return 0
