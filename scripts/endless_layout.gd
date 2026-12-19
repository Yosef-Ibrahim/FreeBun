class_name EndlessLayout

## One generated floor for endless mode, as plain data.
##
## Nothing here touches the scene tree: a layout is a dictionary of rooms,
## walls, doorways, loot spots, hide spots and monster starts. Two reasons it is
## data first:
##
## 1. The run plan sizes the quota from what the floor is actually worth, so the
##    floor has to exist before the run starts.
## 2. A probe can compare two seeds by their numbers instead of by eye.
##
## `endless_level.gd` is the only thing that turns this into CSG walls, loot
## bodies and lights, and it does that only when an endless run starts.

const ROOM_W := 16.0
const ROOM_D := 14.0
const WALL_H := 4.0
const WALL_T := 0.5
const DOOR_W := 2.8
## Loot keeps this far from a wall so a body can never be born inside one.
const MARGIN := 2.2
const PAD_SIZE := 6.0

## Base value per loot scene, matching scenes/loot/*.tscn. Kept here so a layout
## can be priced without instancing anything.
const LOOT_VALUE := {
	"Box": 20,
	"Vase": 50,
	"Statue": 120,
	"Golden Scarab": 200,
	"Pharaoh's Safe": 280,
	"Golden Sarcophagus": 320,
}

const LOOT_HEAVY := ["Pharaoh's Safe", "Golden Sarcophagus"]

## Floor names, picked per cycle so the descent reads as a place, not a number.
const NAMES := [
	"The Lower Shelves", "Sunken Wing", "The Wet Stacks", "The Long Cellar",
	"The Cold Loop", "The Dead Boiler", "The Quiet Annex", "The Back Rooms",
	"The Iron Orchard", "The Deep Vault", "The Last Corridor", "The Dry Well",
]

## How much more every piece of loot is worth at this depth.
static func value_mult(depth: int) -> float:
	return 1.0 + 0.15 * float(maxi(depth, 1) - 1)

## Rooms on a side: the floor grows a little as he goes deeper, then stops.
static func grid_for(depth: int) -> Vector2i:
	var cols := 3
	var rows := 3
	if depth >= 3:
		cols = 4
	if depth >= 6:
		rows = 4
	return Vector2i(cols, rows)

static func cycle_name(layout_seed: int) -> String:
	return str(NAMES[posmod(layout_seed, NAMES.size())])

