class_name NightEventRunner
extends Node

## Makes tonight's draw happen in the room.
##
## One node per run, created by `game_manager._setup_night()` and fed one tick
## per frame. It owns no gameplay rules of its own: it turns lights off, shuts
## the pad for a while, cracks a buddy, folds two doorways, walks a piece off the
## pad and speeds the clock up - and it puts every one of those back when the run
## ends.
##
## Rules this file keeps:
##   * nothing heavy is built at scene load: the first tick (one frame after the
##     level has finished assembling) does the building, and only what tonight's
##     row actually needs;
##   * every change is visible and reversible: the pad comes back, the buddy
##     recovers, the lights come back on at the end of the run, the fold is two
##     doorways and not a hole;
##   * nothing here can end a run, take value away for good, or block the pad
##     for longer than its own countdown.

const PAD_SHUT_SECONDS := 22.0
const PAD_SHUT_AT_LEFT := 90.0
const PANIC_SECONDS := 18.0
const PANIC_CALM_RADIUS := 3.6
const PANIC_CALM_TIME := 1.2
const ECHO_DELAY := 1.15
const ECHO_RADIUS := 1.4
const ECHO_SPREAD := 7.5
const RISE_SPEED := 3.2
const CLOCK_BOOST_SECONDS := 45.0
const CLOCK_BOOST_RATE := 1.6
const LAMP_STEP := 0.85
const AMBIENT_DARK := 0.22

var host
var event: Dictionary = {}
var event_id := "clear"

var _level: Node
var _built := false
var _clock := 0.0
var _length := 480.0
var _beats: Array = []
var _rng := RandomNumberGenerator.new()
var _status := ""
var _status_left := 0.0

# --- the lights -----------------------------------------------------------
var _lamps: Array = []
var _lamp_index := 0
var _lamp_timer := 0.0
var _lamps_running := false
var _lamp_energy: Array = []
var _env_nodes: Array = []
var _env_ambient: Array = []
var _ambient_now := -1.0
var _ambient_from := 0.0

# --- the pad --------------------------------------------------------------
var _pad_closed := false
var _pad_timer := 0.0
var _pad_plate: MeshInstance3D = null
var _pad_light: OmniLight3D = null
var _pad_plate_mat: Material = null
var _pad_light_energy := 0.0
var _pad_light_color := Color(0.36, 0.92, 0.56)

# --- the crew -------------------------------------------------------------
var _panic_buddy = null
var _calm_timer := 0.0

# --- the echo -------------------------------------------------------------
var _echoes: Array = []
var _echo_said := false

# --- the fold -------------------------------------------------------------
var _fold_a: Area3D = null
var _fold_b: Area3D = null
var _fold_points: Array = []
var _fold_cd := 0.0

# --- the piece that gets up ----------------------------------------------
var _risen = null
var _rise_target := Vector3.ZERO
var _rise_hop := 0.0
var _rise_done := true

# --- the clock ------------------------------------------------------------
var _boost_left := 0.0

func setup(manager, row: Dictionary, level: Node) -> void:
	host = manager
	event = row.duplicate(true)
	event_id = str(event.get("id", NightEvents.CLEAR))
	_level = level
	_length = maxf(float(host.night.run_length) if host.night != null else 480.0, 1.0)
	_rng.seed = NightEvents.seed_for(host.level_index if not host.endless_mode else host.endless_depth,
		int(host.run_stats.get("runs", 0)), host._today_index())
	_schedule()

## When each row does its thing, in night seconds. Everything is scheduled from
## the night's own length, so a 480 s night and a 900 s night both get their
## twist in the right part of the run.
func _schedule() -> void:
	_beats.clear()
	var at := -1.0
	match event_id:
		"lights":
			at = clampf(_length * 0.35, 45.0, _length - 120.0)
		"crew":
			at = clampf(_length * 0.40, 50.0, _length - 120.0)
		"rise":
			at = clampf(_length * 0.50, 60.0, _length - 90.0)
		"clock":
			at = clampf(_length * 0.50, 60.0, _length - 120.0)
		"pad":
			at = maxf(_length - PAD_SHUT_AT_LEFT, 30.0)
	if at > 0.0:
		_beats.append({"at": at, "kind": event_id, "done": false})

