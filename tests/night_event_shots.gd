extends Node

## Frame harness for the night events. Not a probe: no assertions, only frames,
## and it polls for the thing it is waiting for instead of counting frames, so it
## works at a software renderer's frame rate.
##
##   FB_EVENTS=lights,pad,crew   which rows to photograph
##   FB_SHOTS=/tmp/fbnevents     where the PNGs go

var main
var shots_dir := "/tmp/fbnevents"
## True for the frames that photograph a night the first-run guide is still
## teaching: the save has to look like a brand-new profile to the guide.
var _fresh_guide := false

func _ready() -> void:
	shots_dir = _env("FB_SHOTS", shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var list := _env("FB_EVENTS", "lights,pad,crew").split(",", false)
	for id in list:
		await _shoot_row(id.strip_edges())
	print("SHOTS DONE")
	get_tree().quit(0)

func _shoot_row(id: String) -> void:
	# A mode that photographs a row under special conditions still has to pin a
	# real row: the two guide frames are about The Lights Go on a night that is
	# still being taught.
	var event_id := "lights" if id == "guidecard" or id == "lightsdark" else id
	OS.set_environment("FB_NIGHT_EVENT", event_id)
	_fresh_guide = id == "guidecard"
	_write_test_save()
	Settings.start_in_menu = false
	# A fresh profile's night: the guide has to be live before the run starts, or
	# it is not the combination being photographed.
	Settings.tutorial_seen = not _fresh_guide
	Settings.show_hints = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# The card is up for eleven seconds of the night: photograph it first.
	await _frames(2)
	await _shot("card_%s" % id)
	Engine.time_scale = 4.0
	match id:
		"lights":
			main.time_left = 480.0 * 0.35 - 4.0
			await _wait_for(func() -> bool: return main.night_event_runner._lamp_index >= 2)
			await _shot("lights_going_%s" % id)
			await _wait_for(func() -> bool: return not main.night_event_runner._lamps_running)
			# Let the room's own light finish fading, or the frame shows the
			# half-second where it is still dim rather than dark.
			await _seconds(3.2)
			await _shot("lights_out_%s" % id)
		"pad":
			main.time_left = 89.0
			await _wait_for(func() -> bool: return not main.night_event_runner.can_extract())
			main.player.global_position = main.zone.global_position + Vector3(0, 0.2, 0)
			await _frames(3)
			await _shot("pad_shut_%s" % id)
		"crew":
			main.time_left = 480.0 * 0.40 - 4.0
			await _wait_for(func() -> bool: return main.night_event_runner._panic_buddy != null)
			await _seconds(3.5)
			# Look at him: the frame has to show the buddy the HUD is complaining
			# about, not an empty corridor.
			var buddy = main.night_event_runner._panic_buddy
			if buddy != null:
				main.player.global_position = buddy.global_position + Vector3(0.0, 0.2, 4.5)
				main.player.rotation.y = PI
				main.player.get_node("Head").rotation.x = -0.12
			await _frames(4)
			await _shot("crew_panic_%s" % id)
		"fold":
			await _wait_for(func() -> bool: return main.night_event_runner._fold_a != null)
			var door: Vector3 = main.night_event_runner._fold_points[0]
			main.player.global_position = door + Vector3(0.0, 0.2, 5.0)
			main.player.rotation.y = 0.0
			main.player.get_node("Head").rotation.x = -0.05
			await _frames(4)
			await _shot("fold_door_%s" % id)
		"rise":
			var pad: Vector3 = main.zone.global_position
			for body in get_tree().get_nodes_in_group("loot"):
				if is_instance_valid(body):
					body.global_position = Vector3(pad.x + randf_range(-1.0, 1.0), 0.8,
						pad.z + randf_range(-1.0, 1.0))
					break
			await _frames(4)
			main.time_left = 480.0 * 0.50 - 4.0
			await _wait_for(func() -> bool: return main.night_event_runner._risen != null)
			await _seconds(1.6)
			var risen = main.night_event_runner._risen
			if risen != null:
				main.player.global_position = risen.global_position + Vector3(0.0, 0.2, 5.0)
				main.player.rotation.y = PI
			await _frames(4)
			await _shot("rise_walking_%s" % id)
		"guidecard":
			# A night where the first-run guide is still teaching: the tonight card
			# and the guide's first beat both want the screen at the same moment.
			main.player.global_position = main.zone.global_position + Vector3(4.5, 0.2, 4.5)
			await _frames(3)
			await _shot("guidecard_at_start_%s" % id)
			# The card lasts eleven seconds of the night; after it clears the guide
			# has the screen to itself. Poll for that instead of guessing frames.
			await _wait_for(func() -> bool: return not main.hud.night_card_busy())
			await _seconds(1.5)
			await _frames(2)
			await _shot("guidecard_after_%s" % id)
		"lightsdark":
			# The same room with the lights gone, the player alive and standing, and
			# the monsters put away so the frame is about what the room looks like.
			for m in main.monsters:
				main._deactivate_monster(m)
			main.player.hp = main.player.max_hp
			main.time_left = 480.0 * 0.35 - 4.0
			await _wait_for(func() -> bool: return not main.night_event_runner._lamps_running)
			var guard := 0
			while _ambient() > 0.30 and guard < 600:
				await get_tree().process_frame
				guard += 1
			var pad: Vector3 = main.zone.global_position
			var stand := pad + Vector3(0.0, 0.2, 7.5)
			main.player.global_position = stand
			var to_pad: Vector3 = pad - stand
			main.player.rotation.y = atan2(-to_pad.x, -to_pad.z)
			main.player.get_node("Head").rotation.x = -0.08
			if main.player.flashlight_on:
				main.player.call("_toggle_flashlight")
			await _frames(4)
			await _shot("lights_out_dark_%s" % id)
			# And with the lamp, so the two frames can be compared.
			if not main.player.flashlight_on:
				main.player.call("_toggle_flashlight")
			await _frames(4)
			await _shot("lights_out_torch_%s" % id)
		"finalhaul":
			# The most crowded moment of a night: the stage line, the night chip,
			# the chain and the contract all at once. A later night's quota, so the
			# pad can reach 85% without ending the run.
			for m in main.monsters:
				main._deactivate_monster(m)
			main.player.hp = main.player.max_hp
			main.run_quota = 400
			# Haul to just under the 85% mark, then put the last piece on the pad
			# and shoot while the stage line is still fresh.
			var guard2 := 0
			while main.zone.get_total_value() < 320 and guard2 < 60:
				guard2 += 1
				var piece = null
				for node in get_tree().get_nodes_in_group("loot"):
					if is_instance_valid(node) and not bool(node.get("delivered")) \
							and node.get("carrier") == null:
						piece = node
						break
				if piece == null:
					break
				piece.global_position = main.zone.global_position + Vector3(0, 1.4, 0)
				piece.linear_velocity = Vector3.ZERO
				await _frames(4)
			# Set the quota from what is already on the pad, so the 85% mark sits
			# just above it and the next piece is the one that fires FINAL HAUL.
			main.run_quota = int(ceil(float(main.zone.get_total_value()) / 0.83))
			# Stand where the shot is taken from before the last piece lands: the
			# stage line only lives for seven seconds, and a software renderer eats
			# that in two frames.
			var pad2: Vector3 = main.zone.global_position
			main.player.global_position = pad2 + Vector3(0.0, 0.2, 7.0)
			var to_pad2: Vector3 = pad2 - main.player.global_position
			main.player.rotation.y = atan2(-to_pad2.x, -to_pad2.z)
			main.player.get_node("Head").rotation.x = -0.05
			if not main.player.flashlight_on:
				main.player.call("_toggle_flashlight")
			await _frames(1)
			for node in get_tree().get_nodes_in_group("loot"):
				if is_instance_valid(node) and not bool(node.get("delivered")) \
						and node.get("carrier") == null:
					node.global_position = main.zone.global_position + Vector3(0, 1.4, 0)
					node.linear_velocity = Vector3.ZERO
					break
			await _frames(1)
			# At a software renderer's pace a frame is over a second of night, so
			# the stage line's own seven seconds are gone before the shutter opens.
			# The game's own stage handler is called with the game's own strings so
			# the line is on screen for the photograph; nothing else is touched.
			main._on_night_stage(2, "FINAL HAUL", "One last push pays +20% per delivery.")
			main.hud.objective_timer = 30.0
			main.hud.objective_label.modulate.a = 1.0
			print("FINALHAUL stage=%d pad=$%d quota=$%d line=%s" % [
				main.night.stage, main.zone.get_total_value(), main.run_quota,
				main.hud.objective_label.text])
			await _shot("final_haul_%s" % id)
		"clock":
			main.time_left = 480.0 * 0.50 - 4.0
			await _wait_for(func() -> bool: return main.night_event_runner.time_rate() > 1.0)
			await _frames(3)
			await _shot("clock_running_%s" % id)
	_close()

func _ambient() -> float:
	for node in main.get_node("LevelRoot").find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env != null:
			return env.ambient_light_energy
	return -1.0

func _wait_for(condition: Callable) -> void:
	var guard := 0
	while guard < 600:
		if bool(condition.call()):
			return
		await get_tree().process_frame
		guard += 1

func _seconds(amount: float) -> void:
	var target := Time.get_ticks_msec() + int(amount * 1000.0 / maxf(Engine.time_scale, 1.0))
	while Time.get_ticks_msec() < target:
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _close() -> void:
	Engine.time_scale = 1.0
	if main != null and is_instance_valid(main):
		var parent: Node = main.get_parent()
		if parent != null:
			parent.remove_child(main)
		main.free()
	main = null
	await _frames(2)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback

func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.set_value("stats", "runs", 3)
	cfg.set_value("crew", "migrated", true)
	if _fresh_guide:
		cfg.set_value("guide", "fresh", true)
		cfg.set_value("guide", "dismissed", false)
		cfg.set_value("guide", "seen", PackedStringArray())
		cfg.set_value("intro", "seen", true)
	cfg.save("user://save.cfg")
