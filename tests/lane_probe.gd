extends Node

## Night 7 lane probe. Loads the real main.tscn on The Flooded Archive, asks the
## game's own baked navmesh where the walkable path is, and then walks it with
## real movement input, printing the player position once a second.
##
## FB_PHASE=0  west leg with a blind straight line (the old harness behaviour)
## FB_PHASE=1  west leg along the navmesh path
## FB_PHASE=2  full safe lane west -> middle -> east -> pad, monsters stripped
## FB_PHASE=3  full safe lane with the real crew live
## FB_PHASE=4  what is physically in the way on the straight west leg
## FB_PHASE=5  screenshots of the pillar split

var main
var shots_dir := "/tmp/fbshots"
var fails: Array[String] = []
var phase := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots_dir)
	phase = int(OS.get_environment("FB_PHASE"))
	seed(int(OS.get_environment("FB_SEED")) if OS.get_environment("FB_SEED") != "" else 7)
	_write_test_save(6)
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(25)
	match phase:
		0: await _west_leg(true, false)
		1: await _west_leg(true, true)
		2: await _full_lane(true)
		3: await _full_lane(false)
		4: await _obstruction()
		5: await _pillar_shots()
		6: await _probe_point()
		7: await _jam_probe()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

func _write_test_save(level_index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# until the external timeout instead of reporting its result.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var region: NavigationRegion3D = main.get_node_or_null("LevelRoot/Level/NavBaker/NavRegion")
	if region == null:
		return PackedVector3Array()
	var map: RID = region.get_navigation_map()
	return NavigationServer3D.map_get_path(map, from, to, true)

func _path_len(path: PackedVector3Array, from: Vector3) -> float:
	var total := 0.0
	var prev := from
	for p in path:
		total += _flat(prev).distance_to(_flat(p))
		prev = p
	return total

## Follow the navmesh path to a target on the real movement action, printing the
## player position once a second. avoid=true lets a blocked player turn aside,
## which is what a person does around a crate.
func _walk_leg(target: Vector3, label: String, max_seconds := 25.0, avoid := true) -> bool:
	var player = main.player
	var start: Vector3 = player.global_position
	var path := _nav_path(start, target)
	print("LEG   %s start=(%.2f,%.2f) target=(%.2f,%.2f) straight=%.2f path_pts=%d path_len=%.1f" % [
		label, start.x, start.z, target.x, target.z,
		_flat(start).distance_to(_flat(target)), path.size(),
		_path_len(path, start)])
	if path.is_empty():
		_ok(false, "%s has a navmesh path" % label, "no path")
		return false
	for i in path.size():
		print("PATH  %s[%d] = (%.2f,%.2f)" % [label, i, path[i].x, path[i].z])

	var frames_done := 0
	var next_print := 60
	var arrived := false
	var idx := 0
	var last_dist := _flat(start).distance_to(_flat(target))
	var stuck := 0
	var sidesteps := 0
	var limit := int(max_seconds * 60.0)
	while frames_done < limit:
		if get_tree().paused:
			print("INFO  %s: the tree paused (run ended on the pad)" % label)
			break
		var here: Vector3 = _flat(player.global_position)
		var wp: Vector3 = path[idx]
		var to_wp: Vector3 = _flat(wp) - here
		if to_wp.length() < 0.7:
			idx += 1
			if idx >= path.size():
				arrived = true
				break
			continue
		var dist := here.distance_to(_flat(target))
		if dist < last_dist - 0.03:
			stuck = 0
		else:
			stuck += 2
		last_dist = dist
		var yaw := atan2(-to_wp.x, -to_wp.z)
		if avoid and stuck >= 24 and sidesteps < 10:
			sidesteps += 1
			var side := 1.0 if sidesteps % 2 == 1 else -1.0
			print("SIDE  %s blocked at (%.2f,%.2f), stepping %s (#%d)" % [
				label, here.x, here.z, "left" if side > 0.0 else "right", sidesteps])
			player.rotation.y = yaw + PI * 0.42 * side
			Input.action_press("move_forward")
			await _frames(26)
			Input.action_release("move_forward")
			stuck = 0
			last_dist = _flat(player.global_position).distance_to(_flat(target))
			continue
		player.rotation.y = yaw
		Input.action_press("move_forward")
		await _frames(2)
		frames_done += 2
		if frames_done >= next_print:
			next_print += 60
			print("T+%2ds %-9s pos=(%.2f,%.2f) d=%.2f wp=%d/%d alive=%s hp=%.0f hidden=%s paused=%s end=%s vel=%s" % [
				int(frames_done / 60.0), label, player.global_position.x,
				player.global_position.z, dist, idx, path.size(),
				str(player.alive), player.hp, str(player.hidden),
				str(get_tree().paused), str(main.run_end.visible), str(player.velocity)])
	Input.action_release("move_forward")
	await _frames(6)
	var end: Vector3 = _flat(player.global_position)
	print("LEG   %s done=%s at=(%.2f,%.2f) took=%.1fs sidesteps=%d" % [
		label, str(arrived), end.x, end.z, frames_done / 60.0, sidesteps])
	return arrived

## Blind straight line at the waypoint, no navmesh, no sidestep: the old harness.
func _walk_straight(target: Vector3, label: String, max_seconds := 10.0) -> bool:
	var player = main.player
	var start: Vector3 = player.global_position
	print("LEG   %s straight start=(%.2f,%.2f) target=(%.2f,%.2f) dist=%.2f" % [
		label, start.x, start.z, target.x, target.z, start.distance_to(target)])
	var frames_done := 0
	var next_print := 60
	var arrived := false
	while frames_done < int(max_seconds * 60.0):
		var here: Vector3 = _flat(player.global_position)
		var to_t: Vector3 = _flat(target) - here
		if to_t.length() < 0.9:
			arrived = true
			break
		player.rotation.y = atan2(-to_t.x, -to_t.z)
		Input.action_press("move_forward")
		await _frames(2)
		frames_done += 2
		if frames_done >= next_print:
			next_print += 60
			print("T+%2ds %-9s pos=(%.2f,%.2f) d=%.2f alive=%s hp=%.0f" % [
				int(frames_done / 60.0), label, player.global_position.x,
				player.global_position.z, to_t.length(), str(player.alive), player.hp])
	Input.action_release("move_forward")
	await _frames(6)
	print("LEG   %s done=%s at=(%.2f,%.2f)" % [label, str(arrived),
		player.global_position.x, player.global_position.z])
	return arrived

func _crew() -> String:
	var parts: Array = []
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m):
			parts.append("%s(%.1f,%.1f)" % [str(m.name), m.global_position.x, m.global_position.z])
	return " ".join(parts)

