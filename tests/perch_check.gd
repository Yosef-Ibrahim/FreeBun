extends Node

## Do generated pieces actually rest where they were put?
##
## Boots a real night, lets the loot settle, then for every body reports its
## height and which kind of anchor it was placed on (shelf, bench, floor...).
## Takes three frames: a piece on a shelf plank, a piece on the bench top, and a
## piece lifted two metres into the air and let fall, to prove gravity still
## works on the things that should fall.
##
##   FB_SHOTS  output folder    FB_NIGHT  ladder night (default 1)
##   FB_LOOT_SEED  loot seed

var shots_dir := "/tmp/fbshots"
var night := 1
var main

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	night = int(OS.get_environment("FB_NIGHT")) if OS.get_environment("FB_NIGHT") != "" else 1
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", night - 1)
	cfg.save("user://save.cfg")
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# Long enough for every body to come to rest.
	for i in 120:
		await get_tree().physics_frame
	main.hud.visible = false
	main.player.viewmodel.visible = false
	for buddy in main.buddies:
		if is_instance_valid(buddy):
			buddy.global_position = Vector3(900.0, 0.0, 900.0)
	for monster in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(monster) and monster is Node3D:
			monster.global_position = Vector3(900.0, 0.0, 900.0)
	# Give the room a moment after the crew is out of it: a piece a buddy was
	# carrying is still falling, and that is not a placement fault.
	for i in 60:
		await get_tree().physics_frame

	var anchors: Array = []
	var level_root: Node = main.get_node_or_null("LevelRoot")
	var level: Node = level_root.get_child(0)
	var dressing: Node = level.get_node_or_null("Dressing")
	if dressing != null:
		anchors = dressing.loot_anchors()
	var tally := {}
	var moving := 0
	if OS.get_environment("FB_DEBUG") != "":
		for n in get_tree().get_nodes_in_group("loot"):
			pass
		var stack: Array = [level]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for c in cur.get_children():
				stack.append(c)
			if cur is StaticBody3D and (cur as StaticBody3D).collision_layer == 32:
				for sh in cur.get_children():
					if sh is CollisionShape3D and sh.shape is BoxShape3D:
						var bs := (sh.shape as BoxShape3D).size
						print("PLANK %s at (%.2f, %.2f, %.2f) size (%.2f, %.2f, %.2f)" % [
							sh.name, (sh as Node3D).global_position.x, (sh as Node3D).global_position.y,
							(whitespace_guard(sh) if false else (sh as Node3D).global_position.z),
							bs.x, bs.y, bs.z])
	var shelf_pick = null
	var bench_pick = null
	var floor_pick = null
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var pos: Vector3 = (node as Node3D).global_position
		# Only a generated body carries the anchor it was put on; the mimic and the
		# hand-placed props are reported but not counted against a perch.
		var kind := str(node.get_meta("anchor_kind", "other"))
		# A piece a buddy has picked up and hauled towards the pad is no longer on
		# its perch by design. Count it as hauled, not as a placement fault.
		var origin: Vector3 = node.get_meta("spawn_pos", pos)
		var hauled := Vector2(pos.x - origin.x, pos.z - origin.z).length() > 0.5
		if hauled:
			kind = "hauled"
		var spawn_y := float(node.get_meta("spawn_y", pos.y))
		var touching := ""
		if OS.get_environment("FB_DEBUG") != "":
			var names: Array = []
			for b in (node as RigidBody3D).get_colliding_bodies():
				names.append("%s@%.2f" % [b.name, (b as Node3D).global_position.y])
			var rb := node as RigidBody3D
			touching = "  asleep=%s touching=%s vel=%.2f freeze=%s grav=%.2f" % [
				str(rb.sleeping), str(names), rb.linear_velocity.length(), str(rb.freeze),
				rb.gravity_scale]
		print("PERCH  %-16s y=%.3f  spawn=%.3f  surface=%.3f  at (%.1f, %.1f)  anchor=%s%s" % [
			str(node.get("display_name")), pos.y, spawn_y, _surface_below(node),
			pos.x, pos.z, kind, touching])
		var t: Dictionary = tally.get(kind, {"n": 0, "stayed": 0})
		t["n"] = int(t["n"]) + 1
		var surf := _surface_below(node)
		var rb0 := node as RigidBody3D
		if rb0 != null and rb0.linear_velocity.length() > 0.3 and (kind == "shelf" or kind == "bench"):
			moving = int(moving) + 1
			print("PERCH  moving: %s at (%.1f, %.1f) y=%.2f vel=%.2f" % [
				str(node.get("display_name")), pos.x, pos.z, pos.y,
				rb0.linear_velocity.length()])
		# "Stayed" means it is still up on the thing it was put on (a tipped-over
		# piece lying on the plank still counts), not that its centre is unmoved.
		var on_perch := surf > 0.5 if (kind == "shelf" or kind == "bench") else surf < 0.1
		if on_perch:
			t["stayed"] = int(t["stayed"]) + 1
		tally[kind] = t
		# Prefer a piece that is still standing exactly where it was put: it is the
		# clearest proof the perch holds. A tipped-over one is the fallback.
		var upright := absf(pos.y - spawn_y) < 0.06
		if kind == "shelf" and pos.y > 0.25:
			if shelf_pick == null or (upright and not bool(shelf_pick.get_meta("upright", false))):
				shelf_pick = node
				shelf_pick.set_meta("upright", upright)
		elif kind == "bench" and pos.y > 0.6:
			if bench_pick == null or (upright and not bool(bench_pick.get_meta("upright", false))):
				bench_pick = node
				bench_pick.set_meta("upright", upright)
		elif kind == "floor" and floor_pick == null:
			floor_pick = node

	for k in tally:
		var t2: Dictionary = tally[k]
		print("PERCH  tally %-6s %d pieces, %d still on their perch" % [
			str(k), int(t2["n"]), int(t2["stayed"])])
	if shelf_pick != null:
		await _frame_of(shelf_pick, "perch_shelf", 2.1)
	else:
		print("PERCH  no shelf piece found")
	if bench_pick != null:
		await _frame_of(bench_pick, "perch_bench", 3.2)
	else:
		print("PERCH  no bench piece found")
	if floor_pick != null:
		# Lift it two metres and let it fall: this is the piece that should end up
		# on the floor, and the frame proves it did.
		var start: Vector3 = (floor_pick as Node3D).global_position
		(floor_pick as Node3D).global_position = start + Vector3(0.0, 2.0, 0.0)
		(floor_pick as RigidBody3D).freeze = false
		(floor_pick as RigidBody3D).sleeping = false
		(floor_pick as Node3D).linear_velocity = Vector3.ZERO
		for i in 90:
			await get_tree().physics_frame
		print("PERCH  dropped piece landed at y=%.3f (was lifted from y=%.3f)" % [
			(floor_pick as Node3D).global_position.y, start.y])
		await _frame_of(floor_pick, "perch_dropped", 2.4)
	print("PERCH  %d piece(s) still moving at the end of the settle window" % moving)
	print("PERCH DONE")
	await _frames(2)
	get_tree().quit()