func event_name() -> String:
	return str(event.get("name", "Quiet Night"))

func event_line() -> String:
	return str(event.get("line", ""))

## The line the night chip carries while the row is doing something.
func status_text() -> String:
	return _status

## The clock rate this row is asking for right now (1.0 for every row but one).
func time_rate() -> float:
	return CLOCK_BOOST_RATE if _boost_left > 0.0 else 1.0

## The pad only ends a run when this says so. Everything else about the pad -
## what it counts, what sits on it - keeps working while it is shut.
func can_extract() -> bool:
	return not _pad_closed

func pad_seconds_left() -> float:
	return maxf(_pad_timer, 0.0) if _pad_closed else 0.0

func is_panicking(buddy) -> bool:
	return _panic_buddy == buddy and is_instance_valid(_panic_buddy)

# ------------------------------------------------------------------ per frame

func tick(delta: float) -> void:
	if not _built:
		_build()
	_clock = clampf(_length - float(host.time_left), 0.0, _length + 5.0)
	for beat in _beats:
		if not bool(beat["done"]) and _clock >= float(beat["at"]):
			beat["done"] = true
			_fire(str(beat["kind"]))
	_tick_lights(delta)
	_tick_pad(delta)
	_tick_crew(delta)
	_tick_echo(delta)
	_tick_fold(delta)
	_tick_rise(delta)
	if _boost_left > 0.0:
		_boost_left = maxf(_boost_left - delta, 0.0)
		if _boost_left <= 0.0:
			_set_status("", 0.0)
	if _status_left > 0.0:
		_status_left = maxf(_status_left - delta, 0.0)
		if _status_left <= 0.0 and not _pad_closed:
			_status = ""

## One frame after the level has assembled: build only what tonight needs.
func _build() -> void:
	_built = true
	match event_id:
		"fold":
			_build_fold()
		"echo":
			if not NoiseBus.noise_made.is_connected(_on_noise):
				NoiseBus.noise_made.connect(_on_noise)
			if host.player != null and host.player.has_signal("talked") \
					and not host.player.talked.is_connected(_on_player_talked):
				host.player.talked.connect(_on_player_talked)

func _fire(kind: String) -> void:
	match kind:
		"lights":
			_start_lights()
		"pad":
			_close_pad()
		"crew":
			_start_panic()
		"rise":
			_start_rise()
		"clock":
			_start_clock()
		_:
			pass

func _set_status(text: String, seconds: float) -> void:
	# The text only changes when the countdown ticks, so the label is written on
	# the seconds and not sixty times a second.
	if text != _status:
		_status = text
		if host.hud != null:
			host.hud.set_event_note(text)
	_status_left = seconds

# -------------------------------------------------------------------- lights

func _start_lights() -> void:
	_lamps = _collect_lamps()
	if _lamps.is_empty():
		return
	_lamp_energy.clear()
	for lamp in _lamps:
		_lamp_energy.append(float(lamp.light_energy))
	_lamp_index = 0
	_lamp_timer = 0.0
	_lamps_running = true
	_ambient_from = -1.0
	AudioDirector.duck(1.4)
	Sfx.play("alert", 0.92, -7.0)
	if host.hud != null:
		host.hud.show_subtitle("The lights are going. One room at a time.")

func _collect_lamps() -> Array:
	var out: Array = []
	if _level == null or not is_instance_valid(_level):
		return out
	# Every light the level owns except the pad's own glow: the ceiling fixtures,
	# the wall sconces and the service lamps. A blackout that leaves the sconces
	# burning is a dimmer, not a blackout.
	for node in _level.find_children("*", "Light3D", true, false):
		if not is_instance_valid(node):
			continue
		if node is DirectionalLight3D:
			continue
		if _zone() != null and _zone().is_ancestor_of(node):
			continue
		out.append(node)
	# Room by room: the far end goes first, so the dark walks toward the player.
	out.sort_custom(func(a, b):
		var pa: Vector3 = a.global_position
		var pb: Vector3 = b.global_position
		if not is_equal_approx(pa.z, pb.z):
			return pa.z < pb.z
		return pa.x < pb.x)
	return out