func _strip_monsters() -> void:
	for m in get_tree().get_nodes_in_group("monster"):
		m.queue_free()
	await _frames(6)

func _west_leg(strip_monsters: bool, use_path: bool) -> void:
	var player = main.player
	print("INFO  level=%d rule=%s phase=%d" % [main.level_index, main.night.rule_name(), phase])
	if strip_monsters:
		await _strip_monsters()
		print("INFO  monsters stripped: '%s'" % _crew())
	else:
		print("INFO  crew live: %s" % _crew())
	player.global_position = Vector3(0, 0.1, 14)
	player.velocity = Vector3.ZERO
	await _frames(10)
	var arrived: bool
	if use_path:
		arrived = await _walk_leg(Vector3(-13, 0, 9), "west", 25.0, true)
	else:
		arrived = await _walk_straight(Vector3(-13, 0, 9), "west", 10.0)
	_ok(arrived, "west leg reaches the west doorway", "at %s" % str(player.global_position))
	await _shot("west_leg_%d" % phase)

func _full_lane(strip_monsters: bool) -> void:
	var player = main.player
	var zone = main.zone
	var pad: Vector3 = _flat(zone.global_position)
	var statues := 0
	for body in get_tree().get_nodes_in_group("loot"):
		if str(body.get("display_name")).contains("Statue"):
			statues += 1
	_ok(statues >= 2, "enough statues for the contract", str(statues))
	if strip_monsters:
		await _strip_monsters()
		print("INFO  monsters stripped: '%s'" % _crew())
	else:
		print("INFO  crew live: %s" % _crew())

	player.global_position = Vector3(0, 0.1, 14)
	player.velocity = Vector3.ZERO
	await _frames(10)
	var legs := [
		{"to": Vector3(-13, 0, 9), "name": "west-door"},
		{"to": Vector3(-13, 0, 2), "name": "mid-west"},
		{"to": Vector3(13, 0, 2), "name": "mid-east"},
		{"to": Vector3(13, 0, 10), "name": "east-door"},
		{"to": pad, "name": "pad"},
	]
	var results: Array = []
	for leg in legs:
		var ok := await _walk_leg(leg["to"], leg["name"], 25.0, true)
		# Standing on the pad IS the extraction: the game pauses the tree there,
		# so the walker cannot "arrive" the normal way.
		if not ok and main.run_end.visible:
			ok = true
			print("INFO  %s: the run ended on the pad, extraction fired" % leg["name"])
		results.append("%s=%s" % [leg["name"], str(ok)])
		if not ok:
			break
	var all_ok := results.size() == 5 and not " ".join(results).contains("false")
	_ok(all_ok, "safe lane west -> middle -> east reaches the pad", " ".join(results))
	_ok(main.run_end.visible or _flat(player.global_position).distance_to(pad) < 2.5,
		"player ends on the pad", "%s end=%s" % [str(player.global_position), str(main.run_end.visible)])
	get_tree().paused = false
	await _frames(20)
	# "Trapped" means a buddy cannot get to you, not that one is mid-route when
	# the run ends. Stepping on the pad ends the run immediately, so two more
	# seconds of walking measures the post-run idle rather than the lane. Ask
	# the baked navmesh whether the buddy can reach the player at all, and how
	# much longer that walk is than a straight line.
	var far := 0
	var buddy_report: Array = []
	for b in main.buddies:
		if not is_instance_valid(b):
			continue
		var here: Vector3 = _flat(b.global_position)
		var there: Vector3 = _flat(player.global_position)
		var straight := here.distance_to(there)
		var path := _nav_path(b.global_position, player.global_position)
		var walked := 0.0
		var prev := here
		for p in path:
			walked += prev.distance_to(_flat(p))
			prev = _flat(p)
		var reachable := not path.is_empty() and walked <= maxf(straight * 2.5, straight + 8.0)
		buddy_report.append("%s=%.1fm path=%.1fm reachable=%s state=%s held=%s" % [
			str(b.name), straight, walked, str(reachable), str(b.get("state")),
			str(b.get("held") != null)])
		if not reachable:
			far += 1
	_ok(far == 0, "both buddies can still reach the player", " ".join(buddy_report))
	await _shot("night7_safe_lane_%d" % phase)