## Builds one floor. Same seed and depth always produce the same place.
static func generate(layout_seed: int, depth: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layout_seed) * 7919 + maxi(depth, 1) * 104729
	var grid := grid_for(maxi(depth, 1))
	var cols := grid.x
	var rows := grid.y
	var origin := Vector3(-float(cols) * ROOM_W * 0.5, 0.0, -float(rows) * ROOM_D * 0.5)

	# --- rooms and links -----------------------------------------------------
	var links := _spanning_tree(cols, rows, rng)
	_extra_links(links, cols, rows, rng)

	var start_cell := Vector2i(0, rows - 1)
	var distances := _distances(cols, rows, links, start_cell)
	var pad_cell := start_cell
	var far := -1
	for gz in rows:
		for gx in cols:
			var cell := Vector2i(gx, gz)
			var d := int(distances.get(cell, 0))
			if d > far:
				far = d
				pad_cell = cell
	var spawn := _room_center(origin, start_cell) + Vector3(0.0, 0.1, ROOM_D * 0.5 - 3.0)
	var pad := _room_center(origin, pad_cell)
	pad.y = 0.0

	var rooms: Array = []
	for gz in rows:
		for gx in cols:
			var cell := Vector2i(gx, gz)
			var kind := "loot"
			if cell == start_cell:
				kind = "start"
			elif cell == pad_cell:
				kind = "pad"
			rooms.append({
				"cell": cell,
				"center": _room_center(origin, cell),
				"kind": kind,
				"distance": int(distances.get(cell, 0)),
			})

	var doors: Array = []
	for link in links:
		doors.append(_door_for(origin, link[0], link[1]))

	var walls := _walls(origin, cols, rows, links)

	# --- what is on the floor ------------------------------------------------
	var value_scale := value_mult(depth)
	var loot: Array = []
	var room_cells: Array = []
	for room in rooms:
		room_cells.append(room["cell"])
	var per_room := _loot_per_room(depth, rooms.size())
	var heavy_budget := maxi(1, int(round(float(per_room * rooms.size()) * 0.12)))
	for room in rooms:
		if str(room["kind"]) == "start":
			continue
		var want := per_room + rng.randi_range(-1, 1)
		if str(room["kind"]) == "pad":
			want += 1
		want = clampi(want, 0, per_room + 2)
		for i in want:
			var spot := _free_spot(room["center"], doors, pad, str(room["kind"]), loot, rng)
			if spot == Vector3.INF:
				continue
			var name := _pick_loot(depth, rng, heavy_budget)
			if name == "":
				continue
			if LOOT_HEAVY.has(name):
				heavy_budget -= 1
			# The piece's own size, and a price that follows it: a small crate is
			# worth less than a big one, and the floor total is still the sum of
			# what is really lying there.
			var piece_size := rng.randf_range(0.88, 1.12)
			loot.append({
				"name": name,
				"pos": spot,
				"yaw": rng.randf_range(-PI, PI),
				"size": piece_size,
				"value": int(round(float(LOOT_VALUE[name]) * value_scale * piece_size)),
			})

	var hides: Array = []
	for room in rooms:
		if str(room["kind"]) == "start" and rooms.size() > 4:
			continue
		if rng.randf() > 0.55:
			continue
		var corner := Vector3(1.0 if rng.randf() < 0.5 else -1.0, 0.0, 1.0 if rng.randf() < 0.5 else -1.0)
		hides.append({
			"pos": room["center"] + corner * Vector3(ROOM_W * 0.5 - 2.6, 0.0, ROOM_D * 0.5 - 2.4),
			"yaw": rng.randf_range(-PI, PI),
		})

	var monster_count := clampi(2 + int((maxi(depth, 1) - 1) / 2), 2, 8)
	var monster_spots: Array = []
	var hunter_rooms: Array = []
	for room in rooms:
		if str(room["kind"]) == "start":
			continue
		hunter_rooms.append(room)
	for i in monster_count:
		if hunter_rooms.is_empty():
			break
		var room: Dictionary = hunter_rooms[rng.randi_range(0, hunter_rooms.size() - 1)]
		var offset := Vector3(rng.randf_range(-4.5, 4.5), 0.1, rng.randf_range(-3.5, 3.5))
		monster_spots.append({
			"pos": room["center"] + offset,
			"listener": (i % 4) == 3,
		})

	var crates: Array = []
	for room in rooms:
		var count := rng.randi_range(1, 3)
		for i in count:
			var side := rng.randi_range(0, 3)
			var along := rng.randf_range(-4.5, 4.5)
			var base: Vector3 = room["center"]
			match side:
				0: base += Vector3(-ROOM_W * 0.5 + 1.4, 0.0, along)
				1: base += Vector3(ROOM_W * 0.5 - 1.4, 0.0, along)
				2: base += Vector3(along, 0.0, -ROOM_D * 0.5 + 1.4)
				_: base += Vector3(along, 0.0, ROOM_D * 0.5 - 1.4)
			if _near_door(base, doors, 2.4) or _near(base, pad, PAD_SIZE * 0.5 + 1.6):
				continue
			crates.append({
				"pos": base,
				"size": Vector3(rng.randf_range(0.9, 1.6), rng.randf_range(0.8, 1.5),
					rng.randf_range(0.9, 1.6)),
				"yaw": rng.randf_range(-PI, PI),
			})

	var total_value := 0
	for entry in loot:
		total_value += int(entry["value"])

	return {
		"seed": int(layout_seed),
		"depth": maxi(depth, 1),
		"name": cycle_name(int(layout_seed)),
		"palette": posmod(int(layout_seed) + maxi(depth, 1) * 3, 6),
		"cols": cols,
		"rows": rows,
		"origin": origin,
		"rooms": rooms,
		"doors": doors,
		"walls": walls,
		"loot": loot,
		"hides": hides,
		"monsters": monster_spots,
		"crates": crates,
		"spawn": spawn,
		"spawn_yaw": 0.0,
		"pad": pad,
		"loot_count": loot.size(),
		"total_value": total_value,
		"value_mult": value_scale,
		"signature": _signature(rooms, doors, loot, pad),
	}

# ------------------------------------------------------------------ helpers

static func _room_center(origin: Vector3, cell: Vector2i) -> Vector3:
	return Vector3(origin.x + (float(cell.x) + 0.5) * ROOM_W, 0.0,
		origin.z + (float(cell.y) + 0.5) * ROOM_D)

