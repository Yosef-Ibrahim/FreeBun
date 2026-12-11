class_name Supplies

## Purchasable supplies for the between-run hub. Everything here is real:
## each entry is either a consumable used during a run (R) or a one-run
## preparation item applied once when the next run starts.

const DEFS := {
	"medkit": {
		"name": "Med Kit",
		"desc": "Patch yourself up mid-run: +40 HP.",
		"effect": "In a run: press R to heal 40 HP",
		"price": 60,
		"max_stack": 5,
		"station": "infirmary",
	},
	"battery": {
		"name": "Spare Battery",
		"desc": "A charged cell for your own frame: +50 energy.",
		"effect": "In a run: press R to refill 50 energy",
		"price": 80,
		"max_stack": 5,
		"station": "charging",
	},
	"boost": {
		"name": "Grease Pack",
		"desc": "Lubricant for the next run only: +10% move speed.",
		"effect": "Next run only: +10% walk and sprint speed",
		"price": 140,
		"max_stack": 1,
		"station": "prep",
	},
	"patch": {
		"name": "Plating Patch",
		"desc": "Bolted on for one run: +20 max HP.",
		"effect": "Next run only: +20 max HP",
		"price": 120,
		"max_stack": 2,
		"station": "infirmary",
	},
	"sparkplug": {
		"name": "Buddy Spark Plug",
		"desc": "Bolt and Rusty recharge faster for one run.",
		"effect": "Next run only: buddy energy regen x1.6",
		"price": 100,
		"max_stack": 1,
		"station": "buddies",
	},
}

const RUN_START_ITEMS := ["boost", "patch", "sparkplug"]
const CONSUMABLES := ["medkit", "battery"]

static func has(id: String) -> bool:
	return DEFS.has(id)

static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})

static func name_of(id: String) -> String:
	return str(DEFS.get(id, {}).get("name", id))

static func effect_of(id: String) -> String:
	return str(DEFS.get(id, {}).get("effect", ""))

static func price_of(id: String) -> int:
	return int(DEFS.get(id, {}).get("price", 0))

static func max_stack(id: String) -> int:
	return int(DEFS.get(id, {}).get("max_stack", 1))

static func empty_inventory() -> Dictionary:
	var inv := {}
	for id in DEFS:
		inv[id] = 0
	return inv

static func sanitize(raw: Dictionary) -> Dictionary:
	var inv := empty_inventory()
	for id in inv:
		inv[id] = clampi(int(raw.get(id, 0)), 0, max_stack(id))
	return inv