func whitespace_guard(n) -> float:
	return 0.0

func _nearest_kind(anchors: Array, pos: Vector3) -> String:
	var best := 99.0
	var kind := "?"
	for entry in anchors:
		var a: Dictionary = entry
		var at: Vector3 = a["pos"]
		var d := Vector2(pos.x - at.x, pos.z - at.z).length() + absf(pos.y - at.y) * 0.5
		if d < best:
			best = d
			kind = str(a.get("kind", "?"))
	return kind if best < 1.6 else "off-anchor"

## First thing under the body, so a plank (0.39 / 1.01 / 1.63) can be told from
## the floor (0.0) without guessing from its centre height.
func _surface_below(body: Node3D) -> float:
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	if space == null:
		return -1.0
	var from: Vector3 = body.global_position + Vector3(0.0, 0.02, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, -5.0, 0.0))
	if body is CollisionObject3D:
		q.exclude = [(body as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else -1.0

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Stand where the piece can actually be seen. A shelf sits against a wall, so
## the camera has to come from the room side, at a bearing whose sight line to
## the piece is clear and whose own spot is well inside the walls.
func _eye_for(target: Vector3, distance: float) -> Vector3:
	var rect := _room_rect()
	var center := rect.get_center()
	var toward := Vector3(center.x - target.x, 0.0, center.y - target.z)
	var space: PhysicsDirectSpaceState3D = target_world().direct_space_state
	var best := Vector3(target.x, 1.62, target.z + distance)
	var best_score := -9.0
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var eye := target + dir * distance
		eye.y = 1.62
		if not rect.grow(-1.0).has_point(Vector2(eye.x, eye.z)):
			continue
		var score := dir.dot(toward.normalized()) if toward.length() > 0.01 else 0.0
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(eye, target)
			if not space.intersect_ray(q).is_empty():
				score -= 2.0
		if score > best_score:
			best_score = score
			best = eye
	return best

func _room_rect() -> Rect2:
	var level_root: Node = main.get_node_or_null("LevelRoot")
	if level_root != null and level_root.get_child_count() > 0:
		var dressing: Node = level_root.get_child(0).get_node_or_null("Dressing")
		if dressing != null and dressing.has_method("room_rect"):
			return dressing.room_rect()
	return Rect2(-21.0, -16.0, 42.0, 32.0)

func target_world() -> World3D:
	var level_root: Node = main.get_node_or_null("LevelRoot")
	return level_root.get_world_3d() if level_root != null else get_viewport().world_3d

func _frame_of(body: Node3D, name: String, distance: float) -> void:
	var target: Vector3 = body.global_position
	var player = main.player
	var eye := _eye_for(target, distance)
	player.global_position = Vector3(eye.x, 0.1, eye.z)
	player.velocity = Vector3.ZERO
	var to := target - eye
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	player.camera.current = true
	await _frames(6)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])
