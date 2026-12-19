class_name LootForge

## Loot that is made, not placed.
##
## The eight ladder nights used to carry a fixed list of loot scenes at fixed
## coordinates, so every run of a night was the same room. This builds the loot
## for a run from a seed instead:
##
##  * what each piece is (family, silhouette, size, colourway, wear) comes from
##    the seed, so a vase is an amphora on one run and a squat crock on the next;
##  * value and mass follow the object, not the slot it stands in;
##  * where it stands is chosen from the room's own anchors (shelf bays, bench
##    tops, corners, the floor under the big props), so nothing is born inside a
##    wall, a doorway or the pad, and nothing is boxed in.
##
## Three systems read the loot and must keep working, so three rules hold:
##
##  1. A night's named anchors keep their type. Every "Box" slot stays a Box (and
##     so a contract's crates exist), every statue stays a statue, the scarab
##     stays a scarab and the two-carrier pieces stay heavy. Only plain vase
##     slots - which nothing keys on - are free to become small finds.
##  2. The type list stays short: the museum's shelves hold twelve types, so the
##     floor only ever produces the same handful of names it always did, plus
##     Tool and Salvage.
##  3. The night's total floor value lands inside a tight band of its measured
##     baseline, so the saved quota and the endless curve stay honest.
##
## Same seed, same floor. A new run is a new arrangement.

const LOOT_SCRIPT := preload("res://scripts/loot.gd")

## display name -> how the object is built
const TYPE_FAMILY := {
	"Box": "crate",
	"Vase": "vase",
	"Statue": "statue",
	"Golden Scarab": "scarab",
	"Pharaoh's Safe": "safe",
	"Golden Sarcophagus": "sarcophagus",
	"Tool": "tool",
	"Salvage": "salvage",
}

## The pieces a plain vase slot may turn into. Nothing keys on "Vase", so these
## are the only slots free to change type.
const FREE_TYPES := ["Vase", "Tool", "Salvage"]

## Baseline value per type, matching the hand-built scenes.
const TYPE_VALUE := {
	"Box": 20, "Vase": 50, "Statue": 120, "Golden Scarab": 200,
	"Pharaoh's Safe": 280, "Golden Sarcophagus": 320, "Tool": 46, "Salvage": 42,
}

## Baseline mass per type, matching the hand-built scenes.
const TYPE_MASS := {
	"Box": 2.0, "Vase": 6.0, "Statue": 12.0, "Golden Scarab": 8.0,
	"Pharaoh's Safe": 34.0, "Golden Sarcophagus": 32.0, "Tool": 3.0, "Salvage": 4.0,
}

const TYPE_BREAK := {
	"Box": 4.5, "Vase": 4.5, "Statue": 4.5, "Golden Scarab": 7.5,
	"Pharaoh's Safe": 8.0, "Golden Sarcophagus": 8.0, "Tool": 5.5, "Salvage": 5.0,
}

const TYPE_CARRIERS := {
	"Box": 1, "Vase": 1, "Statue": 1, "Golden Scarab": 1,
	"Pharaoh's Safe": 2, "Golden Sarcophagus": 2, "Tool": 1, "Salvage": 1,
}

const VARIANTS := {
	"vase": 5, "crate": 4, "statue": 5, "scarab": 3,
	"safe": 3, "sarcophagus": 3, "tool": 5, "salvage": 5,
}

## Collision footprint per family at size 1.0 (full extents, metres).
const EXTENTS := {
	"vase": Vector3(0.50, 0.86, 0.50),
	"crate": Vector3(0.70, 0.74, 0.70),
	"statue": Vector3(0.46, 1.20, 0.46),
	"scarab": Vector3(0.56, 0.36, 0.70),
	"safe": Vector3(1.06, 1.00, 0.90),
	"sarcophagus": Vector3(0.80, 0.64, 1.56),
	"tool": Vector3(0.56, 0.16, 0.18),
	"salvage": Vector3(0.46, 0.32, 0.46),
}

