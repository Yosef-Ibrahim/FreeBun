extends SceneTree

## One-off generator for night 8: takes the shared interior skeleton from
## level_03 and gives it a new identity (a greenhouse), a pad in the far
## north-west corner, a loot field spread over the east and south, two pillars
## that split the walkway, a rich "deep crop" cluster in the far south-east and
## its own monster crew. Run once:
##   godot --headless --path . --script tools/make_level_08.gd

func _initialize() -> void:
	var base: Node3D = load("res://scenes/level/level_03.tscn").instantiate()
	base.name = "Level"

	var env_node: WorldEnvironment = base.get_node("WorldEnvironment")
	var env: Environment = env_node.environment.duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.08, 0.04)
	env.ambient_light_color = Color(0.42, 0.62, 0.36)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.30, 0.16)
	env.fog_density = 0.014
	env_node.environment = env

	var dress: Node3D = base.get_node("Dressing")
	dress.set("wall_color", Color(0.30, 0.44, 0.30))
	dress.set("floor_color", Color(0.14, 0.20, 0.13))
	dress.set("prop_color", Color(0.44, 0.60, 0.38))
	dress.set("accent_color", Color(0.62, 0.95, 0.42))
	dress.set("lamp_color", Color(0.88, 1.0, 0.72))

	# Extraction in the far north-west corner: the crop is on the other side.
	base.get_node("ExtractionPad").position = Vector3(-15.5, 0.0, -12.5)

	# Loot field across the east and south, well clear of the pad, the pillars
	# and every crate the skeleton already places: a carried body has to be able
	# to travel between the pad and the crop without snagging.
	var blockers: Array[Vector3] = []
	for child in base.get_children():
		if str(child.name).begins_with("Crate") or str(child.name).begins_with("Hide"):
			blockers.append(Vector3(child.position.x, 0.0, child.position.z))
	for p in [Vector3(4.5, 0, 6.5), Vector3(9.5, 0, -6.5)]:
		blockers.append(p)
	var slots: Array[Vector3] = []
	var z := -13.0
	while z <= 13.0:
		var x := -2.0
		while x <= 18.0:
			var candidate := Vector3(x, 0.0, z)
			var clear := candidate.distance_to(Vector3(-15.5, 0.0, -12.5)) > 5.0
			for b in blockers:
				if candidate.distance_to(b) < 2.8:
					clear = false
			if clear:
				slots.append(candidate)
			x += 1.6
		z += 1.6

	var loot: Array = []
	for child in base.get_children():
		if child.name.begins_with("Loot"):
			loot.append(child)

	var rich: Array = []
	var plain: Array = []
	for body in loot:
		if int(body.get("base_value")) >= 160:
			rich.append(body)
		else:
			plain.append(body)

	# Plain loot fills the field in order; the rich crop goes to the far
	# south-east corner, the longest carry from the pad.
	var slot_index := 0
	for body in plain:
		if slot_index >= slots.size():
			break
		var slot: Vector3 = slots[slot_index]
		# Keep each body's own height so nothing is buried in the floor.
		body.position = Vector3(slot.x, float(body.position.y), slot.z)
		slot_index += 1
	var deep_spots := [Vector3(17.0, 0.0, 13.0), Vector3(12.5, 0.0, 13.0),
		Vector3(17.0, 0.0, 8.0)]
	for i in rich.size():
		var body = rich[i]
		var deep: Vector3 = deep_spots[i % deep_spots.size()]
		body.position = Vector3(deep.x, float(body.position.y), deep.z)
		# The deep crop is worth the walk, which is the whole trade of the night.
		body.set("base_value", int(round(float(body.get("base_value")) * 1.35)))

	# Two pillars split the middle walkway into a short lane and a safe lane.
	_add_pillar(base, "GreenPillarA", Vector3(4.5, 2.0, 6.5), Vector3(1.6, 4.0, 5.0))
	_add_pillar(base, "GreenPillarB", Vector3(9.5, 2.0, -6.5), Vector3(1.6, 4.0, 4.0))

	var monsters: Array = []
	for child in base.get_children():
		if child.name.begins_with("Monster"):
			monsters.append(child)
	var crew := [
		{"name": "THE HERBICIDE", "pos": Vector3(11.0, 0.1, -11.0), "role": 0,
			"color": Color(0.42, 0.72, 0.34), "sight": 16.0, "speed": 2.9},
		{"name": "THE TRELLIS", "pos": Vector3(-3.0, 0.1, 9.0), "role": 0,
			"color": Color(0.36, 0.60, 0.30), "sight": 13.0, "speed": 2.6},
		{"name": "THE SPRINKLER", "pos": Vector3(6.0, 0.1, -2.0), "role": 1,
			"color": Color(0.52, 0.80, 0.40), "sight": 6.0, "speed": 2.0},
	]
	for i in mini(monsters.size(), crew.size()):
		var m = monsters[i]
		var spec: Dictionary = crew[i]
		m.position = spec["pos"]
		m.set("display_name", spec["name"])
		m.set("body_color", spec["color"])
		m.set("sight_range", spec["sight"])
		m.set("move_speed", spec["speed"])
		if int(spec["role"]) == 1:
			m.set("role", 1)
			m.set("hearing_range", 30.0)
	for extra in range(crew.size(), monsters.size()):
		monsters[extra].queue_free()

	var packed := PackedScene.new()
	var err := packed.pack(base)
	if err != OK:
		push_error("pack failed: %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, "res://scenes/level/level_08.tscn")
	print("saved level_08 err=%d loot=%d rich=%d monsters=%d" % [
		err, loot.size(), rich.size(), mini(monsters.size(), crew.size())])
	quit(0)

func _add_pillar(root: Node3D, name: String, pos: Vector3, size: Vector3) -> void:
	var box := CSGBox3D.new()
	box.name = name
	box.position = pos
	box.size = size
	box.use_collision = true
	root.add_child(box)
	box.owner = root
