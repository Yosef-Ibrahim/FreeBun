extends Node

## Cast sheet: every role that hunts by something other than sight, standing in
## ordinary room light (a ceiling lamp, not the pad), shot from the front and from
## the side at player eye level. Evidence for "does this read wrong, or cute".
##
##   FB_SHOTS  output folder (default /tmp/fbshots)

const ROLES := [
	{"role": 1, "name": "listener", "colour": Color(0.48, 0.34, 0.78)},
	{"role": 5, "name": "brute", "colour": Color(0.58, 0.36, 0.30)},
	{"role": 6, "name": "swarm", "colour": Color(0.40, 0.52, 0.36)},
	{"role": 7, "name": "mimic", "colour": Color(0.62, 0.44, 0.30)},
	{"role": 0, "name": "watcher", "colour": Color(0.78, 0.25, 0.20)},
]
# Directly under a live ceiling lamp: ordinary room light, not the pad.
const SPOT := Vector3(0.0, 0.1, 14.0)

var shots_dir := "/tmp/fbshots"
var main

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.save("user://save.cfg")
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Settings.fullscreen = false
	Settings.apply_all()
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)
	main.hud.visible = false
	main.player.viewmodel.visible = false
	for buddy in main.buddies:
		if is_instance_valid(buddy):
			buddy.global_position = Vector3(900.0, 0.0, 900.0)
	for monster in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(monster) and monster is Node3D:
			monster.global_position = Vector3(900.0, 0.0, 900.0)
	await _frames(4)
	if OS.get_environment("FB_MODE") == "duo":
		await _shoot_duo()
	else:
		for entry in ROLES:
			await _shoot_role(entry)
	print("CAST DONE")
	await _frames(2)
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shoot_role(entry: Dictionary) -> void:
	var body = load("res://scenes/monster/monster.tscn").instantiate()
	body.set("role", int(entry["role"]))
	body.set("display_name", str(entry["name"]).to_upper())
	body.set("body_color", entry["colour"])
	body.set("roam_whole_map", false)
	main.get_node("LevelRoot").add_child(body)
	body.global_position = SPOT
	body.rotation.y = 0.0
	body.set_physics_process(false)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(6)
	# Front, at eye level, three metres back.
	await _look(SPOT + Vector3(0.0, 0.0, -3.1), SPOT + Vector3(0.0, 1.05, 0.0))
	await _shot("%s_front" % str(entry["name"]))
	# Side.
	await _look(SPOT + Vector3(3.0, 0.0, -0.4), SPOT + Vector3(0.0, 1.05, 0.0))
	await _shot("%s_side" % str(entry["name"]))
	body.get_parent().remove_child(body)
	body.queue_free()
	await _frames(4)

func _look(pos: Vector3, target: Vector3) -> void:
	var player = main.player
	player.global_position = Vector3(pos.x, 0.1, pos.z)
	player.velocity = Vector3.ZERO
	var eye := Vector3(pos.x, 1.62, pos.z)
	var to := target - eye
	player.rotation.y = atan2(-to.x, -to.z)
	player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	player.camera.current = true
	await _frames(4)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

## The listener and the mimic in one frame, so the two can be judged against each
## other: one is a bone wall-thing, the other a wrong copy of a crew droid.
func _shoot_duo() -> void:
	var made: Array = []
	for spec in [[1, "listener", Color(0.48, 0.34, 0.78), Vector3(-0.85, 0.1, 14.0)],
			[7, "mimic", Color(0.62, 0.44, 0.30), Vector3(0.85, 0.1, 14.0)]]:
		var body = load("res://scenes/monster/monster.tscn").instantiate()
		body.set("role", int(spec[0]))
		body.set("display_name", str(spec[1]).to_upper())
		body.set("body_color", spec[2])
		body.set("roam_whole_map", false)
		main.get_node("LevelRoot").add_child(body)
		body.global_position = spec[3]
		body.rotation.y = 0.0
		body.set_physics_process(false)
		body.process_mode = Node.PROCESS_MODE_DISABLED
		made.append(body)
	await _frames(6)
	await _look(Vector3(0.0, 0.0, 10.7), Vector3(0.0, 1.05, 14.0))
	await _shot("duo_front")
	await _look(Vector3(3.7, 0.0, 13.4), Vector3(0.0, 1.05, 14.0))
	await _shot("duo_side")
	for body in made:
		if is_instance_valid(body):
			body.get_parent().remove_child(body)
			body.queue_free()
	await _frames(4)
