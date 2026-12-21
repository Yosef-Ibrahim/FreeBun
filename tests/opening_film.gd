extends Node

## The opening film: the story the game plays once, rendered from the game's own
## level, lights and cast. This harness is how the video file is made, so the
## film can be re-rendered from the tree instead of being a mystery binary.
##
##   xvfb-run -s "-screen 0 1280x720x24" \
##     godot --path . res://tests/opening_film.tscn
##
## FB_FILM   frame folder (default /tmp/opening_frames)
## FB_FPS    frames per second (default 30)
## FB_SCOUT  "1" renders one frame per shot and quits (framing check, no film)
## FB_ONLY   comma separated shot names, to re-render one shot while tuning
##
## The camera path is a fixed function of film time and the tree is paused while
## it renders, so the same tree always produces the same frames. Every frame is a
## real render of the real level: nothing here is a mockup or a still.

const WIDTH := 1280
const HEIGHT := 720
const FADE_IN := 1.2
const FADE_OUT := 1.6

## One entry per shot. `kind` picks the camera move; `from`/`to` are the camera,
## `look_from`/`look_to` what it is pointed at, and `orbit` shots take a centre
## plus a radius/height/angle pair.
const SHOTS := [
	{
		"name": "arrival",
		"kind": "dolly",
		"secs": 5.0,
		"from": Vector3(0.0, 1.78, 13.8),
		"to": Vector3(0.0, 1.55, 9.0),
		"look_from": Vector3(0.0, 1.50, 4.0),
		"look_to": Vector3(0.0, 1.32, 1.0),
	},
	{
		"name": "the_scale",
		"kind": "dolly",
		"secs": 6.0,
		"from": Vector3(-13.4, 1.45, -5.4),
		"to": Vector3(-12.6, 1.12, -8.6),
		"look_from": Vector3(-12.0, 0.62, -12.0),
		"look_to": Vector3(-12.0, 0.50, -12.0),
	},
	{
		"name": "the_buddies",
		"kind": "dolly",
		"secs": 5.0,
		"from": Vector3(2.4, 1.02, 5.0),
		"to": Vector3(1.9, 0.92, 3.6),
		"look_from": Vector3(0.3, 0.74, 1.9),
		"look_to": Vector3(0.2, 0.70, 1.9),
	},
	{
		"name": "what_lives_here",
		"kind": "dolly",
		"secs": 5.5,
		"from": Vector3(1.6, 1.22, 5.6),
		"to": Vector3(1.0, 1.12, 4.4),
		"look_from": Vector3(0.2, 0.95, -0.6),
		"look_to": Vector3(2.2, 0.92, -0.8),
	},
	{
		"name": "the_dark",
		"kind": "dolly",
		"secs": 4.5,
		"from": Vector3(13.0, 1.70, 2.2),
		"to": Vector3(13.0, 1.50, -2.4),
		"look_from": Vector3(13.0, 1.35, -10.0),
		"look_to": Vector3(13.0, 1.20, -10.0),
	},
	{
		"name": "the_hall",
		"kind": "dolly",
		"secs": 6.0,
		"from": Vector3(0.0, -198.35, 9.6),
		"to": Vector3(0.0, -198.55, 3.6),
		"look_from": Vector3(0.0, -199.0, 0.0),
		"look_to": Vector3(0.0, -199.2, -6.0),
	},
]

var shots_dir := "/tmp/opening_frames"
var fps := 30
var scout := false
var only: Array = []

var main
var cam: Camera3D
var overlay: ColorRect
var env: Environment
var _level_lights: Array = []
var _fills: Array = []
var _current_shot := ""

func _ready() -> void:
	shots_dir = _env("FB_FILM", "/tmp/opening_frames")
	fps = int(_env("FB_FPS", "30"))
	scout = _env("FB_SCOUT", "") == "1"
	if _env("FB_ONLY", "") != "":
		for name in _env("FB_ONLY", "").split(","):
			only.append(name.strip_edges())
	DirAccess.make_dir_recursive_absolute(shots_dir)
	await _stage()
	if scout:
		await _scout()
	else:
		await _render()
	print("FILM DONE %s" % shots_dir)
	await _frames(2)
	get_tree().quit()

