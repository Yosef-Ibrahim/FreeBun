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
}

static func cost_for(id: String, level: int) -> int:
	if not DEFS.has(id):
		return 0
	var def: Dictionary = DEFS[id]
	return int(round(float(def["base_cost"]) * pow(1.6, level)))
