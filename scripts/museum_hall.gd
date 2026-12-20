extends Node3D

## The Free Museum, walked instead of read.
##
## One bay per night along a dim hall: an earned exhibit stands on its plinth
## under its own spotlight with a plaque naming it and the night it came from;
## a bay that is still sealed shows a covered plinth and a plaque that says so,
## so the far end of the hall reads as a debt at a glance. A smaller room at the
## back holds the small finds collected across runs. A door at the entrance
## walks you back out to the prep hub.
##
## The room reads the same two dictionaries the rest of the game does:
## `data` is `game_manager.museum` (item name -> {count, value}) and `unlocked`
## is `game_manager.unlocks` (unlock id -> true).

signal back_requested

## The hall lives far under the levels so it can share the one scene with them.
const HALL_ORIGIN := Vector3(0.0, -200.0, 0.0)

const HALF_W := 5.5
const WALL_NEAR := 15.0
const WALL_FAR := -15.0
const HEIGHT := 4.4
const BAY_Z: Array[float] = [10.0, 5.0, 0.0, -5.0]
const BAY_W := 2.9
const BAY_H := 2.7
const NICHE_DEPTH := 1.1
const DOOR_Z := 14.4
const DOOR_HALF := 1.2

const SMALL_HALF_W := 4.2
const SMALL_FAR := -23.5
const SMALL_H := 3.4
const ARCH_HALF := 1.8
const ARCH_H := 3.2

## Where the player stands the moment the door closes behind them.
const SPAWN := Vector3(0.0, 0.15, 12.6)

const WALL_COLOR := Color(0.135, 0.135, 0.165)
const WALL_DARK := Color(0.085, 0.088, 0.115)
const FLOOR_COLOR := Color(0.185, 0.16, 0.135)
const GOLD := Color(0.96, 0.78, 0.36)
const STONE := Color(0.30, 0.29, 0.28)
const CLOTH := Color(0.17, 0.19, 0.25)
const WARM := Color(1.0, 0.86, 0.62)
const COLD := Color(0.48, 0.58, 0.78)

## The order the museum reads a save's item names in, so a fresh run of the
## room lays the same shelves out the same way.
const SHELF_SWATCHES := [
	Color(0.95, 0.74, 0.28), Color(0.30, 0.86, 0.60), Color(0.55, 0.72, 1.0),
	Color(0.93, 0.45, 0.45), Color(0.85, 0.60, 0.95), Color(0.62, 0.85, 0.35),
]

var player = null
var buddies: Array = []

## Plaque texts live here so a probe can read the room without guessing at
## Label3D placement: one entry per bay, in night order.
var bays: Array = []
var grid: Node3D
var summary_label: Label
var title_label: Label
var hint_label: Label

var _body: StaticBody3D
var _bays_root: Node3D
var _finds_root: Node3D
var _overlay: CanvasLayer
var _veil: ColorRect
var _close_button: Button
var _materials: Dictionary = {}
var _room_tone: Array[AudioStreamPlayer] = []
var _artifacts: Array[Node3D] = []
var _spotlights: Array[SpotLight3D] = []
var _exiting := false
var _built := false
var _fade: Tween
var _saved_flashlight := true


func _ready() -> void:
	position = HALL_ORIGIN
	visible = false
	_build_materials()
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	grid = Node3D.new()
	grid.name = "Bays"
	add_child(grid)
	_bays_root = grid
	_finds_root = Node3D.new()
	_finds_root.name = "SmallFinds"
	add_child(_finds_root)
	visibility_changed.connect(_on_visibility_changed)


## The room is only built the first time someone walks into it: a run never
## pays for a hall it is not standing in, not even in frame time.
func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_shell()
	_build_small_room()
	_build_entrance()
	_build_lighting()
	_build_overlay()
	_build_audio()


## Called once by game_manager, after the player exists.
func setup(player_node, buddy_list: Array) -> void:
	player = player_node
	buddies = buddy_list


# ------------------------------------------------------------------ open/close

## `data`: item name -> {count, value}. `unlocked`: unlock id -> true.
func open(data: Dictionary, unlocked: Dictionary = {}) -> void:
	_ensure_built()
	_build_bays(unlocked)
	_build_finds(data)
	_update_summary(data, unlocked)
	_exiting = false
	visible = true
	_overlay.visible = true
	_room_tone_on()
	if player != null:
		_saved_flashlight = bool(player.flashlight.visible)
		player.flashlight.visible = false
		player.global_position = global_position + SPAWN
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		player.camera.current = true
		if player.has_method("set_controls_enabled"):
			player.set_controls_enabled(true)
	_fade_in()
	Sfx.play("ui_open", 0.9, -14.0)


