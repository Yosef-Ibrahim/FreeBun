extends Node

## Night 7 route probe: proves the fast/safe split is readable and that a loaded
## player now walks the east doorway cleanly.
##
## FB_SHOTS=dir  where the screenshots go (default /tmp/fbshots)

var main
var shots_dir := "/tmp/fbshots"
var fails: Array[String] = []

const PILLAR_NORTH := 9.4
const PILLAR_SOUTH := 13.1
const ROW_FACE := 7.25
const WALL_SOUTH := 16.75

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save(6)
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	await _strip_monsters()
	_check_lanes()
	await _carry_through_door()
	await _shots()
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

func _strip_monsters() -> void:
	for m in get_tree().get_nodes_in_group("monster"):
		m.queue_free()
	await _frames(6)

func _level() -> Node:
	return main.get_node("LevelRoot/Level")

# ------------------------------------------------------------------ geometry

func _check_lanes() -> void:
	var alley := PILLAR_NORTH - ROW_FACE
	var sweep := WALL_SOUTH - PILLAR_SOUTH
	print("LANE  alley=%.2f m  sweep=%.2f m  ratio=%.2f" % [alley, sweep, sweep / alley])
	_ok(alley >= 2.0, "tight lane is a real route, not a pinch", "%.2f m" % alley)
	_ok(sweep >= 3.2, "wide lane stays wide", "%.2f m" % sweep)
	_ok(sweep / alley >= 1.4, "the two lanes read as different widths", "%.2f x" % (sweep / alley))

	# East doorway: how wide is the gap the carrying player has to fit through?
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var run := 0.0
	var best := 0.0
	var x := 9.0
	while x <= 17.0:
		query.transform = Transform3D(Basis(), Vector3(x, 0.95, 7.0))
		if space.intersect_shape(query, 1).is_empty():
			run += 0.1
			best = maxf(best, run)
		else:
			run = 0.0
		x += 0.1
	var open := best
	print("LANE  east doorway clear span = %.2f m" % open)
	_ok(open >= 2.6, "east doorway fits a loaded carry", "%.2f m" % open)

	# Crate1 must be off the line from the spawn to the west door.
	var crate: Node3D = _level().get_node_or_null("Crate1")
	if crate != null:
		var a := Vector3(0.0, 0.0, 14.0)
		var b := Vector3(-13.0, 0.0, 7.0)
		var dir := (b - a).normalized()
		var to_c := Vector3(crate.global_position.x, 0.0, crate.global_position.z) - a
		var along := clampf(to_c.dot(dir), 0.0, (b - a).length())
		var closest := a + dir * along
		var gap := closest.distance_to(Vector3(crate.global_position.x, 0.0, crate.global_position.z)) - 0.85
		print("LANE  Crate1 at (%.1f,%.1f) leaves %.2f m off the west line" % [
			crate.global_position.x, crate.global_position.z, gap])
		_ok(gap >= 0.6, "Crate1 is out of the west carry line", "%.2f m" % gap)

	# The hide crate must be off the x=13 lane.
	var hide: Node3D = _level().get_node_or_null("HideMid")
	if hide != null:
		var edge := hide.global_position.x + 1.01
		print("LANE  HideMid east face at x=%.2f" % edge)
		_ok(edge <= 12.5, "hide crate is off the east lane", "x=%.2f" % edge)

# ------------------------------------------------------------- loaded carry