func _tick_lights(delta: float) -> void:
	if _lamps_running:
		_lamp_timer -= delta
		if _lamp_timer <= 0.0:
			_lamp_timer = LAMP_STEP
			if _lamp_index < _lamps.size():
				var lamp = _lamps[_lamp_index]
				if is_instance_valid(lamp):
					lamp.light_energy = 0.0
					Sfx.play("flashlight", 0.72, -16.0)
				_lamp_index += 1
			else:
				_lamps_running = false
				_darken_ambient()
				if host.hud != null:
					host.hud.show_subtitle("That is all of them. Whatever you brought is what you have.")
				_set_status("LIGHTS OUT", 6.0)
		return
	if _ambient_now >= 0.0:
		_ambient_now = maxf(_ambient_now - delta * 0.35, AMBIENT_DARK)
		for i in _env_nodes.size():
			var env: Environment = _env_nodes[i]
			if env != null:
				env.ambient_light_energy = _ambient_now

func _darken_ambient() -> void:
	_env_nodes.clear()
	_env_ambient.clear()
	if _level == null or not is_instance_valid(_level):
		return
	for node in _level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env == null:
			continue
		_env_nodes.append(env)
		_env_ambient.append(env.ambient_light_energy)
	if _env_nodes.is_empty():
		return
	_ambient_from = float(_env_ambient[0])
	_ambient_now = _ambient_from

# ----------------------------------------------------------------------- pad

func _close_pad() -> void:
	var zone = _zone()
	if zone == null:
		return
	_pad_closed = true
	_pad_timer = PAD_SHUT_SECONDS
	_pad_plate = zone.get_node_or_null("Mesh") as MeshInstance3D
	if _pad_plate != null:
		_pad_plate_mat = _pad_plate.material_override
		var dead := StandardMaterial3D.new()
		dead.albedo_color = Color(0.22, 0.10, 0.09)
		dead.roughness = 0.95
		dead.emission_enabled = true
		dead.emission = Color(0.55, 0.08, 0.05)
		dead.emission_energy_multiplier = 0.9
		_pad_plate.material_override = dead
	for child in zone.get_children():
		if child is OmniLight3D:
			_pad_light = child as OmniLight3D
			_pad_light_energy = _pad_light.light_energy
			_pad_light_color = _pad_light.light_color
			_pad_light.light_color = Color(0.85, 0.18, 0.12)
			_pad_light.light_energy = 0.35
			break
	Sfx.play("alert", 0.62, -5.0)
	AudioDirector.duck(1.6)
	if host.hud != null:
		host.hud.show_subtitle("The pad just went dead. It comes back. Do not stand still.")

func _open_pad() -> void:
	_pad_closed = false
	_pad_timer = 0.0
	if _pad_plate != null and is_instance_valid(_pad_plate):
		_pad_plate.material_override = _pad_plate_mat
	if _pad_light != null and is_instance_valid(_pad_light):
		_pad_light.light_color = _pad_light_color
		_pad_light.light_energy = _pad_light_energy
	Sfx.play("deliver", 0.9, -8.0)
	if host.hud != null:
		host.hud.show_subtitle("The pad is back. Bring it in.")
	_set_status("", 0.0)

func _tick_pad(delta: float) -> void:
	if not _pad_closed:
		return
	_pad_timer = maxf(_pad_timer - delta, 0.0)
	_set_status("PAD SHUT  %d" % int(ceil(_pad_timer)), 0.5)
	if _pad_timer <= 0.0:
		_open_pad()

# ---------------------------------------------------------------------- crew

func _start_panic() -> void:
	var buddy = _pick_buddy()
	if buddy == null:
		return
	_panic_buddy = buddy
	_calm_timer = 0.0
	if buddy.has_method("panic"):
		buddy.call("panic", PANIC_SECONDS)
	Sfx.play("honk", 1.05, -4.0)
	AudioDirector.duck(1.1)
	if host.hud != null:
		host.hud.show_subtitle("%s: I can't - I can't do this -" % str(buddy.get("buddy_name")))

