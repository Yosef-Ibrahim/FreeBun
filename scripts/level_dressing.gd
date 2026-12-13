extends Node3D

## Adds the shared "dressed room" layer on top of the CSG blockout:
## ceiling, tiled floor, wall trim, lamp fixtures, crates/barrels/pipes
## and a glowing beacon over the extraction pad.
## Put one of these in every level scene and pick a `look`.

enum Look { STORAGE, COLD, VAULT, BOILER, ATTIC, PYRAMID }

@export var look: Look = Look.STORAGE

## Map props go under this node while `_build_map_details()` runs, so a test can
## find them and only them.
var _decor_root: Node3D = null
@export var room_size := Vector2(44, 34)
@export var wall_color := Color(0.56, 0.66, 0.62)
@export var floor_color := Color(0.32, 0.26, 0.21)
@export var prop_color := Color(0.78, 0.5, 0.24)
@export var accent_color := Color(0.25, 0.95, 0.45)
@export var lamp_color := Color(1.0, 0.86, 0.66)
@export var ceiling_height := 4.15
@export var add_ceiling := true

var _cache: Dictionary = {}

## uv is metres per texture repeat: a bigger value paints the pattern smaller.
const SURFACE_STYLES := {
	"wall": {"seed": 11, "freq": 0.05, "contrast": 0.20, "normal": 0.9, "uv": 1.9},
	"floor": {"seed": 23, "freq": 0.085, "contrast": 0.22, "normal": 1.2, "uv": 2.6},
	"wood": {"seed": 37, "freq": 0.03, "contrast": 0.30, "normal": 1.6, "uv": 0.9},
	"metal": {"seed": 51, "freq": 0.12, "contrast": 0.14, "normal": 0.7, "uv": 1.5},
}

const CRATE_SPOTS := [
	Vector3(-20.5, 0, 12.5), Vector3(-20.5, 0, 6.0), Vector3(-20.5, 0, -6.5),
	Vector3(-20.5, 0, -15.5), Vector3(20.5, 0, 12.5), Vector3(20.5, 0, 6.0),
	Vector3(20.5, 0, -6.5), Vector3(20.5, 0, -15.5), Vector3(-8, 0, -16.2),
	Vector3(4, 0, -16.2), Vector3(11, 0, -16.2), Vector3(-16, 0, -16.2),
	Vector3(-19, 0, 15.4), Vector3(19, 0, 15.4),
]

const LAMP_SPOTS := [
	Vector3(0, 3.3, 11), Vector3(0, 3.3, 1), Vector3(-13, 3.3, -10),
	Vector3(13, 3.3, -10), Vector3(-13, 3.3, 2), Vector3(13, 3.3, 2),
	Vector3(0, 3.3, -13),
]

## Doorways from NavRoute: [x, z, opening along X].
const DOORWAYS := [
	[-13.0, 7.0, true], [0.0, 7.0, true], [13.0, 7.0, true],
	[-13.0, -3.0, true], [0.0, -3.0, true], [13.0, -3.0, true],
	[0.0, -10.0, false],
]

func _ready() -> void:
	_apply_surface_materials()
	_tune_environment()
	if add_ceiling:
		_build_ceiling()
	_build_floor_tiles()
	_build_wall_trim()
	_build_lamps()
	_build_crates()
	_build_look_extras()
	_build_wall_details()
	_build_big_props()
	_build_clutter()
	_build_extra_details()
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
		rot := Vector3.ZERO, scl := Vector3.ONE, emit := 0.0,
		style := "") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if style == "":
		node.material_override = _mat(color, rough, emit)
	else:
		node.material_override = _surface_mat(color, style, rough, emit)
	node.position = pos
	node.rotation = rot
	node.scale = scl
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _decor_root != null:
		_decor_root.add_child(node)
	else:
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

