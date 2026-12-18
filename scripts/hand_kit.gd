class_name HandKit
extends RefCounted

## Builds the first-person hands.
##
## The old viewmodel was a sphere with three bumps on it: no wrist, no knuckles
## and no fingers, so it read as a mitten. This builds an actual gloved hand -
## palm, four two-joint fingers, a thumb, a knuckle plate, a cuff and a sleeve -
## and keeps the same `LeftHand` / `RightHand` pivots player.gd animates.

const SLEEVE := Color(0.15, 0.17, 0.21)
const SLEEVE_DARK := Color(0.10, 0.11, 0.14)
const GLOVE := Color(0.21, 0.18, 0.16)
const GLOVE_LIGHT := Color(0.29, 0.25, 0.22)
const SKIN := Color(0.55, 0.37, 0.28)
const BRASS := Color(0.80, 0.63, 0.30)

## `side` is +1 for the right hand and -1 for the left. Everything that has to
## mirror - finger order, thumb side, tilt - is multiplied by it.
static func build(hand: Node3D, side: float) -> void:
	var pose := Node3D.new()
	pose.name = "Pose"
	pose.position = Vector3(0.0, 0.0, 0.0)
	pose.rotation = Vector3(deg_to_rad(-4.0), deg_to_rad(15.0) * side, deg_to_rad(8.0) * side)
	hand.add_child(pose)

	# Sleeve, cuff and wrist. The forearm runs down out of frame.
	_add(pose, _cylinder(0.052, 0.078, 0.40, 14), SLEEVE,
		Vector3(0.0, -0.27, 0.055), Vector3(deg_to_rad(9.0), 0, 0), Vector3.ONE, 0.95)
	_add(pose, _cylinder(0.082, 0.086, 0.022, 14), SLEEVE_DARK,
		Vector3(0.0, -0.085, 0.028), Vector3(deg_to_rad(9.0), 0, 0), Vector3.ONE, 0.9)
	_add(pose, _cylinder(0.062, 0.062, 0.016, 14), BRASS,
		Vector3(0.0, -0.072, 0.026), Vector3(deg_to_rad(9.0), 0, 0), Vector3.ONE, 0.35, true, 0.6)
	_add(pose, _cylinder(0.052, 0.056, 0.05, 12), GLOVE,
		Vector3(0.0, -0.035, 0.012), Vector3(deg_to_rad(9.0), 0, 0), Vector3.ONE, 0.9)

	# Palm and the back of the hand.
	_add(pose, _sphere(0.056, 0.112, 14, 7), GLOVE,
		Vector3(0.0, 0.0, -0.048), Vector3(deg_to_rad(-6.0), 0, 0), Vector3(1.02, 0.86, 1.62), 0.9)
	_add(pose, _sphere(0.05, 0.10, 14, 7), GLOVE_LIGHT,
		Vector3(0.0, 0.026, -0.05), Vector3(deg_to_rad(-6.0), 0, 0), Vector3(1.0, 0.5, 1.4), 0.9)
	# Brass knuckle plate over the knuckles.
	_add(pose, _box(0.092, 0.016, 0.042), BRASS,
		Vector3(0.0, 0.05, -0.098), Vector3(deg_to_rad(-16.0), 0, 0), Vector3.ONE, 0.4, true, 0.55)
	_add(pose, _box(0.02, 0.02, 0.02), BRASS, Vector3(0.0, 0.056, -0.12), Vector3.ZERO, Vector3.ONE, 0.4, false, 0.55)

	# Four fingers: two segments each, curled into a relaxed grip.
	var spread := [-0.050, -0.017, 0.017, 0.050]
	var lengths := [0.050, 0.055, 0.050, 0.041]
	var curls := [0.85, 0.95, 1.0, 0.9]
	for i in 4:
		var x: float = spread[i] * side
		var root := Node3D.new()
		root.name = "Finger%d" % (i + 1)
		root.position = Vector3(x, 0.028, -0.106)
		root.rotation = Vector3(deg_to_rad(-96.0), deg_to_rad(3.0) * (x * 14.0), 0.0)
		pose.add_child(root)
		var prox: float = lengths[i]
		_add(root, _capsule(0.0155, prox), GLOVE, Vector3(0, prox * 0.5, 0), Vector3.ZERO, Vector3.ONE, 0.9)
		var joint := Node3D.new()
		joint.name = "Joint%d" % (i + 1)
		joint.position = Vector3(0, prox, 0)
		joint.rotation = Vector3(deg_to_rad(-58.0) * float(curls[i]), 0, 0)
		root.add_child(joint)
		var dist: float = prox * 0.78
		_add(joint, _capsule(0.0142, dist), GLOVE_LIGHT, Vector3(0, dist * 0.5, 0), Vector3.ZERO, Vector3.ONE, 0.8)
		_add(joint, _sphere(0.0135, 0.027, 10, 5), GLOVE_LIGHT, Vector3(0, dist, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0), 0.75)

	# Thumb: two segments across the palm, on the inward side.
	var thumb := Node3D.new()
	thumb.name = "Thumb"
	thumb.position = Vector3(-0.052 * side, -0.012, -0.045)
	thumb.rotation = Vector3(deg_to_rad(-62.0), deg_to_rad(-34.0) * side, 0)
	pose.add_child(thumb)
	_add(thumb, _capsule(0.0175, 0.048), GLOVE, Vector3(0, 0.024, 0), Vector3.ZERO, Vector3.ONE, 0.9)
	var thumb_joint := Node3D.new()
	thumb_joint.name = "ThumbJoint"
	thumb_joint.position = Vector3(0, 0.048, 0)
	thumb_joint.rotation = Vector3(deg_to_rad(-40.0), 0, 0)
	thumb.add_child(thumb_joint)
	_add(thumb_joint, _capsule(0.0155, 0.038), GLOVE_LIGHT, Vector3(0, 0.019, 0), Vector3.ZERO, Vector3.ONE, 0.8)
	_add(thumb_joint, _sphere(0.0145, 0.029, 10, 5), GLOVE_LIGHT, Vector3(0, 0.038, 0), Vector3.ZERO, Vector3.ONE, 0.75)

static func _add(root: Node3D, part_mesh: Mesh, color: Color, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE, rough := 0.9,
		shadows := false, emit := 0.0, metal := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = part_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	part.material_override = mat
	part.position = pos
	part.rotation = rot
	part.scale = scl
	if not shadows:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	return part

static func _sphere(radius: float, height: float, segments := 12, rings := 6) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = rings
	return m

static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 10
	m.rings = 4
	return m

static func _cylinder(top_radius: float, bottom_radius: float, height: float,
		segments := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = segments
	return m

static func _box(w: float, h: float, d: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(w, h, d)
	return m