# --------------------------------------------------------------------- stage

## A save that opens the run, not the menu: the film is shot inside a live
## night, with the level dressed the way the player will see it.
func _stage() -> void:
	_write_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Settings.show_hints = false
	Settings.fullscreen = false
	Settings.apply_all()
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(WIDTH, HEIGHT))
		get_window().size = Vector2i(WIDTH, HEIGHT)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(60)
	# Nothing that reads as interface belongs in the film.
	main.hud.visible = false
	main.chat_box.visible = false
	main.pause_menu.can_open = false
	main.player.set_controls_enabled(false)
	main.player.visible = false
	# The room is the story's only light source we control: keep the sky out of
	# it, so a lamp going out actually takes the room dark.
	for node in main.get_node("LevelRoot").find_children("*", "WorldEnvironment", true, false):
		env = node.get("environment")
	if env != null:
		env.ambient_light_energy = 0.42
		env.fog_density = 0.02
	for node in main.get_node("LevelRoot").find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			(node as Light3D).light_energy = 0.25
		else:
			node.set_meta("film_energy", node.light_energy)
			_level_lights.append(node)
	for i in 3:
		var fill := OmniLight3D.new()
		fill.light_energy = 0.0
		fill.omni_range = 6.0
		fill.shadow_enabled = false
		main.add_child(fill)
		_fills.append(fill)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.05
	cam.far = 200.0
	main.add_child(cam)
	cam.current = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 1)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	# The hall is built the first time someone walks into it, so the film builds
	# it once here and closes it again: the last shot needs the room, not the UI.
	main.museum_ui.call("open", {"Vase": {"count": 1, "value": 350}}, {"first_clear_1": true})
	main.museum_ui.call("close")
	cam.current = true
	# A buddy's name tag is gameplay furniture, not part of a shot.
	for buddy in main.buddies:
		for node in buddy.find_children("*", "Label3D", true, false):
			node.visible = false
	# The film is a fixed function of time: nothing in the world may move on its
	# own while it renders.
	get_tree().paused = true

# ------------------------------------------------------------------- camera

func _shot_at(time: float) -> Dictionary:
	var acc := 0.0
	for shot in SHOTS:
		var secs := float(shot["secs"])
		if time < acc + secs:
			var row: Dictionary = shot.duplicate()
			row["t"] = clampf((time - acc) / secs, 0.0, 1.0)
			return row
		acc += secs
	var last: Dictionary = SHOTS[SHOTS.size() - 1].duplicate()
	last["t"] = 1.0
	return last

func _apply(time: float) -> void:
	var shot := _shot_at(time)
	if str(shot["name"]) != _current_shot:
		_current_shot = str(shot["name"])
		_clear_around(shot)
	var t: float = float(shot["t"])
	var eased := t * t * (3.0 - 2.0 * t)
	_stage_shot(str(shot["name"]), eased, t)
	var pos: Vector3
	var target: Vector3
	if str(shot["kind"]) == "orbit":
		var centre: Vector3 = shot["centre"]
		var radius := lerpf(float(shot["radius_from"]), float(shot["radius_to"]), eased)
		var height := lerpf(float(shot["height_from"]), float(shot["height_to"]), eased)
		var angle := deg_to_rad(lerpf(float(shot["angle_from"]), float(shot["angle_to"]), eased))
		pos = centre + Vector3(cos(angle) * radius, height, sin(angle) * radius)
		target = centre + Vector3(0.0, float(shot["look_height"]), 0.0)
	else:
		pos = (shot["from"] as Vector3).lerp(shot["to"] as Vector3, eased)
		target = (shot["look_from"] as Vector3).lerp(shot["look_to"] as Vector3, eased)
	cam.global_position = pos
	cam.look_at(target, Vector3.UP)
	overlay.color.a = _fade_alpha(time)

