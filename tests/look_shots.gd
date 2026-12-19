extends Node

## Look-evidence harness.
##
## Loads one real night (or one generated endless floor) through the game's own
## boot path, stands the real player camera at a few fixed vantage points and
## saves PNGs. Nothing here fakes a room: every frame is the live scene, lit by
## the game's own lights, with the HUD and the hand viewmodel out of the way.
##
## Environment:
##   FB_SHOTS    output folder (default /tmp/fbshots)
##   FB_NIGHT    ladder night, 1..8 (default 1)
##   FB_SEED     loot seed override (default: the game's own run seed)
##   FB_TAG      filename prefix (default night<N>)
##   FB_ENDLESS  "1" to capture a generated endless floor instead
##   FB_SHOTS_MAX  how many of the five vantage points to take (default 5)

const WIDTH := 1280
const HEIGHT := 720

var shots_dir := "/tmp/fbshots"
var night := 1
var tag := ""
var seed_override := -1
var endless := false
var shot_limit := 5
var main
var _count := 0

func _ready() -> void:
	shots_dir = _env("FB_SHOTS", "/tmp/fbshots")
	night = int(_env("FB_NIGHT", "1"))
	tag = _env("FB_TAG", "night%d" % night)
	seed_override = int(_env("FB_SEED", "-1"))
	endless = _env("FB_ENDLESS", "0") == "1"
	shot_limit = int(_env("FB_SHOTS_MAX", "5"))
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Settings.fullscreen = false
	Settings.apply_all()
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	if endless:
		Endless.active = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(45)
	main.hud.visible = false
	if main.player != null and main.player.viewmodel != null:
		main.player.viewmodel.visible = false
	# The crew would otherwise walk into the frame and stand in the light.
	for buddy in main.buddies:
		if is_instance_valid(buddy):
			buddy.global_position = Vector3(900.0, 0.0, 900.0)
	# The monsters walk; park them so the room shots are of the room, then bring
	# one back for the frame that is about them.
	for monster in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(monster) and monster is Node3D:
			monster.global_position = Vector3(900.0, 0.0, 900.0)
	await _frames(6)
	await _wide()
	await _loot_shot(0, "loot_a")
	await _loot_shot(1, "loot_b")
	await _pad_shot()
	await _monster_shot()
	print("SHOTS DONE %d in %s" % [_count, shots_dir])
	await _frames(2)
	get_tree().quit()

func _env(key: String, fallback: String) -> String:
	var value := OS.get_environment(key)
	return value if value != "" else fallback

func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", night - 1)
	cfg.set_value("settings", "start_in_menu", false)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.set_value("stats", "runs", 4)
	if endless:
		# The mode is gated behind the eighth night's reward.
		cfg.set_value("unlocks", "harvest_crown", true)
		cfg.set_value("crew", "bolt", 90)
		cfg.set_value("crew", "rusty", 40)
		cfg.set_value("crew", "migrated", true)
	cfg.save("user://save.cfg")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s_%s.png" % [shots_dir, tag, name]
	img.save_png(path)
	_count += 1
	print("SHOT  %s" % path)

## Puts the real player camera at `pos` looking at `target`.
func _look_from(pos: Vector3, target: Vector3) -> void:
	var player = main.player
	player.global_position = Vector3(pos.x, 0.1, pos.z)
	player.velocity = Vector3.ZERO
	var eye := Vector3(pos.x, 1.65, pos.z)
	var to := target - eye
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	player.camera.current = true
	await _frames(4)

func _loot_bodies() -> Array:
	var list: Array = []
	for node in get_tree().get_nodes_in_group("loot"):
		if is_instance_valid(node) and node is Node3D and main.is_ancestor_of(node):
			list.append(node)
	list.sort_custom(func(a, b):
		var da: float = (a as Node3D).global_position.distance_to(main.player.global_position)
		var db: float = (b as Node3D).global_position.distance_to(main.player.global_position)
		if is_equal_approx(da, db):
			return str(a.name) < str(b.name)
		return da < db)
	return list

func _wide() -> void:
	if shot_limit < 1:
		return
	# Standing back from the pad and looking at it: the pad, the room behind it
	# and whatever is lying in between, which is what a player has to be able to
	# read in the dark.
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.is_empty():
		return
	var pad: Vector3 = (zones[0] as Node3D).global_position
	var away: Vector3 = Vector3(0.0, 0.0, 0.0) - pad
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(0.0, 0.0, 1.0)
	away = away.normalized()
	# Close enough that the camera is still inside the pad's own room on a
	# generated floor, where a 9 m pull-back can land inside a wall.
	var dist := float(OS.get_environment("FB_WIDE_DIST")) if OS.get_environment("FB_WIDE_DIST") != "" else 5.0
	var pos: Vector3 = pad + away * dist
	pos.y = 0.1
	await _look_from(pos, pad + Vector3(0.0, 0.9, 0.0))
	await _shot("wide")

func _loot_shot(index: int, name: String) -> void:
	if shot_limit < 2 + index:
		return
	var bodies := _loot_bodies()
	if bodies.size() <= index:
		return
	# A cluster reads better than a single body: aim between two neighbours.
	var anchor: Node3D = bodies[index]
	var cluster := anchor.global_position
	var neighbours := 0
	for other in bodies:
		if other == anchor:
			continue
		if other.global_position.distance_to(cluster) < 4.0:
			cluster = (cluster * float(neighbours + 1) + other.global_position) / float(neighbours + 2)
			neighbours += 1
	var away: Vector3 = (anchor.global_position - main.player.global_position)
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(0.0, 0.0, 1.0)
	away = away.normalized()
	var stand: Vector3 = cluster - away * 3.4
	# Stand on the room side, not inside the wall the loot is tucked against.
	stand.y = 0.0
	await _look_from(stand, cluster + Vector3(0.0, 0.35, 0.0))
	await _shot(name)

func _pad_shot() -> void:
	if shot_limit < 4:
		return
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.is_empty():
		return
	var pad: Node3D = zones[0]
	var target := pad.global_position + Vector3(0.0, 0.6, 0.0)
	var dir := Vector3(0.0, 0.0, 1.0)
	var stand: Vector3 = target + dir * 6.5
	stand.y = 0.0
	await _look_from(stand, target)
	await _shot("pad")

func _monster_shot() -> void:
	if shot_limit < 5:
		return
	var monsters := get_tree().get_nodes_in_group("monster")
	var live: Array = []
	for m in monsters:
		if is_instance_valid(m) and m.process_mode != Node.PROCESS_MODE_DISABLED:
			live.append(m)
	if live.is_empty():
		return
	var body: Node3D = live[0]
	var player = main.player
	var pos: Vector3 = player.global_position
	body.global_position = pos + Vector3(0.0, 0.0, -5.5)
	body.set_physics_process(false)
	body.rotation.y = PI
	await _frames(8)
	await _look_from(pos, body.global_position + Vector3(0.0, 1.0, 0.0))
	await _shot("monster")
	body.set_physics_process(true)
