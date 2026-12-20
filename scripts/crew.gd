class_name Crew

## The crew grows with the player. Every number about buddy levels lives here:
## what experience a job is worth, how much experience a level costs, and what a
## level actually changes on each buddy.
##
## Levels are earned by play only - there is no shop row for them. A level is
## meant to be felt: the slowest step here is +12% of a stat, and the fastest is
## nearly a doubling, so a player who says "Rusty got better" is right.
##
## The look grows with the level too (see ClayKit.dress_buddy): a collar, then a
## rank badge, then a hard hat, then a field rig. A number in a panel is not the
## reward; the thing standing next to you is.

const MAX_LEVEL := 5

## Experience needed to *reach* each level. Index 0 is level 1.
const XP_STEPS := [0, 60, 140, 260, 420]

## The roster, in the order the crew panel lists them.
const ROSTER := ["bolt", "rusty"]

## What doing the job pays, in experience. Small, frequent awards so a normal
## night visibly moves the bar; nothing here is paid for standing still.
const AWARDS := {
	"delivery": 12,
	"team_lift": 16,
	"spark": 10,
	"distraction": 6,
	"run_won": 10,
	"run_lost": 4,
}

const DEFS := {
	"bolt": {
		"name": "Bolt",
		"role": "Hauler",
		"look": "Bolt's kit",
		# Deltas are added once per level above 1.
		"per_level": {
			"move_speed": 0.5,
			"carry_speed": 0.55,
			"max_carry_force": 500.0,
			"search_radius": 3.0,
			"pickup_reach": 0.22,
		},
		"gains": "faster feet, a stronger grip on heavy loot, and eyes that spot a box from further off",
	},
	"rusty": {
		"name": "Rusty",
		"role": "Spark hand",
		"look": "Rusty's kit",
		"per_level": {
			"max_energy": 25.0,
			"energy_gift": 7.0,
			"gift_cooldown": -2.0,
			"regen_mult": 0.25,
			"fear_radius": -1.2,
			"fear_cooldown": 1.5,
			"distract_noise_radius": 5.0,
			"distract_range": 0.7,
			"assist_radius": 2.0,
		},
		"gains": "a deeper tank, bigger sparks, steadier nerve and a louder distraction",
	},
}

## One line per tier, said out loud when a buddy reaches it.
const GEAR_LINES := {
	1: "his working kit",
	2: "a gold collar",
	3: "a rank badge on the chest",
	4: "a hard hat",
	5: "a full field rig",
}

## One word for the crew panel: what this tier actually bought him, so a level
## is a thing the player can name and not only a number.
const TIER_WORDS := {
	1: "raw",
	2: "quick",
	3: "steady",
	4: "sharp",
	5: "rigged",
}

# ---------------------------------------------------------------- levels

static func has(id: String) -> bool:
	return DEFS.has(id)

static func name_of(id: String) -> String:
	return str(DEFS.get(id, {}).get("name", id))

static func level_for_xp(xp: int) -> int:
	var level := 1
	for i in XP_STEPS.size():
		if xp >= int(XP_STEPS[i]):
			level = i + 1
	return clampi(level, 1, MAX_LEVEL)

## Experience banked when the level was reached.
static func xp_floor(level: int) -> int:
	var l := clampi(level, 1, MAX_LEVEL)
	return int(XP_STEPS[l - 1])

## Experience needed to reach the next level, or 0 at the cap.
static func xp_ceiling(level: int) -> int:
	var l := clampi(level, 1, MAX_LEVEL)
	if l >= MAX_LEVEL:
		return 0
	return int(XP_STEPS[l])

## Experience earned inside the current level, and the span of that level.
static func xp_progress(xp: int) -> Dictionary:
	var level := level_for_xp(xp)
	var floor_xp := xp_floor(level)
	var ceil_xp := xp_ceiling(level)
	if ceil_xp <= 0:
		return {"level": level, "into": 0, "span": 0, "left": 0, "text": "Lv %d · MAX" % level}
	var span := ceil_xp - floor_xp
	var into := clampi(xp - floor_xp, 0, span)
	return {
		"level": level,
		"into": into,
		"span": span,
		"left": span - into,
		"text": "Lv %d · %d/%d XP" % [level, into, span],
	}