## The band a night's floor value must stay inside, as a fraction of the value
## the hand-built scene had. Outside it, the plan is rescaled.
const VALUE_BAND := 0.06
const VALUE_TRIM := 0.02
## Where inside the band a night's floor is aimed: a little over baseline.
const VALUE_AIM := 1.05

# ------------------------------------------------------------------ seeds

## The seed for a ladder night. Changes with the run count (a new run is a new
## arrangement) and with the day, so a retry of the same night looks different
## from the run that failed.
static func night_seed(night: int, runs: int, day: int) -> int:
	return int((night + 1) * 7919 + maxi(runs, 0) * 104729 + maxi(day, 0) * 31)

# ------------------------------------------------------------------ slots

## The loot the level scene carries, as slots: a type and a place. The scene is
## still the layout - it says how much loot a night holds and roughly where the
## room expects it - but each slot's object is built fresh.
static func slots_of(level: Node) -> Array:
	var out: Array = []
	for child in level.get_children():
		if not child.has_method("get_value"):
			continue
		var node := child as Node3D
		if node == null:
			continue
		out.append({
			"type": str(child.get("display_name")),
			"pos": node.position,
			"yaw": node.rotation.y,
			"name": str(node.name),
		})
	return out

# ------------------------------------------------------------------ the plan

## One run's loot, as data. Pure: same night + same seed + same slots = same
## plan, with no scene and no physics involved, which is what lets the contract
## board price a night before it is loaded.
static func plan(night: int, seed_value: int, slots: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value)
	var specs: Array = []
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var type := str(slot.get("type", "Box"))
		if type == "Biting Box":
			type = "Box"
		if not TYPE_VALUE.has(type):
			type = "Box"
		# Only a plain vase slot is free to become something else.
		if type == "Vase":
			var roll := rng.randf()
			if roll > 0.91:
				type = "Tool"
			elif roll > 0.82:
				type = "Salvage"
		var family := str(TYPE_FAMILY[type])
		var variant_count := int(VARIANTS[family])
		# A visible spread in size, a narrow one in condition: a small box and a
		# big box read as different objects, but the night's floor does not swing
		# on the draw.
		var size := rng.randf_range(0.90, 1.10)
		if family == "safe" or family == "sarcophagus":
			size = rng.randf_range(0.94, 1.06)
		var wear := rng.randf_range(0.95, 1.05)
		specs.append({
			"type": type,
			"family": family,
			"variant": rng.randi_range(0, variant_count - 1),
			"way": rng.randi_range(0, LootKit.WAYS.size() - 1),
			"size": size,
			"value": float(TYPE_VALUE[type]) * size * wear,
			"mass": float(TYPE_MASS[type]) * size,
			"break": float(TYPE_BREAK[type]) * rng.randf_range(1.0, 1.08),
			"carriers": int(TYPE_CARRIERS[type]),
			"slot": i,
			"slot_pos": slot.get("pos", Vector3.ZERO),
			"slot_yaw": float(slot.get("yaw", 0.0)),
			"pref": _preference(family, size, rng),
		})
	_calibrate(specs, slots)
	return specs

## Where an object of this family would plausibly be left: heavy pieces on the
## floor, small ones on a shelf, a bench, a corner or tucked under something.
static func _preference(family: String, size: float, rng: RandomNumberGenerator) -> Array:
	if family == "safe" or family == "sarcophagus":
		return ["floor", "corner"]
	if family == "statue":
		return ["floor", "corner", "bench", "shelf"] if rng.randf() < 0.55 else ["floor", "corner"]
	var order: Array = ["shelf", "bench", "floor", "corner", "under"]
	var start := rng.randi_range(0, order.size() - 1)
	var out: Array = []
	for k in order.size():
		out.append(order[(start + k) % order.size()])
	return out

