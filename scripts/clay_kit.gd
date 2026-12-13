class_name ClayKit
extends RefCounted

## Builds stylized, articulated clay-toy characters for buddies and monsters.
## Keeps the scene's `$Mesh` as the body root and returns a rig dictionary of
## Node3D pivots so AI scripts can drive walk cycles, carry poses, blinking,
## ear twitches, and chomping animations.

static func build_buddy(root: MeshInstance3D, rusty: bool, base: Color) -> Dictionary:
	if rusty:
		return _build_rusty(root, base)
	return _build_bolt(root, base)

static func build_monster(root: MeshInstance3D, watcher: bool, base: Color,
		egyptian := false) -> Dictionary:
	# Darker clay reads as night creature instead of a toy.
	base = base.darkened(0.34)
	var rig: Dictionary
	if watcher:
		rig = _build_watcher(root, base)
	else:
		rig = _build_listener(root, base)
	_add_tail(root, base)
	_add_toes(root, base)
	_scary_details(root, base, watcher)
	if egyptian:
		_add_egyptian(rig, root, watcher)
	return rig

# ---------------------------------------------------------------- buddies

static func _build_bolt(root: MeshInstance3D, base: Color) -> Dictionary:
	var limb := base.darkened(0.16)
	var shell := base.lightened(0.08)
	var dark_metal := Color(0.16, 0.19, 0.24)
	var steel := Color(0.76, 0.82, 0.90)
	var cream := Color(0.98, 0.96, 0.90)
	var cyan := Color(0.35, 0.92, 1.0)
	var ink := Color(0.08, 0.09, 0.14)
	var pink := Color(0.96, 0.62, 0.62)

	# Torso trim: utility belt + glowing chest core + backpack battery
	_add(root, _cylinder(0.39, 0.39, 0.09, 14), dark_metal, Vector3(0, -0.18, 0), Vector3.ZERO, Vector3.ONE, 0.6)
	_add(root, _box(0.14, 0.09, 0.08), Color(0.95, 0.78, 0.28), Vector3(0, -0.18, -0.37), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.17, 0.34, 12, 6), Color(0.84, 0.89, 0.95), Vector3(0, 0.02, -0.34),
		Vector3.ZERO, Vector3(1.1, 0.95, 0.32), 0.7, false)
	_add(root, _sphere(0.075, 0.15, 10, 5), cyan, Vector3(0, 0.03, -0.39),
		Vector3.ZERO, Vector3(1.0, 1.0, 0.4), 0.2, false, 1.5)
	_add(root, _box(0.3, 0.36, 0.2), steel, Vector3(0, 0.05, 0.33), Vector3.ZERO, Vector3.ONE, 0.45)
	_add(root, _box(0.18, 0.06, 0.04), cyan, Vector3(0, 0.12, 0.43), Vector3.ZERO, Vector3.ONE, 0.2, false, 1.2)

	# Head pivot
	var head := _pivot(root, "Head", Vector3(0, 0.48, 0))
	_add(head, _sphere(0.35, 0.62, 16, 8), shell, Vector3.ZERO, Vector3.ZERO, Vector3(1.04, 0.95, 1.0))
	# Rounded visor screen
	_add(head, _sphere(0.28, 0.42, 14, 7), dark_metal, Vector3(0, 0.04, -0.17),
		Vector3.ZERO, Vector3(1.02, 0.88, 0.75), 0.22, false)
	# Glowing friendly eyes
	var eyes := _pivot(head, "Eyes", Vector3(0, 0.06, -0.35))
	_glow_eye(eyes, Vector3(-0.115, 0, 0), 0.068, cyan, cream)
	_glow_eye(eyes, Vector3(0.115, 0, 0), 0.068, cyan, cream)
	# Ear headphones
	_add(head, _cylinder(0.11, 0.11, 0.08, 12), steel, Vector3(-0.36, 0.04, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.45)
	_add(head, _cylinder(0.11, 0.11, 0.08, 12), steel, Vector3(0.36, 0.04, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.45)
	# Rosy cheeks & friendly smile under visor
	_add(head, _sphere(0.048, 0.096, 8, 4), pink, Vector3(-0.18, -0.1, -0.31), Vector3.ZERO, Vector3(1, 0.7, 0.4), 0.9, false)
	_add(head, _sphere(0.048, 0.096, 8, 4), pink, Vector3(0.18, -0.1, -0.31), Vector3.ZERO, Vector3(1, 0.7, 0.4), 0.9, false)
	_add(head, _sphere(0.045, 0.09, 8, 4), ink, Vector3(0, -0.13, -0.33), Vector3.ZERO, Vector3(1.5, 0.45, 0.5), 0.8, false)
	# Spring antenna
	var antenna := _pivot(head, "Antenna", Vector3(0, 0.3, 0.02))
	_add(antenna, _cylinder(0.015, 0.022, 0.24), steel, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, 0.4)
	_add(antenna, _sphere(0.06, 0.12, 12, 6), cyan, Vector3(0, 0.26, 0), Vector3.ZERO, Vector3.ONE, 0.2, false, 1.6)

	# Articulated arms
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.37, 0.14, 0))
	_add(left_arm, _sphere(0.1, 0.2, 10, 5), steel, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.8, 1), 0.45)
	_add(left_arm, _capsule(0.068, 0.28), shell, Vector3(-0.04, -0.16, 0), Vector3(0, 0, -0.15))
	_add(left_arm, _sphere(0.092, 0.18, 10, 5), limb, Vector3(-0.07, -0.31, -0.03))
	_add(left_arm, _sphere(0.036, 0.07, 8, 4), cream, Vector3(-0.04, -0.33, -0.1), Vector3.ZERO, Vector3.ONE, 0.6, false)

	var right_arm := _pivot(root, "RightArm", Vector3(0.37, 0.14, 0))
	_add(right_arm, _sphere(0.1, 0.2, 10, 5), steel, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.8, 1), 0.45)
	_add(right_arm, _capsule(0.068, 0.28), shell, Vector3(0.04, -0.16, 0), Vector3(0, 0, 0.15))
	_add(right_arm, _sphere(0.092, 0.18, 10, 5), limb, Vector3(0.07, -0.31, -0.03))
	_add(right_arm, _sphere(0.036, 0.07, 8, 4), cream, Vector3(0.04, -0.33, -0.1), Vector3.ZERO, Vector3.ONE, 0.6, false)

	# Articulated legs
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.15, -0.35, 0))
	_add(left_leg, _capsule(0.065, 0.34), limb, Vector3(0, -0.18, 0))
	_add(left_leg, _sphere(0.13, 0.24, 12, 6), dark_metal, Vector3(0, -0.43, -0.05), Vector3.ZERO, Vector3(1, 0.62, 1.4))
	_add(left_leg, _sphere(0.055, 0.1, 8, 4), cream, Vector3(0, -0.45, -0.2), Vector3.ZERO, Vector3(1.15, 0.6, 0.7), 0.5)

	var right_leg := _pivot(root, "RightLeg", Vector3(0.15, -0.35, 0))
	_add(right_leg, _capsule(0.065, 0.34), limb, Vector3(0, -0.18, 0))
	_add(right_leg, _sphere(0.13, 0.24, 12, 6), dark_metal, Vector3(0, -0.43, -0.05), Vector3.ZERO, Vector3(1, 0.62, 1.4))
	_add(right_leg, _sphere(0.055, 0.1, 8, 4), cream, Vector3(0, -0.45, -0.2), Vector3.ZERO, Vector3(1.15, 0.6, 0.7), 0.5)

	return {
		"head": head,
		"eyes": eyes,
		"antenna": antenna,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

static func _build_rusty(root: MeshInstance3D, base: Color) -> Dictionary:
	var limb := base.darkened(0.16)
	var shell := base.lightened(0.05)
	var cream := Color(0.99, 0.94, 0.84)
	var ink := Color(0.14, 0.08, 0.06)
	var brass := Color(0.76, 0.62, 0.34)
	var scarf := Color(0.78, 0.24, 0.22)
	var patch := base.lightened(0.24)
	var amber := Color(1.0, 0.72, 0.2)

	# Scarf collar + patched belly plate + messy backpack
	_add(root, _cylinder(0.32, 0.36, 0.11, 14), scarf, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3.ONE, 0.95)
	_add(root, _box(0.12, 0.22, 0.05), scarf, Vector3(0.14, 0.12, -0.32), Vector3(0, 0, -0.25), Vector3.ONE, 0.95, false)
	_add(root, _sphere(0.14, 0.26, 10, 5), patch, Vector3(0.02, -0.08, -0.34),
		Vector3(0, 0, 0.12), Vector3(1.25, 0.95, 0.3), 0.9, false)
	_add(root, _box(0.26, 0.28, 0.18), brass, Vector3(-0.03, 0.04, 0.33), Vector3(0, 0, 0.12), Vector3.ONE, 0.55)

	# Head pivot (wider, goofy, welded goggles)
	var head := _pivot(root, "Head", Vector3(0, 0.46, 0))
	_add(head, _sphere(0.37, 0.6, 16, 8), shell, Vector3.ZERO, Vector3.ZERO, Vector3(1.08, 0.93, 1.02))
	# Goggle rims
	_add(head, _cylinder(0.145, 0.145, 0.09, 12), brass, Vector3(-0.14, 0.08, -0.29), Vector3(PI * 0.5, 0, 0), Vector3.ONE, 0.45)
	_add(head, _cylinder(0.10, 0.10, 0.09, 12), brass, Vector3(0.135, 0.06, -0.30), Vector3(PI * 0.5, 0, 0), Vector3.ONE, 0.45)
	var eyes := _pivot(head, "Eyes", Vector3(0, 0.07, -0.31))
	_eye(eyes, Vector3(-0.14, 0.01, 0), 0.105, cream, ink, 0.25)
	_eye(eyes, Vector3(0.135, -0.01, -0.01), 0.07, cream, ink, 0.25)
	# Mismatched brows
	_add(head, _box(0.16, 0.032, 0.035), ink, Vector3(-0.14, 0.22, -0.33), Vector3(0, 0, 0.22), Vector3.ONE, 0.9, false)
	_add(head, _box(0.12, 0.03, 0.035), ink, Vector3(0.14, 0.15, -0.34), Vector3(0, 0, -0.28), Vector3.ONE, 0.9, false)
	# Crooked toothy grin
	_add(head, _sphere(0.06, 0.11, 10, 5), ink, Vector3(0.02, -0.14, -0.34),
		Vector3(0, 0, 0.18), Vector3(1.55, 0.55, 0.6), 0.8, false)
	_add(head, _box(0.05, 0.055, 0.02), cream, Vector3(0.09, -0.135, -0.375), Vector3.ZERO, Vector3.ONE, 0.4, false)
	# Stitches
	for i in 3:
		_add(head, _box(0.085, 0.015, 0.015), ink,
			Vector3(-0.26, 0.12 + i * 0.05, -0.25), Vector3(0, 0, 0.55), Vector3.ONE, 0.9, false)
	# Crooked antenna
	var antenna := _pivot(head, "Antenna", Vector3(0.08, 0.28, 0.02))
	_add(antenna, _cylinder(0.016, 0.024, 0.22), brass, Vector3(0.03, 0.11, 0), Vector3(0, 0, -0.28), Vector3.ONE, 0.5)
	_add(antenna, _sphere(0.058, 0.116, 12, 6), amber, Vector3(0.07, 0.22, 0), Vector3.ZERO, Vector3.ONE, 0.2, false, 1.5)

	# Uneven arms
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.39, 0.13, 0))
	_add(left_arm, _sphere(0.095, 0.19, 10, 5), brass, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.85, 1), 0.5)
	_add(left_arm, _capsule(0.07, 0.32), shell, Vector3(-0.06, -0.17, 0), Vector3(0, 0, -0.3))
	_add(left_arm, _sphere(0.095, 0.19, 10, 5), limb, Vector3(-0.11, -0.34, -0.03))

	var right_arm := _pivot(root, "RightArm", Vector3(0.36, 0.14, 0))
	_add(right_arm, _sphere(0.09, 0.18, 10, 5), brass, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.85, 1), 0.5)
	_add(right_arm, _capsule(0.065, 0.26), shell, Vector3(0.04, -0.14, 0), Vector3(0, 0, 0.18))
	_add(right_arm, _sphere(0.09, 0.18, 10, 5), limb, Vector3(0.06, -0.29, -0.02))

	# Articulated legs (one bigger boot)
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.16, -0.35, 0))
	_add(left_leg, _capsule(0.065, 0.34), limb, Vector3(0, -0.18, 0))
	_add(left_leg, _sphere(0.145, 0.25, 12, 6), brass, Vector3(0, -0.43, -0.05), Vector3.ZERO, Vector3(1.05, 0.6, 1.45))

	var right_leg := _pivot(root, "RightLeg", Vector3(0.16, -0.35, 0))
	_add(right_leg, _capsule(0.065, 0.34), limb, Vector3(0, -0.18, 0))
	_add(right_leg, _sphere(0.12, 0.22, 12, 6), ink, Vector3(0, -0.43, -0.05), Vector3.ZERO, Vector3(0.95, 0.58, 1.35))

	return {
		"head": head,
		"eyes": eyes,
		"antenna": antenna,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

# ---------------------------------------------------------------- monsters

static func _build_watcher(root: MeshInstance3D, base: Color) -> Dictionary:
	var limb := base.darkened(0.14)
	var belly := base.lightened(0.22)
	var cream := Color(0.99, 0.95, 0.86)
	var ink := Color(0.14, 0.06, 0.07)
	var inner := Color(0.92, 0.56, 0.56)

	# Belly spots
	_add(root, _sphere(0.14, 0.26, 10, 5), belly, Vector3(0, -0.12, -0.52),
		Vector3.ZERO, Vector3(1.4, 1.0, 0.35), 0.95, false)

	# Head pivot
	var head := _pivot(root, "Head", Vector3(0, 0.58, 0))
	_add(head, _sphere(0.5, 0.9, 16, 8), base.lightened(0.04),
		Vector3(0, 0.22, 0), Vector3.ZERO, Vector3(1.02, 0.95, 0.96))
	# Cute/creepy stubby horns + hair tuft
	_add(head, _cylinder(0.015, 0.085, 0.22, 8), cream, Vector3(-0.24, 0.64, -0.04), Vector3(0.15, 0, 0.35), Vector3.ONE, 0.4)
	_add(head, _cylinder(0.015, 0.085, 0.22, 8), cream, Vector3(0.24, 0.64, -0.04), Vector3(0.15, 0, -0.35), Vector3.ONE, 0.4)
	_add(head, _sphere(0.06, 0.12, 8, 4), limb, Vector3(0, 0.7, 0.02), Vector3.ZERO, Vector3.ONE, 0.95)

	# Articulated floppy ears
	var left_ear := _pivot(head, "LeftEar", Vector3(-0.46, 0.28, 0.02))
	_add(left_ear, _sphere(0.24, 0.52, 12, 6), limb, Vector3(-0.08, -0.04, 0), Vector3(0, 0, 0.5), Vector3(0.55, 1, 0.28))
	_add(left_ear, _sphere(0.15, 0.34, 10, 5), inner, Vector3(-0.1, -0.04, -0.11), Vector3(0, 0, 0.5), Vector3(0.4, 0.85, 0.12), 0.95, false)

	var right_ear := _pivot(head, "RightEar", Vector3(0.46, 0.28, 0.02))
	_add(right_ear, _sphere(0.24, 0.52, 12, 6), limb, Vector3(0.08, -0.04, 0), Vector3(0, 0, -0.5), Vector3(0.55, 1, 0.28))
	_add(right_ear, _sphere(0.15, 0.34, 10, 5), inner, Vector3(0.1, -0.04, -0.11), Vector3(0, 0, -0.5), Vector3(0.4, 0.85, 0.12), 0.95, false)

	# Giant glossy eyeball with articulated pupil & eyelid
	_add(head, _sphere(0.31, 0.58, 16, 8), cream, Vector3(0, 0.34, -0.4),
		Vector3.ZERO, Vector3(0.96, 1.0, 0.78), 0.22, false)
	var eye_pupil := _pivot(head, "EyePupil", Vector3(0, 0.34, -0.62))
	_add(eye_pupil, _sphere(0.165, 0.32, 12, 6), Color(0.85, 0.25, 0.12),
		Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.5), 0.15, false, 0.35)
	_add(eye_pupil, _sphere(0.075, 0.15, 10, 5), Color(0.03, 0.02, 0.03),
		Vector3(0, 0, -0.08), Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false)
	_add(eye_pupil, _sphere(0.036, 0.07, 8, 4), Color(1, 1, 1),
		Vector3(0.075, 0.06, -0.12), Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false)

	var eyelid := _pivot(head, "Eyelid", Vector3(0, 0.54, -0.44))
	_add(eyelid, _sphere(0.28, 0.28, 12, 6), limb, Vector3.ZERO, Vector3(0, 0, 0.08), Vector3(1.12, 0.45, 0.65), 0.9, false)
	for i in 3:
		_add(eyelid, _cylinder(0.008, 0.015, 0.12, 5), ink,
			Vector3(-0.15 + i * 0.15, 0.08, -0.18), Vector3(0.55, 0, -0.25 + i * 0.25), Vector3.ONE, 0.8, false)

	# Articulated jaw/mouth
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.05, -0.42))
	_add(jaw, _sphere(0.14, 0.14, 10, 5), ink, Vector3(0, -0.02, -0.02),
		Vector3(0, 0, 0.08), Vector3(1.45, 0.55, 0.5), 0.8, false)
	for i in 3:
		_add(jaw, _box(0.05, 0.055, 0.03), cream, Vector3(-0.08 + i * 0.08, 0.02, -0.08), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(jaw, _sphere(0.028, 0.056, 8, 4), Color(0.85, 0.95, 1.0),
		Vector3(0.09, -0.08, -0.05), Vector3.ZERO, Vector3(0.8, 1.3, 0.8), 0.1, false)

	# Articulated clawed arms
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.56, 0.16, -0.02))
	_add(left_arm, _capsule(0.1, 0.44), base, Vector3(-0.08, -0.18, 0), Vector3(0, 0, -0.22))
	_add(left_arm, _sphere(0.12, 0.24, 10, 5), limb, Vector3(-0.15, -0.4, -0.03))
	for i in 3:
		_add(left_arm, _cylinder(0.008, 0.03, 0.1, 5), cream,
			Vector3(-0.15 + (i - 1) * 0.06, -0.49, -0.09), Vector3(1.1, 0, 0), Vector3.ONE, 0.4)

	var right_arm := _pivot(root, "RightArm", Vector3(0.56, 0.16, -0.02))
	_add(right_arm, _capsule(0.1, 0.44), base, Vector3(0.08, -0.18, 0), Vector3(0, 0, 0.22))
	_add(right_arm, _sphere(0.12, 0.24, 10, 5), limb, Vector3(0.15, -0.4, -0.03))
	for i in 3:
		_add(right_arm, _cylinder(0.008, 0.03, 0.1, 5), cream,
			Vector3(0.15 + (i - 1) * 0.06, -0.49, -0.09), Vector3(1.1, 0, 0), Vector3.ONE, 0.4)

	# Articulated stomping legs
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.22, -0.46, 0))
	_add(left_leg, _capsule(0.065, 0.46), limb, Vector3(0, -0.26, 0))
	_add(left_leg, _sphere(0.17, 0.22, 12, 6), limb, Vector3(0, -0.54, -0.1), Vector3.ZERO, Vector3(1, 0.55, 1.5))

	var right_leg := _pivot(root, "RightLeg", Vector3(0.22, -0.46, 0))
	_add(right_leg, _capsule(0.065, 0.46), limb, Vector3(0, -0.26, 0))
	_add(right_leg, _sphere(0.17, 0.22, 12, 6), limb, Vector3(0, -0.54, -0.1), Vector3.ZERO, Vector3(1, 0.55, 1.5))

	return {
		"head": head,
		"left_ear": left_ear,
		"right_ear": right_ear,
		"eye_pupil": eye_pupil,
		"eyelid": eyelid,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

static func _build_listener(root: MeshInstance3D, base: Color) -> Dictionary:
	var limb := base.darkened(0.14)
	var belly := base.lightened(0.22)
	var inner := Color(0.92, 0.54, 0.64)
	var ink := Color(0.13, 0.06, 0.12)
	var cream := Color(0.98, 0.95, 0.9)

	_add(root, _sphere(0.15, 0.28, 10, 5), belly, Vector3(0, -0.1, -0.52),
		Vector3.ZERO, Vector3(1.5, 1.0, 0.35), 0.95, false)

	var head := _pivot(root, "Head", Vector3(0, 0.58, 0))
	_add(head, _sphere(0.52, 0.94, 16, 8), base.lightened(0.04),
		Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(1.06, 0.94, 1))

	# Huge articulated acoustic ears
	var left_ear := _pivot(head, "LeftEar", Vector3(-0.48, 0.42, 0.02))
	_add(left_ear, _sphere(0.34, 0.9, 12, 6), base, Vector3(-0.1, 0.02, 0), Vector3(0, 0, 0.34), Vector3(0.5, 1, 0.28))
	_add(left_ear, _sphere(0.26, 0.7, 10, 5), inner, Vector3(-0.12, 0.04, -0.1), Vector3(0, 0, 0.34), Vector3(0.42, 0.85, 0.12), 0.95, false)
	for i in 3:
		_add(left_ear, _sphere(0.05, 0.1, 8, 4), belly, Vector3(-0.17, 0.28 - i * 0.14, -0.07),
			Vector3(0, 0, 0.34), Vector3(0.6, 1, 0.5), 0.95, false)

	var right_ear := _pivot(head, "RightEar", Vector3(0.48, 0.42, 0.02))
	_add(right_ear, _sphere(0.34, 0.9, 12, 6), base, Vector3(0.1, 0.02, 0), Vector3(0, 0, -0.34), Vector3(0.5, 1, 0.28))
	_add(right_ear, _sphere(0.26, 0.7, 10, 5), inner, Vector3(0.12, 0.04, -0.1), Vector3(0, 0, -0.34), Vector3(0.42, 0.85, 0.12), 0.95, false)
	for i in 3:
		_add(right_ear, _sphere(0.05, 0.1, 8, 4), belly, Vector3(0.17, 0.28 - i * 0.14, -0.07),
			Vector3(0, 0, -0.34), Vector3(0.6, 1, 0.5), 0.95, false)

	# Squinty eyes & expressive brows
	_add(head, _sphere(0.09, 0.18, 10, 5), ink, Vector3(-0.17, 0.38, -0.49), Vector3(0, 0, -0.1), Vector3(1, 0.45, 0.5), 0.7, false)
	_add(head, _sphere(0.09, 0.18, 10, 5), ink, Vector3(0.17, 0.38, -0.49), Vector3(0, 0, 0.1), Vector3(1, 0.45, 0.5), 0.7, false)
	_add(head, _box(0.15, 0.03, 0.03), ink, Vector3(-0.17, 0.48, -0.5), Vector3(0, 0, 0.26), Vector3.ONE, 0.9, false)
	_add(head, _box(0.15, 0.03, 0.03), ink, Vector3(0.17, 0.48, -0.5), Vector3(0, 0, -0.26), Vector3.ONE, 0.9, false)

	# Articulated wide toothy mouth
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.05, -0.42))
	_add(jaw, _sphere(0.2, 0.3, 12, 6), Color(0.13, 0.06, 0.1), Vector3(0, -0.02, 0),
		Vector3.ZERO, Vector3(1.5, 0.42, 0.45), 0.9, false)
	for i in 4:
		_add(jaw, _box(0.06, 0.055, 0.03), cream, Vector3(-0.15 + i * 0.1, 0.06, -0.1), Vector3.ZERO, Vector3.ONE, 0.4, false)
	_add(jaw, _sphere(0.1, 0.1, 10, 5), Color(0.88, 0.42, 0.52), Vector3(0, -0.07, -0.08),
		Vector3.ZERO, Vector3(1.4, 0.5, 0.4), 0.6, false)

	var left_arm := _pivot(root, "LeftArm", Vector3(-0.56, 0.14, -0.02))
	_add(left_arm, _capsule(0.1, 0.42), base, Vector3(-0.08, -0.16, 0), Vector3(0, 0, -0.2))
	_add(left_arm, _sphere(0.13, 0.26, 10, 5), limb, Vector3(-0.14, -0.36, -0.03))
	for i in 3:
		_add(left_arm, _cylinder(0.008, 0.03, 0.09, 5), cream,
			Vector3(-0.14 + (i - 1) * 0.06, -0.45, -0.09), Vector3(1.1, 0, 0), Vector3.ONE, 0.4)

	var right_arm := _pivot(root, "RightArm", Vector3(0.56, 0.14, -0.02))
	_add(right_arm, _capsule(0.1, 0.42), base, Vector3(0.08, -0.16, 0), Vector3(0, 0, 0.2))
	_add(right_arm, _sphere(0.13, 0.26, 10, 5), limb, Vector3(0.14, -0.36, -0.03))
	for i in 3:
		_add(right_arm, _cylinder(0.008, 0.03, 0.09, 5), cream,
			Vector3(0.14 + (i - 1) * 0.06, -0.45, -0.09), Vector3(1.1, 0, 0), Vector3.ONE, 0.4)

	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.22, -0.46, 0))
	_add(left_leg, _capsule(0.065, 0.42), limb, Vector3(0, -0.25, 0))
	_add(left_leg, _sphere(0.18, 0.24, 12, 6), limb, Vector3(0, -0.54, -0.1), Vector3.ZERO, Vector3(1, 0.5, 1.5))

	var right_leg := _pivot(root, "RightLeg", Vector3(0.22, -0.46, 0))
	_add(right_leg, _capsule(0.065, 0.42), limb, Vector3(0, -0.25, 0))
	_add(right_leg, _sphere(0.18, 0.24, 12, 6), limb, Vector3(0, -0.54, -0.1), Vector3.ZERO, Vector3(1, 0.5, 1.5))

	return {
		"head": head,
		"left_ear": left_ear,
		"right_ear": right_ear,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

# ---------------------------------------------------------------- monster extras

static func _add_tail(root: Node3D, base: Color) -> void:
	_add(root, _cylinder(0.02, 0.09, 0.42, 6), base.darkened(0.1),
		Vector3(0, -0.3, 0.55), Vector3(1.05, 0, 0), Vector3.ONE, 0.95, false)
	_add(root, _sphere(0.055, 0.11, 8, 4), base.lightened(0.18),
		Vector3(0, -0.44, 0.72), Vector3.ZERO, Vector3.ONE, 0.7, false)

static func _add_toes(root: Node3D, base: Color) -> void:
	var toe := base.darkened(0.08)
	for side in [-1.0, 1.0]:
		for i in 3:
			_add(root, _sphere(0.045, 0.09, 8, 4), toe,
				Vector3(side * 0.22 + (i - 1) * 0.075, -0.62, -0.3),
				Vector3.ZERO, Vector3(1.0, 0.7, 1.1), 0.9, false)

static func _add_egyptian(rig: Dictionary, root: Node3D, watcher: bool) -> void:
	var gold := Color(1.0, 0.79, 0.28)
	var teal := Color(0.16, 0.62, 0.58)
	var lapis := Color(0.2, 0.3, 0.62)
	# Wide pharaoh collar
	_add(root, _cylinder(0.34, 0.58, 0.16, 16), gold,
		Vector3(0, 0.38, 0), Vector3.ZERO, Vector3.ONE, 0.45)
	_add(root, _cylinder(0.36, 0.5, 0.05, 16), lapis,
		Vector3(0, 0.47, 0), Vector3.ZERO, Vector3.ONE, 0.5, false)
	var head: Node3D = rig.get("head")
	if head == null:
		return
	if watcher:
		# Nemes headband, lappets and crown
		_add(head, _box(0.82, 0.12, 0.14), gold, Vector3(0, 0.62, -0.34),
			Vector3.ZERO, Vector3.ONE, 0.4)
		for side in [-1.0, 1.0]:
			_add(head, _box(0.2, 0.6, 0.16), teal, Vector3(side * 0.45, 0.12, 0.02),
				Vector3(0, 0, side * 0.08), Vector3.ONE, 0.85)
			for i in 3:
				_add(head, _box(0.21, 0.07, 0.17), gold,
					Vector3(side * 0.45, 0.34 - i * 0.17, 0.02),
					Vector3(0, 0, side * 0.08), Vector3.ONE, 0.45, false)
		_add(head, _cylinder(0.2, 0.32, 0.22, 10), gold,
			Vector3(0, 0.78, 0.04), Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _cylinder(0.05, 0.07, 0.2, 6), teal,
			Vector3(0, 0.9, -0.16), Vector3(0.5, 0, 0), Vector3.ONE, 0.5, false)
		_add(head, _sphere(0.06, 0.12, 8, 4), gold,
			Vector3(0, 0.98, -0.23), Vector3.ZERO, Vector3.ONE, 0.3, false)
		_add(head, _box(0.52, 0.045, 0.06), lapis,
			Vector3(0, 0.64, -0.47), Vector3(0.25, 0, 0), Vector3.ONE, 0.7, false)
	else:
		# Headband, ear cuffs and small crown
		_add(head, _box(0.9, 0.14, 0.12), gold, Vector3(0, 0.6, -0.36),
			Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _box(0.92, 0.05, 0.13), teal, Vector3(0, 0.68, -0.35),
			Vector3.ZERO, Vector3.ONE, 0.5, false)
		for ear_key in ["left_ear", "right_ear"]:
			var ear: Node3D = rig.get(ear_key)
			if ear == null:
				continue
			_add(ear, _box(0.28, 0.1, 0.26), gold, Vector3(0, 0.18, 0),
				Vector3.ZERO, Vector3.ONE, 0.4, false)
			_add(ear, _box(0.3, 0.04, 0.28), teal, Vector3(0, 0.25, 0),
				Vector3.ZERO, Vector3.ONE, 0.5, false)
		_add(head, _cylinder(0.16, 0.26, 0.18, 10), gold,
			Vector3(0, 0.86, 0.02), Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _sphere(0.055, 0.11, 8, 4), teal,
			Vector3(0, 0.98, -0.14), Vector3.ZERO, Vector3.ONE, 0.4, false)
		for side in [-1.0, 1.0]:
			_add(head, _box(0.16, 0.035, 0.05), gold,
				Vector3(side * 0.17, 0.3, -0.52), Vector3(0, 0, side * 0.25),
				Vector3.ONE, 0.5, false)

# ---------------------------------------------------------------- helpers

static func _pivot(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = node_name
	p.position = pos
	parent.add_child(p)
	return p

static func _eye(root: Node3D, pos: Vector3, size: float, cream: Color,
		ink: Color, rough: float) -> void:
	_add(root, _sphere(size, size * 2.0, 12, 6), cream, pos,
		Vector3.ZERO, Vector3.ONE, rough, false)
	var pupil := size * 0.5
	_add(root, _sphere(pupil, pupil * 2.0, 10, 5), ink,
		pos + Vector3(0, 0, -size * 0.78), Vector3.ZERO, Vector3(1, 1, 0.6), 0.25, false)
	_add(root, _sphere(size * 0.2, size * 0.4, 8, 4), Color(1, 1, 1),
		pos + Vector3(size * 0.2, size * 0.25, -size * 0.98),
		Vector3.ZERO, Vector3.ONE, 0.1, false)

static func _glow_eye(root: Node3D, pos: Vector3, size: float, glow: Color, highlight: Color) -> void:
	_add(root, _sphere(size, size * 2.0, 12, 6), glow, pos,
		Vector3.ZERO, Vector3(1.0, 1.15, 0.5), 0.15, false, 1.4)
	_add(root, _sphere(size * 0.35, size * 0.7, 8, 4), highlight,
		pos + Vector3(size * 0.25, size * 0.3, -size * 0.45),
		Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false, 1.8)

static func _add(root: Node3D, part_mesh: Mesh, color: Color, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE, rough := 0.95,
		shadows := true, emit := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = part_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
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
	m.radial_segments = 8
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

## Thorns, claws, long fangs and one burning eye, so a monster in a dark room
## reads as a threat from far away.
static func _scary_details(root: MeshInstance3D, base: Color, watcher: bool) -> void:
	var bone := Color(0.86, 0.84, 0.74)
	var ink := Color(0.05, 0.03, 0.03)
	var ember := Color(0.95, 0.16, 0.08)
	# Spine of thorns down the back.
	for i in 4:
		var y := 0.28 + float(i) * 0.26
		var size := 0.26 - float(i) * 0.03
		_add(root, _cylinder(0.005, 0.06, size, 6), bone,
			Vector3(0, y, 0.52 + float(i) * 0.02), Vector3(-0.45, 0, 0),
			Vector3.ONE, 0.55, false)
	# Shoulder spikes.
	_add(root, _cylinder(0.004, 0.05, 0.34, 6), bone,
		Vector3(-0.42, 0.72, 0.16), Vector3(-0.2, 0, 0.6), Vector3.ONE, 0.55, false)
	_add(root, _cylinder(0.004, 0.05, 0.34, 6), bone,
		Vector3(0.42, 0.72, 0.16), Vector3(-0.2, 0, -0.6), Vector3.ONE, 0.55, false)
	# Long claws on the front feet.
	for side in [-1.0, 1.0]:
		for i in 3:
			_add(root, _cylinder(0.004, 0.035, 0.16, 5), bone,
				Vector3(side * (0.16 + float(i) * 0.1), -0.62, -0.34),
				Vector3(1.2, 0, 0), Vector3.ONE, 0.5, false)
	# Fangs and a burning eye.
	var eye_z := -0.66 if watcher else -0.52
	_add(root, _sphere(0.1, 0.2, 10, 5), ember, Vector3(0, 0.9, eye_z),
		Vector3.ZERO, Vector3(1, 1, 0.6), 0.2, false, 2.6)
	for i in 3:
		_add(root, _cylinder(0.002, 0.022, 0.14, 5), bone,
			Vector3(-0.11 + float(i) * 0.11, 0.44, -0.55), Vector3(PI, 0, 0),
			Vector3.ONE, 0.4, false)
	_add(root, _sphere(0.03, 0.06, 6, 4), ink, Vector3(0.02, 0.2, -0.5),
		Vector3.ZERO, Vector3(1, 2.2, 1), 0.3, false)
	_add(root, _sphere(0.028, 0.056, 6, 4), ink, Vector3(-0.06, 0.18, -0.5),
		Vector3.ZERO, Vector3(1, 1.6, 1), 0.3, false)
