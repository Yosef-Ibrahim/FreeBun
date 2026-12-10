extends Node3D

## Adds the shared "dressed room" layer on top of the CSG blockout:
## ceiling, tiled floor, wall trim, lamp fixtures, crates/barrels/pipes
## and a glowing beacon over the extraction pad.
## Put one of these in every level scene and pick a `look`.

enum Look { STORAGE, COLD, VAULT, BOILER, ATTIC, PYRAMID }

@export var look: Look = Look.STORAGE
@export var room_size := Vector2(44, 34)
@export var wall_color := Color(0.56, 0.66, 0.62)
@export var floor_color := Color(0.32, 0.26, 0.21)
@export var prop_color := Color(0.78, 0.5, 0.24)
@export var accent_color := Color(0.25, 0.95, 0.45)
@export var lamp_color := Color(1.0, 0.86, 0.66)
@export var ceiling_height := 4.15
@export var add_ceiling := true

var _cache: Dictionary = {}

const CRATE_SPOTS := [
	Vector3(-20.5, 0, 12.5), Vector3(-20.5, 0, 6.0), Vector3(-20.5, 0, -6.5),
	Vector3(-20.5, 0, -15.5), Vector3(20.5, 0, 12.5), Vector3(20.5, 0, 6.0),
	Vector3(20.5, 0, -6.5), Vector3(20.5, 0, -15.5), Vector3(-8, 0, -16.2),
	Vector3(4, 0, -16.2), Vector3(11, 0, -16.2), Vector3(-16, 0, -16.2),
	Vector3(-19, 0, 15.4), Vector3(19, 0, 15.4),
]

const LAMP_SPOTS := [
	Vector3(0, 3.3, 11), Vector3(0, 3.3, 1), Vector3(-13, 3.3, -10),
	Vector3(13, 3.3, -10),
]

func _ready() -> void:
	if add_ceiling:
		_build_ceiling()
	_build_floor_tiles()
	_build_wall_trim()
	_build_lamps()
	_build_crates()
	_build_look_extras()
	_build_pad_beacon()

func _mat(color: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), rough, emit]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	_cache[key] = mat
	return mat

func _add_mesh(mesh: Mesh, color: Color, pos: Vector3, rough := 0.9,
		rot := Vector3.ZERO, scl := Vector3.ONE, emit := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color, rough, emit)
	node.position = pos
	node.rotation = rot
	node.scale = scl
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

func _cyl(top: float, bottom: float, height: float, segments := 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	return m

func _build_ceiling() -> void:
	var ceil_color := wall_color.darkened(0.55)
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(room_size.x, 0.3, room_size.y)
	node.mesh = mesh
	node.material_override = _mat(ceil_color, 0.95)
	node.position = Vector3(0, ceiling_height + 0.15, 0)
	add_child(node)
	# steel beams under the ceiling
	var beam_color := wall_color.darkened(0.35)
	var beams_z := maxi(5, int(round(room_size.y / 6.8)) + 1)
	for i in beams_z:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(room_size.x, 0.22, 0.35)
		beam.mesh = bm
		beam.material_override = _mat(beam_color, 0.8)
		var z := -room_size.y * 0.5 + room_size.y * float(i) / float(beams_z - 1)
		beam.position = Vector3(0, ceiling_height - 0.12, z)
		add_child(beam)
	var beams_x := maxi(3, int(round(room_size.x / 8.8)))
	for i in beams_x:
		var beam2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.3, 0.2, room_size.y)
		beam2.mesh = bm2
		beam2.material_override = _mat(beam_color, 0.8)
		var x := -room_size.x * 0.5 + room_size.x * float(i + 1) / float(beams_x + 1)
		beam2.position = Vector3(x, ceiling_height - 0.25, 0)
		add_child(beam2)

