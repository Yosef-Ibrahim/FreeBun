class_name NavRoute
extends RefCounted

const SOUTH := 0
const MID := 1
const NW := 2
const NE := 3

const DOORS := {
	"SOUTH_MID": [Vector3(-13, 0, 7), Vector3(0, 0, 7), Vector3(13, 0, 7)],
	"MID_NW": [Vector3(-13, 0, -3), Vector3(0, 0, -3)],
	"MID_NE": [Vector3(13, 0, -3), Vector3(0, 0, -3)],
	"NW_NE": [Vector3(0, 0, -10)],
}

static func room_of(p: Vector3) -> int:
	if p.z >= 7.0:
		return SOUTH
	if p.z >= -3.0:
		return MID
	return NW if p.x < 0.0 else NE

static func route(from: Vector3, to: Vector3) -> Array:
	var chain := _room_chain(room_of(from), room_of(to))
	var points: Array = []
	var current := from
	for i in range(chain.size() - 1):
		var key := _edge_key(chain[i], chain[i + 1])
		var doors: Array = DOORS[key]
		var best: Vector3 = doors[0]
		var best_dist := INF
		for door in doors:
			var d: float = current.distance_to(door) + door.distance_to(to)
			if d < best_dist:
				best_dist = d
				best = door
		points.append(best)
		current = best
	return points

static func _room_chain(a: int, b: int) -> Array:
	if a == b:
		return [a]
	var adjacency := {
		SOUTH: [MID],
		MID: [SOUTH, NW, NE],
		NW: [MID, NE],
		NE: [MID, NW],
	}
	var queue := [[a]]
	while queue.size() > 0:
		var path: Array = queue.pop_front()
		var last: int = path[-1]
		if last == b:
			return path
		for neighbor in adjacency[last]:
			if not path.has(neighbor):
				queue.append(path + [neighbor])
	return [a, b]

static func _edge_key(a: int, b: int) -> String:
	var lo := mini(a, b)
	var hi := maxi(a, b)
	if lo == SOUTH:
		return "SOUTH_MID"
	if lo == MID and hi == NW:
		return "MID_NW"
	if lo == MID and hi == NE:
		return "MID_NE"
	return "NW_NE"