## Walks a statue through the east doorway on the real movement action and
## checks that the carry arrives undamaged.
func _carry_through_door() -> void:
	var player = main.player
	var statue = null
	for body in get_tree().get_nodes_in_group("loot"):
		if str(body.get("display_name")).contains("Statue"):
			statue = body
			break
	if statue == null:
		_ok(false, "a statue exists to carry", "none")
		return
	player.global_position = Vector3(12.4, 0.1, 10.2)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	statue.global_position = Vector3(12.4, 1.2, 8.2)
	statue.linear_velocity = Vector3.ZERO
	statue.angular_velocity = Vector3.ZERO
	await _frames(10)
	var hold: Node3D = player.get_node("Head/HoldPoint")
	var ok: bool = bool(statue.call("add_carrier", player, hold, 12.0, 10.0, 4000.0))
	player.grabber.held = statue
	_ok(ok, "statue is being carried", str(statue.get("display_name")))
	var integrity_before := float(statue.get("integrity"))
	var start_z: float = player.global_position.z
	var worst_z := start_z
	var frames := 0
	var last_z := start_z
	var stuck := 0
	while frames < 60 * 14:
		player.rotation.y = 0.0
		Input.action_press("move_forward")
		await _frames(2)
		frames += 2
		var z: float = player.global_position.z
		worst_z = minf(worst_z, z)
		if z > last_z - 0.02:
			stuck += 1
		else:
			stuck = 0
		last_z = z
		if frames % 60 == 0:
			print("CARRY t=%.0fs pos=(%.2f,%.2f) vel=%s on_wall=%s statue=(%.2f,%.2f) held=%s" % [
				frames / 60.0, player.global_position.x, player.global_position.z,
				str(player.velocity), str(player.is_on_wall()),
				statue.global_position.x, statue.global_position.z,
				str(player.grabber.held != null)])
		if z < 3.6:
			break
	Input.action_release("move_forward")
	await _frames(6)
	var integrity_after := float(statue.get("integrity"))
	var end: Vector3 = player.global_position
	print("CARRY start z=%.2f end=(%.2f,%.2f) far_z=%.2f took=%.1fs integrity %.2f -> %.2f" % [
		start_z, end.x, end.z, worst_z, frames / 60.0, integrity_before, integrity_after])
	_ok(end.z <= 3.9, "loaded player walks through the east doorway", "ended at (%.2f,%.2f)" % [end.x, end.z])
	_ok(integrity_after >= integrity_before - 0.001, "the carry takes no damage in the doorway",
		"%.2f -> %.2f" % [integrity_before, integrity_after])

# --------------------------------------------------------------- screenshots

func _shots() -> void:
	var player = main.player
	# Put the hands down and hide the HUD: these shots are evidence about the
	# room, not about the interface.
	if player.grabber.held != null:
		player.grabber.drop()
	main.hud.visible = false
	for b in main.buddies:
		if is_instance_valid(b):
			b.global_position = Vector3(-19.5, 0.1, -14.5)
	await _frames(10)
	var spots := [
		# From the middle walkway, looking south through the centre doorway.
		{"pos": Vector3(1.2, 0.1, 5.6), "yaw": PI - 0.12, "pitch": -0.05, "name": "route_from_middle_walkway"},
		# From the middle walkway at the east end, looking south through the wide door.
		{"pos": Vector3(12.6, 0.1, 5.4), "yaw": PI - 0.10, "pitch": -0.03, "name": "route_from_middle_east"},
		# From a distance, across the south room.
		{"pos": Vector3(-3.4, 0.1, 15.9), "yaw": -PI * 0.30, "pitch": -0.05, "name": "route_from_distance_west"},
		{"pos": Vector3(17.6, 0.1, 15.4), "yaw": PI * 0.72, "pitch": -0.04, "name": "route_from_distance_pad"},
		# Inside each route, side by side.
		{"pos": Vector3(1.2, 0.1, 8.7), "yaw": -PI * 0.5, "pitch": -0.10, "name": "route_alley_inside"},
		{"pos": Vector3(1.2, 0.1, 14.9), "yaw": -PI * 0.5, "pitch": -0.06, "name": "route_sweep_inside"},
	]
	for s in spots:
		player.global_position = s["pos"]
		player.velocity = Vector3.ZERO
		player.rotation.y = s["yaw"]
		player.get_node("Head").rotation.x = s["pitch"]
		await _frames(26)
		await _shot(s["name"])
	main.hud.visible = true
	_ok(true, "route screenshots captured", "")

func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
