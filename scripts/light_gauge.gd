class_name LightGauge
extends RefCounted

## How much light is on a point, in one number.
##
## The HUD has to know when the room has gone dark, and a buddy's eye glint wants
## the same answer. Both ask the same question - "how lit is the spot I am in" -
## and not "is the lights-out twist running": a blackout, a room the dressing
## never lit, a corridor between two lamps and a night with the ceiling off all
## read the same way, which is the point.
##
## The gauge reads the level's own lights rather than a flag. It sums every light
## that reaches the point plus the environment's ambient and normalises against a
## room that is actually lit. Nothing is sampled from the frame buffer, so it
## costs a few dozen distance checks per poll and works headless.

## A lit room under one of the game's lamps reads about this much.
const FULL_SCALE := 3.2
## Ambient-only rooms never read as pitch black: fog and sky still put something
## on a wall.
const FLOOR := 0.03

var _level: Node
var _lights: Array = []
var _envs: Array = []
var _refresh := 0.0

func bind(level: Node) -> void:
	_level = level
	_refresh = 0.0
	_collect()

func _collect() -> void:
	_lights.clear()
	_envs.clear()
	if _level == null or not is_instance_valid(_level):
		return
	for node in _level.find_children("*", "Light3D", true, false):
		if is_instance_valid(node):
			_lights.append(node)
	for node in _level.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env != null:
			_envs.append(env)

## 0 (nothing reaching the point) .. 1 (a lit room).
func sample(point: Vector3) -> float:
	var total := 0.0
	for env in _envs:
		if env != null:
			total += maxf(env.ambient_light_energy, 0.0) * 0.9
			break
	for light in _lights:
		if not is_instance_valid(light) or not (light as Node).is_visible_in_tree():
			continue
		var energy: float = (light as Light3D).light_energy
		if energy <= 0.001:
			continue
		if light is DirectionalLight3D:
			total += energy * 0.8
			continue
		var reach := 0.0
		if light is OmniLight3D:
			reach = (light as OmniLight3D).omni_range
		elif light is SpotLight3D:
			reach = (light as SpotLight3D).spot_range
		if reach <= 0.01:
			continue
		var d: float = point.distance_to((light as Node3D).global_position)
		if d >= reach:
			continue
		var att: float = pow(clampf(1.0 - d / reach, 0.0, 1.0), 1.4)
		total += energy * att
	return clampf(total / FULL_SCALE, FLOOR, 1.0)

## Lights can be added or freed under a running level (a wave spawning a lamp,
## a level rebuild). Cheap enough to re-scan on a slow clock.
func tick(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 2.0
		_collect()

func light_count() -> int:
	return _lights.size()
