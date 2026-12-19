class_name Unlocks

## What a first clear of a night is worth, in one place.
##
## Every night hands back exactly one permanent thing the player can point at:
## a museum exhibit that only that night can put on the shelf, plus one extra
## that changes how later runs play. `kind` says which:
##
##   "prep"     a permanent perk the prep hub lists (applied every run)
##   "shop"     a new item that only appears in the shop after the clear
##   "modifier" a new night that joins the nightly weather pool
##
## Keep this list short and legible: one row per night, no trees, no tiers.

const DEFS := [
	{
		"id": "storage_keyring",
		"night": 0,
		"exhibit": "Storage Keyring",
		"exhibit_note": "Night 1 · The Storage",
		"kind": "prep",
		"name": "Starter Med Kit",
		"text": "Every run now starts with one med kit in the bag.",
	},
	{
		"id": "frosted_lens",
		"night": 1,
		"exhibit": "Frosted Lens",
		"exhibit_note": "Night 2 · Cold Storage",
		"kind": "prep",
		"name": "Warm Gloves",
		"text": "Loot breaks 12% less when you slam it into things.",
	},
	{
		"id": "vault_seal",
		"night": 2,
		"exhibit": "Vault Seal",
		"exhibit_note": "Night 3 · The Vault",
		"kind": "shop",
		"name": "Long Tongs",
		"text": "A new shop item: grab from further away, two levels.",
		"upgrade": "reach",
	},
	{
		"id": "boiler_valve",
		"night": 3,
		"exhibit": "Brass Pressure Valve",
		"exhibit_note": "Night 4 · The Boiler Room",
		"kind": "prep",
		"name": "Steam Guard",
		"text": "+15 max HP before every run starts.",
	},
	{
		"id": "windup_bunny",
		"night": 4,
		"exhibit": "Wind-Up Bunny",
		"exhibit_note": "Night 5 · The Toy Attic",
		"kind": "prep",
		"name": "Spare Wind",
		"text": "Buddies recharge 30% faster.",
	},
	{
		"id": "pharaoh_warrant",
		"night": 5,
		"exhibit": "Pharaoh's Warrant",
		"exhibit_note": "Night 6 · The Pyramid",
		"kind": "shop",
		"name": "Bun Idol",
		"text": "A new shop item: +10% on every payout.",
		"upgrade": "idol",
	},
	{
		"id": "diving_bell",
		"night": 6,
		"exhibit": "Archive Diving Bell",
		"exhibit_note": "Night 7 · The Flooded Archive",
		"kind": "prep",
		"name": "Dry Boots",
		"text": "+6% walk and sprint speed, for good.",
	},
	{
		"id": "harvest_crown",
		"night": 7,
		"exhibit": "First Harvest Crown",
		"exhibit_note": "Night 8 · The Greenhouse",
		"kind": "modifier",
		"name": "Harvest Moon",
		"text": "A new night joins the weather: the house wakes late and waves come slower.",
	},
]

static func def_for_night(index: int) -> Dictionary:
	for def in DEFS:
		if int(def["night"]) == index:
			return def
	return {}

static func id_for_night(index: int) -> String:
	return str(def_for_night(index).get("id", ""))

static func night_of(id: String) -> int:
	for def in DEFS:
		if str(def["id"]) == id:
			return int(def["night"])
	return -1

## The exhibit card the museum shows for a night, unlocked or still sealed.
static func exhibit_for_night(index: int) -> Dictionary:
	var def := def_for_night(index)
	if def.is_empty():
		return {}
	return {
		"exhibit": str(def.get("exhibit", "")),
		"note": str(def.get("exhibit_note", "")),
		"id": str(def.get("id", "")),
	}

static func count() -> int:
	return DEFS.size()