func _build_floor_tiles() -> void:
	var cols := maxi(8, int(round(room_size.x / 5.5)))
	var rows := maxi(6, int(round(room_size.y / 5.7)))
	var tile_w := room_size.x / cols
	var tile_d := room_size.y / rows
	var light := floor_color.lightened(0.06)
	var dark := floor_color.darkened(0.1)
	for c in cols:
		for r in rows:
			var pos := Vector3(-room_size.x * 0.5 + tile_w * (c + 0.5), 0.012,
				-room_size.y * 0.5 + tile_d * (r + 0.5))
			var color: Color = light if (c + r) % 2 == 0 else dark
			_add_mesh(_box(Vector3(tile_w - 0.12, 0.02, tile_d - 0.12)), color, pos, 0.98)

func _build_wall_trim() -> void:
	var trim := wall_color.lightened(0.18)
	var dark := wall_color.darkened(0.4)
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	var lx := room_size.x - 0.4
	var lz := room_size.y - 0.4
	# skirting and a top rail on the outer walls
	_add_mesh(_box(Vector3(lx, 0.22, 0.16)), dark, Vector3(0, 0.12, -half_z + 0.32), 0.85)
	_add_mesh(_box(Vector3(lx, 0.22, 0.16)), dark, Vector3(0, 0.12, half_z - 0.32), 0.85)
	_add_mesh(_box(Vector3(0.16, 0.22, lz)), dark, Vector3(-half_x + 0.32, 0.12, 0), 0.85)
	_add_mesh(_box(Vector3(0.16, 0.22, lz)), dark, Vector3(half_x - 0.32, 0.12, 0), 0.85)
	_add_mesh(_box(Vector3(lx, 0.2, 0.14)), trim, Vector3(0, 3.55, -half_z + 0.3), 0.8)
	_add_mesh(_box(Vector3(lx, 0.2, 0.14)), trim, Vector3(0, 3.55, half_z - 0.3), 0.8)
	_add_mesh(_box(Vector3(0.14, 0.2, lz)), trim, Vector3(-half_x + 0.3, 3.55, 0), 0.8)
	_add_mesh(_box(Vector3(0.14, 0.2, lz)), trim, Vector3(half_x - 0.3, 3.55, 0), 0.8)
	# room number plates by the doors
	_add_mesh(_box(Vector3(1.1, 0.5, 0.06)), accent_color.darkened(0.3),
		Vector3(-13, 3.1, 7.28), 0.6, Vector3.ZERO, Vector3.ONE, 0.6)
	_add_mesh(_box(Vector3(1.1, 0.5, 0.06)), accent_color.darkened(0.3),
		Vector3(13, 3.1, 7.28), 0.6, Vector3.ZERO, Vector3.ONE, 0.6)

func _build_lamps() -> void:
	var shade := wall_color.darkened(0.5)
	for spot in LAMP_SPOTS:
		var cord := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = ceiling_height - spot.y - 0.25
		cm.radial_segments = 6
		cord.mesh = cm
		cord.material_override = _mat(shade, 0.8)
		cord.position = spot + Vector3(0, (ceiling_height - spot.y + 0.25) * 0.5, 0)
		add_child(cord)
		_add_mesh(_cyl(0.32, 0.12, 0.24, 12), shade,
			spot + Vector3(0, 0.12, 0), 0.7)
		_add_mesh(_cyl(0.26, 0.26, 0.05, 12), lamp_color,
			spot + Vector3(0, -0.02, 0), 0.3, Vector3.ZERO, Vector3.ONE, 2.4)

func _build_crates() -> void:
	var spots: Array = CRATE_SPOTS.duplicate()
	if room_size.x > 46.0:
		var half_x := room_size.x * 0.5
		var half_z := room_size.y * 0.5
		for z in [-half_z + 2.0, -half_z * 0.25, half_z * 0.35, half_z - 2.0]:
			spots.append(Vector3(-half_x + 1.7, 0, z))
			spots.append(Vector3(half_x - 1.7, 0, z))
		for x in [-half_x * 0.45, half_x * 0.45]:
			spots.append(Vector3(x, 0, -half_z + 1.7))
	for i in spots.size():
		var spot: Vector3 = spots[i]
		var size := 1.1 + float(i % 3) * 0.15
		_crate(spot, size, float(i) * 0.7)
		if i % 4 == 0:
			_crate(spot + Vector3(0.15, size, 0.1), size * 0.7, float(i) * 1.3)
		if i % 5 == 2:
			_barrel(spot + Vector3(-1.3, 0, 0.4), prop_color.darkened(0.25))

