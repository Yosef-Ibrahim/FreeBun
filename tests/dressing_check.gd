extends Node

## Headless check for the dressing layer on all six maps.
## Fails if a prop pokes through a wall, sinks under the floor, or floats away
## from both the floor and the wall it should hang on.

const LEVELS := [
	"res://scenes/level/level_01.tscn", "res://scenes/level/level_02.tscn",
	"res://scenes/level/level_03.tscn", "res://scenes/level/level_04.tscn",
	"res://scenes/level/level_05.tscn", "res://scenes/level/level_06.tscn",
]

var fails := 0

func _ready() -> void:
	for i in LEVELS.size():
		await _check(i, LEVELS[i])
	print("DRESSING CHECK DONE fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)

## Real world AABB: rotate every corner, do not trust the axis-aligned size.
func _world_box(node: MeshInstance3D) -> AABB:
	var local := node.mesh.get_aabb()
	var xf := node.global_transform
	var box := AABB(xf * local.position, Vector3.ZERO)
	for i in 8:
		var corner := local.position + Vector3(
			local.size.x if i & 1 else 0.0,
			local.size.y if i & 2 else 0.0,
			local.size.z if i & 4 else 0.0)
		box = box.expand(xf * corner)
	return box

func _check(index: int, path: String) -> void:
	var level: Node = load(path).instantiate()
	add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	var dressing := level.get_node_or_null("Dressing")
	if dressing == null:
		print("FAIL map", index + 1, ": no Dressing node")
		fails += 1
		level.queue_free()
		return
	var decor := dressing.get_node_or_null("MapDecor")
	if decor == null:
		print("FAIL map", index + 1, ": no Dressing/MapDecor node")
		fails += 1
		level.queue_free()
		return
	var size: Vector2 = dressing.room_size
	var half := size * 0.5
	var meshes := 0
	var through_wall := 0
	var under_floor := 0
	var floating := 0
	var bodies := 0
	for child in decor.get_children():
		if child is CollisionObject3D:
			bodies += 1
		if not (child is MeshInstance3D) or child.mesh == null:
			continue
		meshes += 1
		var box := _world_box(child)
		if box.end.x > half.x + 0.02 or box.position.x < -half.x - 0.02 				or box.end.z > half.y + 0.02 or box.position.z < -half.y - 0.02:
			through_wall += 1
			if through_wall <= 6:
				print("  wall: pos=", child.global_position, " box=", box)
		if box.position.y < -0.05:
			under_floor += 1
		# Off the floor and away from every wall: nothing holds it up.
		var clear_x: bool = box.position.x > -half.x + 1.5 and box.end.x < half.x - 1.5
		var clear_z: bool = box.position.z > -half.y + 1.5 and box.end.z < half.y - 1.5
		if box.position.y > 0.7 and clear_x and clear_z:
			floating += 1
	print("map ", index + 1, " size=", size, ": meshes=", meshes, " through_wall=", through_wall,
		" under_floor=", under_floor, " floating=", floating, " collision_bodies=", bodies)
	if through_wall > 0 or under_floor > 0 or floating > 0 or bodies > 0:
		fails += 1
	level.queue_free()
	await get_tree().process_frame
