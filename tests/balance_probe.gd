extends Node

## Balance probe: how much value can a competent run actually bank before the
## clock runs out on a given night?
##
## It boots the real main.tscn on the chosen night, disables the extraction
## trigger (run_quota is raised out of reach so the run cannot end early) and
## then plays the loop the way a person plays it: pick the best value-per-metre
## item, sprint to it, grab it with the real grab action, sprint back to the
## pad, drop it, repeat. Buddies work their own AI in the background.
##
## Everything it prints is measured in the real simulation: pad value after
## every trip, the in-game clock at that moment, and the wilt price that the
## night rule actually charged.
##
## FB_NIGHT=6    0-based night index (6 = The Flooded Archive, 7 = The Greenhouse)
## FB_MONSTERS=0 strip the monsters (a clean capacity ceiling); default 1 keeps
##               the real crew so deaths and chases are part of the measurement
## FB_SHOTS=dir  screenshot directory (default /tmp/fbbalance)
## FB_MAXTRIP=n  stop after n deliveries (default 60)

var main
var shots_dir := "/tmp/fbbalance"
var night_index := 6
var keep_monsters := true
var max_trips := 60

var trips: Array = []
## FB_TRACE=1 watches every loot body's integrity and prints who was next to it
## when it lost value. Off by default so the measurement itself is unchanged.
var trace_damage := false
var _last_integrity: Dictionary = {}
var _trace_t := 0.0
## Value the pad actually took, summed as it arrived (items can be nudged off
## the pad again, and the run total only ever counts what is still on it).
var _banked := 0
var _banked_before_trip := 0
var _counted: Dictionary = {}
var _misses: Dictionary = {}
var _banned: Dictionary = {}
var _pad_before := 0
var deaths := 0
var _last_alive := true

