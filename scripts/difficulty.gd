class_name Difficulty

## Hybrid difficulty: the player picks a mode; a small, bounded "help" nudge can
## make the NEXT run slightly easier after repeated failures. Nothing here
## changes the rules mid-run, and Standard with no assists is the baseline.

enum Mode { RELAXED, STANDARD, CHALLENGING }

## time / quota are multipliers on the baseline run. *_min / *_max are the hard
## bounds a mode may never leave, even with adaptive assistance.
const MODES := [
	{
		"id": "relaxed",
		"name": "Relaxed",
		"blurb": "More time, lower quota, calmer monsters. Best for learning a map.",
		"time": 1.30, "quota": 0.80, "sight": 0.80,
		"wave_gap": 1.35, "first_delay": 20.0, "damage": 0.70,
		"time_min": 1.30, "time_max": 1.45,
		"quota_min": 0.70, "quota_max": 0.80,
	},
	{
		"id": "standard",
		"name": "Standard",
		"blurb": "The intended balance: baseline time, quota and monster pressure.",
		"time": 1.00, "quota": 1.00, "sight": 1.00,
		"wave_gap": 1.00, "first_delay": 0.0, "damage": 1.00,
		"time_min": 1.00, "time_max": 1.08,
		"quota_min": 0.94, "quota_max": 1.00,
	},
	{
		"id": "challenging",
		"name": "Challenging",
		"blurb": "Less time, a higher quota and monsters that look further. Still fair.",
		"time": 0.85, "quota": 1.18, "sight": 1.15,
		"wave_gap": 0.80, "first_delay": -10.0, "damage": 1.20,
		"time_min": 0.85, "time_max": 0.93,
		"quota_min": 1.10, "quota_max": 1.18,
	},
]

## Bounded assistance, applied only to the next run. Two failures in a row start
## it; it stops at two steps and never leaves the mode's bounds.
const ADAPT_TIME_STEP := 0.05
const ADAPT_QUOTA_STEP := 0.03
const ADAPT_MAX_STEPS := 2

static func count() -> int:
	return MODES.size()

static func config(index: int) -> Dictionary:
	return MODES[clampi(index, 0, MODES.size() - 1)]

static func name_of(index: int) -> String:
	return str(config(index)["name"])

static func blurb_of(index: int) -> String:
	return str(config(index)["blurb"])

## Plan for one run. `fails`/`wins` are the current streaks from the save.
static func run_plan(mode_index: int, adaptive_enabled: bool, fails: int, wins: int) -> Dictionary:
	var cfg := config(mode_index)
	var steps := clampi(fails - 1, 0, ADAPT_MAX_STEPS) if adaptive_enabled else 0
	var time_mult := clampf(float(cfg["time"]) + ADAPT_TIME_STEP * steps,
		float(cfg["time_min"]), float(cfg["time_max"]))
	var quota_mult := clampf(float(cfg["quota"]) - ADAPT_QUOTA_STEP * steps,
		float(cfg["quota_min"]), float(cfg["quota_max"]))
	return {
		"id": str(cfg["id"]),
		"name": str(cfg["name"]),
		"time": time_mult,
		"quota": quota_mult,
		"sight": float(cfg["sight"]),
		"wave_gap": float(cfg["wave_gap"]),
		"first_delay": float(cfg["first_delay"]),
		"damage": float(cfg["damage"]),
		"adapted": steps > 0,
		"help_percent": int(round(ADAPT_QUOTA_STEP * steps * 100.0)),
	}
