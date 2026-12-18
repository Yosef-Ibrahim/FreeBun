extends Node3D

## Night 7's route split, made readable from across the room.
##
## The Flooded Archive has two ways past the divider pillar to the pad. Before
## this node existed both sides looked like the same grey slab, so the choice was
## invisible. The split now carries its meaning in light and paint instead of a
## tutorial line:
##
##   the sweep (south, wide)  - warm amber wall lamps, a painted walkway lane
##                              and a clear run at the pad. Longer, calm, lit.
##   the alley (north, tight) - no lamps, wet dark floor, hazard chevrons at
##                              both mouths, cold drips on the pillar's north
##                              face. Shorter, and the patroller walks it.
##
## Everything is original procedural geometry; nothing here collides, so the
## baked navmesh is untouched.

const WARM := Color(1.0, 0.66, 0.36)
const WARM_PAINT := Color(0.95, 0.6, 0.24)
const COLD := Color(0.34, 0.86, 0.78)
const WET := Color(0.05, 0.12, 0.13)
const HAZARD := Color(0.74, 0.52, 0.14)
const HAZARD_DARK := Color(0.07, 0.09, 0.1)

## The divider pillar's faces, as authored in level_07.tscn.
const PILLAR_WEST := 4.3
const PILLAR_EAST := 5.7
const PILLAR_NORTH := 9.4
const PILLAR_SOUTH := 13.1
const ROW_FACE := 7.25
const WALL_SOUTH := 16.75
const PAD_X := 16.0

func _ready() -> void:
	_build_warm_sweep()
	_build_cold_alley()
	_build_pillar_faces()
	_build_mouth_markers()