## Albedo pattern per surface. Two noise layers (fine grain + large stains) plus
## style shapes: planks and grain for wood, brush marks for metal, soft streaks
## for plaster. One flat noise field read like sandpaper on every wall, which is
## what made the rooms look cheap.
func _noise_tex(style: String) -> ImageTexture:
	var key := "alb|" + style
	if _cache.has(key):
		return _cache[key]
	var st: Dictionary = SURFACE_STYLES[style]
	var size := 256
	var contrast := float(st.contrast)
	var grain := FastNoiseLite.new()
	grain.seed = int(st.seed)
	grain.frequency = float(st.freq) * 0.3
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX
	grain.fractal_octaves = 5
	grain.fractal_gain = 0.5
	var stain := FastNoiseLite.new()
	stain.seed = int(st.seed) + 31
	stain.frequency = maxf(float(st.freq) * 0.085, 0.005)
	stain.noise_type = FastNoiseLite.TYPE_SIMPLEX
	stain.fractal_octaves = 3
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var fx := float(x)
			var fy := float(y)
			var g := grain.get_noise_2d(fx, fy)
			var b := stain.get_noise_2d(fx, fy)
			var v := 0.5
			match style:
				"wood":
					var band := fposmod(fy + g * 6.0, 32.0)
					var seam := 1.0 if band < 2.0 else 0.0
					v = 0.54 + sin(band * 0.42) * 0.05 + sin(fy * 1.7 + g * 5.0) * 0.035
					v += g * 0.07 + b * 0.08 - seam * 0.2
				"metal":
					v = 0.5 + b * 0.1 + sin(fy * 0.22) * 0.045 + sin(fy * 2.1) * 0.012 + g * 0.03
					if b > 0.42:
						v -= 0.03
				"floor":
					v = 0.5 + g * 0.07 + b * 0.1 + sin(fx * 0.05) * 0.01
				_:
					# plaster: mostly level, faint damp patches, thin vertical streaks
					v = 0.52 + g * 0.10 + b * 0.03
					v += sin(fx * 0.045 + b * 3.0) * 0.012 + sin(fy * 0.03) * 0.008
			img.set_pixel(x, y, Color(clampf(v, 0.0, 1.0), clampf(v, 0.0, 1.0), clampf(v, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

func _normal_tex(style: String) -> ImageTexture:
	var key := "nrm|" + style
	if _cache.has(key):
		return _cache[key]
	var st: Dictionary = SURFACE_STYLES[style]
	var size := 96
	var n := FastNoiseLite.new()
	n.seed = int(st.seed) + 7
	n.frequency = float(st.freq) * 5.0
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var strength := float(st.normal)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var h := n.get_noise_2d(float(x), float(y))
			var hr := n.get_noise_2d(float(x) + 1.0, float(y))
			var hd := n.get_noise_2d(float(x), float(y) + 1.0)
			var nx := clampf((h - hr) * strength * 20.0 + 0.5, 0.0, 1.0)
			var ny := clampf((h - hd) * strength * 20.0 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(nx, ny, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

func _surface_mat(color: Color, style: String, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var key := "surf|%s|%s|%.2f|%.2f" % [color.to_html(), style, rough, emit]
	if _cache.has(key):
		return _cache[key]
	var st: Dictionary = SURFACE_STYLES.get(style, SURFACE_STYLES["wall"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.albedo_texture = _noise_tex(style)
	mat.uv1_triplanar = true
	var uv := float(st.uv)
	mat.uv1_scale = Vector3(uv, uv, uv)
	mat.normal_enabled = true
	mat.normal_texture = _normal_tex(style)
	mat.normal_scale = clampf(float(st.normal) * 0.16, 0.05, 1.0)
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	_cache[key] = mat
	return mat

func _apply_surface_materials() -> void:
	var level := get_parent()
	if level == null:
		return
	for node in level.find_children("*", "CSGBox3D", true, false):
		var csg := node as CSGBox3D
		if csg == null:
			continue
		var base := Color(0.5, 0.5, 0.5)
		if csg.material is StandardMaterial3D:
			base = (csg.material as StandardMaterial3D).albedo_color
		var style := "wall"
		var lname := String(csg.name).to_lower()
		if lname.contains("floor"):
			style = "floor"
		elif lname.contains("crate"):
			style = "wood"
		csg.material = _surface_mat(base, style, 0.92)

func _tune_environment() -> void:
	var level := get_parent()
	if level == null:
		return
	for child in level.get_children():
		if child is WorldEnvironment:
			var env := (child as WorldEnvironment).environment
			if env == null:
				env = Environment.new()
				(child as WorldEnvironment).environment = env
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.tonemap_exposure = 1.12
			env.ambient_light_energy = maxf(env.ambient_light_energy, 1.35)
			env.glow_enabled = true
			env.glow_intensity = 0.32
			env.glow_strength = 1.0
			env.glow_bloom = 0.04
			env.glow_hdr_threshold = 1.15
			env.adjustment_enabled = true
			env.adjustment_contrast = 1.07
			env.adjustment_saturation = 1.05
			return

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
			_add_mesh(_box(Vector3(tile_w - 0.12, 0.02, tile_d - 0.12)), color, pos, 0.98,
				Vector3.ZERO, Vector3.ONE, 0.0, "floor")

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
	for index in LAMP_SPOTS.size():
		var spot: Vector3 = LAMP_SPOTS[index]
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
		var light := OmniLight3D.new()
		light.light_color = lamp_color
		light.light_energy = 1.6
		light.omni_range = 11.0
		light.omni_attenuation = 1.2
		# Only the two centre lamps cast shadows: enough contact shadow for the
		# rooms without paying for seven shadow maps on the compatibility renderer.
		light.shadow_enabled = index < 2
		light.shadow_bias = 0.05
		light.position = spot + Vector3(0, -0.15, 0)
		add_child(light)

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
	mesh.material_override = _surface_mat(prop_color, "wood", 0.92)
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
	mesh.material_override = _surface_mat(color, "metal", 0.75)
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

func _pad_position() -> Vector3:
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.is_empty():
		return Vector3(9999, 0, 9999)
	var pad := zones[0] as Node3D
	return pad.global_position if pad != null else Vector3(9999, 0, 9999)

func _build_wall_details() -> void:
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	_poster(Vector3(-15.0, 2.5, -half_z + 0.34), 0.0, 1.2, 0.9)
	_poster(Vector3(16.5, 2.3, half_z - 0.34), PI, 1.0, 0.8)
	_poster(Vector3(-half_x + 0.34, 2.4, -6.0), PI * 0.5, 1.1, 0.85)
	_poster(Vector3(half_x - 0.34, 2.6, 4.0), -PI * 0.5, 1.2, 0.95)
	_sconce(Vector3(-half_x + 0.7, 2.5, -half_z * 0.65), 0.0)
	_sconce(Vector3(half_x - 0.7, 2.5, half_z * 0.65), PI)
	_sconce(Vector3(5.5, 2.5, half_z - 0.7), -PI * 0.5)
	_sconce(Vector3(-5.5, 2.5, -half_z + 0.7), PI * 0.5)
	# ceiling conduits over the walkways
	var conduit := Color(0.34, 0.33, 0.31)
	for z in [-9.0, 4.5]:
		_add_mesh(_cyl(0.07, 0.07, room_size.x - 5.0, 8), conduit,
			Vector3(0, ceiling_height - 0.48, z), 0.6, Vector3(0, 0, PI * 0.5),
			Vector3.ONE, 0.0, "metal")

func _poster(pos: Vector3, rot_y: float, w: float, h: float) -> void:
	var frame := prop_color.darkened(0.45)
	var panel := Color(0.82, 0.78, 0.66)
	var accent := accent_color.lerp(Color.WHITE, 0.25)
	_add_mesh(_box(Vector3(w + 0.12, h + 0.12, 0.05)), frame, pos, 0.8,
		Vector3(0, rot_y, 0), Vector3.ONE, 0.0, "wood")
	_add_mesh(_box(Vector3(w, h * 0.55, 0.06)), panel,
		pos + Vector3(0, h * 0.12, 0), 0.95, Vector3(0, rot_y, 0))
	_add_mesh(_box(Vector3(w * 0.7, h * 0.12, 0.065)), accent,
		pos + Vector3(0, h * 0.3, 0), 0.7, Vector3(0, rot_y, 0))
	_add_mesh(_box(Vector3(w * 0.5, h * 0.08, 0.065)), accent.darkened(0.3),
		pos + Vector3(0, h * 0.08, 0), 0.7, Vector3(0, rot_y, 0))

func _sconce(pos: Vector3, rot_y: float) -> void:
	var metal := Color(0.4, 0.38, 0.33)
	_add_mesh(_box(Vector3(0.14, 0.5, 0.06)), metal, pos, 0.6,
		Vector3(0, rot_y, 0), Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.16, 0.09, 0.22, 10), metal.darkened(0.15),
		pos + Vector3(0, -0.3, 0), 0.5)
	_add_mesh(_sphere(0.11), lamp_color, pos + Vector3(0, -0.26, 0), 0.35,
		Vector3.ZERO, Vector3.ONE, 1.8)

func _build_big_props() -> void:
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	_shelf_unit(Vector3(-half_x + 0.55, 0, -half_z * 0.55), 1.0)
	_shelf_unit(Vector3(half_x - 0.55, 0, half_z * 0.55), -1.0)
	match look:
		Look.STORAGE:
			_workbench(Vector3(-8.0, 0, 13.8))
			_generator(Vector3(14.0, 0, 12.0))
		Look.COLD:
			_freezer(Vector3(-half_x + 2.0, 0, -2.0))
			_freezer(Vector3(half_x - 2.0, 0, -2.0))
		Look.VAULT:
			_vault_door(Vector3(0, 0, -half_z + 0.45))
			_workbench(Vector3(half_x - 3.0, 0, half_z * 0.35 - 2.0))
		Look.BOILER:
			_generator(Vector3(half_x - 3.2, 0, half_z - 4.0))
			_workbench(Vector3(-half_x + 2.5, 0, 10.0))
		Look.ATTIC:
			_toy_chest(Vector3(half_x - 2.2, 0, -half_z + 3.4))
			_toy_chest(Vector3(-half_x + 2.2, 0, 1.0))
		Look.PYRAMID:
			_relief(Vector3(half_x - 0.5, 0, 6.0), -PI * 0.5)
			_relief(Vector3(-half_x + 0.5, 0, 14.0), PI * 0.5)

func _shelf_unit(base: Vector3, side: float) -> void:
	var wood := prop_color.darkened(0.35)
	var metal := Color(0.45, 0.44, 0.42)
	var depth := 0.55
	var length := 3.2
	var height := 2.4
	for sz in [-1.0, 1.0]:
		_add_mesh(_box(Vector3(depth, height, 0.08)), metal,
			base + Vector3(0, height * 0.5, sz * length * 0.5), 0.7,
			Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	for level_i in 4:
		var y := 0.35 + level_i * 0.62
		_add_mesh(_box(Vector3(depth, 0.06, length)), wood,
			base + Vector3(0, y, 0), 0.85, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	_add_mesh(_box(Vector3(0.06, height, length)), wood.darkened(0.15),
		base + Vector3(-side * depth * 0.35, height * 0.5, 0), 0.9,
		Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(base.x) * 10.0 + absf(base.z)) + 31
	for level_i in 3:
		var y := 0.35 + level_i * 0.62
		for i in 3:
			if rng.randf() < 0.3:
				continue
			var bsize := Vector3(0.4, rng.randf_range(0.22, 0.4), rng.randf_range(0.3, 0.55))
			var c := prop_color.lightened(rng.randf_range(0.0, 0.2))
			_add_mesh(_box(bsize), c,
				base + Vector3(side * rng.randf_range(-0.05, 0.1), y + 0.03 + bsize.y * 0.5,
				-length * 0.4 + i * 1.2), 0.9, Vector3.ZERO, Vector3.ONE, 0.0, "wood")

func _workbench(pos: Vector3) -> void:
	var wood := prop_color.darkened(0.25)
	var metal := Color(0.35, 0.36, 0.4)
	_add_mesh(_box(Vector3(2.4, 0.1, 0.9)), wood, pos + Vector3(0, 0.95, 0),
		0.85, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_mesh(_box(Vector3(0.1, 0.9, 0.1)), wood.darkened(0.2),
				pos + Vector3(sx * 1.05, 0.45, sz * 0.35), 0.9,
				Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	_add_mesh(_box(Vector3(0.3, 0.25, 0.3)), metal, pos + Vector3(0.8, 1.12, 0),
		0.4, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(0.5, 0.22, 0.3)), Color(0.6, 0.2, 0.15),
		pos + Vector3(-0.6, 1.11, 0.1), 0.6, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	# pegboard on the back
	_add_mesh(_box(Vector3(2.2, 1.0, 0.05)), wood.lightened(0.2),
		pos + Vector3(0, 1.75, 0.42), 0.95, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	for i in 4:
		_add_mesh(_box(Vector3(0.05, 0.32, 0.05)), metal,
			pos + Vector3(-0.75 + i * 0.5, 1.62, 0.46), 0.55,
			Vector3(0, 0, 0.08 * (i - 1.5)), Vector3.ONE, 0.0, "metal")

func _generator(pos: Vector3) -> void:
	var metal := Color(0.42, 0.44, 0.48)
	_add_mesh(_box(Vector3(2.2, 1.2, 1.0)), Color(0.45, 0.33, 0.18),
		pos + Vector3(0, 0.6, 0), 0.7, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(2.0, 0.1, 0.9)), metal, pos + Vector3(0, 1.24, 0),
		0.5, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	for x in [-0.7, 0.0, 0.7]:
		_add_mesh(_box(Vector3(0.08, 0.5, 0.08)), metal.lightened(0.1),
			pos + Vector3(x, 1.02, 0.54), 0.5, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.1, 0.1, 1.4, 8), metal, pos + Vector3(0.8, 1.9, 0),
		0.5, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.14, 0.12, 0.16, 8), Color(0.75, 0.4, 0.2),
		pos + Vector3(0.8, 2.6, 0), 0.5)

func _freezer(pos: Vector3) -> void:
	var steel := Color(0.62, 0.72, 0.78)
	_add_mesh(_box(Vector3(1.8, 2.2, 0.8)), steel, pos + Vector3(0, 1.1, 0),
		0.35, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(1.7, 0.06, 0.06)), steel.darkened(0.35),
		pos + Vector3(0, 1.2, 0.42), 0.5, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.04, 0.04, 0.7, 8), steel.darkened(0.5),
		pos + Vector3(0.55, 1.1, 0.45), 0.4, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(0.5, 0.18, 0.04)), Color(0.35, 0.55, 0.7),
		pos + Vector3(-0.2, 1.85, 0.41), 0.5, Vector3.ZERO, Vector3.ONE, 0.6)

func _vault_door(pos: Vector3) -> void:
	var metal := Color(0.42, 0.45, 0.5)
	_add_mesh(_cyl(1.5, 1.5, 0.3, 24), metal, pos + Vector3(0, 2.0, 0),
		0.35, Vector3(PI * 0.5, 0, 0), Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.95, 0.95, 0.34, 20), metal.darkened(0.2),
		pos + Vector3(0, 2.0, 0), 0.3, Vector3(PI * 0.5, 0, 0),
		Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(1.6, 0.08, 0.1)), metal.lightened(0.2),
		pos + Vector3(0, 2.0, 0.18), 0.4, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_box(Vector3(0.08, 1.6, 0.1)), metal.lightened(0.2),
		pos + Vector3(0, 2.0, 0.18), 0.4, Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_sphere(0.16), Color(1.0, 0.82, 0.3), pos + Vector3(0, 2.0, 0.22),
		0.3, Vector3.ZERO, Vector3.ONE, 0.8)
	for i in 8:
		var a := float(i) * TAU / 8.0
		_add_mesh(_cyl(0.05, 0.05, 0.08, 6), metal.lightened(0.3),
			pos + Vector3(cos(a) * 1.25, 2.0 + sin(a) * 1.25, 0.17), 0.4,
			Vector3(PI * 0.5, 0, 0), Vector3.ONE, 0.0, "metal")

func _toy_chest(pos: Vector3) -> void:
	var wood := Color(0.55, 0.35, 0.22)
	_add_mesh(_box(Vector3(1.5, 0.8, 0.9)), wood, pos + Vector3(0, 0.4, 0),
		0.85, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
	_add_mesh(_box(Vector3(1.56, 0.14, 0.96)), wood.darkened(0.2),
		pos + Vector3(0, 0.84, -0.05), 0.8, Vector3(-0.12, 0, 0),
		Vector3.ONE, 0.0, "wood")
	_add_mesh(_box(Vector3(0.16, 0.16, 0.06)), Color(0.9, 0.75, 0.3),
		pos + Vector3(0, 0.62, 0.47), 0.35, Vector3.ZERO, Vector3.ONE, 0.5)
	var colors := [Color(0.95, 0.45, 0.45), Color(0.45, 0.75, 0.95),
		Color(0.95, 0.85, 0.4)]
	for i in 3:
		_add_mesh(_box(Vector3.ONE * 0.24), colors[i],
			pos + Vector3(-0.4 + i * 0.3, 0.95, 0.1), 0.7,
			Vector3(0, 0.4 * i, 0.2))

func _relief(pos: Vector3, rot_y: float) -> void:
	_add_mesh(_box(Vector3(2.6, 1.8, 0.08)), Color(0.9, 0.72, 0.3),
		pos + Vector3(0, 2.0, 0), 0.5, Vector3(0, rot_y, 0), Vector3.ONE, 0.15)
	_add_mesh(_box(Vector3(2.2, 1.4, 0.1)), Color(0.72, 0.55, 0.25),
		pos + Vector3(0, 2.0, 0), 0.7, Vector3(0, rot_y, 0))
	for i in 4:
		var off := Vector3(0, 1.45 + i * 0.36, 0)
		_add_mesh(_box(Vector3(1.7, 0.08, 0.14)), Color(0.3, 0.86, 0.7),
			pos + off, 0.4, Vector3(0, rot_y, 0), Vector3.ONE, 0.7)

func _detail_palette() -> Array:
	match look:
		Look.COLD:
			return [Color(0.6, 0.8, 0.9), Color(0.75, 0.8, 0.84), Color(0.5, 0.62, 0.7),
				Color(0.9, 0.95, 1.0), Color(0.44, 0.55, 0.66)]
		Look.VAULT:
			return [Color(0.9, 0.72, 0.3), Color(0.42, 0.4, 0.38), Color(0.75, 0.6, 0.3),
				Color(0.95, 0.9, 0.75), Color(0.3, 0.28, 0.26)]
		Look.BOILER:
			return [Color(0.55, 0.3, 0.2), Color(0.45, 0.42, 0.36), Color(0.5, 0.52, 0.54),
				Color(0.7, 0.58, 0.4), Color(0.35, 0.3, 0.26)]
		Look.ATTIC:
			return [Color(0.9, 0.5, 0.55), Color(0.5, 0.75, 0.9), Color(0.95, 0.82, 0.4),
				Color(0.6, 0.85, 0.55), Color(0.8, 0.62, 0.85)]
		Look.PYRAMID:
			return [Color(0.85, 0.7, 0.4), Color(0.8, 0.68, 0.45), Color(1.0, 0.82, 0.3),
				Color(0.9, 0.85, 0.7), Color(0.7, 0.55, 0.32)]
		_:
			return [Color(0.6, 0.66, 0.6), Color(0.8, 0.55, 0.28), Color(0.5, 0.55, 0.58),
				Color(0.85, 0.8, 0.65), Color(0.45, 0.38, 0.28)]

func _near_keep_out(p: Vector2, spots: Array, radius: float) -> bool:
	for i in spots.size():
		var s: Vector2 = spots[i]
		if p.distance_to(s) < radius:
			return true
	return false

func _build_clutter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 990531
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	var pad := _pad_position()
	var pad2 := Vector2(pad.x, pad.z)
	var spawn := Vector2(0.0, half_z - 3.0)
	var doors: Array = [
		Vector2(-13, 7), Vector2(0, 7), Vector2(13, 7),
		Vector2(-13, -3), Vector2(0, -3), Vector2(13, -3),
		Vector2(0, -10),
	]
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 320:
		tries += 1
		var p := Vector2(rng.randf_range(-half_x + 1.6, half_x - 1.6),
			rng.randf_range(-half_z + 1.6, half_z - 1.6))
		if p.distance_to(spawn) < 5.5:
			continue
		if p.distance_to(pad2) < 4.8:
			continue
		if _near_keep_out(p, doors, 3.2):
			continue
		_clutter_item(Vector3(p.x, 0.03, p.y), rng, placed)
		placed += 1

func _clutter_item(pos: Vector3, rng: RandomNumberGenerator, index: int) -> void:
	var d := _detail_palette()
	match index % 5:
		0:
			_add_mesh(_cyl(0.07, 0.09, rng.randf_range(0.22, 0.34), 8),
				d[0], pos + Vector3(0, 0.15, 0), 0.25)
		1:
			var s := rng.randf_range(0.25, 0.42)
			_add_mesh(_box(Vector3.ONE * s), d[1], pos + Vector3(0, s * 0.5, 0),
				0.9, Vector3(0, rng.randf() * TAU, 0), Vector3.ONE, 0.0, "wood")
		2:
			_add_mesh(_cyl(0.11, 0.09, 0.2, 10), d[2],
				pos + Vector3(0, 0.1, 0), 0.4)
		3:
			_add_mesh(_box(Vector3(0.3, 0.05, 0.22)), d[3],
				pos + Vector3(0, 0.025, 0), 0.95,
				Vector3(0, rng.randf() * TAU, 0))
		_:
			_add_mesh(_box(Vector3(rng.randf_range(0.15, 0.3), 0.1,
				rng.randf_range(0.12, 0.24))), d[4], pos + Vector3(0, 0.05, 0),
				0.95, Vector3(0, rng.randf() * TAU, 0.15))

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
			_build_hall_dressing()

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

## Small set dressing that makes a room read as a real place: wall conduits,
## hazard paint at every doorway, pallets, buckets, a clock, a fire point and
## low wall lamps that add local pools of light.
func _build_extra_details() -> void:
	var half_x := room_size.x * 0.5
	var half_z := room_size.y * 0.5
	var pipe := Color(0.36, 0.35, 0.33)
	for side in [-1.0, 1.0]:
		_add_mesh(_cyl(0.06, 0.06, room_size.x - 3.0, 8), pipe,
			Vector3(0, 2.95, side * (half_z - 0.42)), 0.6,
			Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.0, "metal")
		for i in int(room_size.x / 6.0):
			var x := -room_size.x * 0.5 + 3.0 + float(i) * 6.0
			_add_mesh(_box(Vector3(0.1, 0.28, 0.16)), pipe.darkened(0.2),
				Vector3(x, 2.95, side * (half_z - 0.42)), 0.7)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_mesh(_cyl(0.09, 0.09, 3.6, 8), pipe,
				Vector3(sx * (half_x - 0.55), 1.8, sz * (half_z - 0.55)), 0.7,
				Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	for door in DOORWAYS:
		var px: float = door[0]
		var pz: float = door[1]
		if bool(door[2]):
			_hazard_strip(Vector3(px, 0.03, pz + (0.9 if pz > 0.0 else -0.9)), true)
		else:
			_hazard_strip(Vector3(px, 0.03, pz + 0.9), false)
	_wall_clock(Vector3(-7.0, 3.0, -half_z + 0.34), 0.0)
	# The fire point stays on the same wall on every map: it is a shared prop,
	# not map decor, so the player always finds it in the same place.
	_fire_point(Vector3(half_x - 0.36, 0, -2.0), -PI * 0.5)
	_build_map_details(half_x, half_z)
	for spot in [Vector3(-half_x + 0.95, 2.2, -half_z * 0.65),
			Vector3(half_x - 0.95, 2.2, half_z * 0.65),
			Vector3(5.5, 2.2, half_z - 0.95),
			Vector3(-5.5, 2.2, -half_z + 0.95)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = lamp_color
		lamp.light_energy = 0.8
		lamp.omni_range = 5.0
		lamp.omni_attenuation = 1.4
		lamp.position = spot
		add_child(lamp)

func _hazard_strip(pos: Vector3, along_x: bool) -> void:
	var stripe := Color(0.86, 0.72, 0.18)
	var dark := Color(0.12, 0.12, 0.12)
	var length := 2.4
	var count := 6
	for i in count:
		var t := -length * 0.5 + length * (float(i) + 0.5) / float(count)
		var size := Vector3(length / float(count) - 0.02, 0.02, 0.3)
		var p := pos + Vector3(t, 0, 0)
		if not along_x:
			size = Vector3(0.3, 0.02, length / float(count) - 0.02)
			p = pos + Vector3(0, 0, t)
		_add_mesh(_box(size), stripe if i % 2 == 0 else dark, p, 0.9)

func _pallet(base: Vector3, yaw: float) -> void:
	var wood := prop_color.darkened(0.28)
	for i in 5:
		_add_mesh(_box(Vector3(1.2, 0.06, 0.16)), wood,
			base + Vector3(0, 0.14, -0.5 + float(i) * 0.25), 0.95, Vector3(0, yaw, 0))
	for s in [-0.5, 0.0, 0.5]:
		_add_mesh(_box(Vector3(0.16, 0.12, 1.2)), wood.darkened(0.18),
			base + Vector3(s, 0.06, 0), 0.95, Vector3(0, yaw, 0))

func _bucket(base: Vector3) -> void:
	var colour := prop_color.darkened(0.1)
	_add_mesh(_cyl(0.19, 0.15, 0.34, 10), colour, base + Vector3(0, 0.17, 0), 0.8,
		Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.2, 0.2, 0.03, 10), colour.darkened(0.3),
		base + Vector3(0, 0.35, 0), 0.6)

func _wall_clock(pos: Vector3, rot_y: float) -> void:
	_add_mesh(_cyl(0.32, 0.32, 0.06, 18), Color(0.18, 0.17, 0.16), pos, 0.7,
		Vector3(PI * 0.5, 0, rot_y), Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.28, 0.28, 0.03, 18), Color(0.86, 0.84, 0.76), pos + Vector3(0, 0, 0.02), 0.9,
		Vector3(PI * 0.5, 0, rot_y))
	_add_mesh(_box(Vector3(0.03, 0.2, 0.01)), Color(0.1, 0.1, 0.1), pos + Vector3(0, 0.09, 0.04), 0.6)
	_add_mesh(_box(Vector3(0.15, 0.03, 0.01)), Color(0.1, 0.1, 0.1), pos + Vector3(0.06, 0, 0.04), 0.6)

func _fire_point(pos: Vector3, rot_y: float) -> void:
	var red := Color(0.62, 0.12, 0.1)
	_add_mesh(_cyl(0.12, 0.12, 0.55, 12), red, pos + Vector3(0, 0.75, 0), 0.55,
		Vector3.ZERO, Vector3.ONE, 0.0, "metal")
	_add_mesh(_cyl(0.05, 0.05, 0.12, 8), Color(0.2, 0.2, 0.2),
		pos + Vector3(0, 1.06, 0), 0.6)
	_add_mesh(_box(Vector3(0.5, 0.06, 0.28)), Color(0.35, 0.34, 0.32),
		pos + Vector3(0, 0.42, 0), 0.6, Vector3(0, rot_y, 0), Vector3.ONE, 0.0, "metal")

## The Pyramid hall was a bare box. Rows of stone columns, hanging banners and
## seated statues give it scale and depth. Mesh only, no collision, so the nav
## mesh and every path stay exactly as they are.
func _build_hall_dressing() -> void:
	var stone := wall_color.lightened(0.14)
	var stone_dark := wall_color.darkened(0.22)
	var gold := Color(1.0, 0.82, 0.34)
	var cloth := Color(0.42, 0.12, 0.1)
	var glyph := Color(0.28, 0.86, 0.7)
	for x in [-24.0, -12.0, 12.0, 24.0]:
		for z in [11.0, 19.0, 27.0]:
			_column(Vector3(x, 0, z), stone, stone_dark, glyph)
	for z in [10.0, 16.0, 22.0, 28.0]:
		_banner(Vector3(-34.5, ceiling_height - 0.2, z), cloth, gold)
		_banner(Vector3(34.5, ceiling_height - 0.2, z), cloth, gold)
	_statue(Vector3(-32, 0, 9), stone, gold)
	_statue(Vector3(32, 0, 9), stone, gold)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 10:
		var p := Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(9, 32))
		if Vector2(p.x, p.z).distance_to(Vector2(0, 14)) < 4.0:
			continue
		_add_mesh(_sphere(rng.randf_range(0.35, 0.8)), stone_dark,
			p + Vector3(0, 0.12, 0), 0.98, Vector3.ZERO,
			Vector3(1.6, 0.45, 1.3))

func _column(base: Vector3, stone: Color, dark: Color, glyph: Color) -> void:
	var height := ceiling_height - 0.4
	_add_mesh(_box(Vector3(1.1, 0.3, 1.1)), dark, base + Vector3(0, 0.15, 0), 0.95)
	_add_mesh(_cyl(0.42, 0.48, height, 12), stone,
		base + Vector3(0, height * 0.5 + 0.3, 0), 0.92)
	_add_mesh(_box(Vector3(1.0, 0.28, 1.0)), dark,
		base + Vector3(0, height + 0.45, 0), 0.95)
	_add_mesh(_cyl(0.46, 0.46, 0.08, 12), glyph,
		base + Vector3(0, height * 0.62, 0), 0.4, Vector3.ZERO, Vector3.ONE, 1.4)
	for i in 3:
		_add_mesh(_box(Vector3(0.62, 0.05, 0.02)), glyph,
			base + Vector3(0, 1.1 + float(i) * 0.9, -0.47), 0.4,
			Vector3(0, 0, 0.1), Vector3.ONE, 1.2)

func _banner(top: Vector3, cloth: Color, gold: Color) -> void:
	_add_mesh(_box(Vector3(0.08, 0.08, 1.1)), gold, top, 0.5)
	_add_mesh(_box(Vector3(0.05, 1.1, 0.95)), cloth, top + Vector3(0, -0.55, 0), 0.98)
	_add_mesh(_box(Vector3(0.06, 0.34, 0.45)), gold, top + Vector3(0, -0.5, 0), 0.45)

func _statue(base: Vector3, stone: Color, gold: Color) -> void:
	_add_mesh(_box(Vector3(1.6, 0.5, 1.6)), stone, base + Vector3(0, 0.25, 0), 0.95)
	_add_mesh(_box(Vector3(1.1, 1.9, 0.9)), stone, base + Vector3(0, 1.45, 0), 0.92)
	_add_mesh(_sphere(0.42), stone, base + Vector3(0, 2.7, 0), 0.92)
	_add_mesh(_box(Vector3(1.3, 0.16, 1.0)), gold, base + Vector3(0, 3.1, 0), 0.4)
	_add_mesh(_box(Vector3(0.7, 1.2, 0.14)), stone, base + Vector3(-0.75, 1.6, 0), 0.92,
		Vector3(0, 0, 0.12))
	_add_mesh(_box(Vector3(0.7, 1.2, 0.14)), stone, base + Vector3(0.75, 1.6, 0), 0.92,
		Vector3(0, 0, -0.12))

## Wall spots for map props: close to an outer wall, facing the room, and kept
## clear of the pad, the spawn area and the doorways. Props are mesh only, so a
## misplaced one can never trap the player or block a path.
func _wall_spots(half_x: float, half_z: float) -> Array:
	var pad := _pad_position()
	var spots: Array = []
	# Interleaved order so the first few props of every map land in different
	# parts of the room instead of all on one wall.
	var zs := [-half_z + 2.6, 11.0, -half_z + 9.0, 3.0, half_z - 5.0]
	for z in zs:
		for side in [-1.0, 1.0]:
			var p := Vector3(side * (half_x - 1.4), 0, z)
			if absf(z - 7.0) < 3.0 or absf(z + 3.0) < 3.0:
				continue
			if Vector2(p.x, p.z).distance_to(Vector2(pad.x, pad.z)) < 5.0:
				continue
			if Vector2(p.x, p.z).distance_to(Vector2(0, half_z - 3.0)) < 5.0:
				continue
			spots.append({"pos": p, "rot": -PI * 0.5 * side})
	return spots

func _build_map_details(half_x: float, half_z: float) -> void:
	var spots := _wall_spots(half_x, half_z)
	if spots.is_empty():
		return
	_decor_root = Node3D.new()
	_decor_root.name = "MapDecor"
	add_child(_decor_root)
	match look:
		Look.STORAGE:
			_details_storage(spots)
		Look.COLD:
			_details_cold(spots)
		Look.VAULT:
			_details_vault(spots)
		Look.BOILER:
			_details_boiler(spots)
		Look.ATTIC:
			_details_attic(spots)
		Look.PYRAMID:
			_details_pyramid(spots)
	_decor_root = null

## Storage: shelves stacked with cardboard boxes, pallets, a bucket.
func _details_storage(spots: Array) -> void:
	for i in mini(3, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.35)
		_shelf_unit(at, -1.0 if s.pos.x > 0.0 else 1.0)
		_pile_of_boxes(_wall_x(s.pos, 0.95) + Vector3(0, 0, 1.6), s.rot, 3)
	for i in range(3, mini(5, spots.size())):
		var s2: Dictionary = spots[i]
		var at2 := _wall_x(s2.pos, 0.95)
		_pallet(at2, 0.0)
		_pile_of_boxes(at2 + Vector3(0, 0.2, 0), s2.rot, 2)
	_bucket(_wall_x(spots[0].pos, 0.9) + Vector3(0, 0, 0.9))

## Cold storage: ice blocks and frosted crates along the walls.
func _details_cold(spots: Array) -> void:
	var ice := Color(0.62, 0.85, 0.95)
	for i in mini(4, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.78)
		_add_mesh(_box(Vector3(1.5, 1.1, 1.3)), ice, at + Vector3(0, 0.55, 0), 0.15)
		_add_mesh(_box(Vector3(1.0, 0.7, 0.9)), ice.lightened(0.12),
			at + Vector3(0.1, 1.45, -0.1), 0.12)
	for i in range(4, mini(6, spots.size())):
		var s2: Dictionary = spots[i]
		var at2 := _wall_x(s2.pos, 0.95)
		_pallet(at2, 0.0)
		_add_mesh(_box(Vector3(1.0, 0.8, 1.0)), Color(0.8, 0.86, 0.9),
			at2 + Vector3(0, 0.55, 0), 0.7, Vector3(0, 0.3, 0), Vector3.ONE, 0.0, "wood")

## Vault: a bank of deposit boxes and stacks of gold bars.
func _details_vault(spots: Array) -> void:
	var steel := Color(0.42, 0.44, 0.46)
	var gold := Color(1.0, 0.82, 0.32)
	for i in mini(2, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.16)
		_add_mesh(_box(Vector3(0.24, 2.1, 2.8)), steel, at + Vector3(0, 1.05, 0), 0.45,
			Vector3.ZERO, Vector3.ONE, 0.0, "metal")
		for row in 4:
			for col in 3:
				_add_mesh(_box(Vector3(0.08, 0.28, 0.6)), steel.darkened(0.25),
					at + Vector3(-0.14 * signf(at.x), 0.45 + float(row) * 0.5,
					-0.85 + float(col) * 0.85), 0.5)
	for i in range(2, mini(5, spots.size())):
		var s2: Dictionary = spots[i]
		var at2 := _wall_x(s2.pos, 0.95)
		# A solid crate under the bars, so a stack never looks like it floats.
		_add_mesh(_box(Vector3(1.0, 0.34, 1.1)), prop_color.darkened(0.3),
			at2 + Vector3(0, 0.17, 0), 0.9, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
		for row in 3:
			for col in 2:
				_add_mesh(_box(Vector3(0.34, 0.1, 0.18)), gold,
					at2 + Vector3(-0.2 + float(col) * 0.4, 0.39 + float(row) * 0.1, 0),
					0.25, Vector3(0, s2.rot, 0))

## Boiler room: fat steam pipes, valve wheels and a pressure gauge on the walls.
func _details_boiler(spots: Array) -> void:
	var pipe := Color(0.44, 0.34, 0.28)
	var brass := Color(0.72, 0.58, 0.28)
	for i in mini(4, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.36)
		_add_mesh(_cyl(0.22, 0.22, 3.4, 10), pipe, at + Vector3(0, 2.3, 0), 0.6,
			Vector3(PI * 0.5, 0, 0), Vector3.ONE, 0.0, "metal")
		_add_mesh(_cyl(0.26, 0.26, 0.3, 10), pipe.darkened(0.15),
			at + Vector3(0, 2.3, 1.2), 0.6, Vector3(PI * 0.5, 0, 0))
		_add_mesh(_cyl(0.34, 0.34, 0.05, 12), brass,
			at + Vector3(0, 2.3, 1.2), 0.4, Vector3(PI * 0.5, 0, 0))
		# Drop pipe and gauge, so the dial hangs from the pipe instead of floating.
		var drop := at + Vector3(0.05 * signf(at.x), 1.85, -0.9)
		_add_mesh(_cyl(0.05, 0.05, 0.9, 8), pipe.darkened(0.15), drop + Vector3(0, 0.45, 0), 0.6)
		_add_mesh(_cyl(0.18, 0.18, 0.1, 14), brass, drop, 0.35,
			Vector3(0, 0, PI * 0.5))
		_add_mesh(_box(Vector3(0.16, 0.1, 0.1)), pipe.darkened(0.2), drop + Vector3(0, 0.1, 0), 0.6)
	for i in range(4, mini(6, spots.size())):
		var s2: Dictionary = spots[i]
		_add_mesh(_cyl(0.5, 0.5, 1.5, 12), pipe.darkened(0.1),
			_wall_x(s2.pos, 0.62) + Vector3(0, 0.75, 0), 0.55, Vector3.ZERO, Vector3.ONE,
			0.0, "metal")

## Toy attic: a low shelf of blocks and a chest.
func _details_attic(spots: Array) -> void:
	var bright := [Color(0.9, 0.35, 0.35), Color(0.35, 0.55, 0.9), Color(0.95, 0.78, 0.25),
		Color(0.45, 0.8, 0.45)]
	for i in mini(4, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.3)
		_add_mesh(_box(Vector3(0.5, 1.0, 2.2)), prop_color.darkened(0.2),
			at + Vector3(0, 0.5, 0), 0.9, Vector3.ZERO, Vector3.ONE, 0.0, "wood")
		for k in 3:
			_add_mesh(_box(Vector3(0.34, 0.34, 0.34)), bright[k % bright.size()],
				at + Vector3(0, 1.17, -0.7 + float(k) * 0.6), 0.8)

## Pyramid: sarcophagi, canopic urns and glowing glyph panels.
func _details_pyramid(spots: Array) -> void:
	var stone := wall_color.lightened(0.1)
	var gold := Color(1.0, 0.82, 0.34)
	var glyph := Color(0.28, 0.86, 0.7)
	for i in mini(3, spots.size()):
		var s: Dictionary = spots[i]
		var at := _wall_x(s.pos, 0.62)
		_add_mesh(_box(Vector3(1.05, 0.62, 2.2)), stone, at + Vector3(0, 0.31, 0), 0.92)
		_add_mesh(_box(Vector3(0.9, 0.16, 2.0)), stone.lightened(0.06),
			at + Vector3(0, 0.7, 0), 0.9)
		_add_mesh(_box(Vector3(0.34, 0.1, 2.1)), gold, at + Vector3(0, 0.79, 0), 0.35)
		_add_mesh(_sphere(0.22), gold, at + Vector3(0, 0.95, 0.85), 0.3,
			Vector3.ZERO, Vector3(1, 0.8, 1.3))
	for i in range(3, mini(5, spots.size())):
		var s2: Dictionary = spots[i]
		var wx := _wall_x(s2.pos, 0.09)
		_add_mesh(_box(Vector3(0.06, 1.6, 1.4)), stone.darkened(0.1),
			wx + Vector3(0, 1.9, 0), 0.95)
		for k in 3:
			_add_mesh(_box(Vector3(0.08, 0.12, 0.9)), glyph,
				wx + Vector3(-0.03 * signf(wx.x), 1.3 + float(k) * 0.4, 0), 0.4,
				Vector3.ZERO, Vector3.ONE, 1.2)
		var urns := _wall_x(s2.pos, 0.5)
		_add_mesh(_cyl(0.18, 0.12, 0.5, 10), stone, urns + Vector3(0, 0.25, 0.7), 0.9)
		_add_mesh(_cyl(0.2, 0.14, 0.4, 10), gold, urns + Vector3(0, 0.2, -0.2), 0.4)

## Puts a prop against the side wall it belongs to. `inset` is the distance from
## the wall face, so a thin panel sits on the wall and a deep shelf touches it.
func _wall_x(pos: Vector3, inset: float) -> Vector3:
	var wall := room_size.x * 0.5
	var sign_x := 1.0 if pos.x > 0.0 else -1.0
	return Vector3(sign_x * (wall - inset), 0.0, pos.z)

func _pile_of_boxes(base: Vector3, rot: float, count: int) -> void:
	var tones := [prop_color, prop_color.darkened(0.12), prop_color.lightened(0.08)]
	for i in count:
		var s := 0.55 + float(i % 2) * 0.15
		_add_mesh(_box(Vector3.ONE * s), tones[i % tones.size()],
			base + Vector3(0, s * 0.5 + floorf(float(i) / 2.0) * s * 0.9,
				float(i % 2) * 0.35 * (1.0 if base.z >= 0.0 else -1.0)),
			0.95, Vector3(0, rot + float(i) * 0.3, 0), Vector3.ONE, 0.0, "wood")