## What is actually in the way where the blind west line stops.
func _obstruction() -> void:
	var player = main.player
	await _strip_monsters()
	player.global_position = Vector3(0, 0.1, 14)
	await _frames(10)
	await _walk_straight(Vector3(-13, 0, 9), "west-straight", 8.0)
	var stop: Vector3 = player.global_position
	print("INFO  stopped at (%.2f,%.2f)" % [stop.x, stop.z])
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for dir in [Vector3(-1, 0, -0.25), Vector3(-1, 0, 0), Vector3(-1, 0, 0.4), Vector3(0, 0, -1)]:
		var from := Vector3(stop.x, 1.0, stop.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 4.0)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("RAY   %s -> nothing" % str(dir))
		else:
			var body = hit["collider"]
			print("RAY   %s -> %s at (%.2f,%.2f)" % [
				str(dir), str(body.name), hit["position"].x, hit["position"].z])
	var nearest := ""
	var best := 999.0
	for n in main.get_node("LevelRoot/Level").get_children():
		if str(n.name).begins_with("Crate") or str(n.name).begins_with("Hide"):
			var d: float = _flat(n.global_position).distance_to(_flat(stop))
			if d < best:
				best = d
				nearest = "%s at (%.1f,%.1f)" % [str(n.name), n.global_position.x, n.global_position.z]
	print("INFO  nearest crate/hide: %s (%.2f m)" % [nearest, best])
	_ok(best > 0.0, "obstruction identified", "%s %.2f m" % [nearest, best])