## The buddy carrying the most is the one who cracks: losing the loot is the
## part of the night the player has to deal with.
func _pick_buddy():
	var best = null
	var best_value := -1.0
	for b in host.buddies:
		if not is_instance_valid(b):
			continue
		if b.has_method("is_panicking") and bool(b.call("is_panicking")):
			continue
		var value := 0.0
		if b.get("held") != null and is_instance_valid(b.get("held")):
			value = float(b.get("held").call("get_value")) + 1.0
		if value > best_value:
			best_value = value
			best = b
	return best

func _tick_crew(delta: float) -> void:
	if _panic_buddy == null or not is_instance_valid(_panic_buddy):
		return
	if not bool(_panic_buddy.call("is_panicking")):
		_panic_buddy = null
		_set_status("", 0.0)
		return
	_set_status("CREW PANIC  %d" % int(ceil(float(_panic_buddy.get("panic_left")))), 0.5)
	var player = host.player
	if player != null and is_instance_valid(player) \
			and player.global_position.distance_to(_panic_buddy.global_position) <= PANIC_CALM_RADIUS:
		_calm_timer += delta
		if _calm_timer >= PANIC_CALM_TIME:
			_calm_buddy()
	else:
		_calm_timer = 0.0

func _on_player_talked() -> void:
	if _panic_buddy == null or not is_instance_valid(_panic_buddy):
		return
	if not bool(_panic_buddy.call("is_panicking")):
		return
	var player = host.player
	if player == null or not is_instance_valid(player):
		return
	if player.global_position.distance_to(_panic_buddy.global_position) <= 9.0:
		_calm_buddy()

func _calm_buddy() -> void:
	if _panic_buddy == null or not is_instance_valid(_panic_buddy):
		return
	_panic_buddy.call("calm")
	if host.hud != null:
		host.hud.show_subtitle("%s: Okay. Okay. I'm with you." % str(_panic_buddy.get("buddy_name")))
	_panic_buddy = null
	_calm_timer = 0.0
	_set_status("", 0.0)

# ---------------------------------------------------------------------- echo

func _on_noise(position: Vector3, loudness: float, source: Node) -> void:
	if source == null:
		return
	var mine: bool = source == host.player
	if not mine and is_instance_valid(source) and source.is_in_group("loot"):
		mine = true
	if not mine:
		return
	var away := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	if away.length() < 0.2:
		away = Vector3.RIGHT
	_echoes.append({
		"left": ECHO_DELAY,
		"pos": position + away.normalized() * _rng.randf_range(4.0, ECHO_SPREAD),
		"loud": loudness * ECHO_RADIUS,
	})

func _tick_echo(delta: float) -> void:
	if _echoes.is_empty():
		return
	var still: Array = []
	for echo in _echoes:
		var left := float(echo["left"]) - delta
		if left > 0.0:
			echo["left"] = left
			still.append(echo)
			continue
		NoiseBus.emit_noise(echo["pos"], float(echo["loud"]), null)
		Sfx.play("talk", 0.82, -18.0)
		if not _echo_said:
			_echo_said = true
			if host.hud != null:
				host.hud.show_subtitle("That was you. A second ago. From over there.")
	_echoes = still

# ---------------------------------------------------------------------- fold

func _build_fold() -> void:
	var points: Array = host.night_event_doorways()
	points = _dedupe(points)
	if points.size() < 2:
		return
	var best_a: Vector3 = points[0]
	var best_b: Vector3 = points[1]
	var best_d := -1.0
	for i in points.size():
		for j in range(i + 1, points.size()):
			var d: float = (points[i] as Vector3).distance_to(points[j] as Vector3)
			if d > best_d:
				best_d = d
				best_a = points[i]
				best_b = points[j]
	_fold_points = [best_a, best_b]
	var level: Node = _level if _level != null else host.get_node("LevelRoot")
	_fold_a = _make_fold_area(best_a, level)
	_fold_b = _make_fold_area(best_b, level)
	if host.hud != null:
		host.hud.show_subtitle("Two doors in this place are the same door tonight. The frames hum.")

