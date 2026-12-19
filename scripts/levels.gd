class_name Levels

## Display data for every level scene in game_manager.LEVEL_SCENES.
## Order MUST match LEVEL_SCENES (index 0 = The Storage).

const DEFS := [
	{
		"name": "The Storage",
		"tagline": "Warm, roomy, one very big eye.",
		"loot": 13,
		"monsters": 2,
		"color": Color(0.92, 0.68, 0.34),
		"difficulty": "Easy",
		"time": 480,
		"preview": "res://assets/previews/map_1.png",
		"rule": {
			"id": "warm_up",
			"name": "Warm-Up",
			"text": "A lighter quota and a slow first monster. Learn the map.",
			"quota": 0.9,
			"wave": 1.15,
		},
		"contract": {"kind": "boxes", "count": 2, "bonus": 60,
			"text": "2 boxes on the pad"},
	},
	{
		"name": "Cold Storage",
		"tagline": "Blue light and colder floors.",
		"loot": 15,
		"monsters": 2,
		"color": Color(0.44, 0.74, 0.94),
		"difficulty": "Normal",
		"time": 480,
		"preview": "res://assets/previews/map_2.png",
		"rule": {
			"id": "brittle_cold",
			"name": "Brittle Cold",
			"text": "The cold makes everything crack: loot breaks 20% easier, but cold-hard cash pays +10%.",
			"break": 0.8,
			"payout": 1.1,
		},
		"contract": {"kind": "items", "count": 4, "bonus": 80,
			"text": "4 items on the pad"},
	},
	{
		"name": "The Vault",
		"tagline": "Valuable, dark, three guards.",
		"loot": 17,
		"monsters": 3,
		"color": Color(1.0, 0.66, 0.36),
		"difficulty": "Hard",
		"time": 540,
		"preview": "res://assets/previews/map_3.png",
		"rule": {
			"id": "silent_alarm",
			"name": "Silent Alarm",
			"text": "Every delivery rings the pad. Anything listening comes to look.",
			"noise": 34.0,
		},
		"contract": {"kind": "statue", "count": 1, "bonus": 100,
			"text": "a statue on the pad"},
	},
	{
		"name": "The Boiler Room",
		"tagline": "Steam, pipes and rude noises.",
		"loot": 19,
		"monsters": 3,
		"color": Color(0.9, 0.5, 0.34),
		"difficulty": "Hard",
		"time": 540,
		"preview": "res://assets/previews/map_4.png",
		"rule": {
			"id": "steam",
			"name": "Steam Vents",
			"text": "The pipes hiss every 40 seconds and monsters come to listen.",
			"wave": 0.9,
		},
		"contract": {"kind": "heavy", "count": 1, "bonus": 120,
			"text": "a heavy piece on the pad"},
	},
	{
		"name": "The Toy Attic",
		"tagline": "Cute blocks. Not cute owners.",
		"loot": 21,
		"monsters": 6,
		"color": Color(0.76, 0.58, 0.98),
		"difficulty": "Insane",
		"time": 600,
		"preview": "res://assets/previews/map_5.png",
		"rule": {
			"id": "wind_up",
			"name": "Wind-Up Toys",
			"text": "Everything here moves 15% faster, and the attic pays +15% for it.",
			"monster_speed": 1.15,
			"payout": 1.15,
		},
		"contract": {"kind": "items", "count": 5, "bonus": 140,
			"text": "5 items on the pad"},
	},
	{
		"name": "The Pyramid",
		"tagline": "A colossal 90 x 70 m tomb. Bring the cart.",
		"loot": 23,
		"monsters": 5,
		"color": Color(0.95, 0.72, 0.32),
		"difficulty": "Insane",
		"time": 900,
		"preview": "res://assets/previews/map_6.png",
		"rule": {
			"id": "pharaoh",
			"name": "The Pharaoh's Patience",
			"text": "The guards wake early and waves come hot. The long haul pays for it.",
			"first_delay": -15.0,
			"wave": 0.75,
			"payout": 1.1,
		},
		"contract": {"kind": "scarab", "count": 1, "bonus": 200,
			"text": "a Golden Scarab on the pad"},
	},	{
		"name": "The Flooded Archive",
		"tagline": "Knee-deep, teal and quiet. The pad is in the far corner.",
		"loot": 17,
		"monsters": 3,
		"color": Color(0.34, 0.86, 0.72),
		"difficulty": "Insane",
		"time": 600,
		"preview": "res://assets/previews/map_7.png",
		"rule": {
			"id": "deep_water",
			"name": "Deep Water",
			"text": "Long carry, fragile loot, and the water pays 25% over the odds.",
			"break": 1.15,
			"payout": 1.25,
			# Measured twice, and the second measurement is the one that counts.
			# tests/balance_probe.gd at its 8x clock banks $810 of the map with
			# the crew stripped and $460 with the real crew live (14 deaths),
			# against $1,094 in the earlier run that this number was set from -
			# that run does not reproduce. 1.30 puts the night at $628: 29%
			# headroom on the no-monster ceiling, and 63% of the map's value.
			"quota": 1.30,
		},
		"contract": {"kind": "statue", "count": 2, "bonus": 150,
			"text": "2 statues on the pad"},
	},
	{
		"name": "The Greenhouse",
		"tagline": "Glass and vines. The crop will not keep.",
		"loot": 17,
		"monsters": 5,
		"color": Color(0.58, 0.92, 0.46),
		"difficulty": "Insane",
		"time": 600,
		"preview": "res://assets/previews/map_8.png",
		"rule": {
			"id": "wilt",
			"name": "Wilting Harvest",
			"text": "Every delivery is worth less the later it lands: full price at the start, down to 60% by the last minute. The deep crop pays 35% over the odds.",
			"wilt": 0.4,
			"payout": 1.15,
		},
		"contract": {"kind": "items", "count": 4, "bonus": 160,
			"text": "4 items on the pad"},
	},
]

static func count() -> int:
	return DEFS.size()

static func def_at(index: int) -> Dictionary:
	return DEFS[clampi(index, 0, DEFS.size() - 1)]

static func title(index: int) -> String:
	return str(def_at(index)["name"])

static func run_time(index: int) -> float:
	return float(def_at(index).get("time", 480))

## The map's night rule. Every map must have one; an empty dict means a plain
## night, which the director treats as no twist at all.
static func rule(index: int) -> Dictionary:
	return def_at(index).get("rule", {})

static func rule_name(index: int) -> String:
	return str(rule(index).get("name", "Clear Night"))

static func rule_text(index: int) -> String:
	return str(rule(index).get("text", ""))

## Quota multiplier for this map's rule (0.9 on the opener, 1.0 elsewhere).
## Optional bonus job for the night: a small extra goal that pays cash.
static func contract(index: int) -> Dictionary:
	return def_at(index).get("contract", {})

static func rule_quota(index: int) -> float:
	return float(rule(index).get("quota", 1.0))
