class_name ClayKit
extends RefCounted

static func build_buddy(root: MeshInstance3D, rusty: bool, base: Color) -> void:
	if rusty:
		_build_rusty(root, base)
	else:
		_build_bolt(root, base)

static func build_monster(root: MeshInstance3D, watcher: bool, base: Color) -> void:
	if watcher:
		_build_watcher(root, base)
	else:
		_build_listener(root, base)

static func _build_bolt(root: MeshInstance3D, base: Color) -> void:
	var limb := base.darkened(0.1)
	var cream := Color(0.98, 0.96, 0.9)
	var ink := Color(0.1, 0.09, 0.14)
	var pink := Color(0.9, 0.58, 0.55)
	_add(root, _sphere(0.34, 0.64, 16, 8), base.lightened(0.03),
		Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(1, 0.96, 1))
	# antenna
	_add(root, _cylinder(0.014, 0.022, 0.28), Color(0.72, 0.74, 0.8),
		Vector3(0, 0.92, 0.02), Vector3(0, 0, 0.06), Vector3.ONE, 0.7)
	_add(root, _sphere(0.055, 0.11, 12, 6), base.lightened(0.18),
		Vector3(0.008, 1.07, 0.02))
	# big friendly eyes
	_add(root, _sphere(0.105, 0.21, 12, 6), cream,
		Vector3(-0.125, 0.6, -0.285), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.105, 0.21, 12, 6), cream,
		Vector3(0.125, 0.6, -0.285), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.052, 0.104, 10, 5), ink,
		Vector3(-0.125, 0.6, -0.372), Vector3.ZERO, Vector3(1, 1, 0.6), 0.25, false)
	_add(root, _sphere(0.052, 0.104, 10, 5), ink,
		Vector3(0.125, 0.6, -0.372), Vector3.ZERO, Vector3(1, 1, 0.6), 0.25, false)
	_add(root, _sphere(0.02, 0.04, 8, 4), Color(1, 1, 1),
		Vector3(-0.145, 0.62, -0.405), Vector3.ZERO, Vector3.ONE, 0.1, false)
	_add(root, _sphere(0.02, 0.04, 8, 4), Color(1, 1, 1),
		Vector3(0.145, 0.62, -0.405), Vector3.ZERO, Vector3.ONE, 0.1, false)
	_add(root, _sphere(0.05, 0.1, 10, 5), ink,
		Vector3(0, 0.4, -0.33), Vector3.ZERO, Vector3(1.4, 0.5, 0.6), 0.8, false)
	_add(root, _sphere(0.06, 0.12, 8, 4), pink,
		Vector3(-0.19, 0.43, -0.33), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	_add(root, _sphere(0.06, 0.12, 8, 4), pink,
		Vector3(0.19, 0.43, -0.33), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	# stubby arms
	_add(root, _capsule(0.07, 0.3), base,
		Vector3(-0.37, 0, 0), Vector3(0, 0, -0.3))
	_add(root, _capsule(0.07, 0.3), base,
		Vector3(0.37, 0, 0), Vector3(0, 0, 0.3))
	_add(root, _sphere(0.09, 0.18, 10, 5), limb, Vector3(-0.415, -0.145, -0.02))
	_add(root, _sphere(0.09, 0.18, 10, 5), limb, Vector3(0.415, -0.145, -0.02))
	# stubby legs and clay feet
	_add(root, _capsule(0.06, 0.4), limb, Vector3(-0.15, -0.55, 0))
	_add(root, _capsule(0.06, 0.4), limb, Vector3(0.15, -0.55, 0))
	_add(root, _sphere(0.14, 0.28, 12, 6), limb,
		Vector3(-0.15, -0.8, -0.06), Vector3.ZERO, Vector3(1, 0.55, 1.45))
	_add(root, _sphere(0.14, 0.28, 12, 6), limb,
		Vector3(0.15, -0.8, -0.06), Vector3.ZERO, Vector3(1, 0.55, 1.45))
	# robot belly panel
	_add(root, _sphere(0.16, 0.32, 12, 6), Color(0.82, 0.87, 0.93),
		Vector3(0, -0.1, -0.35), Vector3.ZERO, Vector3(1.05, 0.95, 0.28), 0.8, false)

static func _build_rusty(root: MeshInstance3D, base: Color) -> void:
	var limb := base.darkened(0.1)
	var cream := Color(0.98, 0.94, 0.84)
	var ink := Color(0.14, 0.08, 0.07)
	var pink := Color(0.92, 0.52, 0.45)
	_add(root, _sphere(0.37, 0.62, 16, 8), base.lightened(0.02),
		Vector3(0, 0.47, 0.01), Vector3.ZERO, Vector3(1.06, 0.94, 1))
	# crooked antenna
	_add(root, _cylinder(0.015, 0.022, 0.22), Color(0.74, 0.7, 0.62),
		Vector3(0.06, 0.85, 0.02), Vector3(0, 0, 0.3), Vector3.ONE, 0.7)
	_add(root, _sphere(0.05, 0.1, 12, 6), base.lightened(0.18),
		Vector3(0.03, 0.955, 0.02))
	# mismatched eyes
	_add(root, _sphere(0.135, 0.27, 12, 6), cream,
		Vector3(-0.145, 0.58, -0.27), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.085, 0.17, 12, 6), cream,
		Vector3(0.135, 0.56, -0.3), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.07, 0.14, 10, 5), ink,
		Vector3(-0.145, 0.58, -0.365), Vector3.ZERO, Vector3(1, 1, 0.6), 0.25, false)
	_add(root, _sphere(0.038, 0.076, 8, 4), ink,
		Vector3(0.135, 0.56, -0.375), Vector3.ZERO, Vector3(1, 1, 0.6), 0.25, false)
	_add(root, _sphere(0.024, 0.048, 8, 4), Color(1, 1, 1),
		Vector3(-0.17, 0.605, -0.405), Vector3.ZERO, Vector3.ONE, 0.1, false)
	_add(root, _sphere(0.018, 0.036, 8, 4), Color(1, 1, 1),
		Vector3(0.148, 0.578, -0.397), Vector3.ZERO, Vector3.ONE, 0.1, false)
	_add(root, _sphere(0.055, 0.11, 10, 5), ink,
		Vector3(0.03, 0.34, -0.34), Vector3(0, 0, 0.2), Vector3(1.5, 0.55, 0.6), 0.8, false)
	_add(root, _sphere(0.06, 0.12, 8, 4), pink,
		Vector3(-0.21, 0.4, -0.355), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	_add(root, _sphere(0.06, 0.12, 8, 4), pink,
		Vector3(0.21, 0.37, -0.355), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	# uneven stubby arms
	_add(root, _capsule(0.07, 0.34), base,
		Vector3(-0.38, 0, 0), Vector3(0, 0, -0.55))
	_add(root, _capsule(0.07, 0.26), base,
		Vector3(0.35, 0.03, 0), Vector3(0, 0, 0.25))
	_add(root, _sphere(0.09, 0.18, 10, 5), limb, Vector3(-0.47, -0.15, -0.02))
	_add(root, _sphere(0.09, 0.18, 10, 5), limb, Vector3(0.38, -0.1, -0.02))
	# stubby legs, one bigger foot
	_add(root, _capsule(0.06, 0.4), limb, Vector3(-0.15, -0.55, 0))
	_add(root, _capsule(0.06, 0.4), limb, Vector3(0.15, -0.55, 0))
	_add(root, _sphere(0.15, 0.3, 12, 6), limb,
		Vector3(-0.15, -0.8, -0.06), Vector3.ZERO, Vector3(1, 0.55, 1.45))
	_add(root, _sphere(0.12, 0.24, 12, 6), limb,
		Vector3(0.15, -0.8, -0.06), Vector3.ZERO, Vector3(1, 0.55, 1.45))
	# lighter clay patches
	_add(root, _sphere(0.1, 0.2, 10, 5), base.lightened(0.2),
		Vector3(-0.17, -0.05, -0.36), Vector3.ZERO, Vector3(1, 0.8, 0.3), 0.95, false)
	_add(root, _sphere(0.1, 0.2, 10, 5), base.lightened(0.2),
		Vector3(0.17, -0.05, -0.36), Vector3.ZERO, Vector3(1, 0.8, 0.3), 0.95, false)

static func _build_watcher(root: MeshInstance3D, base: Color) -> void:
	var limb := base.darkened(0.1)
	var belly := base.lightened(0.18)
	var cream := Color(0.98, 0.93, 0.82)
	var ink := Color(0.16, 0.08, 0.08)
	_add(root, _sphere(0.5, 0.9, 16, 8), base.lightened(0.04),
		Vector3(0, 0.8, 0), Vector3.ZERO, Vector3(1.02, 0.95, 0.96))
	# floppy ears
	_add(root, _sphere(0.26, 0.55, 12, 6), limb,
		Vector3(-0.48, 0.82, 0.02), Vector3(0, 0, 0.55), Vector3(0.55, 1, 0.28))
	_add(root, _sphere(0.26, 0.55, 12, 6), limb,
		Vector3(0.48, 0.82, 0.02), Vector3(0, 0, -0.55), Vector3(0.55, 1, 0.28))
	# one huge glossy eye
	_add(root, _sphere(0.3, 0.56, 16, 8), cream,
		Vector3(0, 0.94, -0.4), Vector3.ZERO, Vector3(0.95, 1, 0.8), 0.35, false)
	_add(root, _sphere(0.17, 0.32, 12, 6), Color(0.22, 0.1, 0.06),
		Vector3(0, 0.94, -0.63), Vector3.ZERO, Vector3(1, 1, 0.55), 0.15, false)
	_add(root, _sphere(0.07, 0.14, 10, 5), Color(0.03, 0.02, 0.03),
		Vector3(0, 0.94, -0.71), Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false)
	_add(root, _sphere(0.035, 0.07, 8, 4), Color(1, 1, 1),
		Vector3(0.08, 1.0, -0.745), Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false)
	_add(root, _sphere(0.12, 0.12, 10, 5), ink,
		Vector3(0, 0.53, -0.46), Vector3(0, 0, 0.12), Vector3(1.35, 0.45, 0.4), 0.8, false)
	# stubby arms
	_add(root, _capsule(0.1, 0.5), base,
		Vector3(-0.64, 0.05, -0.02), Vector3(0, 0, -0.25))
	_add(root, _capsule(0.1, 0.5), base,
		Vector3(0.64, 0.05, -0.02), Vector3(0, 0, 0.25))
	_add(root, _sphere(0.12, 0.24, 10, 5), limb, Vector3(-0.72, -0.22, -0.04))
	_add(root, _sphere(0.12, 0.24, 10, 5), limb, Vector3(0.72, -0.22, -0.04))
	# tiny legs, big feet
	_add(root, _capsule(0.055, 0.5), limb, Vector3(-0.2, -0.75, 0))
	_add(root, _capsule(0.055, 0.5), limb, Vector3(0.2, -0.75, 0))
	_add(root, _sphere(0.16, 0.2, 12, 6), limb,
		Vector3(-0.22, -1.0, -0.1), Vector3.ZERO, Vector3(1, 0.55, 1.5))
	_add(root, _sphere(0.16, 0.2, 12, 6), limb,
		Vector3(0.22, -1.0, -0.1), Vector3.ZERO, Vector3(1, 0.55, 1.5))
	# clay belly spots
	_add(root, _sphere(0.1, 0.2, 10, 5), belly,
		Vector3(-0.2, 0.5, -0.53), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	_add(root, _sphere(0.1, 0.2, 10, 5), belly,
		Vector3(0.2, 0.5, -0.53), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)

static func _build_listener(root: MeshInstance3D, base: Color) -> void:
	var limb := base.darkened(0.1)
	var belly := base.lightened(0.18)
	var inner := Color(0.88, 0.52, 0.6)
	var ink := Color(0.14, 0.07, 0.13)
	_add(root, _sphere(0.52, 0.94, 16, 8), base.lightened(0.04),
		Vector3(0, 0.82, 0), Vector3.ZERO, Vector3(1.06, 0.94, 1))
	# oversized floppy ears
	_add(root, _sphere(0.34, 0.9, 12, 6), base,
		Vector3(-0.55, 1.0, 0.03), Vector3(0, 0, 0.32), Vector3(0.5, 1, 0.28))
	_add(root, _sphere(0.34, 0.9, 12, 6), base,
		Vector3(0.55, 1.0, 0.03), Vector3(0, 0, -0.32), Vector3(0.5, 1, 0.28))
	_add(root, _sphere(0.26, 0.7, 10, 5), inner,
		Vector3(-0.57, 1.02, -0.08), Vector3(0, 0, 0.32), Vector3(0.42, 0.85, 0.12), 0.95, false)
	_add(root, _sphere(0.26, 0.7, 10, 5), inner,
		Vector3(0.57, 1.02, -0.08), Vector3(0, 0, -0.32), Vector3(0.42, 0.85, 0.12), 0.95, false)
	# tiny squinty eyes
	_add(root, _sphere(0.09, 0.18, 10, 5), ink,
		Vector3(-0.17, 0.98, -0.49), Vector3(0, 0, -0.1), Vector3(1, 0.45, 0.5), 0.7, false)
	_add(root, _sphere(0.09, 0.18, 10, 5), ink,
		Vector3(0.17, 0.98, -0.49), Vector3(0, 0, 0.1), Vector3(1, 0.45, 0.5), 0.7, false)
	# wide silly mouth
	_add(root, _sphere(0.2, 0.3, 12, 6), Color(0.13, 0.06, 0.1),
		Vector3(0, 0.5, -0.42), Vector3.ZERO, Vector3(1.5, 0.42, 0.45), 0.9, false)
	# stubby arms
	_add(root, _capsule(0.1, 0.46), base,
		Vector3(-0.64, 0.02, -0.02), Vector3(0, 0, -0.2))
	_add(root, _capsule(0.1, 0.46), base,
		Vector3(0.64, 0.02, -0.02), Vector3(0, 0, 0.2))
	_add(root, _sphere(0.13, 0.26, 10, 5), limb, Vector3(-0.7, -0.22, -0.04))
	_add(root, _sphere(0.13, 0.26, 10, 5), limb, Vector3(0.7, -0.22, -0.04))
	# short legs, flat feet
	_add(root, _capsule(0.06, 0.42), limb, Vector3(-0.22, -0.79, 0))
	_add(root, _capsule(0.06, 0.42), limb, Vector3(0.22, -0.79, 0))
	_add(root, _sphere(0.18, 0.24, 12, 6), limb,
		Vector3(-0.24, -1.0, -0.1), Vector3.ZERO, Vector3(1, 0.5, 1.5))
	_add(root, _sphere(0.18, 0.24, 12, 6), limb,
		Vector3(0.24, -1.0, -0.1), Vector3.ZERO, Vector3(1, 0.5, 1.5))
	# clay belly spots
	_add(root, _sphere(0.1, 0.2, 10, 5), belly,
		Vector3(-0.2, 0.5, -0.53), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)
	_add(root, _sphere(0.1, 0.2, 10, 5), belly,
		Vector3(0.2, 0.5, -0.53), Vector3.ZERO, Vector3(1, 0.7, 0.35), 0.95, false)

static func _add(root: MeshInstance3D, part_mesh: Mesh, color: Color, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE, rough := 0.95,
		shadows := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = part_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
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
	m.radial_segments = 8
	m.rings = 4
	return m

static func _cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = 8
	return m