static func _spanning_tree(cols: int, rows: int, rng: RandomNumberGenerator) -> Array:
	var visited := {Vector2i(0, 0): true}
	var stack: Array = [Vector2i(0, 0)]
	var links: Array = []
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not stack.is_empty():
		var cell: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for dir in dirs:
			var next: Vector2i = cell + dir
			if next.x < 0 or next.y < 0 or next.x >= cols or next.y >= rows:
				continue
			if visited.has(next):
				continue
			options.append(next)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: Vector2i = options[rng.randi_range(0, options.size() - 1)]
		visited[pick] = true
		links.append([cell, pick])
		stack.append(pick)
	return links

static func _linked(links: Array, a: Vector2i, b: Vector2i) -> bool:
	for link in links:
		var one: Vector2i = link[0]
		var two: Vector2i = link[1]
		if (one == a and two == b) or (one == b and two == a):
			return true
	return false

## A few extra doorways so the floor has loops: a grid with only a spanning tree
## is a maze, and a maze is a bad place to carry a sarcophagus.
static func _extra_links(links: Array, cols: int, rows: int, rng: RandomNumberGenerator) -> void:
	for gz in rows:
		for gx in cols:
			var cell := Vector2i(gx, gz)
			if gx + 1 < cols:
				var east := Vector2i(gx + 1, gz)
				if rng.randf() < 0.32 and not _linked(links, cell, east):
					links.append([cell, east])
			if gz + 1 < rows:
				var south := Vector2i(gx, gz + 1)
				if rng.randf() < 0.32 and not _linked(links, cell, south):
					links.append([cell, south])

static func _distances(cols: int, rows: int, links: Array, start: Vector2i) -> Dictionary:
	var out := {start: 0}
	var queue: Array = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var here := int(out[cell])
		for link in links:
			var one: Vector2i = link[0]
			var two: Vector2i = link[1]
			var other := Vector2i(-99, -99)
			if one == cell:
				other = two
			elif two == cell:
				other = one
			if other.x < 0:
				continue
			if out.has(other):
				continue
			out[other] = here + 1
			queue.append(other)
	return out

## Where the doorway between two neighbouring cells sits, and which way the wall
## runs. Vertical walls split rooms left/right (the wall runs along Z).
static func _door_for(origin: Vector3, a: Vector2i, b: Vector2i) -> Dictionary:
	var left := a if (a.x < b.x or a.y < b.y) else b
	var right := b if left == a else a
	if left.x != right.x:
		# side by side: the wall runs along Z at the shared X edge
		var edge_x := origin.x + float(right.x) * ROOM_W
		var center_z := _room_center(origin, left).z
		return {"at": Vector3(edge_x, 0.0, center_z), "vertical": true, "cells": [left, right]}
	var edge_z := origin.z + float(right.y) * ROOM_D
	var center_x := _room_center(origin, left).x
	return {"at": Vector3(center_x, 0.0, edge_z), "vertical": false, "cells": [left, right]}

## Every wall box, already split around its doorway.
static func _walls(origin: Vector3, cols: int, rows: int, links: Array) -> Array:
	var walls: Array = []
	# Vertical boundary lines (walls that run along Z).
	for gx in range(0, cols + 1):
		var x := origin.x + float(gx) * ROOM_W
		for gz in rows:
			var left := Vector2i(gx - 1, gz)
			var right := Vector2i(gx, gz)
			var has_door := gx > 0 and gx < cols and _linked(links, left, right)
			var z0 := origin.z + float(gz) * ROOM_D + WALL_T * 0.5
			var z1 := origin.z + float(gz + 1) * ROOM_D - WALL_T * 0.5
			_add_wall_run(walls, Vector3(x, WALL_H * 0.5, (z0 + z1) * 0.5),
				Vector3(WALL_T, WALL_H, z1 - z0), has_door, true)
	# Horizontal boundary lines (walls that run along X).
	for gz in range(0, rows + 1):
		var z := origin.z + float(gz) * ROOM_D
		for gx in cols:
			var north := Vector2i(gx, gz - 1)
			var south := Vector2i(gx, gz)
			var has_door := gz > 0 and gz < rows and _linked(links, north, south)
			var x0 := origin.x + float(gx) * ROOM_W
			var x1 := origin.x + float(gx + 1) * ROOM_W
			_add_wall_run(walls, Vector3((x0 + x1) * 0.5, WALL_H * 0.5, z),
				Vector3(x1 - x0, WALL_H, WALL_T), has_door, false)
	return walls

