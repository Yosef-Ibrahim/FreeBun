extends Node3D

## Builds one generated endless floor out of the game's own kit: the same CSG
## blockout walls, the same loot scenes, the same monster scene, the same
## extraction pad and hide crates. Only the arrangement is new.
##
## This node is created and filled in `game_manager._spawn_level()` and only when
## an endless run starts, so nothing here runs at boot or in a ladder run. The
## scene is assembled from `EndlessLayout.generate()` data; no geometry is
## decided in this file.

const LOOT_SCENES := {
	"Box": preload("res://scenes/loot/loot_box.tscn"),
	"Vase": preload("res://scenes/loot/loot_vase.tscn"),
	"Statue": preload("res://scenes/loot/loot_statue.tscn"),
	"Golden Scarab": preload("res://scenes/loot/loot_scarab.tscn"),
	"Pharaoh's Safe": preload("res://scenes/loot/loot_safe.tscn"),
	"Golden Sarcophagus": preload("res://scenes/loot/loot_sarcophagus.tscn"),
}
const MONSTER_SCENE := preload("res://scenes/monster/monster.tscn")
const HIDE_SCENE := preload("res://scenes/hide/hide_spot.tscn")
const PAD_SCRIPT := preload("res://scripts/extraction_zone.gd")

## One palette per look, so a cycle reads as a different wing of the same place.
const PALETTES := [
	{"wall": Color(0.56, 0.66, 0.62), "floor": Color(0.32, 0.26, 0.21),
		"prop": Color(0.78, 0.5, 0.24), "accent": Color(0.25, 0.95, 0.45),
		"lamp": Color(1.0, 0.86, 0.66), "fog": Color(0.5, 0.56, 0.62)},
	{"wall": Color(0.44, 0.6, 0.68), "floor": Color(0.2, 0.26, 0.3),
		"prop": Color(0.42, 0.6, 0.72), "accent": Color(0.45, 0.9, 1.0),
		"lamp": Color(0.76, 0.9, 1.0), "fog": Color(0.42, 0.52, 0.62)},
	{"wall": Color(0.62, 0.5, 0.42), "floor": Color(0.3, 0.22, 0.18),
		"prop": Color(0.76, 0.44, 0.26), "accent": Color(1.0, 0.72, 0.32),
		"lamp": Color(1.0, 0.78, 0.52), "fog": Color(0.52, 0.4, 0.32)},
	{"wall": Color(0.5, 0.52, 0.58), "floor": Color(0.24, 0.26, 0.3),
		"prop": Color(0.6, 0.62, 0.68), "accent": Color(0.7, 0.85, 1.0),
		"lamp": Color(0.86, 0.9, 1.0), "fog": Color(0.44, 0.46, 0.52)},
	{"wall": Color(0.5, 0.62, 0.46), "floor": Color(0.2, 0.26, 0.2),
		"prop": Color(0.56, 0.68, 0.44), "accent": Color(0.72, 1.0, 0.56),
		"lamp": Color(0.92, 1.0, 0.8), "fog": Color(0.42, 0.52, 0.42)},
	{"wall": Color(0.6, 0.5, 0.62), "floor": Color(0.26, 0.22, 0.3),
		"prop": Color(0.68, 0.52, 0.74), "accent": Color(0.95, 0.7, 1.0),
		"lamp": Color(1.0, 0.84, 1.0), "fog": Color(0.48, 0.42, 0.56)},
]

const MONSTER_NAMES := [
	"THE LAMPLIGHTER", "THE HOARDER", "THE NIGHT SHIFT", "THE DUST BUNNY",
	"THE BOOKKEEPER", "THE LOST PORTER", "THE CROOKED SHELF", "THE SNIFFER",
	"THE UNDERSTUDY", "THE BOILERMAN", "THE GREETER", "THE AUDITOR",
]

const HIDE_SPOT_SCENE_NOTE := "hide crates come from the shared hide_spot.tscn"

var layout: Dictionary = {}
var palette: Dictionary = {}

