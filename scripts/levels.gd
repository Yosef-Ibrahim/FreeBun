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
	},
	{
		"name": "Cold Storage",
		"tagline": "Blue light and colder floors.",
		"loot": 15,
		"monsters": 2,
		"color": Color(0.44, 0.74, 0.94),
		"difficulty": "Normal",
	},
	{
		"name": "The Vault",
		"tagline": "Valuable, dark, three guards.",
		"loot": 17,
		"monsters": 3,
		"color": Color(1.0, 0.66, 0.36),
		"difficulty": "Hard",
	},
	{
		"name": "The Boiler Room",
		"tagline": "Steam, pipes and rude noises.",
		"loot": 19,
		"monsters": 3,
		"color": Color(0.9, 0.5, 0.34),
		"difficulty": "Hard",
	},
	{
		"name": "The Toy Attic",
		"tagline": "Cute blocks. Not cute owners.",
		"loot": 21,
		"monsters": 4,
		"color": Color(0.76, 0.58, 0.98),
		"difficulty": "Insane",
	},
]

static func count() -> int:
	return DEFS.size()

static func def_at(index: int) -> Dictionary:
	return DEFS[clampi(index, 0, DEFS.size() - 1)]

static func title(index: int) -> String:
	return str(def_at(index)["name"])
