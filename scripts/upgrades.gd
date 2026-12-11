class_name Upgrades

const DEFS := {
	"speed": {
		"name": "Spring Boots",
		"desc": "+8% walk and sprint speed per level",
		"base_cost": 100,
		"max_level": 5,
	},
	"vitality": {
		"name": "Reinforced Plating",
		"desc": "+20 max HP per level",
		"base_cost": 120,
		"max_level": 5,
	},
	"grip": {
		"name": "Magnetic Claw",
		"desc": "+10% hold strength per level",
		"base_cost": 150,
		"max_level": 5,
	},
	"buddy": {
		"name": "Buddies' Union Card",
		"desc": "+8% buddy move and carry speed per level",
		"base_cost": 80,
		"max_level": 5,
	},
	"cart": {
		"name": "Mighty Wheels",
		"desc": "+8% cart tow force and +3% tow speed per level",
		"base_cost": 120,
		"max_level": 5,
	},
	"cage": {
		"name": "Locked Cargo Cage",
		"desc": "Steel bars over the cart bed - the Collector cannot steal cargo",
		"base_cost": 160,
		"max_level": 1,
	},
	"lamp": {
		"name": "Cart Headlamp",
		"desc": "A warm lamp on the handle that lights the road ahead",
		"base_cost": 90,
		"max_level": 1,
	},
}

## Human-readable effect at a given level (0 = not owned). Keeps the shop
## honest: it only prints numbers the game actually applies.
static func effect_text(id: String, level: int, with_numbers := true) -> String:
	match id:
		"speed":
			return ("+%d%% walk & sprint speed" % (8 * level)) if with_numbers else "Faster movement"
		"vitality":
			return ("+%d max HP" % (20 * level)) if with_numbers else "More health"
		"grip":
			return ("+%d%% hold strength" % (10 * level)) if with_numbers else "Stronger grip"
		"buddy":
			return ("+%d%% buddy speed" % (8 * level)) if with_numbers else "Faster buddies"
		"cart":
			return ("+%d%% tow force, +%d%% tow speed" % [8 * level, 3 * level]) if with_numbers else "Better cart"
		"cage":
			return "Cargo cage fitted" if level > 0 else "No cargo cage"
		"lamp":
			return "Headlamp fitted" if level > 0 else "No headlamp"
	return ""

static func cost_for(id: String, level: int) -> int:
	if not DEFS.has(id):
		return 0
	var def: Dictionary = DEFS[id]
	return int(round(float(def["base_cost"]) * pow(1.6, level)))