## Keeps the night's floor value inside VALUE_BAND of the value the hand-built
## scene carried, aimed a touch above it (VALUE_AIM) so a generated floor never
## comes in under the number the saved quota was measured against. The relative
## prices are untouched: one piece is still worth more than another.
static func _calibrate(specs: Array, slots: Array) -> void:
	if specs.is_empty():
		return
	var baseline := 0.0
	for slot in slots:
		var type := str((slot as Dictionary).get("type", "Box"))
		if type == "Biting Box":
			type = "Box"
		baseline += float(TYPE_VALUE.get(type, 20))
	var raw := 0.0
	for spec in specs:
		raw += float((spec as Dictionary).get("value", 0.0))
	if raw <= 0.0 or baseline <= 0.0:
		return
	var target := baseline * VALUE_AIM
	if absf(raw / target - 1.0) <= VALUE_TRIM:
		return
	var factor := target / raw
	for spec in specs:
		var entry: Dictionary = spec
		entry["value"] = float(entry["value"]) * factor

# ------------------------------------------------------------------ census

## What a night's floor holds, straight from the plan: the same numbers the
## spawned bodies will report. No scene tree, no physics.
static func census(specs: Array) -> Dictionary:
	var out := {"total": 0, "value": 0, "heavy": 0, "counts": {}}
	var counts: Dictionary = out["counts"]
	for spec in specs:
		var entry: Dictionary = spec
		var type := str(entry.get("type", "Box"))
		counts[type] = int(counts.get(type, 0)) + 1
		out["total"] = int(out["total"]) + 1
		out["value"] = int(out["value"]) + int(round(float(entry.get("value", 0.0))))
		if int(entry.get("carriers", 1)) > 1:
			out["heavy"] = int(out["heavy"]) + 1
	return out

# ------------------------------------------------------------------ bodies

static func extents(spec: Dictionary) -> Vector3:
	var base: Vector3 = EXTENTS.get(str(spec.get("family", "crate")), Vector3.ONE * 0.6)
	return base * float(spec.get("size", 1.0))

## Builds one real loot body: the shared loot script, a collision box that
## matches the object and a single merged mesh.
static func body_for(spec: Dictionary) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.set_script(LOOT_SCRIPT)
	body.mass = maxf(float(spec.get("mass", 2.0)), 0.5)
	body.collision_layer = 4
	# world + player + the loot-only perch layer (32) that shelf planks sit on
	body.collision_mask = 3 | 32
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.set("base_value", maxi(1, int(round(float(spec.get("value", 20.0))))))
	body.set("display_name", str(spec.get("type", "Box")))
	body.set("break_speed", maxf(float(spec.get("break", 4.5)), 1.5))
	body.set("required_carriers", maxi(int(spec.get("carriers", 1)), 1))
	var ext := extents(spec)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = ext
	shape.shape = box
	body.add_child(shape)
	var mesh := LootKit.build(body, spec)
	# LootKit builds from the floor up; the body's origin is its centre.
	mesh.position.y = -ext.y * 0.5
	return body

# ------------------------------------------------------------------ spawning

