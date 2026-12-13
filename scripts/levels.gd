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
		"hero": {"pos": Vector3(-9.0, 2.4, -5.0), "look": Vector3(-21.0, 1.6, -13.0)},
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
		"hero": {"pos": Vector3(6.0, 2.4, -8.0), "look": Vector3(20.0, 1.5, -13.0)},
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
		"hero": {"pos": Vector3(-12.0, 2.4, -8.0), "look": Vector3(-21.0, 1.5, -13.0)},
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
		"hero": {"pos": Vector3(12.0, 2.2, 8.0), "look": Vector3(21.0, 1.7, 2.0)},
	},
	{
		"name": "The Toy Attic",
		"tagline": "Cute blocks. Not cute owners.",
		"loot": 21,
		"monsters": 4,
		"color": Color(0.76, 0.58, 0.98),
		"difficulty": "Insane",
		"time": 600,
		"preview": "res://assets/previews/map_5.png",
		"hero": {"pos": Vector3(-4.0, 2.4, -4.0), "look": Vector3(-21.0, 1.5, -12.0)},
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
		"hero": {"pos": Vector3(0.0, 2.4, 30.0), "look": Vector3(0.0, 2.0, 8.0)},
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
