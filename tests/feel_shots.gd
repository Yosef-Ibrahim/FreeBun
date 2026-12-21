extends Node

## Feel-round frames. Run under a display (xvfb-run) - every frame is the live
## scene through the game's own camera and lights, not a mockup.
##
##   xvfb-run -s "-screen 0 1280x720x24" \
##     godot --path . res://tests/feel_shots.tscn
##
## FB_SHOTS  output folder (default user://feel_shots)
##
## Frames:
##   hud_lights_out_before  the same lights-out frame with the old, always-bright
##                          HUD (the fade switched off), for comparison
##   hud_lights_out_after   the HUD receded: the room is the only thing lit
##   buddy_light            Bolt and Rusty in normal light
##   buddy_dark             the same two, same place, lights out
##   story_first_frame      the opening film, a few seconds in

const WIDTH := 1280
const HEIGHT := 720

var shots_dir := "user://feel_shots"
var main
var test_light: OmniLight3D
var _count := 0

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "user://feel_shots"
	shots_dir = ProjectSettings.globalize_path(shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Settings.fullscreen = false
	Settings.apply_all()
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(WIDTH, HEIGHT))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(45)
	# Nothing that walks gets into a still frame.
	for buddy in main.buddies:
		if is_instance_valid(buddy):
			buddy.global_position = Vector3(900.0, 0.0, 900.0)
	for monster in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(monster) and monster is Node3D:
			monster.process_mode = Node.PROCESS_MODE_DISABLED
			(monster as Node3D).global_position = Vector3(900.0, 0.0, 900.0)
	await _frames(6)
	await _hud_shots()
	await _buddy_shots()
	await _story_shot()
	print("SHOTS DONE %d in %s" % [_count, shots_dir])
	await _frames(2)
	get_tree().quit()

# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [shots_dir, name]
	img.save_png(path)
	_count += 1
	print("SHOT  %s  (%dx%d)" % [path, img.get_width(), img.get_height()])

func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 1240)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.set_value("settings", "start_in_menu", false)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.set_value("stats", "runs", 4)
	cfg.save("user://save.cfg")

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

## The lights-out twist, as the night does it: every fixture the level owns goes
## out and the ambient drops to the blackout floor.
func _blackout(on: bool) -> void:
	for node in main.get_node("LevelRoot").find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			continue
		var light := node as Light3D
		if on:
			light.set_meta("feel_energy", light.light_energy)
			light.light_energy = 0.0
		elif light.has_meta("feel_energy"):
			light.light_energy = float(light.get_meta("feel_energy"))
	for node in main.get_node("LevelRoot").find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env != null:
			env.ambient_light_energy = 0.22 if on else 1.15

func _lamp_on() -> void:
	if test_light == null or not is_instance_valid(test_light):
		test_light = OmniLight3D.new()
		test_light.light_energy = 1.5
		test_light.omni_range = 10.0
		test_light.omni_attenuation = 1.5
		main.get_node("LevelRoot").get_child(0).add_child(test_light)
	test_light.global_position = main.player.global_position + Vector3(0.0, 2.9, -2.4)
	test_light.light_energy = 1.5

# -------------------------------------------------------------------- frames

func _hud_shots() -> void:
	var hud = main.hud
	# A frame a player actually sees: standing back from the pad with the HUD up.
	var zones := get_tree().get_nodes_in_group("extraction")
	var pad: Vector3 = (zones[0] as Node3D).global_position
	var away := Vector3(-pad.x, 0.0, -pad.z)
	if away.length() < 0.5:
		away = Vector3(0.0, 0.0, 1.0)
	away = away.normalized()
	var stand: Vector3 = pad + away * 7.0
	await _look_from(stand, pad + Vector3(0.0, 1.0, 0.0))
	# Real numbers on the cards, not an empty HUD.
	hud.set_money(1240)
	hud.set_run_progress(86, 100)
	hud.set_hp(72.0, 100.0)
	hud.set_time(203.0)
	hud.set_buddy_status("Bolt", "fetching a vase", false, 84, 1, 0)
	hud.set_buddy_status("Rusty", "carrying a box", true, 61, 1, 0)
	hud.set_threat(2, 3)
	hud.set_flashlight(main.player.flashlight_on)
	# No bark in the comparison frame: the panels are what is being judged.
	hud.subtitle_timer = 0.0
	hud.subtitle_label.text = ""
	hud.subtitle_panel.visible = false
	_blackout(true)
	hud._attention = 0.0
	await _frames(30)
	# Before: the old HUD, bright in a black room.
	hud.dark_fade = false
	await _frames(6)
	await _shot("hud_lights_out_before")
	# After: the same frame, the fade doing its work.
	hud.dark_fade = true
	for i in 100:
		hud._attention = 0.0
		await get_tree().physics_frame
	await _shot("hud_lights_out_after")
	_blackout(false)

func _pose_crew() -> void:
	# The open floor of the spawn room: nothing between the camera and the crew.
	var eye := Vector3(0.0, 1.65, 15.4)
	await _look_from(eye, Vector3(0.0, 1.0, 11.6))
	var spots := [Vector3(-0.85, 0.0, 11.7), Vector3(0.85, 0.0, 11.7)]
	var ids := ["bolt", "rusty"]
	for i in ids.size():
		var buddy = main._buddy_by_id(ids[i])
		if buddy == null:
			continue
		buddy.global_position = spots[i]
		buddy.velocity = Vector3.ZERO
		# Facing the camera: the face is where the eyes and the tilt are.
		buddy.rotation.y = PI
		buddy.set_physics_process(false)
		buddy.mesh.rotation.y = 0.0
	await _frames(10)

func _buddy_shots() -> void:
	_blackout(false)
	# The crew, and nothing else on the screen.
	main.hud.visible = false
	main.player.flashlight.visible = false
	main.player.flashlight_on = false
	if main.player.viewmodel != null:
		main.player.viewmodel.visible = false
	await _pose_crew()
	_lamp_on()
	await _frames(30)
	await _shot("buddy_light")
	# Same two, same place, lights out: they have to read as shapes with a glint.
	_blackout(true)
	test_light.light_energy = 0.0
	for i in 150:
		main.hud._attention = 0.0
		await get_tree().physics_frame
	await _shot("buddy_dark")

func _story_shot() -> void:
	_blackout(false)
	# On a launch the HUD is not there yet: the story is the only thing on screen.
	main.hud.visible = false
	# The launch order: the film, with the title menu waiting behind it.
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	cfg.set_value("intro", "video", false)
	cfg.save("user://save.cfg")
	Settings.start_in_menu = true
	main.main_menu.visible = true
	main._install_onboarding()
	for i in 40:
		await get_tree().physics_frame
	await _shot("story_first_frame")
	if main.opening_video != null:
		main.opening_video.call("_close")