func build(lay: Dictionary, plan: Dictionary) -> void:
	layout = lay
	name = "EndlessLevel"
	palette = PALETTES[posmod(int(lay.get("palette", 0)), PALETTES.size())]
	_build_environment()
	_build_shell()
	_build_lamps()
	_build_room_dressing()
	_build_crates()
	_build_pad()
	_build_hides()
	_build_loot()
	_build_monsters(plan)

# ------------------------------------------------------------------ pieces

func _mat(color: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	return mat

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = palette["fog"] * 0.4
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = palette["fog"]
	env.ambient_light_energy = 0.95
	env.fog_enabled = true
	env.fog_light_color = palette["fog"]
	env.fog_density = 0.008
	env.fog_sky_affect = 0.4
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-58.0, -38.0, 0.0)
	sun.light_energy = 1.0
	sun.light_color = palette["lamp"]
	# No shadow maps on generated floors: they are the first thing to cost
	# frames under a software renderer, and the lamps already read as light.
	sun.shadow_enabled = false
	add_child(sun)

func _build_shell() -> void:
	var cols := int(layout["cols"])
	var rows := int(layout["rows"])
	var origin: Vector3 = layout["origin"]
	var span := Vector3(float(cols) * EndlessLayout.ROOM_W, 0.0, float(rows) * EndlessLayout.ROOM_D)

	var floor := CSGBox3D.new()
	floor.name = "Floor"
	floor.use_collision = true
	floor.size = Vector3(span.x, 0.5, span.z)
	floor.position = Vector3(origin.x + span.x * 0.5, -0.25, origin.z + span.z * 0.5)
	floor.material = _mat(palette["floor"], 0.95)
	add_child(floor)

	var wall_mat := _mat(palette["wall"], 0.9)
	var index := 0
	for entry in layout["walls"]:
		var box := CSGBox3D.new()
		box.name = "Wall%d" % index
		index += 1
		box.use_collision = true
		box.size = entry["size"]
		box.position = entry["pos"]
		box.material = wall_mat
		add_child(box)

	# A ceiling with no collision: it closes the room in without giving the
	# navmesh another surface to walk on.
	var ceiling := MeshInstance3D.new()
	ceiling.name = "Ceiling"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(span.x, 0.3, span.z)
	ceiling.mesh = mesh
	ceiling.material_override = _mat(palette["wall"].darkened(0.35), 0.95)
	ceiling.position = Vector3(origin.x + span.x * 0.5, EndlessLayout.WALL_H, origin.z + span.z * 0.5)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ceiling)

## Hanging lamps. A spot aimed at the floor, not an omni under the ceiling: an
## omni 40 cm below the ceiling blows a white hole in it, and that hole sits
## exactly behind the objective line at the top of the screen.
func _build_lamps() -> void:
	var fixture_mat := _mat(palette["lamp"].darkened(0.35), 0.6, 0.5)
	var index := 0
	for room in layout["rooms"]:
		var center: Vector3 = room["center"]
		var lamp := SpotLight3D.new()
		lamp.name = "Lamp%d" % index
		lamp.position = center + Vector3(0.0, EndlessLayout.WALL_H - 0.9, 0.0)
		lamp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		lamp.light_color = palette["lamp"]
		lamp.light_energy = 3.2
		lamp.spot_range = 12.0
		lamp.spot_angle = 62.0
		lamp.spot_angle_attenuation = 0.9
		lamp.shadow_enabled = false
		add_child(lamp)
		var shade := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.16
		disc.bottom_radius = 0.46
		disc.height = 0.24
		disc.radial_segments = 12
		shade.mesh = disc
		shade.material_override = fixture_mat
		shade.position = center + Vector3(0.0, EndlessLayout.WALL_H - 0.62, 0.0)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shade)
		index += 1

