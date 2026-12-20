extends Node

## Frames for the crew round. Three pictures, each one a thing the round claims:
##
##  1. a buddy mid-carry, seen from the player's eye, with the panel saying what
##     he is doing and how far he still has to go
##  2. a delivery landing on the pad
##  3. the crew panel with one buddy out of the night, so the loss is visible
##
## Run with a display (xvfb-run): the point of these is pixels.

const SHOTS_DEFAULT := "user://crew_shots"

var main
var shots_dir := SHOTS_DEFAULT
const STATE_NAMES := ["FOLLOW", "FETCH", "CARRY", "ASSIST", "ASSIST_CARRY", "STAY", "DISTRACT", "FLEE", "PANIC"]

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots_dir))
	seed(11)
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	_write_save()
	await _boot()
	# The opening story plays over a launch by design; a photograph does not need
	# it, and it covers the panel these frames exist to show.
	if main.opening_story != null and is_instance_valid(main.opening_story):
		main.opening_story.close(false)
		await _frames(4)
	main._on_menu_play()
	await _frames(12)
	_calm_the_house()
	await _frames(20)
	await _mid_carry_shot()
	await _delivery_shot()
	await _trouble_shot()
	print("SHOTS DONE")
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _write_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", 0)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.set_value("stats", "wins", 0)
	cfg.save("user://save.cfg")

func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(3)
	get_tree().current_scene = main
	await _frames(24)

func _calm_the_house() -> void:
	for m in main.monsters:
		if is_instance_valid(m):
			m.process_mode = Node.PROCESS_MODE_DISABLED
			m.visible = false
	if main.night != null:
		main._wave_first_delay = 100000.0

func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, shot_name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, shot_name, img.get_width(), img.get_height()])

func _buddy(id: String):
	return main._buddy_by_id(id)

## Puts the player's eye a few metres in front of a buddy and off to one side,
## looking at his chest: the box he is carrying is in front of him, so a camera
## behind him photographs the one angle where the cargo cannot be seen.
func _watch(buddy, back := 4.2, side := 1.6, height := 0.0) -> void:
	var at: Vector3 = buddy.global_position
	var forward: Vector3 = -buddy.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.1:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	main.player.global_position = at + forward * back + right * side + Vector3(0.0, 0.05 + height, 0.0)
	main.player.velocity = Vector3.ZERO
	var to_buddy: Vector3 = (at + Vector3(0.0, 0.85, 0.0)) - main.player.global_position
	main.player.rotation.y = atan2(-to_buddy.x, -to_buddy.z)
	if main.player.head != null:
		main.player.head.rotation.x = atan2(to_buddy.y, Vector2(to_buddy.x, to_buddy.z).length())
	main.player.camera.current = true
	main.player.set_controls_enabled(false)

func _floor_box():
	var best = null
	var best_d := 1e9
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node):
			continue
		if str(node.get("display_name")) != "Box":
			continue
		if bool(node.get("delivered")) or node.get("carrier") != null or node.get("claimed_by") != null:
			continue
		if int(node.get("required_carriers")) > 1 or node.global_position.y > 0.9:
			continue
		var d: float = node.global_position.distance_to(main.zone.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _mid_carry_shot() -> void:
	var bolt = _buddy("bolt")
	var box = _floor_box()
	if box == null:
		print("SHOT skipped: no floor box")
		return
	bolt.global_position = box.global_position + Vector3(1.4, 0.1, 0.0)
	main.player.global_position = box.global_position + Vector3(2.6, 0.1, 0.0)
	await _frames(6)
	bolt.command_fetch(box)
	# Wait until he is really carrying and about halfway to the pad.
	var guard := 0
	while guard < 1200:
		await _frames(10)
		guard += 10
		if int(bolt.state) == 2 and bolt.held != null and bolt.job_progress() > 0.6:
			break
	# Close and side-on, so the box in his hands is the subject of the frame.
	_watch(bolt, 2.4, 3.1, 0.95)
	await _frames(6)
	_watch(bolt, 2.4, 3.1, 0.95)
	await _frames(4)
	print("MIDCARRY held=%s state=%s why=%s meters=%.1f job=%.2f panel=%s | %s" % [
		str(bolt.held.get("display_name")) if bolt.held != null else "nothing",
		STATE_NAMES[int(bolt.state)], bolt.status_detail(), bolt.status_meters(),
		bolt.job_progress(), main.hud.bolt_label.text, main.hud._crew_rows["bolt"]["why"].text])
	await _shot("crew_midcarry")

func _delivery_shot() -> void:
	var bolt = _buddy("bolt")
	var guard := 0
	while guard < 1800:
		await _frames(6)
		guard += 6
		if int(bolt.state) == 2 and bolt.global_position.distance_to(main.zone.global_position) < 4.5:
			break
	_watch(bolt, 3.0, 1.4, 0.6)
	await _frames(3)
	# Hold the frame until the pad has counted it: the buddy marks a box delivered
	# when he reaches the pad, and the ledger reads the bodies that are actually
	# on it, which is a frame or two later.
	var guard2 := 0
	while guard2 < 300 and (main.zone.get_total_value() <= 0 or str(main.hud.run_value.text) == "$0"):
		await _frames(3)
		guard2 += 3
	await _frames(2)
	print("DELIVERY pad_value=%d chain=%d xp=%d panel=%s | %s" % [
		main.zone.get_total_value(), int(main.night.chain) if main.night != null else -1,
		main.crew_xp_of("bolt"), main.hud.bolt_label.text,
		main.hud._crew_rows["bolt"]["why"].text])
	await _shot("crew_delivery")

func _trouble_shot() -> void:
	var bolt = _buddy("bolt")
	var rusty = _buddy("rusty")
	# Rusty is out of the night, Bolt is on a job: the panel has one of each.
	rusty.panic(14.0)
	main.player.global_position = bolt.global_position + Vector3(4.0, 0.1, 1.4)
	await _frames(20)
	var box = _floor_box()
	if box != null and int(bolt.state) != 2:
		bolt.command_fetch(box)
	await _frames(40)
	_watch(bolt, 4.4, 1.6, 0.1)
	await _frames(4)
	print("TROUBLE bolt=%s/%s  rusty=%s/%s  cap=%s" % [
		STATE_NAMES[int(bolt.state)], main.hud._crew_rows["bolt"]["why"].text,
		STATE_NAMES[int(rusty.state)], main.hud._crew_rows["rusty"]["why"].text,
		main.hud.get_node("BuddyPanel/VBox/CrewCap").text])
	await _shot("crew_trouble")
