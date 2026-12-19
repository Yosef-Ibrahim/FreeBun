extends Node

## Loot balance report: for every ladder night, what the hand-built scene used to
## hold next to what the generated floor holds now. Run it headless:
##   godot --headless --path . res://tests/loot_report.tscn
##
## The baseline is read from the scene itself (its slots and their types), the
## generated numbers come from LootForge's plan for this run's seed - the same
## plan the run spawns - so the two lines describe the same night.

const SCENES := [
	"res://scenes/level/level_01.tscn", "res://scenes/level/level_02.tscn",
	"res://scenes/level/level_03.tscn", "res://scenes/level/level_04.tscn",
	"res://scenes/level/level_05.tscn", "res://scenes/level/level_06.tscn",
	"res://scenes/level/level_07.tscn", "res://scenes/level/level_08.tscn",
]

func _ready() -> void:
	print("LOOT REPORT  (baseline = the hand-placed scene, generated = this run's seed)")
	for index in SCENES.size():
		for seed_value in [11, 4242]:
			_report(index, seed_value)
	get_tree().quit()

func _report(index: int, seed_value: int) -> void:
	var level: Node = load(SCENES[index]).instantiate()
	var slots := LootForge.slots_of(level)
	level.free()
	var before := {"value": 0, "counts": {}}
	for slot in slots:
		var type := str((slot as Dictionary).get("type", "Box"))
		if type == "Biting Box":
			type = "Box"
		var counts: Dictionary = before["counts"]
		counts[type] = int(counts.get(type, 0)) + 1
		before["value"] = int(before["value"]) + int(LootForge.TYPE_VALUE.get(type, 20))
	var specs := LootForge.plan(index, seed_value, slots)
	var after := LootForge.census(specs)
	var delta := 0.0
	if int(before["value"]) > 0:
		delta = 100.0 * (float(after["value"]) / float(before["value"]) - 1.0)
	print("NIGHT %d seed %d" % [index + 1, seed_value])
	print("  before    %2d pieces  $%4d  %s" % [int(before["value"]) / 20 * 0 + _count(before), int(before["value"]), _fmt(before["counts"])])
	print("  after     %2d pieces  $%4d  %s" % [int(after["total"]), int(after["value"]), _fmt(after["counts"])])
	print("  floor value %+.1f%%  heavy %d" % [delta, int(after["heavy"])])

func _count(before: Dictionary) -> int:
	var total := 0
	for key in before["counts"]:
		total += int((before["counts"] as Dictionary)[key])
	return total

func _fmt(counts: Dictionary) -> String:
	var keys: Array = counts.keys()
	keys.sort()
	var parts: Array = []
	for key in keys:
		parts.append("%s x%d" % [str(key), int(counts[key])])
	return ", ".join(parts)
