extends Node

## Horror evidence shots: the real scene, the real light, one frame per monster.
##
## Run it windowed (not --headless): it needs a real GL context to read pixels.
##   FB_NIGHT=0 FB_SHOTS=/tmp/shots xvfb-run -a godot --path . tests/horror_shot.tscn
##
## For every monster in the level it parks the player six metres away, aims the
## camera at the thing, freezes the AI (so the frame is reproducible) and saves a
## 1280x720 PNG named after the monster. Then it puts two of them loose together
## in one frame and saves that too.

var main
var shots_dir := "/tmp/shots"
var night := 0

const VIEW_DISTANCE := 6.0
const WIDE_DISTANCE := 9.0


func _ready() -> void:
	shots_dir = _env("FB_SHOTS", "/tmp/shots")
	night = int(_env("FB_NIGHT", "0"))
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save(night)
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
	await _portraits()
	await _pair()
	print("SHOTS DONE night=%d dir=%s" % [night + 1, shots_dir])
	get_tree().quit(0)


func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback


func _write_test_save(level_index: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _cast() -> Array:
	var out: Array = []
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and str(m.get("display_name")) != "THE COLLECTOR":
			out.append(m)
	return out


func _awake() -> void:
	# Everything in the level is on the map, awake and visible: the shot is about
	# the creature, not about which wave timer has fired.
	var spot := Vector3(-2.0, 0.1, 9.5)
	for i in _cast().size():
		var m = _cast()[i]
		main.call("_activate_monster", m, spot + Vector3(i * 2.4, 0.0, 0.0))
	await _frames(4)


func _portraits() -> void:
	var cast := _cast()
	await _awake()
	for m in cast:
		if not is_instance_valid(m):
			continue
		m.set_physics_process(false)
		m.velocity = Vector3.ZERO
		_look_at_monster(m, VIEW_DISTANCE, 0.0)
		await _frames(8)
		var slug := _slug(str(m.get("display_name")))
		await _shot("night%d_%s_%dm" % [night + 1, slug, int(VIEW_DISTANCE)])
		# A second, closer frame: silhouette at arm's length in the same light.
		_look_at_monster(m, 4.2 if int(m.get("role")) == 6 else 2.6, 0.0)
		await _frames(6)
		await _shot("night%d_%s_close" % [night + 1, slug])
		m.set_physics_process(true)


func _pair() -> void:
	var cast := _cast()
	if cast.size() < 2:
		print("PAIR skipped: %d monsters" % cast.size())
		return
	var a = cast[0]
	var b = cast[1]
	for m in cast:
		if is_instance_valid(m):
			m.set_physics_process(false)
			m.velocity = Vector3.ZERO
	var player = main.player
	player.global_position = Vector3(0.0, 0.1, 17.4)
	a.global_position = Vector3(-2.2, 0.1, 9.0)
	b.global_position = Vector3(2.6, 0.1, 7.6)
	_aim(Vector3(0.2, 1.3, 8.4), WIDE_DISTANCE)
	await _frames(10)
	await _shot("night%d_pair_%s_%s" % [night + 1, _slug(str(a.get("display_name"))),
		_slug(str(b.get("display_name")))])
	for m in cast:
		if is_instance_valid(m):
			m.set_physics_process(true)


## Put the camera where it can actually see the body: twelve candidate bearings
## around it, keep the one with the longest clear line, so a portrait never ends
## up nose-first into a wall.
func _clear_bearing(target: Vector3, distance: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var best := Vector3(0.0, 0.0, 1.0)
	var best_clear := -1.0
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var from: Vector3 = target + dir * distance + Vector3(0.0, 1.5, 0.0)
		var to: Vector3 = target + Vector3(0.0, 1.1, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collision_mask = 1
		var hit: Dictionary = space.intersect_ray(query)
		var clear := 99.0 if hit.is_empty() else from.distance_to(hit["position"])
		if clear > best_clear:
			best_clear = clear
			best = dir
	return best


func _look_at_monster(m, distance: float, lift: float) -> void:
	var player = main.player
	# Keep the body on the navmesh so it is standing in the room, not in a prop.
	var map: RID = main.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var snapped: Vector3 = NavigationServer3D.map_get_closest_point(map, m.global_position)
		m.global_position = Vector3(snapped.x, 0.1, snapped.z)
	var dir := _clear_bearing(m.global_position, distance)
	player.global_position = m.global_position + dir * distance
	player.velocity = Vector3.ZERO
	var to: Vector3 = m.global_position + Vector3(0.0, 1.25 + lift, 0.0) - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	var head = player.get_node_or_null("Head")
	if head != null:
		var flat := Vector2(to.x, to.z).length()
		head.rotation.x = atan2(to.y, maxf(flat, 0.01))


func _aim(point: Vector3, distance: float) -> void:
	var player = main.player
	var dir := Vector3(0.0, 0.0, 1.0)
	player.global_position = point + dir * distance
	player.velocity = Vector3.ZERO
	var to: Vector3 = point - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	var head = player.get_node_or_null("Head")
	if head != null:
		var flat := Vector2(to.x, to.z).length()
		head.rotation.x = atan2(to.y, maxf(flat, 0.01))


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])


func _slug(text: String) -> String:
	return text.to_lower().replace(" ", "_").replace("'", "")