## Every room gets the same kind of furniture the hand-built nights have:
## shelving on a wall, stacked crates, a run of pipe, a sconce, a painted floor
## patch and some clutter. All primitives from the palette, all decided by a
## per-room RNG seeded from the floor, so a seed rebuilds the same room.
func _build_room_dressing() -> void:
	var room_index := 0
	for room in layout["rooms"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(layout["seed"]) * 733 + room_index * 977 + int(layout["depth"]) * 31
		_dress_room(room, rng)
		room_index += 1

func _dress_room(room: Dictionary, rng: RandomNumberGenerator) -> void:
	var center: Vector3 = room["center"]
	var half_x := EndlessLayout.ROOM_W * 0.5 - EndlessLayout.WALL_T * 0.5
	var half_z := EndlessLayout.ROOM_D * 0.5 - EndlessLayout.WALL_T * 0.5
	var wood := _mat(palette["prop"].darkened(0.15), 0.92)
	var steel := _mat(palette["prop"].lightened(0.2), 0.55)
	var dark := _mat(palette["wall"].darkened(0.45), 0.9)
	var glow := _mat(palette["lamp"], 0.5, 1.1)

	# A painted floor patch: the room reads as a room, not a corridor.
	var patch := MeshInstance3D.new()
	var patch_mesh := BoxMesh.new()
	patch_mesh.size = Vector3(rng.randf_range(5.0, 8.0), 0.02, rng.randf_range(4.0, 6.0))
	patch.mesh = patch_mesh
	patch.material_override = _mat(palette["accent"].darkened(0.55), 0.95)
	patch.position = center + Vector3(rng.randf_range(-2.0, 2.0), 0.014, rng.randf_range(-2.0, 2.0))
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)

	# Shelving against one wall, with stock on it.
	var shelf_wall := rng.randi_range(0, 3)
	var along := rng.randf_range(-3.5, 3.5)
	var shelf_origin := center
	var shelf_yaw := 0.0
	match shelf_wall:
		0:
			shelf_origin += Vector3(-half_x + 0.5, 0.0, along)
			shelf_yaw = PI * 0.5
		1:
			shelf_origin += Vector3(half_x - 0.5, 0.0, along)
			shelf_yaw = PI * 0.5
		2:
			shelf_origin += Vector3(along, 0.0, -half_z + 0.5)
		_:
			shelf_origin += Vector3(along, 0.0, half_z - 0.5)
	_build_shelves(shelf_origin, shelf_yaw, rng, wood, dark)

	# A stack of crates in a corner.
	var corner := Vector3(1.0 if rng.randf() < 0.5 else -1.0, 0.0, 1.0 if rng.randf() < 0.5 else -1.0)
	var stack := center + corner * Vector3(half_x - 1.6, 0.0, half_z - 1.6)
	var height := 0.0
	for i in rng.randi_range(2, 4):
		var size := rng.randf_range(0.7, 1.1)
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(size, size, size)
		box.mesh = mesh
		box.material_override = wood
		box.position = stack + Vector3(rng.randf_range(-0.25, 0.25), height + size * 0.5,
			rng.randf_range(-0.25, 0.25))
		box.rotation.y = rng.randf_range(-0.6, 0.6)
		add_child(box)
		height += size

	# A run of pipe along a wall, with a valve wheel.
	var pipe_z := center.z + (half_z - 0.35) * (1.0 if rng.randf() < 0.5 else -1.0)
	var pipe := MeshInstance3D.new()
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.11
	pipe_mesh.bottom_radius = 0.11
	pipe_mesh.height = EndlessLayout.ROOM_W - 1.0
	pipe_mesh.radial_segments = 8
	pipe.mesh = pipe_mesh
	pipe.material_override = steel
	pipe.rotation.z = PI * 0.5
	pipe.position = Vector3(center.x, 2.6, pipe_z)
	add_child(pipe)
	var valve := MeshInstance3D.new()
	var valve_mesh := CylinderMesh.new()
	valve_mesh.top_radius = 0.34
	valve_mesh.bottom_radius = 0.34
	valve_mesh.height = 0.06
	valve_mesh.radial_segments = 10
	valve.mesh = valve_mesh
	valve.material_override = steel
	valve.rotation.x = PI * 0.5
	valve.position = Vector3(center.x + rng.randf_range(-3.0, 3.0), 2.6, pipe_z)
	add_child(valve)

	# A sconce on the wall opposite the shelf, low energy, no shadows.
	var sconce := MeshInstance3D.new()
	var sconce_mesh := BoxMesh.new()
	sconce_mesh.size = Vector3(0.5, 0.18, 0.16)
	sconce.mesh = sconce_mesh
	sconce.material_override = glow
	sconce.position = center + Vector3(0.0, 2.4, -(half_z - 0.2))
	sconce.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sconce)
	var sconce_light := OmniLight3D.new()
	sconce_light.position = center + Vector3(0.0, 2.3, -(half_z - 0.6))
	sconce_light.light_color = palette["lamp"]
	sconce_light.light_energy = 0.55
	sconce_light.omni_range = 5.0
	sconce_light.shadow_enabled = false
	add_child(sconce_light)

	# Floor clutter: small boxes and a barrel, kept off the walls.
	for i in rng.randi_range(2, 4):
		var spot := center + Vector3(rng.randf_range(-half_x + 1.2, half_x - 1.2), 0.0,
			rng.randf_range(-half_z + 1.2, half_z - 1.2))
		if spot.distance_to(center) < 2.2:
			continue
		if rng.randf() < 0.35:
			var barrel := MeshInstance3D.new()
			var barrel_mesh := CylinderMesh.new()
			barrel_mesh.top_radius = 0.34
			barrel_mesh.bottom_radius = 0.34
			barrel_mesh.height = 0.9
			barrel_mesh.radial_segments = 10
			barrel.mesh = barrel_mesh
			barrel.material_override = steel
			barrel.position = spot + Vector3(0.0, 0.45, 0.0)
			add_child(barrel)
		else:
			var junk := MeshInstance3D.new()
			var junk_mesh := BoxMesh.new()
			junk_mesh.size = Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.15, 0.4),
				rng.randf_range(0.25, 0.6))
			junk.mesh = junk_mesh
			junk.material_override = dark
			junk.position = spot + Vector3(0.0, 0.2, 0.0)
			junk.rotation.y = rng.randf_range(-PI, PI)
			add_child(junk)