static func _add_wall_run(walls: Array, center: Vector3, size: Vector3,
		has_door: bool, vertical: bool) -> void:
	if not has_door:
		walls.append({"pos": center, "size": size})
		return
	var span := size.z if vertical else size.x
	var half := (span - DOOR_W) * 0.5
	if half <= 0.05:
		return
	if vertical:
		walls.append({"pos": center + Vector3(0.0, 0.0, -(DOOR_W * 0.5 + half * 0.5)),
			"size": Vector3(size.x, size.y, half)})
		walls.append({"pos": center + Vector3(0.0, 0.0, DOOR_W * 0.5 + half * 0.5),
			"size": Vector3(size.x, size.y, half)})
	else:
		walls.append({"pos": center + Vector3(-(DOOR_W * 0.5 + half * 0.5), 0.0, 0.0),
			"size": Vector3(half, size.y, size.z)})
		walls.append({"pos": center + Vector3(DOOR_W * 0.5 + half * 0.5, 0.0, 0.0),
			"size": Vector3(half, size.y, size.z)})

static func _loot_per_room(depth: int, rooms: int) -> int:
	var want := 12 + 2 * maxi(depth, 1)
	return clampi(int(round(float(want) / float(maxi(rooms, 1)))), 1, 5)

## Picks a loot type for this depth. Heavy pieces are rationed by the caller.
static func _pick_loot(depth: int, rng: RandomNumberGenerator, heavy_budget: int) -> String:
	var table: Array = [["Box", 4.0], ["Vase", 3.0]]
	if depth >= 2:
		table.append(["Statue", 2.0 + 0.2 * float(depth)])
	if depth >= 3:
		table.append(["Golden Scarab", 0.6 + 0.15 * float(depth)])
	if depth >= 4 and heavy_budget > 0:
		table.append(["Pharaoh's Safe", 0.5])
	if depth >= 6 and heavy_budget > 0:
		table.append(["Golden Sarcophagus", 0.4])
	var total := 0.0
	for row in table:
		total += float(row[1])
	var roll := rng.randf() * total
	for row in table:
		roll -= float(row[1])
		if roll <= 0.0:
			return str(row[0])
	return str(table[0][0])

static func _free_spot(center: Vector3, doors: Array, pad: Vector3, kind: String,
		loot: Array, rng: RandomNumberGenerator) -> Vector3:
	var half_x := ROOM_W * 0.5 - MARGIN
	var half_z := ROOM_D * 0.5 - MARGIN
	for attempt in 24:
		var spot := center + Vector3(rng.randf_range(-half_x, half_x), 0.55,
			rng.randf_range(-half_z, half_z))
		if _near_door(spot, doors, 2.6):
			continue
		if kind == "pad" and _near(spot, pad, PAD_SIZE * 0.5 + 1.2):
			continue
		var crowded := false
		for entry in loot:
			if spot.distance_to(entry["pos"]) < 1.9:
				crowded = true
				break
		if crowded:
			continue
		return spot
	return Vector3.INF

static func _near_door(point: Vector3, doors: Array, radius: float) -> bool:
	for door in doors:
		var at: Vector3 = door["at"]
		if Vector2(point.x - at.x, point.z - at.z).length() < radius:
			return true
	return false

static func _near(point: Vector3, other: Vector3, radius: float) -> bool:
	return Vector2(point.x - other.x, point.z - other.z).length() < radius

## A short fingerprint of the floor's shape, used by the probe to prove two seeds
## are not the same place.
static func _signature(rooms: Array, doors: Array, loot: Array, pad: Vector3) -> String:
	var parts: Array = []
	for room in rooms:
		var cell: Vector2i = room["cell"]
		parts.append("%d:%d" % [cell.x, cell.y])
	for door in doors:
		var at: Vector3 = door["at"]
		parts.append("d%d,%d" % [int(round(at.x * 10.0)), int(round(at.z * 10.0))])
	for entry in loot:
		var pos: Vector3 = entry["pos"]
		parts.append("l%s@%d,%d" % [str(entry["name"]), int(round(pos.x * 10.0)),
			int(round(pos.z * 10.0))])
	parts.append("pad%d,%d" % [int(round(pad.x * 10.0)), int(round(pad.z * 10.0))])
	return "|".join(parts)