## Rebuilds a level's loot in place: the hand-placed bodies go, generated ones
## stand where the room would have put them. Returns a report for the console and
## the probes.
static func populate(level: Node3D, night: int, seed_value: int) -> Dictionary:
	var slots := slots_of(level)
	var specs := plan(night, seed_value, slots)
	var baseline_value := 0
	for slot in slots:
		var type := str((slot as Dictionary).get("type", "Box"))
		if type == "Biting Box":
			type = "Box"
		baseline_value += int(TYPE_VALUE.get(type, 20))
	for child in level.get_children():
		if child.has_method("get_value"):
			level.remove_child(child)
			child.queue_free()

	var anchors := _anchors(level)
	var blockers := _blockers(level)
	var bounds := _bounds(level)
	var pad := _pad_position()
	var doors := _doorways(level)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value) ^ 0x5bf03635
	var placed: Array = []
	var report := {"count": 0, "value": 0, "baseline": baseline_value,
		"anchors": anchors.size(), "off_anchor": 0, "kinds": {}}
	var kinds: Dictionary = report["kinds"]
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var spot := _choose_spot(spec, anchors, blockers, bounds, pad, doors, placed, rng)
		if bool(spot.get("off_anchor", false)):
			report["off_anchor"] = int(report["off_anchor"]) + 1
		var body := body_for(spec)
		body.name = "Loot%d" % i
		body.position = spot["pos"]
		body.rotation.y = float(spot["yaw"])
		level.add_child(body)
		placed.append({"pos": spot["pos"], "radius": _radius_of(spec)})
		report["count"] = int(report["count"]) + 1
		report["value"] = int(report["value"]) + int(round(float(spec.get("value", 0.0))))
		var kind := str(spot.get("kind", "floor"))
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		# A piece put up on a shelf or a bench starts asleep, a centimetre clear of
		# the plank so nothing wakes it: on a 0.90 m plank a live piece creeps and
		# jitters in the first second of the night. It is still an ordinary body,
		# so the first touch wakes it and it behaves like every other piece.
		if kind == "shelf" or kind == "bench":
			body.position.y += 0.012
			body.sleeping = true
		# Where it was put, for the perch check: settled height alone cannot tell
		# a piece that stayed on its plank from one that slid off it.
		body.set_meta("anchor_kind", kind)
		body.set_meta("spawn_y", float((spot["pos"] as Vector3).y))
		body.set_meta("spawn_pos", spot["pos"] as Vector3)
	return report

static func _radius_of(spec: Dictionary) -> float:
	var ext := extents(spec)
	return maxf(ext.x, ext.z) * 0.5

## One spot for one object: try the placements its family prefers, then any
## anchor, then the slot the scene used. A candidate is only taken when it is
## clear of geometry, the doorways, the pad, the other loot, and not boxed in.
static func _choose_spot(spec: Dictionary, anchors: Array, blockers: Array, bounds: Rect2,
		pad: Vector3, doors: Array, placed: Array, rng: RandomNumberGenerator) -> Dictionary:
	var ext := extents(spec)
	var radius := maxf(ext.x, ext.z) * 0.5
	var half := ext.y * 0.5
	var prefs: Array = spec.get("pref", ["floor"])
	for kind in prefs:
		var spot := _try_kind(str(kind), radius, half, anchors, blockers, bounds, pad, doors,
			placed, rng)
		if not spot.is_empty():
			return spot
	var any_spot := _try_kind("", radius, half, anchors, blockers, bounds, pad, doors, placed, rng)
	if not any_spot.is_empty():
		return any_spot
	# The scene's own slot is a last resort: it was legal before, and it stays
	# legal when the generated plan asks for one piece more than the room found.
	var fallback: Vector3 = spec.get("slot_pos", Vector3.ZERO)
	return {"pos": Vector3(fallback.x, half, fallback.z),
		"yaw": float(spec.get("slot_yaw", 0.0)), "kind": "slot", "off_anchor": true}