func _crate(spot: Vector3, size: float, rot: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = spot + Vector3(0, size * 0.5, 0)
	body.rotation.y = rot
	add_child(body)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	mesh.mesh = bm
	mesh.material_override = _mat(prop_color, 0.92)
	body.add_child(mesh)
	var strap := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(size * 1.02, size * 0.09, size * 1.02)
	strap.mesh = sm
	strap.position.y = size * 0.16
	strap.material_override = _mat(prop_color.darkened(0.45), 0.9)
	body.add_child(strap)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * size
	shape.shape = bs
	body.add_child(shape)

func _barrel(spot: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = spot
	add_child(body)
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.34
	cm.height = 0.95
	cm.radial_segments = 14
	mesh.mesh = cm
	mesh.position.y = 0.48
	mesh.material_override = _mat(color, 0.75)
	body.add_child(mesh)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.36
	rm.bottom_radius = 0.36
	rm.height = 0.08
	rm.radial_segments = 14
	ring.mesh = rm
	ring.position.y = 0.72
	ring.material_override = _mat(color.darkened(0.4), 0.6)
	body.add_child(ring)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.34
	cs.height = 0.95
	shape.shape = cs
	shape.position.y = 0.48
	body.add_child(shape)

func _build_look_extras() -> void:
	match look:
		Look.STORAGE:
			_build_rugs()
		Look.COLD:
			_build_ice()
		Look.VAULT:
			_build_gold()
		Look.BOILER:
			_build_pipes()
		Look.ATTIC:
			_build_toys()
		Look.PYRAMID:
			_build_pyramid()

func _build_rugs() -> void:
	var rug := prop_color.darkened(0.5)
	_add_mesh(_box(Vector3(6, 0.02, 4)), rug, Vector3(-9, 0.03, 10.5), 0.98)
	_add_mesh(_box(Vector3(5, 0.02, 3.4)), rug, Vector3(10, 0.03, 1.5), 0.98)

func _build_ice() -> void:
	for spot in [Vector3(-19.4, 0, 3.0), Vector3(19.4, 0, 0.0), Vector3(6, 0, -15.2)]:
		_add_mesh(_box(Vector3(1.4, 1.0, 1.4)), Color(0.62, 0.85, 0.95),
			spot + Vector3(0, 0.5, 0), 0.15)
		_add_mesh(_box(Vector3(0.9, 0.7, 0.9)), Color(0.7, 0.9, 1.0),
			spot + Vector3(0.4, 1.35, -0.2), 0.12)

func _build_gold() -> void:
	for spot in [Vector3(-19.6, 0, -1.5), Vector3(19.6, 0, 2.5), Vector3(-3, 0, -15.4)]:
		_add_mesh(_box(Vector3(1.0, 0.5, 0.7)), Color(1.0, 0.82, 0.3),
			spot + Vector3(0, 0.25, 0), 0.35, Vector3.ZERO, Vector3.ONE, 0.35)
		_add_mesh(_box(Vector3(0.8, 0.2, 0.5)), Color(1.0, 0.88, 0.45),
			spot + Vector3(0.1, 0.6, 0.05), 0.3, Vector3(0, 0.2, 0), Vector3.ONE, 0.3)

func _build_pipes() -> void:
	var pipe := Color(0.62, 0.36, 0.28)
	var metal := Color(0.5, 0.52, 0.55)
	# long pipes running along the west and east walls
	_add_mesh(_cyl(0.18, 0.18, 32.0, 10), pipe, Vector3(-21.0, 3.2, 0),
		0.6, Vector3(PI * 0.5, 0, 0))
	_add_mesh(_cyl(0.13, 0.13, 32.0, 10), metal, Vector3(21.0, 3.3, 0),
		0.5, Vector3(PI * 0.5, 0, 0))
	# vertical risers on the west wall
	for z in [-9.0, 4.0, 12.0]:
		_add_mesh(_cyl(0.14, 0.14, 2.9, 10), pipe, Vector3(-21.0, 1.75, z), 0.6)
		_add_mesh(_cyl(0.22, 0.22, 0.12, 10), metal, Vector3(-21.0, 2.6, z), 0.5)
	# boiler tanks
	for spot in [Vector3(-12, 0, 12), Vector3(12, 0, -4)]:
		_add_mesh(_cyl(0.7, 0.7, 2.6, 16), metal, spot + Vector3(0, 1.3, 0), 0.7)
		_add_mesh(_cyl(0.72, 0.72, 0.18, 16), Color(0.85, 0.55, 0.3),
			spot + Vector3(0, 2.2, 0), 0.6)
		_add_mesh(_cyl(0.08, 0.08, 2.8, 8), pipe, spot + Vector3(0, 1.4, 0.75), 0.7)

func _build_toys() -> void:
	var colors := [Color(0.95, 0.45, 0.45), Color(0.45, 0.75, 0.95),
		Color(0.95, 0.85, 0.4), Color(0.55, 0.85, 0.5)]
	var pad_pos := Vector3.ZERO
	var zones := get_tree().get_nodes_in_group("extraction")
	if not zones.is_empty():
		pad_pos = (zones[0] as Node3D).global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	for i in 16:
		var c: Color = colors[i % colors.size()]
		var p := Vector3(rng.randf_range(-19.0, 19.0), 0.3, rng.randf_range(-15.0, 14.0))
		if p.distance_to(pad_pos) < 4.5 or (absf(p.x) < 3.0 and p.z > 7.0):
			continue
		_add_mesh(_box(Vector3.ONE * rng.randf_range(0.4, 0.8)), c,
			p, 0.7, Vector3(0, rng.randf() * TAU, 0))
	# fairy lights
	for i in 10:
		var t := float(i) / 10.0
		var p := Vector3(-20.0 + t * 40.0, 3.4 + sin(t * PI) * 0.5, -11.0)
		_add_mesh(_sphere(0.09), Color(1.0, 0.9, 0.6), p, 0.3, Vector3.ZERO, Vector3.ONE, 2.0)
	_add_mesh(_sphere(0.15), Color(1.0, 0.9, 0.65), Vector3(-6, 2.6, 5), 0.3,
		Vector3.ZERO, Vector3.ONE, 3.0)

func _build_pyramid() -> void:
	var sand := wall_color.lightened(0.08)
	var gold := Color(1.0, 0.8, 0.3)
	var glyph := Color(0.28, 0.86, 0.7)
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 606060
	# Sand drifts in the corners
	for i in 10:
		var p := Vector3(rng.randf_range(-half_x + 2.0, half_x - 2.0), 0.02,
			rng.randf_range(-half_z + 2.0, half_z - 2.0))
		_add_mesh(_sphere(rng.randf_range(0.5, 1.3)), sand.darkened(0.05),
			p, 1.0, Vector3.ZERO, Vector3(1.6, 0.12, 1.2))
	# Corner obelisks with glowing bands
	for corner in [Vector3(-half_x + 2.0, 0, -half_z + 2.0),
			Vector3(half_x - 2.0, 0, -half_z + 2.0),
			Vector3(-half_x + 2.0, 0, half_z - 2.0),
			Vector3(half_x - 2.0, 0, half_z - 2.0)]:
		_add_mesh(_cyl(0.14, 0.42, 3.4, 4), sand.lightened(0.05),
			corner + Vector3(0, 1.7, 0), 0.85, Vector3(0, PI * 0.25, 0))
		_add_mesh(_cyl(0.1, 0.18, 0.28, 4), gold,
			corner + Vector3(0, 3.45, 0), 0.35, Vector3(0, PI * 0.25, 0))
		for i in 3:
			_add_mesh(_box(Vector3(0.34, 0.06, 0.34)), glyph,
				corner + Vector3(0, 0.9 + i * 0.7, 0), 0.4,
				Vector3(0, PI * 0.25, 0), Vector3.ONE, 0.8)
	# Glyph friezes on the long walls
	for x in range(-5, 6):
		if x == 0:
			continue
		var px := float(x) * 5.0
		if absf(px) > half_x - 3.0:
			continue
		for side in [-1.0, 1.0]:
			_add_mesh(_box(Vector3(1.6, 0.5, 0.08)), glyph,
				Vector3(px, 2.6, side * (half_z - 0.32)), 0.5,
				Vector3.ZERO, Vector3.ONE, 0.7)
	# Braziers and sarcophagus
	for p in [Vector3(-half_x + 3.5, 0, -4.0), Vector3(half_x - 3.5, 0, -4.0),
			Vector3(-half_x + 3.5, 0, 4.0), Vector3(half_x - 3.5, 0, 4.0),
			Vector3(0, 0, half_z - 5.0),
			Vector3(14.5, 0, -9.5), Vector3(25.5, 0, -9.5)]:
		_brazier(p)
	var sac := Vector3(-half_x + 2.2, 0, half_z - 5.0)
	_add_mesh(_box(Vector3(1.1, 0.55, 2.2)), sand.darkened(0.15), sac + Vector3(0, 0.28, 0), 0.9)
	_add_mesh(_box(Vector3(1.2, 0.16, 2.3)), gold.darkened(0.15), sac + Vector3(0, 0.63, 0), 0.45)
	_add_mesh(_sphere(0.28), gold, sac + Vector3(0, 0.85, -0.9),
		0.4, Vector3.ZERO, Vector3(1.0, 0.8, 0.6))

func _brazier(spot: Vector3) -> void:
	_add_mesh(_cyl(0.34, 0.2, 0.9, 10), Color(0.3, 0.26, 0.22),
		spot + Vector3(0, 0.45, 0), 0.8)
	_add_mesh(_cyl(0.4, 0.34, 0.12, 10), Color(0.85, 0.62, 0.26),
		spot + Vector3(0, 0.92, 0), 0.5)
	_add_mesh(_sphere(0.18), Color(1.0, 0.62, 0.2),
		spot + Vector3(0, 1.08, 0), 0.3, Vector3.ZERO, Vector3(1, 1.4, 1), 2.5)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.32)
	light.light_energy = 1.4
	light.omni_range = 10.0
	light.position = spot + Vector3(0, 1.4, 0)
	add_child(light)

func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 10
	m.rings = 5
	return m

func _build_pad_beacon() -> void:
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.is_empty():
		return
	var pad := zones[0] as Node3D
	if pad == null:
		return
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.5
	cm.bottom_radius = 2.4
	cm.height = 3.4
	cm.radial_segments = 20
	cm.cap_top = false
	beam.mesh = cm
	beam.position = Vector3(0, 1.7, 0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.09)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(beam)
	# corner posts of the pad
	for corner in [Vector3(-2.8, 0, -2.8), Vector3(2.8, 0, -2.8),
			Vector3(-2.8, 0, 2.8), Vector3(2.8, 0, 2.8)]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.16, 0.7, 0.16)
		post.mesh = pm
		post.material_override = _mat(Color(0.3, 0.5, 0.38), 0.6)
		post.position = corner + Vector3(0, 0.35, 0)
		pad.add_child(post)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.3
	tm.outer_radius = 2.45
	tm.rings = 20
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _mat(accent_color, 0.3, 2.0)
	ring.position = Vector3(0, 2.9, 0)
	pad.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = accent_color
	light.light_energy = 1.1
	light.omni_range = 9.0
	light.position = Vector3(0, 2.0, 0)
	pad.add_child(light)