func _dedupe(points: Array) -> Array:
	var out: Array = []
	for p in points:
		var seen := false
		for q in out:
			if (p as Vector3).distance_to(q as Vector3) < 1.0:
				seen = true
				break
		if not seen:
			out.append(p)
	return out

func _make_fold_area(at: Vector3, parent: Node) -> Area3D:
	var area := Area3D.new()
	area.name = "NightFold"
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitoring = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.6, 1.6)
	shape.shape = box
	shape.position = Vector3(0, 1.3, 0)
	area.add_child(shape)
	parent.add_child(area)
	area.global_position = at
	# The marker: a frame you can see from across the room, and a hum in the air.
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.42, 0.24, 0.62)
	glow.emission_enabled = true
	glow.emission = Color(0.62, 0.30, 1.0)
	glow.emission_energy_multiplier = 1.6
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.12, 2.5, 0.12)
		post.mesh = mesh
		post.material_override = glow
		post.position = Vector3(side * 1.2, 1.25, 0.0)
		area.add_child(post)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.62, 0.34, 1.0)
	lamp.light_energy = 0.75
	lamp.omni_range = 5.5
	lamp.position = Vector3(0, 1.6, 0)
	area.add_child(lamp)
	area.body_entered.connect(_on_fold_entered.bind(area))
	return area

func _on_fold_entered(body: Node3D, area: Area3D) -> void:
	if _fold_cd > 0.0 or _fold_points.size() < 2:
		return
	if not body.is_in_group("player"):
		return
	var from_index := 0 if area == _fold_a else 1
	var to: Vector3 = _fold_points[1 - from_index]
	_fold_cd = 2.0
	# Whatever is in the hands comes along; a towed cart does not.
	var player = host.player
	if player == null or not is_instance_valid(player):
		return
	var held = null
	var grabber = player.get("grabber")
	if grabber != null:
		if grabber.get("towing_cart") != null:
			grabber.call("drop")
			if host.hud != null:
				host.hud.show_subtitle("The cart will not come through. It waits on this side.")
		held = grabber.get("held")
	player.global_position = to + Vector3(0.0, 0.15, 0.0)
	player.velocity = Vector3.ZERO
	if held != null and is_instance_valid(held):
		held.global_position = to + Vector3(0.0, 1.2, -1.6)
	Sfx.play("boing", 0.55, -6.0)
	AudioDirector.duck(1.0)
	if host.hud != null:
		host.hud.show_subtitle("The hall folds. You are somewhere else.")

func _tick_fold(delta: float) -> void:
	if _fold_cd > 0.0:
		_fold_cd = maxf(_fold_cd - delta, 0.0)

# ---------------------------------------------------------------------- rise

func _start_rise() -> void:
	var body = _pick_risen()
	if body == null:
		return
	_risen = body
	_rise_hop = 0.0
	_rise_done = false
	_rise_target = _rise_spot(body.global_position)
	if body.has_method("set_freeze"):
		body.call("set_freeze", true)
	else:
		body.set("freeze", true)
	if host.hud != null:
		host.hud.show_subtitle("One of them just got up. It is walking.")
	Sfx.play("trip", 0.8, -6.0)
	AudioDirector.duck(1.2)

## The best thing on the pad if there is anything on it, otherwise the best thing
## on the floor: either way it is the piece the player cares about.
func _pick_risen():
	var zone = _zone()
	var best = null
	var best_value := -1.0
	if zone != null:
		for body in zone.get_overlapping_bodies():
			if not body.has_method("get_value"):
				continue
			if body.get("carrier") != null:
				continue
			if int(body.call("get_value")) > best_value:
				best_value = int(body.call("get_value"))
				best = body
	if best != null:
		return best
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node) or not _level.is_ancestor_of(node):
			continue
		if node.get("carrier") != null:
			continue
		if int(node.call("get_value")) > best_value:
			best_value = int(node.call("get_value"))
			best = node
	return best

