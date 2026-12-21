extends Node

## The first night's hints: each one fires at the moment it teaches, once, and
## never again - and never in endless mode.
##
## FB_MODE=beats    drive the real first night and fire all seven beats
## FB_MODE=dismiss  one action retires the whole thing
##
## FB_SHOTS=dir  where the frames go (default /tmp/fbshots)

const SAVE := "user://save.cfg"

var main
var guide
var shots_dir := "/tmp/fbshots"
var mode := "beats"
var fails: Array[String] = []

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "/tmp/fbshots"
	mode = OS.get_environment("FB_MODE") if OS.get_environment("FB_MODE") != "" else "beats"
	DirAccess.make_dir_recursive_absolute(shots_dir)
	await _boot()
	if mode == "dismiss":
		await _dismiss()
	else:
		await _beats()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

# ------------------------------------------------------------------- boot

func _boot() -> void:
	_remove_save()
	Settings.start_in_menu = true
	Settings.tutorial_seen = false
	Settings.show_hints = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(6)
	# The story has its own probe; here it just gets out of the way.
	if main.opening_video != null and is_instance_valid(main.opening_video):
		main.opening_video.call("_close")
		await _frames(2)
	main._start_run()
	await _frames(4)
	guide = main.first_run_guide

func _beats() -> void:
	_ok(OnboardingState.is_fresh(), "this profile is a first launch")
	_ok(guide != null and is_instance_valid(guide), "the guide exists on the first night")
	if guide == null:
		return
	_ok(guide.is_active(), "the guide is teaching")
	# Staging, not talking: extra boxes where the player is already walking, and
	# a listener awake first.
	var boxes := 0
	for node in main.get_node("LevelRoot").find_children("*", "RigidBody3D", true, false):
		if node.is_in_group("loot") and node.scene_file_path.ends_with("loot_box.tscn"):
			boxes += 1
	_ok(boxes >= 3, "the first night stages boxes where the player walks", "%d boxes" % boxes)
	var awake := []
	for m in main.monsters:
		if is_instance_valid(m) and m.visible:
			awake.append(m)
	_ok(awake.size() == 1, "one monster is awake at the start", str(awake.size()))
	if awake.size() == 1:
		_ok(int(awake[0].get("role")) == NightCast.LISTENER,
			"the monster that is awake first is a listener", str(awake[0].get("display_name")))
	await _shot("guide_first_night")

	# The key strip: one control at a time, in the player's own keys, and it
	# moves on when the player actually does the thing.
	var keys = main.key_prompts
	_ok(keys != null and is_instance_valid(keys), "the key strip is up on the first night")
	if keys != null:
		_ok(keys.current_id() == "move", "it teaches walking first", keys.current_id())
		await _shot("keys_move")
		Input.action_press("move_forward")
		var walked := 0
		while keys.current_id() == "move" and walked < 90:
			await _frames(1)
			walked += 1
		Input.action_release("move_forward")
		_ok(keys.current_id() != "move", "walking retires the walking prompt", keys.current_id())
		await _shot("keys_after_move")

	# 0. the controls, before anything else on the first night: how to walk,
	# then how to pick something up. The clock is seeded because a headless run
	# burns frames faster than a player ever would.
	# 1. the pad, at the moment the player is standing near it
	main.player.global_position = main.zone.global_position + Vector3(4.5, 0.2, 4.5)
	await _frames(3)
	await _beat("pad", "guide_1_pad")

	# 2. weight, at the moment the player picks something up
	await _grab_a_box()
	await _frames(2)
	await _beat("weight", "guide_2_weight")

	# 3. the lamp, at the moment the player reaches for it
	_press("flashlight")
	await _frames(2)
	await _beat("light", "guide_3_light")

	# 4. they hear you, at the moment the player makes a noise
	_press("talk")
	await _frames(2)
	await _beat("noise", "guide_4_noise")

	# 5. the buddies, at the moment the first loot reaches the pad
	await _deliver_one()
	await _frames(2)
	# Headless can burn 200 frames in a fraction of a second, so seed the run
	# clock past the 5 s mark the beat waits for on a real night.
	guide._run_time = 5.5
	await _beat("buddies", "guide_5_buddies")

	# 6. the clock, when it is nearly out
	main.time_left = 90.0
	guide._run_time = 21.0
	var waited := 0
	while guide.showing() == "" and waited < 200:
		await _frames(1)
		waited += 1
	await _beat("clock", "guide_6_clock")

	# 7. the hall and the board, on the night after the player finished one.
	# The probe seeds the finished-run counter instead of playing a whole second
	# night: the trigger under test is the counter, not the run-end screen.
	main.run_stats["runs"] = 1
	guide.begin_run()
	guide._run_time = 3.5
	waited = 0
	while guide.showing() == "" and waited < 20:
		await _frames(1)
		waited += 1
	await _beat("return", "guide_7_return")

	# Every beat exactly once, and nothing left to say.
	var seen := OnboardingState.seen_beats()
	_ok(seen.size() == 7, "all seven beats were said once", str(seen))
	_ok(OnboardingState.guide_done(), "the guide is finished for this profile")
	guide.begin_run()
	_ok(not guide.is_active(), "a later night is not taught again")
	# Endless mode never teaches.
	main.endless_mode = true
	guide.begin_run()
	_ok(not guide.is_active(), "endless mode never fires a hint")
	main.endless_mode = false
	# Hints off in settings means hints off.
	Settings.show_hints = false
	OnboardingState.forget_beats()
	guide.begin_run()
	_ok(not guide.is_active(), "a player who turned hints off is not taught")
	Settings.show_hints = true

