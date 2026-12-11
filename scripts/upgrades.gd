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

static func cost_for(id: String, level: int) -> int:
	if not DEFS.has(id):
		return 0
	var def: Dictionary = DEFS[id]
	return int(round(float(def["base_cost"]) * pow(1.6, level)))