func close() -> void:
	visible = false
	if _overlay != null:
		_overlay.visible = false
	_room_tone_off()
	if player != null:
		player.flashlight.visible = _saved_flashlight
	_artifacts.clear()


func is_open() -> bool:
	return visible


## Where the door is, in world space. Used by the transition and by probes.
func door_position() -> Vector3:
	return global_position + Vector3(0.0, 0.0, DOOR_Z)


func entrance_position() -> Vector3:
	return global_position + SPAWN


## Stand in front of a bay, looking at it. Index 0..7 in night order.
func focus_bay(index: int) -> void:
	if index < 0 or index >= bays.size() or player == null:
		return
	var bay: Dictionary = bays[index]
	var side := float(bay["side"])
	var target: Vector3 = global_position + Vector3(side * (HALF_W + 0.35), 1.15, float(bay["z"]))
	var stand: Vector3 = global_position + Vector3(side * 1.9, 0.15, float(bay["z"]))
	player.global_position = stand
	player.velocity = Vector3.ZERO
	var look := target - (stand + Vector3(0.0, 1.55, 0.0))
	player.rotation.y = atan2(-look.x, -look.z)


## Stand in the small-finds room, looking at the shelves.
func focus_finds() -> void:
	if player == null:
		return
	player.global_position = global_position + Vector3(0.0, 0.15, -16.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0


func sealed_count() -> int:
	var n := 0
	for bay in bays:
		if not bool(bay["earned"]):
			n += 1
	return n


func earned_count() -> int:
	return bays.size() - sealed_count()


func plaque_text(index: int) -> String:
	if index < 0 or index >= bays.size():
		return ""
	return str(bays[index]["name"])


# ------------------------------------------------------------------ materials

func _build_materials() -> void:
	_materials["wall"] = _mat(WALL_COLOR, 0.92)
	_materials["wall_dark"] = _mat(WALL_DARK, 0.95)
	_materials["floor"] = _mat(FLOOR_COLOR, 0.8)
	_materials["ceiling"] = _mat(Color(0.07, 0.07, 0.09), 0.98)
	_materials["gold"] = _mat(GOLD, 0.32, 0.75)
	_materials["brass"] = _mat(Color(0.72, 0.55, 0.24), 0.42, 0.6)
	_materials["stone"] = _mat(STONE, 0.7)
	_materials["plinth"] = _mat(Color(0.19, 0.185, 0.19), 0.55)
	_materials["cloth"] = _mat(CLOTH, 0.95)
	_materials["plate"] = _mat(Color(0.06, 0.055, 0.05), 0.45, 0.25)
	_materials["glow"] = _emissive(Color(1.0, 0.82, 0.5), 1.6)
	_materials["ice"] = _emissive(Color(0.55, 0.75, 1.0), 0.9)


func _mat(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


# ------------------------------------------------------------------ geometry helpers

func _add_box(size: Vector3, pos: Vector3, mat_name: String, parent: Node3D = null,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_cyl(radius: float, height: float, pos: Vector3, mat_name: String,
		parent: Node3D = null, rot := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_sphere(radius: float, pos: Vector3, mat_name: String,
		parent: Node3D = null, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.scale = scale
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_torus(inner: float, outer: float, pos: Vector3, mat_name: String,
		parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _solid(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	_body.add_child(cs)


func _add_label(text: String, pos: Vector3, rot_y: float, pixel: float,
		font_size: int, color: Color, parent: Node3D = null) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = rot_y
	label.pixel_size = pixel
	label.font_size = font_size
	label.modulate = color
	label.outline_size = 0
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = false
	label.no_depth_test = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	(parent if parent != null else self).add_child(label)
	return label


# ------------------------------------------------------------------ the shell

func _build_shell() -> void:
	# Floor and ceiling of the long hall.
	_add_box(Vector3(HALF_W * 2.0, 0.3, WALL_NEAR - WALL_FAR),
		Vector3(0.0, -0.15, (WALL_NEAR + WALL_FAR) * 0.5), "floor")
	_solid(Vector3(HALF_W * 2.0, 0.3, WALL_NEAR - WALL_FAR),
		Vector3(0.0, -0.15, (WALL_NEAR + WALL_FAR) * 0.5))
	_add_box(Vector3(HALF_W * 2.0, 0.3, WALL_NEAR - WALL_FAR),
		Vector3(0.0, HEIGHT + 0.15, (WALL_NEAR + WALL_FAR) * 0.5), "ceiling")

	# A runner down the middle, so the room has a floor line to walk along.
	_add_box(Vector3(2.4, 0.02, WALL_NEAR - WALL_FAR - 1.0),
		Vector3(0.0, 0.005, (WALL_NEAR + WALL_FAR) * 0.5), "wall_dark")

	for side in [-1.0, 1.0]:
		_side_wall(side)

	# The near wall holds the way out.
	_far_or_near_wall(WALL_NEAR, true)
	# The far wall holds the arch into the small-finds room.
	_far_or_near_wall(WALL_FAR, false)


func _side_wall(side: float) -> void:
	var x := side * HALF_W
	var thickness := 0.3
	var holes: Array = []
	for z in BAY_Z:
		holes.append(Vector2(z - BAY_W * 0.5, z + BAY_W * 0.5))
	holes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := WALL_FAR
	for hole in holes:
		if hole.x > cursor:
			var span: float = hole.x - cursor
			var mid := cursor + span * 0.5
			_add_box(Vector3(thickness, HEIGHT, span), Vector3(x, HEIGHT * 0.5, mid), "wall")
			_solid(Vector3(thickness, HEIGHT, span), Vector3(x, HEIGHT * 0.5, mid))
		var span2: float = hole.y - hole.x
		var mid2: float = (hole.x + hole.y) * 0.5
		_add_box(Vector3(thickness, HEIGHT - BAY_H, span2),
			Vector3(x, (HEIGHT + BAY_H) * 0.5, mid2), "wall")
		cursor = hole.y
	if cursor < WALL_NEAR:
		var span3: float = WALL_NEAR - cursor
		var mid3: float = cursor + span3 * 0.5
		_add_box(Vector3(thickness, HEIGHT, span3), Vector3(x, HEIGHT * 0.5, mid3), "wall")
		_solid(Vector3(thickness, HEIGHT, span3), Vector3(x, HEIGHT * 0.5, mid3))


func _far_or_near_wall(z: float, near: bool) -> void:
	var thickness := 0.3
	var opening := DOOR_HALF if near else ARCH_HALF
	var opening_h := 3.0 if near else ARCH_H
	var left_w := HALF_W - opening
	_add_box(Vector3(left_w, HEIGHT, thickness), Vector3(-(opening + left_w * 0.5), HEIGHT * 0.5, z), "wall")
	_add_box(Vector3(left_w, HEIGHT, thickness), Vector3(opening + left_w * 0.5, HEIGHT * 0.5, z), "wall")
	_solid(Vector3(left_w, HEIGHT, thickness), Vector3(-(opening + left_w * 0.5), HEIGHT * 0.5, z))
	_solid(Vector3(left_w, HEIGHT, thickness), Vector3(opening + left_w * 0.5, HEIGHT * 0.5, z))
	_add_box(Vector3(opening * 2.0, HEIGHT - opening_h, thickness),
		Vector3(0.0, (HEIGHT + opening_h) * 0.5, z), "wall")
	# Gold trim around the opening.
	_add_box(Vector3(0.12, opening_h, thickness + 0.06), Vector3(-opening, opening_h * 0.5, z), "gold")
	_add_box(Vector3(0.12, opening_h, thickness + 0.06), Vector3(opening, opening_h * 0.5, z), "gold")
	_add_box(Vector3(opening * 2.0 + 0.24, 0.12, thickness + 0.06), Vector3(0.0, opening_h, z), "gold")


func _build_entrance() -> void:
	# The door itself, standing open into the hall.
	var z := WALL_NEAR
	for side in [-1.0, 1.0]:
		var hinge_x: float = side * DOOR_HALF
		var panel := _add_box(Vector3(DOOR_HALF * 1.0, 2.9, 0.12),
			Vector3(hinge_x + side * DOOR_HALF * 0.52, 1.45, z - 0.35), "wall_dark")
		panel.rotation.y = side * 1.15
		_add_cyl(0.03, 0.5, Vector3(hinge_x + side * 0.42, 1.1, z - 0.55), "gold")
	# Threshold step and the sign over the door.
	_add_box(Vector3(DOOR_HALF * 2.0 + 0.5, 0.08, 0.7), Vector3(0.0, 0.04, z - 0.4), "stone")
	_add_label("WAY OUT", Vector3(0.0, 3.28, z - 0.22), PI, 0.0042, 46, GOLD)
	_add_label("the X closes the room", Vector3(0.0, 2.95, z - 0.22), PI, 0.0028, 30,
		Color(0.72, 0.76, 0.84))

	# The room's own name, read as you come in.
	_add_label("THE FREE MUSEUM", Vector3(0.0, 3.85, z - 0.22), PI, 0.0072, 64, GOLD)

	# The doorway is scenery. The room closes with the X in the corner, the way
	# every other screen in the game closes, not by walking out of it.


func _build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.022, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.19, 0.2, 0.26)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = false
	env.fog_light_color = Color(0.022, 0.026, 0.036)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "MuseumEnvironment"
	world.environment = env
	add_child(world)

	# Sconces between the bays: the low fill that gives the walls a shape.
	for side in [-1.0, 1.0]:
		for z in [12.6, 7.5, 2.5, -2.5, -7.5, -12.4]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side * (HALF_W - 0.45), 2.9, z)
			lamp.light_color = WARM
			lamp.light_energy = 0.55
			lamp.omni_range = 6.0
			lamp.omni_attenuation = 1.4
			lamp.shadow_enabled = false
			add_child(lamp)
			_add_sphere(0.09, Vector3(side * (HALF_W - 0.42), 2.9, z), "glow")
			_add_box(Vector3(0.12, 0.3, 0.12), Vector3(side * (HALF_W - 0.4), 2.9, z), "brass")

	# A cold wash on the small-finds room so it reads as a second space.
	var back := OmniLight3D.new()
	back.position = Vector3(0.0, 2.8, (WALL_FAR + SMALL_FAR) * 0.5)
	back.light_color = COLD
	back.light_energy = 0.5
	back.omni_range = 7.0
	back.shadow_enabled = true
	add_child(back)


# ------------------------------------------------------------------ bays

func _build_bays(unlocked: Dictionary) -> void:
	for child in _bays_root.get_children():
		_bays_root.remove_child(child)
		child.queue_free()
	bays.clear()
	_artifacts.clear()
	_spotlights.clear()
	for night in Unlocks.count():
		var def := Unlocks.def_for_night(night)
		if def.is_empty():
			continue
		var slot := night % 4
		var side := -1.0 if night < 4 else 1.0
		var z: float = BAY_Z[slot]
		var got := bool(unlocked.get(str(def.get("id", "")), false))
		bays.append(_build_bay(night, side, z, def, got))


func _build_bay(night: int, side: float, z: float, def: Dictionary, got: bool) -> Dictionary:
	var root := Node3D.new()
	root.name = "Bay%d" % (night + 1)
	_bays_root.add_child(root)

	var x_wall := side * HALF_W
	var x_deep := side * (HALF_W + NICHE_DEPTH)

	# The niche: back, sides, ceiling, floor.
	_add_box(Vector3(0.2, BAY_H, BAY_W + 0.3), Vector3(x_deep, BAY_H * 0.5, z), "wall_dark", root)
	_add_box(Vector3(NICHE_DEPTH, BAY_H, 0.2), Vector3(side * (HALF_W + NICHE_DEPTH * 0.5), BAY_H * 0.5, z - BAY_W * 0.5), "wall_dark", root)
	_add_box(Vector3(NICHE_DEPTH, BAY_H, 0.2), Vector3(side * (HALF_W + NICHE_DEPTH * 0.5), BAY_H * 0.5, z + BAY_W * 0.5), "wall_dark", root)
	_add_box(Vector3(NICHE_DEPTH, 0.16, BAY_W), Vector3(side * (HALF_W + NICHE_DEPTH * 0.5), BAY_H - 0.08, z), "wall_dark", root)
	_add_box(Vector3(NICHE_DEPTH, 0.14, BAY_W), Vector3(side * (HALF_W + NICHE_DEPTH * 0.5), 0.07, z), "floor", root)
	_solid(Vector3(NICHE_DEPTH, 0.14, BAY_W), Vector3(side * (HALF_W + NICHE_DEPTH * 0.5), 0.07, z))
	# Trim on the lip of the niche.
	_add_box(Vector3(0.1, BAY_H, 0.1), Vector3(x_wall, BAY_H * 0.5, z - BAY_W * 0.5), "gold", root)
	_add_box(Vector3(0.1, BAY_H, 0.1), Vector3(x_wall, BAY_H * 0.5, z + BAY_W * 0.5), "gold", root)
	_add_box(Vector3(0.1, 0.1, BAY_W + 0.1), Vector3(x_wall, BAY_H, z), "gold", root)

	# Plinth.
	var px := side * (HALF_W + NICHE_DEPTH * 0.52)
	_add_box(Vector3(0.72, 0.14, 0.72), Vector3(px, 0.07, z), "stone", root)
	_add_box(Vector3(0.56, 0.82, 0.56), Vector3(px, 0.55, z), "plinth", root)
	_add_box(Vector3(0.74, 0.1, 0.74), Vector3(px, 1.0, z), "stone", root)
	_solid(Vector3(0.74, 1.05, 0.74), Vector3(px, 0.52, z))

	var item: Node3D
	if got:
		item = _artifact(str(def.get("id", "")), root)
		item.position = Vector3(px, 1.12, z)
		item.scale = Vector3(1.25, 1.25, 1.25)
		item.set_meta("spin", 0.25 + 0.04 * night)
		_artifacts.append(item)
		# A small brass number plate on the plinth face.
		_add_box(Vector3(0.06, 0.16, 0.34), Vector3(px - side * 0.3, 0.62, z), "brass", root)
	else:
		# Cloth over the plinth: two stacked, slightly turned blocks read as a
		# drape at a distance and cost nothing.
		_add_box(Vector3(0.66, 0.42, 0.66), Vector3(px, 1.22, z), "cloth", root)
		_add_box(Vector3(0.5, 0.16, 0.5), Vector3(px, 1.5, z), "cloth", root, Vector3(0.0, 0.18, 0.0))
		_add_torus(0.08, 0.16, Vector3(px, 1.59, z), "brass", root, Vector3(PI * 0.5, 0.0, 0.0))

	# Plaque on the back of the niche: the name, then which night it came from.
	var plate_x := x_deep - side * 0.13
	var face_yaw := PI * 0.5 * -side
	_add_box(Vector3(0.05, 0.46, 1.5), Vector3(plate_x, 1.95, z), "plate", root)
	_add_box(Vector3(0.05, 0.05, 1.54), Vector3(plate_x, 2.19, z), "gold", root)
	_add_box(Vector3(0.05, 0.05, 1.54), Vector3(plate_x, 1.71, z), "gold", root)
	var name_text := str(def.get("exhibit", "")) if got else "Sealed"
	var name_color := Color(1.0, 0.9, 0.6) if got else Color(0.66, 0.71, 0.8)
	var name_label := _add_label(name_text, Vector3(plate_x - side * 0.04, 2.02, z),
		face_yaw, 0.0032, 40, name_color, root)
	name_label.name = "Plaque"
	var caption := _add_label(str(def.get("exhibit_note", "")),
		Vector3(plate_x - side * 0.04, 1.8, z), face_yaw, 0.0022, 26,
		Color(0.74, 0.79, 0.87) if got else Color(0.62, 0.67, 0.76), root)
	caption.name = "Caption"

	# Its own light: warm and tight on an earned exhibit, barely there on a
	# sealed one, so the room itself says what is still owed.
	var spot := SpotLight3D.new()
	spot.position = Vector3(px, BAY_H - 0.18, z)
	spot.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	spot.light_color = WARM if got else COLD
	spot.light_energy = 5.5 if got else 1.6
	spot.spot_range = 5.5
	spot.spot_angle = 26.0
	spot.spot_attenuation = 1.2
	spot.shadow_enabled = got
	spot.spot_angle_attenuation = 0.7
	root.add_child(spot)
	_spotlights.append(spot)
	var fill := OmniLight3D.new()
	fill.position = Vector3(side * (HALF_W + 0.6), 1.5, z)
	fill.light_color = WARM if got else COLD
	fill.light_energy = 0.5 if got else 0.35
	fill.omni_range = 2.6
	fill.shadow_enabled = false
	root.add_child(fill)
	_add_cyl(0.07, 0.1, Vector3(px, BAY_H - 0.06, z), "brass", root)

	return {
		"night": night,
		"index": night,
		"id": str(def.get("id", "")),
		"name": name_text,
		"exhibit": str(def.get("exhibit", "")),
		"note": str(def.get("exhibit_note", "")),
		"earned": got,
		"side": side,
		"z": z,
		"plaque": name_label,
		"spot": spot,
	}


## A small procedural relic per night. Cheap primitives, but each one is
## recognisably its own thing on the plinth.
func _artifact(id: String, parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Exhibit"
	parent.add_child(root)
	match id:
		"storage_keyring":
			_add_torus(0.09, 0.16, Vector3.ZERO, "brass", root, Vector3(PI * 0.5, 0.0, 0.0))
			for i in 3:
				var a := TAU * float(i) / 3.0
				_add_box(Vector3(0.03, 0.16, 0.05), Vector3(cos(a) * 0.13, -0.14, sin(a) * 0.13), "gold", root)
		"frosted_lens":
			_add_cyl(0.17, 0.05, Vector3(0.0, 0.0, 0.0), "ice", root, Vector3(PI * 0.5, 0.0, 0.0))
			_add_torus(0.15, 0.19, Vector3.ZERO, "brass", root, Vector3(PI * 0.5, 0.0, 0.0))
		"vault_seal":
			_add_cyl(0.18, 0.06, Vector3.ZERO, "gold", root, Vector3(PI * 0.5, 0.0, 0.0))
			_add_cyl(0.09, 0.1, Vector3(0.0, 0.0, 0.02), "brass", root, Vector3(PI * 0.5, 0.0, 0.0))
		"boiler_valve":
			_add_cyl(0.09, 0.2, Vector3.ZERO, "brass", root)
			_add_torus(0.13, 0.18, Vector3(0.0, 0.14, 0.0), "gold", root, Vector3(PI * 0.5, 0.0, 0.0))
			for i in 4:
				var a2 := TAU * float(i) / 4.0
				_add_box(Vector3(0.16, 0.02, 0.02),
					Vector3(cos(a2) * 0.0, 0.14, 0.0), "gold", root, Vector3(0.0, a2, 0.0))
		"windup_bunny":
			_add_sphere(0.13, Vector3.ZERO, "cloth", root, Vector3(1.0, 1.1, 0.9))
			_add_box(Vector3(0.05, 0.2, 0.03), Vector3(-0.05, 0.19, 0.0), "cloth", root, Vector3(0.0, 0.0, 0.2))
			_add_box(Vector3(0.05, 0.2, 0.03), Vector3(0.05, 0.19, 0.0), "cloth", root, Vector3(0.0, 0.0, -0.2))
			_add_cyl(0.03, 0.1, Vector3(0.0, 0.06, 0.13), "brass", root, Vector3(PI * 0.5, 0.0, 0.0))
		"pharaoh_warrant":
			_add_box(Vector3(0.34, 0.05, 0.24), Vector3.ZERO, "stone", root, Vector3(0.0, 0.2, 0.06))
			_add_cyl(0.025, 0.36, Vector3(0.0, 0.03, 0.0), "gold", root, Vector3(0.0, 0.0, PI * 0.5))
		"diving_bell":
			_add_sphere(0.15, Vector3(0.0, 0.05, 0.0), "brass", root, Vector3(1.0, 0.85, 1.0))
			_add_cyl(0.16, 0.05, Vector3(0.0, -0.08, 0.0), "gold", root)
			_add_torus(0.03, 0.07, Vector3(0.0, 0.2, 0.0), "gold", root, Vector3(PI * 0.5, 0.0, 0.0))
		"harvest_crown":
			_add_torus(0.1, 0.16, Vector3.ZERO, "gold", root, Vector3(PI * 0.5, 0.0, 0.0))
			for i in 6:
				var a3 := TAU * float(i) / 6.0
				_add_cyl(0.02, 0.12, Vector3(cos(a3) * 0.14, 0.06, sin(a3) * 0.14), "gold", root,
					Vector3.ZERO, 0.0)
		_:
			_add_box(Vector3(0.2, 0.2, 0.2), Vector3.ZERO, "gold", root)
	return root


# ------------------------------------------------------------------ small finds

func _build_small_room() -> void:
	var mid := (WALL_FAR + SMALL_FAR) * 0.5
	var length := WALL_FAR - SMALL_FAR
	_add_box(Vector3(SMALL_HALF_W * 2.0, 0.3, length),
		Vector3(0.0, -0.15, mid), "floor")
	_solid(Vector3(SMALL_HALF_W * 2.0, 0.3, length), Vector3(0.0, -0.15, mid))
	_add_box(Vector3(SMALL_HALF_W * 2.0, 0.3, length),
		Vector3(0.0, SMALL_H + 0.15, mid), "ceiling")
	# Far wall and the two sides.
	_add_box(Vector3(SMALL_HALF_W * 2.0, SMALL_H, 0.3), Vector3(0.0, SMALL_H * 0.5, SMALL_FAR), "wall")
	_solid(Vector3(SMALL_HALF_W * 2.0, SMALL_H, 0.3), Vector3(0.0, SMALL_H * 0.5, SMALL_FAR))
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.3, SMALL_H, length),
			Vector3(side * SMALL_HALF_W, SMALL_H * 0.5, mid), "wall")
		_solid(Vector3(0.3, SMALL_H, length), Vector3(side * SMALL_HALF_W, SMALL_H * 0.5, mid))
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.5, SMALL_H, 0.6), Vector3(side * (ARCH_HALF + 0.25), SMALL_H * 0.5, WALL_FAR + 0.3), "wall_dark")
		_solid(Vector3(0.5, SMALL_H, 0.6), Vector3(side * (ARCH_HALF + 0.25), SMALL_H * 0.5, WALL_FAR + 0.3))
	_add_label("SMALL FINDS", Vector3(0.0, SMALL_H - 0.45, SMALL_FAR + 0.2), 0.0, 0.0055, 54, GOLD)

	# A table down the middle for the collection's running total.
	_add_box(Vector3(1.2, 0.08, 1.2), Vector3(0.0, 0.9, -21.9), "stone")
	_add_box(Vector3(0.3, 0.9, 0.3), Vector3(0.0, 0.45, -21.9), "plinth")
	_solid(Vector3(1.2, 1.0, 1.2), Vector3(0.0, 0.5, -21.9))

	# Two sconces so the room is dim, not black.
	for side in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(side * (SMALL_HALF_W - 0.5), 2.6, -19.0)
		lamp.light_color = WARM
		lamp.light_energy = 0.7
		lamp.omni_range = 9.0
		lamp.shadow_enabled = false
		add_child(lamp)


## One shelf slot per collected item type, plus the running total on the table.
func _build_finds(data: Dictionary) -> void:
	for child in _finds_root.get_children():
		_finds_root.remove_child(child)
		child.queue_free()
	var names: Array = data.keys()
	names.sort()
	var total_items := 0
	var total_value := 0
	for key in names:
		total_items += int((data[key] as Dictionary).get("count", 0))
		total_value += int((data[key] as Dictionary).get("value", 0))

	# Six slots down each side wall: three along the wall, two shelves high, so
	# the whole collection reads in one look from the arch. Item types alternate
	# walls as they are laid out, so a young collection fills both sides instead
	# of leaving the right wall bare until the seventh type turns up.
	for i in names.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var slot := i / 2
		var tier := slot / 3
		var along := slot % 3
		var z := -17.3 - float(along) * 1.7
		var x := side * (SMALL_HALF_W - 0.45)
		var y := 1.15 + float(tier) * 0.72
		_shelf_item(str(names[i]), int((data[names[i]] as Dictionary).get("count", 0)),
			int((data[names[i]] as Dictionary).get("value", 0)),
			Vector3(x, y, z), -side)

	# The total, on the table in the middle of the room.
	_add_label("SMALL FINDS COLLECTED", Vector3(0.0, 1.32, -21.9), 0.0, 0.0026, 30,
		Color(0.78, 0.82, 0.9))
	_add_label("%d item%s  ·  $%d" % [total_items, "" if total_items == 1 else "s", total_value],
		Vector3(0.0, 1.12, -21.9), 0.0, 0.0042, 44, GOLD)
	if names.is_empty():
		_add_label("Nothing on the shelves yet.\nExtract loot to fill them.",
			Vector3(0.0, 1.9, SMALL_FAR + 0.35), 0.0, 0.0034, 34, Color(0.6, 0.65, 0.74))


func _shelf_item(item_name: String, count: int, value: int, pos: Vector3, facing: float) -> void:
	_add_box(Vector3(0.4, 0.06, 0.4), pos, "stone", _finds_root)
	_add_box(Vector3(0.3, 0.5, 0.3), pos + Vector3(0.0, 0.3, 0.0), "plinth", _finds_root)
	var swatch: Color = SHELF_SWATCHES[absi(item_name.hash()) % SHELF_SWATCHES.size()]
	var mat := _mat(swatch, 0.5, 0.2)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.22, 0.22, 0.22)
	var cube := MeshInstance3D.new()
	cube.mesh = mesh
	cube.material_override = mat
	cube.position = pos + Vector3(0.0, 0.68, 0.0)
	cube.rotation = Vector3(0.0, 0.5, 0.3)
	_finds_root.add_child(cube)
	var label := _add_label(item_name, pos + Vector3(facing * 0.28, 0.42, 0.0),
		PI * 0.5 * facing, 0.0022, 26, Color(0.88, 0.9, 0.95), _finds_root)
	label.name = "Find"
	var detail := _add_label("x%d  ·  $%d" % [count, value], pos + Vector3(facing * 0.28, 0.3, 0.0),
		PI * 0.5 * facing, 0.0018, 22, Color(0.66, 0.72, 0.82), _finds_root)
	detail.name = "FindDetail"


# ------------------------------------------------------------------ overlay

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "Overlay"
	_overlay.layer = 5
	_overlay.visible = false
	add_child(_overlay)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(root)

	title_label = Label.new()
	title_label.text = "THE FREE MUSEUM"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	title_label.position = Vector2(40, 26)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_label)

	summary_label = Label.new()
	summary_label.text = "Night exhibits: 0 / 8"
	summary_label.add_theme_font_size_override("font_size", 15)
	summary_label.add_theme_color_override("font_color", Color(0.74, 0.79, 0.88))
	summary_label.position = Vector2(40, 56)
	summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(summary_label)

	hint_label = Label.new()
	hint_label.text = "X closes the museum   ·   Esc also closes it"
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.74))
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.position = Vector2(-220, -46)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)

	# The close button: the room's one way out, in the corner where a window's
	# close button belongs.
	_close_button = Button.new()
	_close_button.name = "Close"
	_close_button.text = "X"
	_close_button.add_theme_font_size_override("font_size", 20)
	_close_button.custom_minimum_size = Vector2(44, 36)
	_close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_close_button.position = Vector2(-64, 24)
	_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.pressed.connect(_on_close_pressed)
	root.add_child(_close_button)

	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_veil)