func _fade_alpha(time: float) -> float:
	var total := total_seconds()
	if time < FADE_IN:
		return 1.0 - clampf(time / FADE_IN, 0.0, 1.0)
	if time > total - FADE_OUT:
		return clampf((time - (total - FADE_OUT)) / FADE_OUT, 0.0, 1.0)
	return 0.0

func total_seconds() -> float:
	var sum := 0.0
	for shot in SHOTS:
		sum += float(shot["secs"])
	return sum

# -------------------------------------------------------------- shot staging

## Where the cast stands for each shot, and what moves while the camera does.
## A body is only ever placed here, never animated by its own script: the tree is
## paused, so a shot is exactly the frames this function writes.
func _stage_shot(name: String, eased: float, t: float) -> void:
	var bolt = main.buddies[0]
	var rusty = main.buddies[1]
	main.museum_ui.visible = false
	_fill(Vector3.ZERO, 0.0, Color.WHITE, 1.0)
	_fill2(Vector3.ZERO, 0.0, Color.WHITE, 1.0)
	_fill3(Vector3.ZERO, 0.0, Color.WHITE, 1.0)
	match name:
		"arrival":
			_clear_cast()
		"the_scale":
			_clear_cast()
			_scale_loot()
			_fill(Vector3(-12.0, 3.0, -12.0), 0.55, Color(1.0, 0.86, 0.62), 9.0)
		"the_buddies":
			_park(bolt, Vector3(-0.6, 0.05, 1.6))
			_park(rusty, Vector3(1.2, 0.05, 2.1))
			_face(bolt, Vector3(3.0, 0.0, 6.0))
			_face(rusty, Vector3(3.0, 0.0, 6.0))
			_clear_monsters()
			_fill(Vector3(0.2, 2.3, 3.4), 0.75, Color(1.0, 0.88, 0.68), 5.5)
		"what_lives_here":
			var walker = main.monsters[0]
			walker.visible = true
			walker.global_position = Vector3(-3.2 + 7.4 * eased, 0.05, -0.8)
			_face(walker, Vector3(20.0, 0.0, -0.8))
			_park(main.monsters[1], Vector3(500, 0, 500))
			_park(bolt, Vector3(500, 0, 500))
			_park(rusty, Vector3(500, 0, 500))
			# A hard light behind it, so the shape reads before the face does.
			_fill2(Vector3(-2.0, 2.4, -2.6), 2.2, Color(0.85, 0.9, 1.0), 9.0)
			_fill(Vector3(1.5, 1.2, 3.2), 0.25, Color(1.0, 0.86, 0.62), 5.0)
		"the_dark":
			var dim := clampf(1.0 - t / 0.72, 0.0, 1.0)
			for light in _level_lights:
				light.light_energy = float(light.get_meta("film_energy", 1.5)) * dim
			if env != null:
				env.ambient_light_energy = 0.42 * dim
			_clear_cast()
			_scale_loot()
		"the_hall":
			for light in _level_lights:
				light.light_energy = float(light.get_meta("film_energy", 1.5))
			if env != null:
				env.ambient_light_energy = 0.42
			_clear_cast()
			main.museum_ui.visible = true

## Every body out of frame, the way a shot of the room wants it.
func _clear_cast() -> void:
	for node in main.buddies:
		_park(node, Vector3(500, 0, 500))
	_clear_monsters()

func _clear_monsters() -> void:
	for node in main.monsters:
		_park(node, Vector3(500, 0, 500))

## Two pieces on the scale, the way a first delivery lands.
func _scale_loot() -> void:
	var pad: Vector3 = main.zone.global_position
	var at: Array[Vector3] = [pad + Vector3(-0.9, 0.35, 0.2), pad + Vector3(0.8, 0.3, -0.5),
		pad + Vector3(0.1, 0.55, 0.9)]
	var moved := 0
	var level = main.get_node("LevelRoot").get_child(0)
	for node in level.get_children():
		if moved >= at.size():
			return
		if not node.is_in_group("loot") or not node is RigidBody3D:
			continue
		var body := node as RigidBody3D
		body.freeze = true
		body.global_position = at[moved]
		moved += 1