## Three shelves with stock, built against one wall and turned to face in.
func _build_shelves(base: Vector3, yaw: float, rng: RandomNumberGenerator,
		wood: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	var unit := Node3D.new()
	unit.position = base
	unit.rotation.y = yaw
	add_child(unit)
	var upright := MeshInstance3D.new()
	var upright_mesh := BoxMesh.new()
	upright_mesh.size = Vector3(2.6, 2.2, 0.12)
	upright.mesh = upright_mesh
	upright.material_override = dark
	upright.position = Vector3(0.0, 1.1, 0.0)
	unit.add_child(upright)
	for level in 3:
		var shelf := MeshInstance3D.new()
		var shelf_mesh := BoxMesh.new()
		shelf_mesh.size = Vector3(2.6, 0.08, 0.55)
		shelf.mesh = shelf_mesh
		shelf.material_override = wood
		shelf.position = Vector3(0.0, 0.55 + 0.62 * float(level), 0.26)
		unit.add_child(shelf)
		for i in rng.randi_range(1, 3):
			var item := MeshInstance3D.new()
			var item_mesh := BoxMesh.new()
			var size := Vector3(rng.randf_range(0.18, 0.34), rng.randf_range(0.2, 0.4),
				rng.randf_range(0.18, 0.3))
			item_mesh.size = size
			item.mesh = item_mesh
			item.material_override = wood if rng.randf() < 0.6 else dark
			item.position = Vector3(rng.randf_range(-1.1, 1.1), 0.6 + 0.62 * float(level)
				+ size.y * 0.5, 0.26)
			unit.add_child(item)

func _build_crates() -> void:
	var crate_mat := _mat(palette["prop"], 0.9)
	var index := 0
	for entry in layout["crates"]:
		var box := CSGBox3D.new()
		box.name = "Crate%d" % index
		index += 1
		box.use_collision = true
		box.size = entry["size"]
		box.position = entry["pos"] + Vector3(0.0, float(entry["size"].y) * 0.5, 0.0)
		box.rotation.y = float(entry["yaw"])
		box.material = crate_mat
		add_child(box)

func _build_pad() -> void:
	var pad_pos: Vector3 = layout["pad"]
	var pad := Area3D.new()
	pad.name = "ExtractionPad"
	pad.set_script(PAD_SCRIPT)
	pad.add_to_group("extraction")
	pad.position = pad_pos
	pad.collision_layer = 0
	pad.collision_mask = 6

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(EndlessLayout.PAD_SIZE, 2.0, EndlessLayout.PAD_SIZE)
	collision.shape = shape
	collision.position = Vector3(0.0, 1.0, 0.0)
	pad.add_child(collision)

	var disc := MeshInstance3D.new()
	disc.name = "Mesh"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(EndlessLayout.PAD_SIZE, 0.04, EndlessLayout.PAD_SIZE)
	disc.mesh = mesh
	disc.material_override = _mat(palette["accent"], 0.4, 1.4)
	disc.position = Vector3(0.0, 0.03, 0.0)
	pad.add_child(disc)

	# The beacon: a light column you can see over the walls from across the
	# floor, which is how a generated map stays navigable without a minimap.
	var beacon := OmniLight3D.new()
	beacon.name = "Beacon"
	beacon.position = Vector3(0.0, 2.4, 0.0)
	beacon.light_color = palette["accent"]
	beacon.light_energy = 2.2
	beacon.omni_range = 11.0
	beacon.shadow_enabled = false
	pad.add_child(beacon)

	var post_mat := _mat(palette["accent"], 0.5, 0.8)
	for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.16, 1.6, 0.16)
		post.mesh = post_mesh
		post.material_override = post_mat
		post.position = corner * Vector3(EndlessLayout.PAD_SIZE * 0.5, 0.8,
			EndlessLayout.PAD_SIZE * 0.5)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(post)

	add_child(pad)