func _update_summary(data: Dictionary, unlocked: Dictionary) -> void:
	var items := 0
	var total := 0
	for key in data:
		items += int((data[key] as Dictionary).get("count", 0))
		total += int((data[key] as Dictionary).get("value", 0))
	if summary_label != null:
		summary_label.text = "Night exhibits: %d / %d   ·   Item types: %d   ·   Total finds: %d   ·   Lifetime value: $%d" % [
			earned_count(), Unlocks.count(), data.size(), items, total]


func _fade_in() -> void:
	if _veil == null:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_veil.color = Color(0, 0, 0, 1)
	_fade = create_tween()
	_fade.tween_property(_veil, "color", Color(0, 0, 0, 0), 0.45)


func _fade_out() -> void:
	if _veil == null:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_veil, "color", Color(0, 0, 0, 1), 0.28)
	await _fade.finished


func _on_visibility_changed() -> void:
	if _overlay != null and not visible:
		_overlay.visible = false


# ------------------------------------------------------------------ sound

func _build_audio() -> void:
	# A room bus with a short reverb: the whole point is that footsteps come
	# back off the far wall.
	var idx := AudioServer.get_bus_index("Museum")
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "Museum")
		AudioServer.set_bus_send(idx, "Master")
		AudioServer.set_bus_volume_db(idx, -2.0)
		if AudioServer.get_bus_effect_count(idx) == 0:
			var reverb := AudioEffectReverb.new()
			reverb.room_size = 0.78
			reverb.damping = 0.5
			reverb.wet = 0.22
			reverb.dry = 0.85
			reverb.predelay_msec = 28.0
			reverb.spread = 0.6
			AudioServer.add_bus_effect(idx, reverb)