func _mat(color: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	return mat

func _panel(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	add_child(node)
	return node

func _lamp(pos: Vector3, color: Color, energy: float, reach: float, shadow := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.15
	light.shadow_enabled = shadow
	light.shadow_bias = 0.06
	light.position = pos
	add_child(light)
	return light

# ------------------------------------------------------------------- warm side

## The safe way: a lit walkway painted on the floor, running east to the pad.
func _build_warm_sweep() -> void:
	var lane_z := 14.9
	for x in [1.5, 7.5, 13.5]:
		_lamp(Vector3(x, 2.75, lane_z + 0.2), WARM, 1.7, 10.0, x == 7.5)
	# The walkway itself: two painted edge lines with chevrons between them.
	var paint := _mat(WARM_PAINT, 0.55, 0.55)
	for z in [lane_z - 1.15, lane_z + 1.15]:
		_panel(Vector3(17.0, 0.02, 0.14), Vector3(6.5, 0.035, z), paint)
	var chevron := _mat(WARM_PAINT, 0.5, 0.85)
	var x: float = -1.0
	while x < 15.0:
		var v := _panel(Vector3(0.5, 0.02, 0.1), Vector3(x, 0.04, lane_z - 0.32), chevron)
		v.rotation.y = deg_to_rad(38.0)
		var v2 := _panel(Vector3(0.5, 0.02, 0.1), Vector3(x, 0.04, lane_z + 0.32), chevron)
		v2.rotation.y = deg_to_rad(-38.0)
		x += 1.6
	# Sconces on the south wall so the lane is lit from two directions and the
	# far end of the room reads warm from the middle walkway.
	var sconce := _mat(WARM, 0.4, 1.6)
	for sx in [3.0, 9.0, 15.0]:
		_panel(Vector3(0.7, 0.34, 0.12), Vector3(sx, 2.7, WALL_SOUTH - 0.28), sconce)
		_panel(Vector3(0.9, 0.08, 0.3), Vector3(sx, 2.5, WALL_SOUTH - 0.34), _mat(Color(0.2, 0.16, 0.12), 0.9))

# -------------------------------------------------------------------- cold side

## The risk: a tight, wet, unlit strip. Dark floor, cold drips, hazard mouths.
func _build_cold_alley() -> void:
	var wet := _mat(WET, 0.18)
	wet.metallic = 0.25
	_panel(Vector3(16.0, 0.02, PILLAR_NORTH - ROW_FACE - 0.35), Vector3(6.4, 0.032,
		(ROW_FACE + PILLAR_NORTH) * 0.5), wet)
	# One cold lamp on the floor, aimed at nothing: it only shows you the puddle.
	_lamp(Vector3(5.0, 0.7, (ROW_FACE + PILLAR_NORTH) * 0.5), COLD, 0.5, 5.0)
	# Water running down the pillar's north face.
	var drip := _mat(COLD, 0.25, 0.7)
	for i in 3:
		var dx := PILLAR_WEST + 0.35 + float(i) * 0.35
		_panel(Vector3(0.04, 3.1, 0.03), Vector3(dx, 1.6, PILLAR_NORTH - 0.02), drip)
	# A low drain channel so the floor reads as a working alley, not a corridor.
	_panel(Vector3(16.0, 0.03, 0.22), Vector3(6.4, 0.045, (ROW_FACE + PILLAR_NORTH) * 0.5 + 0.85),
		_mat(Color(0.03, 0.06, 0.07), 0.3))

## The pillar is the signpost: warm and painted on the pad side, cold and
## hazard-striped on the alley side. Same object, two meanings.
func _build_pillar_faces() -> void:
	var width := PILLAR_EAST - PILLAR_WEST
	var height := PILLAR_SOUTH - PILLAR_NORTH
	_panel(Vector3(width - 0.06, 3.9, 0.05), Vector3((PILLAR_WEST + PILLAR_EAST) * 0.5, 2.0,
		PILLAR_SOUTH + 0.03), _mat(Color(0.62, 0.44, 0.3), 0.85, 0.12))
	_panel(Vector3(width - 0.06, 3.9, 0.05), Vector3((PILLAR_WEST + PILLAR_EAST) * 0.5, 2.0,
		PILLAR_NORTH - 0.03), _mat(Color(0.1, 0.2, 0.21), 0.5))
	# Amber band at chest height on the pad side, hazard band at ankle height on
	# the alley side: the two "paint" languages sit on the same pillar.
	_panel(Vector3(width - 0.04, 0.16, 0.03), Vector3((PILLAR_WEST + PILLAR_EAST) * 0.5, 1.35,
		PILLAR_SOUTH + 0.06), _mat(WARM_PAINT, 0.5, 0.8))
	var x: float = PILLAR_WEST + 0.05
	var stripe := 0
	while x < PILLAR_EAST - 0.05:
		var band := _panel(Vector3(0.24, 0.42, 0.03), Vector3(x + 0.12, 0.3, PILLAR_NORTH - 0.06),
			_mat(HAZARD if stripe % 2 == 0 else HAZARD_DARK, 0.7))
		band.rotation.z = deg_to_rad(28.0)
		x += 0.24
		stripe += 1
	print("LANE  pillar split: alley %.2f m, sweep %.2f m" % [
		PILLAR_NORTH - ROW_FACE, WALL_SOUTH - PILLAR_SOUTH])

## Hazard chevrons painted on the floor at both mouths of the alley, pointing
## along it: "this way is the risk" without a single word.
func _build_mouth_markers() -> void:
	var z0 := ROW_FACE + 0.25
	var z1 := PILLAR_NORTH - 0.15
	for mouth in [-0.4, 10.2]:
		var stripe := 0
		var x: float = float(mouth)
		while x < mouth + 2.6:
			var tile := _panel(Vector3(0.4, 0.02, z1 - z0), Vector3(x + 0.2, 0.05, (z0 + z1) * 0.5),
				_mat(HAZARD if stripe % 2 == 0 else HAZARD_DARK, 0.75))
			tile.rotation.y = 0.0
			x += 0.4
			stripe += 1
	# The pillar's west face is what the middle walkway sees: warm band up high
	# (the pad side of the split) over a hazard band at the floor (the alley).
	var mid_z := (PILLAR_NORTH + PILLAR_SOUTH) * 0.5
	var deep := PILLAR_SOUTH - PILLAR_NORTH - 0.4
	_panel(Vector3(0.05, 0.8, deep), Vector3(PILLAR_WEST - 0.03, 2.75, mid_z),
		_mat(WARM_PAINT, 0.5, 0.7))
	_panel(Vector3(0.05, 0.42, deep), Vector3(PILLAR_WEST - 0.03, 0.32, mid_z),
		_mat(HAZARD, 0.7, 0.2))
	# A painted edge line along the alley side of the row, so the boundary reads
	# even when the room is dark.
	_panel(Vector3(16.0, 0.02, 0.1), Vector3(6.4, 0.04, z0), _mat(HAZARD, 0.6, 0.35))