func _ready() -> void:
	shots_dir = _env("FB_SHOTS", shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	night_index = int(_env("FB_NIGHT", "6"))
	keep_monsters = _env("FB_MONSTERS", "1") != "0"
	max_trips = int(_env("FB_MAXTRIP", "60"))
	trace_damage = _env("FB_TRACE", "0") != "0"
	seed(11)
	_write_test_save(night_index)
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Engine.time_scale = float(_env("FB_TIMESCALE", "8"))
	await _frames(45)
	await _run()
	get_tree().quit(0)

func _env(name: String, fallback: String) -> String:
	var v := OS.get_environment(name)
	return v if v != "" else fallback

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

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var region: NavigationRegion3D = main.get_node_or_null("LevelRoot/Level/NavBaker/NavRegion")
	if region == null:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(region.get_navigation_map(), from, to, true)

func _path_len(path: PackedVector3Array, from: Vector3) -> float:
	var total := 0.0
	var prev := from
	for p in path:
		total += _flat(prev).distance_to(_flat(p))
		prev = p
	return total

func _loot_free() -> Array:
	var bodies: Array = []
	for body in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(body):
			continue
		if bool(body.get("delivered")):
			continue
		if _banned.has(body.get_instance_id()):
			continue
		if body.get("carriers") != null and int(body.get("carriers").size()) > 0:
			continue
		var claim = body.get("claimed_by")
		if claim != null:
			# A stale claim (a buddy that is not actually holding it) must not
			# hide loot from the measurement.
			if not is_instance_valid(claim) or claim.get("held") == null:
				body.set("claimed_by", null)
			else:
				continue
		# One pair of hands: heavy pieces need a second carrier, which the
		# probe does not drive. They stay in the map and are reported apart.
		if int(body.get("required_carriers")) > 1:
			continue
		bodies.append(body)
	return bodies

## Best value per metre of walking, which is what a person does with a clock on.
func _pick_target():
	var player = main.player
	var here: Vector3 = player.global_position
	var best = null
	var best_score := -1.0
	for body in _loot_free():
		var path := _nav_path(here, body.global_position)
		var d := _path_len(path, here) if not path.is_empty() else _flat(here).distance_to(_flat(body.global_position)) * 2.0
		var score := float(body.get_value()) / maxf(d, 1.0)
		if score > best_score:
			best_score = score
			best = body
	return best

func _walk_leg(target: Vector3, label: String, max_seconds := 40.0) -> bool:
	var player = main.player
	var start: Vector3 = player.global_position
	var path := _nav_path(start, target)
	if path.is_empty():
		# A loot body can sit against a wall, just off the baked mesh. Walk to the
		# nearest walkable point instead of giving up on the item.
		var region: NavigationRegion3D = main.get_node_or_null("LevelRoot/Level/NavBaker/NavRegion")
		if region != null:
			var snapped: Vector3 = NavigationServer3D.map_get_closest_point(
				region.get_navigation_map(), target)
			path = _nav_path(start, snapped)
	if path.is_empty():
		return false
	var frames_done := 0
	var idx := 0
	var arrived := false
	var last_dist := _flat(start).distance_to(_flat(target))
	var stuck := 0
	var limit := int(max_seconds * 60.0)
	while frames_done < limit:
		if get_tree().paused or main.time_left <= 0.0:
			break
		var here: Vector3 = _flat(player.global_position)
		if not player.alive:
			deaths += 1
			await _frames(30)
			continue
		var to_wp: Vector3 = _flat(path[idx]) - here
		if to_wp.length() < 0.8:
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
		player.rotation.y = atan2(-to_wp.x, -to_wp.z)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await _frames(2)
		frames_done += 2
		if stuck >= 40:
			break
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _frames(4)
	return arrived

func _grab(target: Node) -> bool:
	var player = main.player
	var head: Node3D = player.get_node("Head")
	var grabber = player.get_node_or_null("Grabber")
	for attempt in 3:
		var look: Vector3 = _flat(target.global_position) - _flat(player.global_position)
		if look.length() > 1.9:
			# Step in on foot: a person does not grab from across the room.
			await _walk_leg(target.global_position, "close in", 8.0)
			look = _flat(target.global_position) - _flat(player.global_position)
		player.rotation.y = atan2(-look.x, -look.z) + (0.0 if attempt == 0 else (0.3 if attempt == 1 else -0.3))
		await _frames(4)
		if grabber != null and grabber.get("ray") != null:
			var ray = grabber.get("ray")
			for step in range(0, 26):
				head.rotation.x = -0.04 * float(step)
				ray.force_raycast_update()
				if ray.get_collider() == target:
					break
			ray.force_raycast_update()
		Input.action_press("grab")
		await _frames(4)
		Input.action_release("grab")
		await _frames(14)
		if target.get("carriers") != null and int(target.get("carriers").size()) > 0:
			return true
		if grabber != null:
			grabber.toggle()
			await _frames(14)
			if target.get("carriers") != null and int(target.get("carriers").size()) > 0:
				return true
	return false

func _run() -> void:
	var player = main.player
	var ladder_quota := int(round(100.0 * pow(1.3, float(night_index))))
	var all_loot := 0
	var all_value := 0
	var heavy_value := 0
	for body in get_tree().get_nodes_in_group("loot"):
		all_loot += 1
		all_value += int(body.get_value())
		if int(body.get("required_carriers")) > 1:
			heavy_value += int(body.get_value())
	print("NIGHT %d  %s  rule=%s" % [night_index + 1, Levels.title(night_index),
		main.night.rule_name()])
	print("MAP   loot=%d  on-map value=$%d  (heavy pieces $%d)" % [all_loot, all_value, heavy_value])
	print("QUOTA ladder-derived=$%d  game run_quota=$%d  difficulty-mode=$%s  run_length=%.0fs" % [
		ladder_quota, int(main.run_quota), Difficulty.name_of(main.difficulty_mode), main.time_left])
	if not keep_monsters:
		for m in get_tree().get_nodes_in_group("monster"):
			m.queue_free()
		await _frames(6)
		print("CREW  monsters stripped for a capacity ceiling")
	# Measurement mode: the pad must not end the run early, or the probe would
	# only ever measure "time to reach the quota", not what the night can hold.
	main.run_quota = 100000000
	main.night.quota = main.run_quota
	print("MEASURE extraction disabled (run_quota raised); clock still live")
	for b in main.buddies:
		if is_instance_valid(b) and b.has_method("command_stay"):
			b.command_stay()
	print("CREW  buddies told to stay: the probe measures the player's own haul")
	# The pad pays out on what is lying on it, and a dropped body can bounce off
	# again. Count the value at the instant it lands, after the night rule has
	# had its say (game_manager applies the wilt before this handler runs).
	main.zone.loot_entered.connect(_on_delivered)

	var pad := _flat(main.zone.global_position)
	var trip := 0
	while trip < max_trips and main.time_left > 2.0 and not get_tree().paused:
		var target = _pick_target()
		if target == null:
			var total := 0
			var delivered := 0
			var carried := 0
			var claimed := 0
			var heavy := 0
			for b in get_tree().get_nodes_in_group("loot"):
				total += 1
				if bool(b.get("delivered")):
					delivered += 1
				elif b.get("carriers") != null and int(b.get("carriers").size()) > 0:
					carried += 1
				elif b.get("claimed_by") != null:
					claimed += 1
				elif int(b.get("required_carriers")) > 1:
					heavy += 1
			print("LOOT  nothing left: %d on map, %d delivered, %d carried, %d claimed, %d heavy" % [
				total, delivered, carried, claimed, heavy])
			break
		trip += 1
		var t0: float = main.time_left
		var name := str(target.get("display_name"))
		var worth := int(target.get_value())
		var near := _flat(target.global_position)
		var away: Vector3 = (near - pad).normalized()
		var got: bool = await _walk_leg(near + away * 1.3, "t%d approach" % trip, 45.0)
		if not got:
			var key := "%s|%d" % [name, target.get_instance_id()]
			var misses := int(_misses.get(key, 0)) + 1
			_misses[key] = misses
			print("TRIP %d  could not reach %s at (%.1f,%.1f) miss=%d" % [
				trip, name, near.x, near.z, misses])
			if misses >= 2:
				_banned[target.get_instance_id()] = true
			continue
		var grabbed: bool = await _grab(target)
		if not grabbed:
			var gkey := "%s|%d|grab" % [name, target.get_instance_id()]
			var gmiss := int(_misses.get(gkey, 0)) + 1
			_misses[gkey] = gmiss
			print("TRIP %d  grab failed on %s miss=%d" % [trip, name, gmiss])
			if gmiss >= 2:
				_banned[target.get_instance_id()] = true
			continue
		var dir: Vector3 = (pad - near).normalized()
		await _walk_leg(pad + dir * 2.0, "t%d carry" % trip, 60.0)
		await _frames(12)
		if not main.run_end.visible:
			Input.action_press("drop")
			await _frames(4)
			Input.action_release("drop")
			await _frames(16)
		var pad_value: int = int(main.zone.get_total_value())
		var gained: int = _banked - _banked_before_trip
		_banked_before_trip = _banked
		var spent: float = t0 - main.time_left
		trips.append({"trip": trip, "item": name, "worth": worth, "pad": pad_value,
			"spent": spent, "left": main.time_left})
		print("TRIP %-2d %-22s listed=$%-4d pad=$%-6d  leg=%.1fs  clock_left=%.0fs" % [
			trip, name, worth, pad_value, spent, main.time_left])
		if not player.alive:
			deaths += 1
			await _frames(40)

	var capacity: int = _banked
	var used: float = main.night.elapsed if main.night != null else 0.0
	var run_length: float = Levels.run_time(night_index)
	print("CAPACITY night %d: $%d banked over %.0fs of the %.0fs clock (%.0f%%), %d trips, %d deaths" % [
		night_index + 1, capacity, used, run_length, 100.0 * used / maxf(run_length, 1.0),
		trips.size(), deaths])
	print("RATE     $%.2f per second of clock" % (float(capacity) / maxf(used, 1.0)))
	print("QUOTA    ladder=$%d  measured capacity=$%d  headroom=%.0f%%  (target 20-30%%)" % [
		ladder_quota, capacity,
		(100.0 * (float(capacity) / maxf(float(ladder_quota), 1.0)) - 100.0)])
	var heavy_delivered := 0
	for body in get_tree().get_nodes_in_group("loot"):
		if int(body.get("required_carriers")) > 1 and bool(body.get("delivered")):
			heavy_delivered += 1
	print("NOTE     heavy pieces delivered by the probe: %d" % heavy_delivered)
	await _shot("balance_night%02d" % (night_index + 1))

## Integrity watchdog: a loot body only loses value from a physics impact, so
## whatever is standing next to it when it drops is what broke it.
func _process(delta: float) -> void:
	if not trace_damage or main == null:
		return
	_trace_t += delta
	if _trace_t < 0.2:
		return
	_trace_t = 0.0
	for body in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(body):
			continue
		var id := body.get_instance_id()
		var now := float(body.get("integrity"))
		var before := float(_last_integrity.get(id, now))
		_last_integrity[id] = now
		if now >= before - 0.001:
			continue
		var near := []
		for m in get_tree().get_nodes_in_group("monster"):
			if not is_instance_valid(m):
				continue
			var d: float = m.global_position.distance_to(body.global_position)
			if d < 3.0:
				near.append("%s(%s,%.1fm,spd%.1f)" % [str(m.get("display_name")), str(m.get("role")), d, m.velocity.length() if m.get("velocity") != null else 0.0])
		var pd: float = main.player.global_position.distance_to(body.global_position) if main.player != null else 99.0
		print("DMG   %-16s integrity %.2f -> %.2f  at (%.1f,%.1f)  player=%.1fm  near=%s" % [
			str(body.get("display_name")), before, now, body.global_position.x, body.global_position.z, pd, str(near)])

## A body landed on the pad. Count it once, at the value it landed with.
func _on_delivered(body: Node3D) -> void:
	if body == null or not is_instance_valid(body):
		return
	var id := body.get_instance_id()
	if _counted.has(id):
		return
	_counted[id] = true
	var worth: int = int(body.get_value())
	_banked += worth
	print("LAND  %-22s $%-4d  clock_left=%.0fs  banked=$%d" % [
		str(body.get("display_name")), worth, main.time_left, _banked])

func _shot(name: String) -> void:
	# Headless never emits frame_post_draw, so the await would hang the probe
	# forever and the run would only end on the external timeout.
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png" % [shots_dir, name])