## The footsteps (and everything else on SFX) get the room's tail while the
## player is inside, and lose it again on the way out.
func _reverb_on_sfx() -> void:
	var idx := AudioServer.get_bus_index("SFX")
	if idx == -1 or AudioServer.get_bus_effect_count(idx) > 0:
		return
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.7
	reverb.damping = 0.55
	reverb.wet = 0.3
	reverb.dry = 0.8
	reverb.predelay_msec = 32.0
	AudioServer.add_bus_effect(idx, reverb)


func _reverb_off_sfx() -> void:
	var idx := AudioServer.get_bus_index("SFX")
	if idx == -1:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectReverb:
			AudioServer.remove_bus_effect(idx, i)
			return


func _room_tone_on() -> void:
	_reverb_on_sfx()
	Music.stop()
	if not _room_tone.is_empty():
		for p in _room_tone:
			if is_instance_valid(p) and not p.playing:
				p.play()
		return
	for spec in [["res://assets/audio/ambient/drone.wav", -20.0, 0.92],
			["res://assets/audio/ambient/pad_hum.wav", -24.0, 1.0]]:
		var path: String = str(spec[0])
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path)
		if stream is AudioStreamWAV:
			var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bytes := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			if wav.stereo:
				bytes *= 2
			wav.loop_end = wav.data.size() / maxi(bytes, 1)
			stream = wav
		var p := AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.stream = stream
		p.volume_db = float(spec[1])
		p.pitch_scale = float(spec[2])
		add_child(p)
		p.play()
		_room_tone.append(p)


func _room_tone_off() -> void:
	_reverb_off_sfx()
	for p in _room_tone:
		if is_instance_valid(p):
			p.stop()


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _exiting:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_request_exit()



func _on_close_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	_request_exit()

func _request_exit() -> void:
	if _exiting:
		return
	_exiting = true
	Sfx.play("ui_select", 0.9, -12.0)
	await _fade_out()
	back_requested.emit()


# ------------------------------------------------------------------ tick

func _process(delta: float) -> void:
	if not visible:
		return
	for item in _artifacts:
		if is_instance_valid(item):
			item.rotation.y += float(item.get_meta("spin", 0.25)) * delta
