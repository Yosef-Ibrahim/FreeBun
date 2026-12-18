extends SceneTree

## One-off generator for night 7: takes the shared interior skeleton from
## level_03 and gives it a new identity (flooded archive), a pad in the opposite
## corner, a re-arranged loot route, new pillars in the walkway and its own
## monster crew. Run once:
##   godot --headless --path . --script tools/make_level_07.gd

func _initialize() -> void:
	var base: Node3D = load("res://scenes/level/level_03.tscn").instantiate()
	base.name = "Level"

	var env_node: WorldEnvironment = base.get_node("WorldEnvironment")
	var env: Environment = env_node.environment.duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.06, 0.07)
	env.ambient_light_color = Color(0.20, 0.52, 0.46)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.38, 0.34)
	env.fog_density = 0.02
	env_node.environment = env

	var dress: Node3D = base.get_node("Dressing")
	dress.set("wall_color", Color(0.34, 0.50, 0.47))
	dress.set("floor_color", Color(0.11, 0.20, 0.20))
	dress.set("prop_color", Color(0.40, 0.62, 0.52))
	dress.set("accent_color", Color(0.32, 0.95, 0.74))
	dress.set("lamp_color", Color(0.70, 1.0, 0.92))

	# Extraction in the south-east corner: the long carry now runs the other way.
	base.get_node("ExtractionPad").position = Vector3(16.0, 0.0, 12.0)

	# Loot moves to the west and north so the route is a real crossing.
	var loot_index := 0
	for child in base.get_children():
		if not child.name.begins_with("Loot"):
			continue
		loot_index += 1
		var p: Vector3 = child.position
		var x: float = clampf(-p.x * 0.85 - 1.5, -19.0, 19.0)
		var z: float = clampf(p.z * 0.8 - 1.0, -15.0, 15.0)
		if absf(x) < 3.0:
			x += 4.0 * signf(x if x != 0.0 else 1.0)
		child.position = Vector3(x, p.y, z)

	# Two pillars split the middle walkway into a fast lane and a safe lane.
	_add_pillar(base, "FloodPillarA", Vector3(5.0, 2.0, 10.5), Vector3(1.4, 4.0, 5.0))
	_add_pillar(base, "FloodPillarB", Vector3(-5.5, 2.0, -6.5), Vector3(1.4, 4.0, 4.5))

	var monsters: Array = []
	for child in base.get_children():
		if child.name.begins_with("Monster"):
			monsters.append(child)
	var crew := [
		{"name": "THE DROWNED", "pos": Vector3(-14.0, 0.1, 4.0), "role": 0,
			"color": Color(0.28, 0.68, 0.60), "sight": 15.0, "speed": 2.8},
		{"name": "SILT", "pos": Vector3(10.0, 0.1, -6.0), "role": 0,
			"color": Color(0.36, 0.58, 0.50), "sight": 13.0, "speed": 2.6},
		{"name": "THE DRIP", "pos": Vector3(-8.0, 0.1, 11.0), "role": 1,
			"color": Color(0.30, 0.74, 0.66), "sight": 6.0, "speed": 2.0},
	]
	for i in mini(monsters.size(), crew.size()):
		var m = monsters[i]
		var spec: Dictionary = crew[i]
		m.position = spec["pos"]
		m.set("display_name", spec["name"])
		m.set("body_color", spec["color"])
		m.set("sight_range", spec["sight"])
		m.set("move_speed", spec["speed"])
		if i == 2:
			m.set("role", 1)
			m.set("hearing_range", 30.0)
	for extra in range(crew.size(), monsters.size()):
		monsters[extra].queue_free()

	# Hide spots move with the new route.
	var hides: Array = []
	for child in base.get_children():
		if child.name.begins_with("Hide"):
			hides.append(child)
	var hide_spots := [Vector3(-15.0, 0.0, 9.5), Vector3(12.0, 0.0, 3.5),
		Vector3(-6.5, 0.0, -12.0), Vector3(17.0, 0.0, -9.0)]
	for i in mini(hides.size(), hide_spots.size()):
		hides[i].position = hide_spots[i]

	var packed := PackedScene.new()
	var err := packed.pack(base)
	if err != OK:
		push_error("pack failed: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://scenes/level/level_07.tscn")
	print("saved level_07 err=%d loot=%d monsters=%d" % [err, loot_index, monsters.size()])
	quit(0)

func _add_pillar(root: Node3D, name: String, pos: Vector3, size: Vector3) -> void:
	var box := CSGBox3D.new()
	box.name = name
	box.position = pos
	box.size = size
	box.use_collision = true
	root.add_child(box)
	box.owner = root
