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
	palette = _graded(PALETTES[posmod(int(lay.get("palette", 0)), PALETTES.size())])
	_build_environment()
	_build_shell()
	_build_lamps()
	_build_room_dressing()
	_build_grime()
	_build_crates()
	_build_pad()
	_build_hides()
	_build_loot()
	_build_monsters(plan)

# ------------------------------------------------------------------ pieces

## The same grade the hand-built nights get: saturation out, cold cast in, the
## light dropped. A generated floor is the same building as the eight nights, so
## it has to be the same darkness.
const COLD_CAST := Color(0.30, 0.38, 0.52)

func _grade(color: Color, saturation: float, brightness: float) -> Color:
	var lum := color.get_luminance()
	var muted := Color(lum, lum, lum).lerp(color, clampf(saturation, 0.0, 1.0))
	muted = muted.lerp(COLD_CAST, 0.16)
	return muted.darkened(1.0 - clampf(brightness, 0.0, 1.0))

func _graded(source: Dictionary) -> Dictionary:
	return {
		"wall": _grade(source["wall"], 0.44, 0.60),
		"floor": _grade(source["floor"], 0.42, 0.50),
		"prop": _grade(source["prop"], 0.58, 0.72),
		"accent": Color(source["accent"].r * 0.55, source["accent"].g * 0.95,
			source["accent"].b * 0.72),
		"lamp": Color(1.0, 0.68, 0.40),
		"fog": _grade(source["fog"], 0.35, 0.55),
	}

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
	env.background_color = Color(0.03, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.44, 0.56)
	env.ambient_light_energy = 1.15
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.10
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.05
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.66
	env.fog_enabled = true
	env.fog_light_color = palette["fog"]
	env.fog_light_energy = 0.6
	env.fog_density = 0.018
	env.fog_sky_affect = 0.15
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-58.0, -38.0, 0.0)
	sun.light_energy = 0.10
	sun.light_color = Color(0.40, 0.50, 0.70)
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
		# One room in three keeps its light off: a floor where every room is lit
		# is a showroom, not a place you are afraid of.
		var dead := index % 3 == 1
		var lamp := SpotLight3D.new()
		lamp.name = "Lamp%d" % index
		lamp.position = center + Vector3(0.0, EndlessLayout.WALL_H - 0.9, 0.0)
		lamp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		lamp.light_color = palette["lamp"]
		lamp.light_energy = 0.0 if dead else 2.6
		lamp.spot_range = 11.0
		lamp.spot_angle = 50.0
		lamp.spot_angle_attenuation = 1.25
		lamp.shadow_enabled = false
		# The blackout row turns these off one at a time; the pad's own glow is
		# built elsewhere and is never in this group.
		lamp.add_to_group("night_lamp")
		add_child(lamp)
		var shade := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.16
		disc.bottom_radius = 0.46
		disc.height = 0.24
		disc.radial_segments = 12
		shade.mesh = disc
		shade.material_override = fixture_mat if not dead else _mat(palette["wall"].darkened(0.6), 0.8)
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
	sconce_light.light_energy = 0.60
	sconce_light.omni_range = 5.6
	sconce_light.omni_attenuation = 1.6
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
	# A dim plate, not a lamp: green enough to find from across a dark floor,
	# dark enough that it does not light the room it stands in.
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color(0.10, 0.26, 0.16)
	plate_mat.roughness = 0.94
	plate_mat.emission_enabled = true
	plate_mat.emission = Color(0.10, 0.42, 0.22)
	plate_mat.emission_energy_multiplier = 0.55
	disc.material_override = plate_mat
	disc.position = Vector3(0.0, 0.03, 0.0)
	pad.add_child(disc)
	# A scuffed frame around the plate.
	var frame_mat := _mat(Color(0.24, 0.25, 0.24), 0.8)
	var half := EndlessLayout.PAD_SIZE * 0.5 + 0.05
	for side in 4:
		var yaw := float(side) * PI * 0.5
		var offset := Vector3(sin(yaw), 0.0, cos(yaw)) * half
		var strip := MeshInstance3D.new()
		var strip_mesh := BoxMesh.new()
		strip_mesh.size = Vector3(EndlessLayout.PAD_SIZE + 0.4, 0.10, 0.30)
		strip.mesh = strip_mesh
		strip.material_override = frame_mat
		strip.position = offset + Vector3(0.0, 0.02, 0.0)
		strip.rotation.y = yaw
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(strip)

	# The beacon: a light column you can see over the walls from across the
	# floor, which is how a generated map stays navigable without a minimap.
	var beacon := OmniLight3D.new()
	beacon.name = "Beacon"
	beacon.position = Vector3(0.0, 0.9, 0.0)
	beacon.light_color = palette["accent"]
	beacon.light_energy = 0.55
	beacon.omni_range = 5.0
	beacon.omni_attenuation = 1.9
	beacon.shadow_enabled = false
	pad.add_child(beacon)

	# Low corner studs instead of four tall glowing posts: markers, not lamps.
	var post_mat := _mat(Color(0.24, 0.25, 0.24), 0.75)
	var tip_mat := _mat(palette["accent"], 0.4, 0.9)
	for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.10
		post_mesh.bottom_radius = 0.13
		post_mesh.height = 0.34
		post_mesh.radial_segments = 8
		post.mesh = post_mesh
		post.material_override = post_mat
		post.position = corner * Vector3(EndlessLayout.PAD_SIZE * 0.5 + 0.1, 0.17,
			EndlessLayout.PAD_SIZE * 0.5 + 0.1)
		pad.add_child(post)
		var tip := MeshInstance3D.new()
		var tip_mesh := CylinderMesh.new()
		tip_mesh.top_radius = 0.055
		tip_mesh.bottom_radius = 0.055
		tip_mesh.height = 0.03
		tip_mesh.radial_segments = 8
		tip.mesh = tip_mesh
		tip.material_override = tip_mat
		tip.position = corner * Vector3(EndlessLayout.PAD_SIZE * 0.5 + 0.1, 0.35,
			EndlessLayout.PAD_SIZE * 0.5 + 0.1)
		pad.add_child(tip)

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

