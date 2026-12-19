extends Node3D

## Bakes a NavigationMesh for the level at load time.
## Uses procedural box/prism triangle faces (no RenderingServer GPU readback)
## from CSGBox3D rooms/walls and StaticBody3D props/hide spots.

signal nav_ready

@export var agent_radius := 0.5
@export var agent_height := 2.0
@export var agent_max_climb := 0.5
@export var cell_size := 0.25

var region: NavigationRegion3D
var _unit_box_faces: PackedVector3Array

func _ready() -> void:
	_unit_box_faces = _build_unit_box_faces()
	call_deferred("_bake")

func _bake() -> void:
	var level := get_parent()
	if level == null:
		return
	var source := NavigationMeshSourceGeometryData3D.new()
	var count := 0

	for node in level.find_children("*", "CSGBox3D", true, false):
		var csg := node as CSGBox3D
		if csg.size.x < 0.05 or csg.size.z < 0.05:
			continue
		_add_box_faces(source, csg.global_transform, csg.size)
		count += 1

	for node in level.find_children("*", "StaticBody3D", true, false):
		# A shelf plank or a bench top is a perch for loot, not an obstacle: it
		# must not cut the navmesh the crew and the monsters were tuned against.
		if node.is_in_group("nav_skip"):
			continue
		for child in node.get_children():
			if not (child is CollisionShape3D):
				continue
			var col := child as CollisionShape3D
			if col.disabled or col.shape == null:
				continue
			if col.shape is BoxShape3D:
				_add_box_faces(source, col.global_transform, (col.shape as BoxShape3D).size)
				count += 1
			elif col.shape is CylinderShape3D:
				var cyl := col.shape as CylinderShape3D
				var d := cyl.radius * 2.0
				_add_box_faces(source, col.global_transform, Vector3(d, cyl.height, d))
				count += 1

	if count == 0:
		return

	var nav := NavigationMesh.new()
	nav.cell_size = cell_size
	nav.cell_height = cell_size
	nav.agent_radius = agent_radius
	nav.agent_height = agent_height
	nav.agent_max_climb = agent_max_climb
	nav.agent_max_slope = 45.0
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	NavigationServer3D.bake_from_source_geometry_data(nav, source)

	region = NavigationRegion3D.new()
	region.name = "NavRegion"
	region.navigation_mesh = nav
	add_child(region)
	nav_ready.emit()

func _add_box_faces(source: NavigationMeshSourceGeometryData3D, xform: Transform3D, size: Vector3) -> void:
	var scaled := Transform3D(xform.basis.scaled(size), xform.origin)
	source.add_faces(_unit_box_faces, scaled)

static func _build_unit_box_faces() -> PackedVector3Array:
	var h := 0.5
	var v := [
		Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h),
		Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h),
	]
	var tris := [
		# top (+Y) and bottom (-Y)
		3, 2, 6, 3, 6, 7,
		0, 5, 1, 0, 4, 5,
		# north (-Z) and south (+Z)
		0, 1, 2, 0, 2, 3,
		4, 7, 6, 4, 6, 5,
		# west (-X) and east (+X)
		0, 3, 7, 0, 7, 4,
		1, 5, 6, 1, 6, 2,
	]
	var faces := PackedVector3Array()
	faces.resize(tris.size())
	for i in tris.size():
		faces[i] = v[tris[i]]
	return faces