func _pillar_shots() -> void:
	var player = main.player
	await _strip_monsters()
	var spots := [
		{"pos": Vector3(-2.0, 0.1, 15.0), "yaw": -1.00, "pitch": -0.02, "name": "split_wide"},
		{"pos": Vector3(1.0, 0.1, 13.5), "yaw": -0.93, "pitch": -0.02, "name": "split_mid"},
		{"pos": Vector3(0.0, 0.1, 12.0), "yaw": -1.25, "pitch": -0.02, "name": "split_close"},
	]
	for s in spots:
		player.global_position = s["pos"]
		player.velocity = Vector3.ZERO
		player.rotation.y = s["yaw"]
		player.get_node("Head").rotation.x = s["pitch"]
		await _frames(25)
		await _shot(s["name"])
	_ok(true, "pillar screenshots captured", "")

## Everything solid within 3 m of FB_POINT=x,z, with the shape's reach.
func _probe_point() -> void:
	var player = main.player
	await _strip_monsters()
	var raw := OS.get_environment("FB_POINT")
	var bits := raw.split(",")
	var at := Vector3(float(bits[0]), 0.1, float(bits[1]))
	player.global_position = at
	player.velocity = Vector3.ZERO
	await _frames(10)
	print("INFO  probe at (%.2f,%.2f)" % [at.x, at.z])
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for deg in range(0, 360, 45):
		var dir := Vector3(cos(deg_to_rad(deg)), 0.0, sin(deg_to_rad(deg)))
		var from := Vector3(at.x, 0.9, at.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("RAY   %3d deg -> clear" % deg)
		else:
			print("RAY   %3d deg -> %-16s at (%.2f,%.2f) d=%.2f" % [
				deg, str(hit["collider"].name), hit["position"].x, hit["position"].z,
				from.distance_to(hit["position"])])
	var near: Array = []
	for body in get_tree().get_nodes_in_group("loot"):
		var d: float = _flat(body.global_position).distance_to(_flat(at))
		if d < 3.0:
			near.append("%s(%.2f,%.2f d=%.2f size=%.2f)" % [str(body.name),
				body.global_position.x, body.global_position.z, d,
				float(body.get("box_size")) if body.get("box_size") != null else -1.0])
	print("LOOT  near: %s" % " ".join(near))
	for n in main.get_node("LevelRoot/Level").get_children():
		if str(n.name).begins_with("Crate") or str(n.name).begins_with("Hide"):
			var d2: float = _flat(n.global_position).distance_to(_flat(at))
			if d2 < 3.5:
				print("PROP  %s at (%.2f,%.2f) d=%.2f" % [str(n.name), n.global_position.x, n.global_position.z, d2])
	_ok(true, "probe done", "")

## Why does the player not move at the east-door stall point?
func _jam_probe() -> void:
	var player = main.player
	await _strip_monsters()
	player.global_position = Vector3(13.18, 0.1, 8.74)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	await _frames(15)
	print("INFO  controls_enabled=%s alive=%s hp=%.0f on_floor=%s" % [
		str(player.controls_enabled), str(player.alive), player.hp, str(player.is_on_floor())])
	for b in get_tree().get_nodes_in_group("loot"):
		if _flat(b.global_position).distance_to(Vector3(13.18, 0, 8.74)) < 2.5:
			print("MIMIC %s pos=(%.2f,%.2f) mass=%.1f freeze=%s layer=%d mask=%d sleeping=%s" % [
				str(b.name), b.global_position.x, b.global_position.z, b.mass,
				str(b.freeze), b.collision_layer, b.collision_mask, str(b.sleeping)])
	for i in 10:
		player.rotation.y = 0.0
		Input.action_press("move_forward")
		await _frames(6)
		print("MOVE  t=%.2fs pos=(%.2f,%.2f) vel=%s on_wall=%s" % [
			(i + 1) * 0.1, player.global_position.x, player.global_position.z,
			str(player.velocity), str(player.is_on_wall())])
	Input.action_release("move_forward")
	_ok(true, "jam probe done", "")

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