## The generated floor's loot is built the same way the ladder's is: the layout
## says where a piece stands and what it is worth, LootForge decides what it
## looks like. Nothing here is a fixed scene any more.
func _build_loot() -> void:
	var specs := LootForge.endless_specs(layout["loot"], int(layout["seed"]) + int(layout["depth"]) * 977)
	var index := 0
	for spec in specs:
		var entry: Dictionary = layout["loot"][index]
		var body := LootForge.body_for(spec)
		body.name = "Loot%d" % index
		body.position = entry["pos"]
		body.rotation.y = float(entry["yaw"])
		add_child(body)
		index += 1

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

# ------------------------------------------------------------------ grime

## The generated floor gets the same kind of wear the hand-built nights do: what
## the floor soaked up, damp running down the walls, a dead cable, debris that
## fell and stayed down, and marks nobody painted. Seeded from the floor, so the
## same seed wears the same way.
func _build_grime() -> void:
	var grime := Color(0.085, 0.085, 0.08)
	var damp := Color(0.10, 0.11, 0.11)
	var cable := Color(0.07, 0.07, 0.08)
	var ink := Color(0.05, 0.05, 0.055)
	var room_index := 0
	for room in layout["rooms"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(layout["seed"]) * 541 + room_index * 1237 + int(layout["depth"]) * 17
		var center: Vector3 = room["center"]
		var half_x := EndlessLayout.ROOM_W * 0.5 - 1.2
		var half_z := EndlessLayout.ROOM_D * 0.5 - 1.2
		# What the floor soaked up.
		for i in 2:
			var p := center + Vector3(rng.randf_range(-half_x, half_x), 0.026,
				rng.randf_range(-half_z, half_z))
			_add_grime_box(Vector3(rng.randf_range(1.2, 3.2), 0.008, rng.randf_range(0.9, 2.2)),
				p, rng.randf() * TAU, grime if i == 0 else damp)
		# Damp down a wall.
		var side := rng.randi_range(0, 3)
		var h := rng.randf_range(1.0, 2.4)
		var y := h * 0.5 + 0.2
		var w := rng.randf_range(0.9, 2.4)
		var p2 := center
		var size := Vector3(w, h, 0.02)
		match side:
			0:
				p2 = center + Vector3(rng.randf_range(-half_x, half_x), y,
					-EndlessLayout.ROOM_D * 0.5 + 0.32)
			1:
				p2 = center + Vector3(rng.randf_range(-half_x, half_x), y,
					EndlessLayout.ROOM_D * 0.5 - 0.32)
			2:
				p2 = center + Vector3(-EndlessLayout.ROOM_W * 0.5 + 0.32, y,
					rng.randf_range(-half_z, half_z))
				size = Vector3(0.02, h, w)
			_:
				p2 = center + Vector3(EndlessLayout.ROOM_W * 0.5 - 0.32, y,
					rng.randf_range(-half_z, half_z))
				size = Vector3(0.02, h, w)
		_add_grime_box(size, p2, 0.0, damp.darkened(rng.randf_range(0.0, 0.2)))
		# A dead cable out of the ceiling.
		var at := center + Vector3(rng.randf_range(-half_x, half_x), 0.0,
			rng.randf_range(-half_z, half_z))
		var drop := rng.randf_range(0.9, 2.0)
		var cord := MeshInstance3D.new()
		var cord_mesh := CylinderMesh.new()
		cord_mesh.top_radius = 0.018
		cord_mesh.bottom_radius = 0.018
		cord_mesh.height = drop
		cord_mesh.radial_segments = 5
		cord.mesh = cord_mesh
		cord.material_override = _mat(cable, 0.9)
		cord.position = Vector3(at.x, EndlessLayout.WALL_H - drop * 0.5, at.z)
		cord.rotation = Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cord)
		# Debris that fell and stayed down.
		for i in 2:
			var p3 := center + Vector3(rng.randf_range(-half_x, half_x), 0.0,
				rng.randf_range(-half_z, half_z))
			_add_grime_box(Vector3(rng.randf_range(0.2, 0.5), 0.05, rng.randf_range(0.14, 0.3)),
				Vector3(p3.x, 0.05, p3.z), rng.randf() * TAU,
				palette["prop"].darkened(0.5))
		# Marks nobody painted.
		var wall_z := center.z - (EndlessLayout.ROOM_D * 0.5 - 0.30)
		for k in 3:
			_add_grime_box(Vector3(0.02, 0.4 + float(k) * 0.2, 0.02),
				Vector3(center.x + rng.randf_range(-2.5, 2.5) + float(k) * 0.13,
					rng.randf_range(1.1, 2.2), wall_z), 0.25, ink)
		room_index += 1

func _add_grime_box(size: Vector3, pos: Vector3, yaw: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = _mat(color, 1.0)
	node.position = pos
	node.rotation.y = yaw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