func _build_hides() -> void:
	var index := 0
	for entry in layout["hides"]:
		var hide := HIDE_SCENE.instantiate()
		hide.name = "Hide%d" % index
		index += 1
		hide.position = entry["pos"]
		hide.rotation.y = float(entry["yaw"])
		hide.add_to_group("hide_spots")
		add_child(hide)

func _build_loot() -> void:
	var index := 0
	for entry in layout["loot"]:
		var loot_name := str(entry["name"])
		if not LOOT_SCENES.has(loot_name):
			continue
		var body = LOOT_SCENES[loot_name].instantiate()
		body.name = "Loot%d" % index
		index += 1
		body.position = entry["pos"]
		body.rotation.y = float(entry["yaw"])
		# The value is priced once, here, from the depth: the pad, the quota and
		# the summary all read the body, so they cannot disagree.
		body.set("base_value", int(entry["value"]))
		body.set("display_name", loot_name)
		body.collision_layer = 4
		body.collision_mask = 3
		body.contact_monitor = true
		body.max_contacts_reported = 4
		add_child(body)

func _build_monsters(plan: Dictionary) -> void:
	var speed_mult := float(plan.get("speed", 1.0))
	var index := 0
	for entry in layout["monsters"]:
		var monster = MONSTER_SCENE.instantiate()
		monster.name = "Monster%d" % index
		var listener := bool(entry.get("listener", false))
		monster.set("display_name", str(MONSTER_NAMES[posmod(index * 5 + int(layout["seed"]), MONSTER_NAMES.size())]))
		monster.set("body_color", palette["prop"].lightened(0.15))
		monster.set("role", 1 if listener else 0)
		monster.set("sight_range", 6.0 if listener else 14.0)
		monster.set("hearing_range", 30.0 if listener else 0.0)
		monster.set("move_speed", (2.0 if listener else 2.6) * speed_mult)
		monster.set("wander_speed", 1.2 * speed_mult)
		monster.set("investigate_speed", 2.3 * speed_mult)
		monster.set("roam_whole_map", true)
		monster.position = entry["pos"]
		monster.collision_layer = 8
		monster.add_to_group("monster")
		add_child(monster)
		index += 1