func _dismiss() -> void:
	_ok(guide != null and guide.is_active(), "the guide is teaching before the dismiss")
	if guide == null:
		return
	# One hint has already been said, then one action ends the rest.
	main.player.global_position = main.zone.global_position + Vector3(4.5, 0.2, 4.5)
	await _frames(3)
	await _beat("pad", "guide_dismiss_before")
	guide.dismiss()
	await _frames(2)
	_ok(not guide.is_active(), "one action stops the whole thing")
	_ok(not guide.card.visible, "the card is gone")
	_ok(OnboardingState.dismissed(), "the save remembers the player said no")
	_ok(OnboardingState.seen_beats().size() == 7, "every remaining beat is retired")
	guide.begin_run()
	_ok(not guide.is_active(), "and it stays gone on the next night")

# ------------------------------------------------------------------ driving

## A beat counts as taught when the guide says it by itself; the probe only
## shortens the card's own display timer so the next lesson can be reached.
func _beat(id: String, shot: String) -> void:
	var waited := 0
	while guide.showing() != id and waited < 8:
		await _frames(1)
		waited += 1
	_ok(guide.showing() == id, "beat '%s' fires at its moment" % id, "showing '%s'" % guide.showing())
	await _frames(1)
	await _shot(shot)
	# Let the card go on its own timer, then skip the quiet gap between cards.
	# (process_frame resumes before the node's _process, so the gap is zeroed on
	# the frame after the card actually hides.)
	guide._show_time = guide.CARD_SECONDS
	await _frames(2)
	guide._gap = 0.0
	await _frames(1)
	print("STATE after %s: running=%s left=%.0f run_time=%.1f active=%s inside=%s value=%d" % [
		id, main.running, main.time_left, guide._run_time, guide.is_active(),
		main.zone.player_inside, main.zone.get_total_value()])

func _grab_a_box() -> void:
	var box = null
	for node in main.get_node("LevelRoot").find_children("*", "RigidBody3D", true, false):
		if node.is_in_group("loot") and not bool(node.get("delivered")):
			box = node
			break
	if box == null:
		fails.append("no loot to grab")
		return
	var head = main.player.get_node("Head")
	head.rotation.x = 0.0
	# Put the item exactly where a carried item sits, then press E: the grab ray
	# is 3 m and the hold point is 2.2 m, so this is the shot a player takes.
	# Frozen first: at a software renderer's frame rate an unfrozen body falls out
	# of the ray between two frames, which no player ever experiences at 60 fps.
	box.freeze = true
	box.global_position = main.player.get_node("Head/HoldPoint").global_position
	box.linear_velocity = Vector3.ZERO
	await _frames(2)
	_press("grab")
	await _frames(1)
	box.freeze = false

func _deliver_one() -> void:
	var box = null
	for node in main.get_node("LevelRoot").find_children("*", "RigidBody3D", true, false):
		if node.is_in_group("loot") and not bool(node.get("delivered")):
			box = node
			break
	if box == null:
		fails.append("no loot to deliver")
		return
	if main.player.grabber.held != null:
		main.player.grabber.drop()
	box.global_position = main.zone.global_position + Vector3(0, 1.2, 0)
	await _frames(3)

func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)

# ------------------------------------------------------------------ helpers

func _remove_save() -> void:
	for path in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _report() -> void:
	print("RESULT %s (%d failures)" % ["OK" if fails.is_empty() else "FAILED", fails.size()])
	for f in fails:
		print("  failed: %s" % f)