## Just the experience numbers: "42/120 XP", or "MAX".
static func xp_text(xp: int) -> String:
	var p := xp_progress(xp)
	if int(p["span"]) <= 0:
		return "MAX"
	return "%d/%d XP" % [int(p["into"]), int(p["span"])]

## Short line for the HUD: "Lv 3 · 42/120".
static func hud_text(xp: int) -> String:
	var p := xp_progress(xp)
	if int(p["span"]) <= 0:
		return "Lv %d · MAX" % int(p["level"])
	return "Lv %d · %d/%d" % [int(p["level"]), int(p["into"]), int(p["span"])]

static func next_text(xp: int) -> String:
	var p := xp_progress(xp)
	if int(p["span"]) <= 0:
		return "fully trained"
	return "%d XP to Lv %d" % [int(p["left"]), int(p["level"]) + 1]

# ---------------------------------------------------------------- stats

## Every stat delta a buddy carries at `level`, relative to a level 1 buddy.
static func deltas(id: String, level: int) -> Dictionary:
	var out := {}
	var def: Dictionary = DEFS.get(id, {})
	if def.is_empty():
		return out
	var steps := maxi(level - 1, 0)
	var per: Dictionary = def.get("per_level", {})
	for key in per:
		out[key] = float(per[key]) * float(steps)
	return out

## How much of a panic this level shrugs off, as a multiplier on its length.
## A level 5 buddy is out for roughly three quarters of what a level 1 buddy is.
## Kept out of DEFS.per_level on purpose: that table is the stat sheet the probe
## measures, and this is not a stat on the body, it is how long he stays scared.
const PANIC_RESIST_PER_LEVEL := 0.06

static func panic_scale(level: int) -> float:
	return clampf(1.0 - PANIC_RESIST_PER_LEVEL * float(maxi(level - 1, 0)), 0.45, 1.0)

## The word the crew panel shows beside the level.
static func tier_word(level: int) -> String:
	return str(TIER_WORDS.get(clampi(level, 1, MAX_LEVEL), "raw"))

## What a single level hands over, as one readable line: the piece he puts on,
## then what it does for him. Numbers live in the probe, not on the summary.
static func level_line(id: String, level: int) -> String:
	var gear := gear_line(level)
	var lead := gear.substr(0, 1).to_upper() + gear.substr(1)
	return "%s. %s" % [lead, pitch(id, level)]

static func gear_line(level: int) -> String:
	return str(GEAR_LINES.get(clampi(level, 1, MAX_LEVEL), ""))

## The one-sentence pitch the hub and the summary both print.
static func pitch(id: String, level: int) -> String:
	var def: Dictionary = DEFS.get(id, {})
	return "He gets %s." % str(def.get("gains", "better at the job"))

# ---------------------------------------------------------------- earning

static func award(reason: String) -> int:
	return int(AWARDS.get(reason, 0))

## Experience for progress made before this system existed. Deliberately
## conservative: one win is worth a little, and the whole grant is capped so an
## old save can never arrive at a level it did not earn on screen.
const RETRO_PER_WIN := 20
const RETRO_CAP := 100

static func retro_xp(run_stats: Dictionary, museum_kinds: int) -> int:
	var wins := maxi(0, int(run_stats.get("wins", 0)))
	var kinds := maxi(0, museum_kinds)
	var raw := wins * RETRO_PER_WIN + kinds * 2
	return clampi(raw, 0, RETRO_CAP)

## Clean, saveable experience: whole numbers, never negative.
static func sanitize(raw) -> int:
	if raw == null:
		return 0
	if raw is float:
		return maxi(0, int(raw))
	if raw is int:
		return maxi(0, raw)
	return 0