## Somewhere else, far enough to be a trip and inside the room the floor has.
func _rise_spot(from: Vector3) -> Vector3:
	var best := from + Vector3(0, 0, 0)
	var best_d := -1.0
	var zone = _zone()
	var pad: Vector3 = zone.global_position if zone != null else from
	if _level != null and _level.has_method("loot_anchors"):
		for anchor in _level.call("loot_anchors"):
			var pos: Vector3 = anchor["pos"]
			var d := pos.distance_to(pad)
			if d < 7.0 or d > 45.0:
				continue
			if str(anchor.get("kind", "")) == "shelf":
				continue
			if d > best_d:
				best_d = d
				best = pos
	if best_d < 0.0:
		best = pad + Vector3(9.0, 0.4, 9.0)
	best.y = maxf(best.y, 0.4)
	return best

func _tick_rise(delta: float) -> void:
	if _rise_done or _risen == null or not is_instance_valid(_risen):
		return
	var pos: Vector3 = _risen.global_position
	var to := _rise_target - pos
	to.y = 0.0
	if to.length() <= 0.6:
		_finish_rise()
		return
	var step: Vector3 = to.normalized() * RISE_SPEED * delta
	_rise_hop += delta * 6.0
	var hop := absf(sin(_rise_hop)) * 0.22
	_risen.global_position = Vector3(pos.x + step.x, _rise_target.y + 0.15 + hop, pos.z + step.z)

func _finish_rise() -> void:
	_rise_done = true
	if _risen != null and is_instance_valid(_risen):
		_risen.global_position = Vector3(_risen.global_position.x, _rise_target.y + 0.2,
			_risen.global_position.z)
		if _risen.has_method("set_freeze"):
			_risen.call("set_freeze", false)
		else:
			_risen.set("freeze", false)
		if _risen.has_method("get_value") and host.hud != null:
			host.hud.show_subtitle("It has gone to ground somewhere in the dark. It is still worth $%d."
				% int(_risen.call("get_value")))
	_risen = null

# --------------------------------------------------------------------- clock

func _start_clock() -> void:
	_boost_left = CLOCK_BOOST_SECONDS
	AudioDirector.duck(1.0)
	Sfx.play("alert", 1.35, -6.0)
	if host.hud != null:
		host.hud.show_subtitle("The clock is running. Forty-five seconds, half again as fast.")
	_set_status("CLOCK RUNNING", CLOCK_BOOST_SECONDS)

# ------------------------------------------------------------------ teardown

## Puts the room back the way the night found it. Called when the run ends.
func teardown() -> void:
	if NoiseBus.noise_made.is_connected(_on_noise):
		NoiseBus.noise_made.disconnect(_on_noise)
	if host != null and host.player != null and is_instance_valid(host.player) \
			and host.player.has_signal("talked") and host.player.talked.is_connected(_on_player_talked):
		host.player.talked.disconnect(_on_player_talked)
	_open_pad()
	for i in _lamps.size():
		if is_instance_valid(_lamps[i]) and i < _lamp_energy.size():
			_lamps[i].light_energy = float(_lamp_energy[i])
	for i in _env_nodes.size():
		var env: Environment = _env_nodes[i]
		if env != null and i < _env_ambient.size():
			env.ambient_light_energy = float(_env_ambient[i])
	_lamps_running = false
	_echoes.clear()
	if _fold_a != null and is_instance_valid(_fold_a):
		_fold_a.queue_free()
	if _fold_b != null and is_instance_valid(_fold_b):
		_fold_b.queue_free()
	_fold_a = null
	_fold_b = null
	if _risen != null and is_instance_valid(_risen):
		if _risen.has_method("set_freeze"):
			_risen.call("set_freeze", false)
		else:
			_risen.set("freeze", false)
	_risen = null
	if _panic_buddy != null and is_instance_valid(_panic_buddy) \
			and bool(_panic_buddy.call("is_panicking")):
		_panic_buddy.call("calm")
	_panic_buddy = null
	_boost_left = 0.0
	_status = ""
	_status_left = 0.0

func _zone():
	if host == null:
		return null
	return host.zone

func _exit_tree() -> void:
	if NoiseBus.noise_made.is_connected(_on_noise):
		NoiseBus.noise_made.disconnect(_on_noise)