## A camera path that starts inside a crate is a bad shot. Anything the dressing
## put on the lens is hidden for that shot and stays hidden.
func _clear_around(shot: Dictionary) -> void:
	var points: Array[Vector3] = []
	if str(shot["kind"]) == "orbit":
		points.append(shot["centre"] as Vector3)
	else:
		points.append(shot["from"] as Vector3)
		points.append(shot["to"] as Vector3)
	var level = main.get_node("LevelRoot").get_child(0)
	for node in level.get_children():
		if not node is Node3D:
			continue
		# The cast and the loot are placed by the shot, never hidden by it: a
		# body the camera happened to be near on an earlier shot is exactly the
		# body a later shot needs.
		if node.is_in_group("loot") or node.is_in_group("monster"):
			continue
		if main.buddies.has(node):
			continue
		var body := node as Node3D
		for point in points:
			if body.global_position.distance_to(point) < 3.4:
				body.visible = false
				break

func _fill(at: Vector3, energy: float, color: Color, reach: float) -> void:
	_set_fill(0, at, energy, color, reach)

func _fill2(at: Vector3, energy: float, color: Color, reach: float) -> void:
	_set_fill(1, at, energy, color, reach)

func _fill3(at: Vector3, energy: float, color: Color, reach: float) -> void:
	_set_fill(2, at, energy, color, reach)

func _set_fill(index: int, at: Vector3, energy: float, color: Color, reach: float) -> void:
	if index >= _fills.size():
		return
	var light: OmniLight3D = _fills[index]
	light.global_position = at
	light.light_energy = energy
	light.light_color = color
	light.omni_range = reach

func _park(node, at: Vector3) -> void:
	if node == null or not is_instance_valid(node):
		return
	# Whatever the level parked before the film started, a body this shot asks
	# for is on screen.
	if at.distance_to(Vector3(500, 0, 500)) > 1.0:
		node.visible = true
	node.global_position = at
	if node is CollisionObject3D:
		(node as CollisionObject3D).process_mode = Node.PROCESS_MODE_DISABLED

func _face(node, at: Vector3) -> void:
	if node == null or not is_instance_valid(node):
		return
	var to: Vector3 = at - node.global_position
	node.rotation.y = atan2(-to.x, -to.z)

# -------------------------------------------------------------------- render

func _scout() -> void:
	var time := 0.0
	for shot in SHOTS:
		var name := str(shot["name"])
		time += float(shot["secs"]) * 0.5
		_apply(time)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/scout_%s.png" % [shots_dir, name])
		print("SCOUT %s/%s.png" % [shots_dir, name])
		time += float(shot["secs"]) * 0.5

func _render() -> void:
	var total := total_seconds()
	var count := int(round(total * fps))
	var first := int(_env("FB_START", "0"))
	var limit := int(_env("FB_LIMIT", str(count)))
	var stop := mini(count, first + limit)
	var start := Time.get_ticks_msec()
	for i in range(first, stop):
		var time := float(i) / float(fps)
		var shot := _shot_at(time)
		if not only.is_empty() and not only.has(str(shot["name"])):
			continue
		_apply(time)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if _env("FB_JPEG", "") == "1":
			img.save_jpg("%s/%05d.jpg" % [shots_dir, i], 0.94)
		else:
			img.save_png("%s/%05d.png" % [shots_dir, i])
		if i % 30 == 0:
			var spent := (Time.get_ticks_msec() - start) / 1000.0
			print("FRAME %d/%d  %.1fs" % [i, count, spent])

# ------------------------------------------------------------------- helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback

func _write_save() -> void:
	for path in ["user://save.cfg", "user://save.cfg.bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 0)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.set_value("settings", "start_in_menu", false)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.save("user://save.cfg")