static func _try_kind(kind: String, radius: float, half: float, anchors: Array,
		blockers: Array, bounds: Rect2, pad: Vector3, doors: Array, placed: Array,
		rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for anchor in anchors:
		var entry: Dictionary = anchor
		if kind != "" and str(entry.get("kind", "")) != kind:
			continue
		pool.append(entry)
	# A shelf bay only takes what actually fits and stands on the plank: no wider
	# than the plank, and not so tall and narrow that it topples off. A statue is
	# top heavy on a 0.74 m plank, a crate is not.
	# 0.40 is the plank's usable half-depth. A piece has to fit inside it and has
	# to stand: a crate does, a tall round vase tips over and rolls off.
	if kind == "shelf" and (radius > 0.40 or radius < half * 0.75):
		return {}
	# A bench top has no lip, so it only takes something that stands: a crate or a
	# scarab, not a tall round vase that rolls off the edge and ends up wedged.
	if kind == "bench" and radius < half * 0.7:
		return {}
	if pool.is_empty():
		return {}
	# Deterministic shuffle: the seed decides which anchor a piece tries first.
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	for anchor in pool:
		var entry: Dictionary = anchor
		var base: Vector3 = entry["pos"]
		# A shelf bay is only 0.74 m deep, so a piece there is nudged by at most
		# what keeps its whole footprint on the plank; anywhere else the full
		# scatter is fine.
		var spread := 0.45
		if str(entry.get("kind", "")) == "shelf":
			spread = clampf(0.40 - radius, 0.0, 0.45)
		for attempt in 3:
			var jitter := Vector3.ZERO if attempt == 0 else Vector3(
				rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
			var candidate := base + jitter
			if not _clear(candidate, radius, base.y, blockers, bounds, pad, doors, placed):
				continue
			return {"pos": Vector3(candidate.x, base.y + half, candidate.z),
				"yaw": rng.randf_range(-PI, PI),
				"kind": str(entry.get("kind", "floor"))}
	return {}

# ------------------------------------------------------------------ checks

## Is this spot clear? A circle of `radius` around it may not touch a wall, a
## crate, a hide box, a doorway, the pad or another piece of loot, and at least
## four of eight directions have to be open, so nothing is boxed in.
static func _clear(pos: Vector3, radius: float, surface_y: float, blockers: Array,
		bounds: Rect2, pad: Vector3, doors: Array, placed: Array) -> bool:
	if pos.x < bounds.position.x + radius or pos.x > bounds.end.x - radius:
		return false
	if pos.z < bounds.position.y + radius or pos.z > bounds.end.y - radius:
		return false
	for entry in blockers:
		var block: Dictionary = entry
		# Anything whose top is at or below the surface the piece stands on is
		# the shelf or bench it stands on, not an obstacle in front of it.
		if float(block.get("top", 0.0)) <= surface_y + 0.03:
			continue
		if (block["rect"] as Rect2).grow(radius * 0.85).has_point(Vector2(pos.x, pos.z)):
			return false
	for door in doors:
		var at: Vector3 = door
		if Vector2(pos.x - at.x, pos.z - at.z).length() < 2.3:
			return false
	if Vector2(pos.x - pad.x, pos.z - pad.z).length() < 4.6:
		return false
	for other in placed:
		var entry2: Dictionary = other
		var at2: Vector3 = entry2.get("pos", Vector3.ZERO)
		var other_r := float(entry2.get("radius", 0.35))
		# Two footprints that overlap end with one piece balanced on the other.
		if Vector2(pos.x - at2.x, pos.z - at2.z).length() < maxf(1.05, radius + other_r + 0.12):
			return false
	var open := 0
	for i in 8:
		var a := TAU * float(i) / 8.0
		var probe := Vector2(pos.x + cos(a) * 1.35, pos.z + sin(a) * 1.35)
		var hit := false
		for entry2 in blockers:
			var block2: Dictionary = entry2
			if float(block2.get("top", 0.0)) <= surface_y + 0.03:
				continue
			if (block2["rect"] as Rect2).has_point(probe):
				hit = true
				break
		if not hit:
			open += 1
	return open >= 4

## Walls, big props and hide boxes as flat rectangles. The floor and the ceiling
## are not obstacles; a piece standing on the floor is the normal case.
static func _blockers(level: Node) -> Array:
	var out: Array = []
	for node in level.find_children("*", "CSGBox3D", true, false):
		var csg := node as CSGBox3D
		if csg == null or csg.size.y < 0.6:
			continue
		var centre := csg.global_position
		if centre.y > 2.6 or centre.y < 0.4:
			continue
		out.append({"rect": Rect2(centre.x - csg.size.x * 0.5, centre.z - csg.size.z * 0.5,
			csg.size.x, csg.size.z), "top": centre.y + csg.size.y * 0.5})
	for node in level.find_children("*", "StaticBody3D", true, false):
		var body := node as StaticBody3D
		for child in body.get_children():
			var shape := child as CollisionShape3D
			if shape == null or shape.shape == null:
				continue
			if not (shape.shape is BoxShape3D):
				continue
			var box := shape.shape as BoxShape3D
			var centre2 := shape.global_position
			if centre2.y - box.size.y * 0.5 > 1.9:
				continue
			out.append({"rect": Rect2(centre2.x - box.size.x * 0.5, centre2.z - box.size.z * 0.5,
				box.size.x, box.size.z), "top": centre2.y + box.size.y * 0.5})
	return out

static func _bounds(level: Node) -> Rect2:
	var dressing := level.get_node_or_null("Dressing")
	if dressing != null and dressing.has_method("room_rect"):
		return dressing.room_rect()
	# Generated floors have no dressing node: use their own data.
	if level.has_method("room_rect"):
		return level.room_rect()
	return Rect2(-21.0, -16.0, 42.0, 32.0)

static func _doorways(level: Node) -> Array:
	var dressing := level.get_node_or_null("Dressing")
	if dressing != null and dressing.has_method("doorway_points"):
		return dressing.doorway_points()
	if level.has_method("doorway_points"):
		return level.doorway_points()
	return []

static func _pad_position() -> Vector3:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return Vector3(9999.0, 0.0, 9999.0)
	var zones := tree.get_nodes_in_group("extraction")
	if zones.is_empty():
		return Vector3(9999.0, 0.0, 9999.0)
	var pad := zones[0] as Node3D
	return pad.global_position if pad != null else Vector3(9999.0, 0.0, 9999.0)

## Where a room expects loose loot: shelf bays, bench tops, corners, the floor
## under the big props, and the open floor between them.
static func _anchors(level: Node) -> Array:
	var dressing := level.get_node_or_null("Dressing")
	if dressing != null and dressing.has_method("loot_anchors"):
		var list: Array = dressing.loot_anchors()
		if not list.is_empty():
			return list
	var out: Array = []
	var rect := _bounds(level)
	var step := 4.0
	var z := rect.position.y + 2.0
	while z < rect.end.y - 2.0:
		var x := rect.position.x + 2.0
		while x < rect.end.x - 2.0:
			out.append({"pos": Vector3(x, 0.03, z), "kind": "floor"})
			x += step
		z += step
	return out

# ------------------------------------------------------------------ endless

## Generated floors already decide where loot stands; the forge only decides what
## each piece is. The value stays the one the layout priced, so the cycle's quota
## keeps matching the floor.
static func endless_specs(entries: Array, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value) ^ 0x2c1b3c6d
	var specs: Array = []
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var type := str(entry.get("name", "Box"))
		if not TYPE_VALUE.has(type):
			type = "Box"
		var family := str(TYPE_FAMILY[type])
		var variant_count := int(VARIANTS[family])
		var size := float(entry.get("size", rng.randf_range(0.88, 1.12)))
		specs.append({
			"type": type,
			"family": family,
			"variant": rng.randi_range(0, variant_count - 1),
			"way": rng.randi_range(0, LootKit.WAYS.size() - 1),
			"size": size,
			"value": float(entry.get("value", TYPE_VALUE[type])),
			"mass": float(TYPE_MASS[type]) * size,
			"break": float(TYPE_BREAK[type]) * rng.randf_range(1.0, 1.08),
			"carriers": int(TYPE_CARRIERS[type]),
			"slot": i,
			"slot_pos": entry.get("pos", Vector3.ZERO),
			"slot_yaw": float(entry.get("yaw", 0.0)),
			"pref": ["floor"],
		})
	return specs
