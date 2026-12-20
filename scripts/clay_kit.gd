class_name ClayKit
extends RefCounted

## Builds the clay-toy cast: two buddy droids and two monsters.
## Keeps the scene's `$Mesh` as the body root and returns a rig dictionary of
## Node3D pivots so the AI scripts can drive walk cycles, carry poses, blinking,
## ear twitches and chomping.
##
## The root mesh is cleared here: the builders own the whole silhouette, so the
## old engine sphere is not left poking out of the chest.

static func build_buddy(root: MeshInstance3D, rusty: bool, base: Color) -> Dictionary:
	root.mesh = null
	var rig: Dictionary
	if rusty:
		rig = _build_rusty(root, base)
	else:
		rig = _build_bolt(root, base)
	_buddy_mood(root, rig, rusty)
	return rig

## The mood pass: the same two droids, seen in a worse light.
##
## No new models and no new silhouette. What changes is how they sit in the
## room: the body materials carry a faint rim instead of a bright albedo, so in
## the dark they read as shapes rather than coloured figurines; the eyes are
## smaller and darker, with a glint that only shows when the light goes; and the
## head hangs a little, so neither of them ever stands to attention. Bolt is
## still the blue one and Rusty is still the rusty one.
static func _buddy_mood(root: Node3D, rig: Dictionary, rusty: bool) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.is_in_group("buddy_glint") or part.is_in_group("buddy_eye"):
			continue
		var mat := part.material_override as StandardMaterial3D
		if mat == null:
			continue
		mat.rim_enabled = true
		mat.rim = 0.42
		mat.rim_tint = 0.30
	# A tired set to the head. The idle animation adds its own sway on top, so
	# this is the angle he rests at, not a pose he is holding.
	var head: Node3D = rig.get("head")
	if head != null:
		head.rotation.x += 0.10 if not rusty else 0.13
		head.rotation.z += 0.05 if not rusty else -0.07

## Which silhouette a monster wears. Every kind has a different shape at 30 m
## in the dark, which is the only information a player gets before it is close.
enum Kind { WATCHER, LISTENER, BRUTE, SWARM, MIMIC }

static func build_monster(root: MeshInstance3D, kind: int, base: Color,
		egyptian := false) -> Dictionary:
	root.mesh = null
	var rig: Dictionary
	match kind:
		Kind.LISTENER:
			rig = _build_listener(root, base)
		Kind.BRUTE:
			rig = _build_brute(root, base)
		Kind.SWARM:
			rig = _build_swarm(root, base)
		Kind.MIMIC:
			rig = _build_mimic(root, base)
		_:
			rig = _build_watcher(root, base)
	# The swarm crawls and the mimic wears a crew droid's shell: neither one
	# carries the watcher family's tail or tomb regalia.
	if kind != Kind.SWARM and kind != Kind.MIMIC:
		_add_tail(root, base, kind == Kind.WATCHER)
		if egyptian:
			_add_egyptian(rig, root, kind == Kind.WATCHER)
	return rig

# ---------------------------------------------------------------- buddies

## Bolt: a stocky service droid. Wide chest, small visor head, heavy boots and a
## tool gripper, so he reads as a worker at a glance instead of a toy.
static func _build_bolt(root: MeshInstance3D, base: Color) -> Dictionary:
	var shell := base.lightened(0.02)
	var plate := base.lightened(0.18)
	var dark := Color(0.14, 0.16, 0.20)
	var steel := Color(0.40, 0.44, 0.50)
	# Dull slate instead of a bright cyan: a service light that has been on for
	# years, not a toy's LED.
	var cyan := Color(0.34, 0.46, 0.53)
	var hazard := Color(0.52, 0.42, 0.21)

	# Hips and legs. Feet sit on the ground (mesh origin is 0.9 up).
	_add(root, _box(0.30, 0.13, 0.21), dark, Vector3(0, -0.40, 0), Vector3.ZERO, Vector3.ONE, 0.7)
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.115, -0.44, 0))
	_add(left_leg, _capsule(0.078, 0.24), dark, Vector3(0, -0.11, 0))
	_add(left_leg, _sphere(0.066, 0.132, 10, 5), steel, Vector3(0, -0.235, 0))
	_add(left_leg, _capsule(0.068, 0.22), dark, Vector3(0, -0.34, 0))
	_add(left_leg, _box(0.26, 0.15, 0.36), dark, Vector3(0, -0.435, -0.05), Vector3.ZERO, Vector3.ONE, 0.6)
	_add(left_leg, _box(0.23, 0.035, 0.12), steel, Vector3(0, -0.395, -0.16), Vector3.ZERO, Vector3.ONE, 0.4)
	_add(left_leg, _box(0.20, 0.05, 0.28), Color(0.09, 0.10, 0.12), Vector3(0, -0.50, -0.05), Vector3.ZERO, Vector3.ONE, 0.8)

	var right_leg := _pivot(root, "RightLeg", Vector3(0.115, -0.40, 0))
	_add(right_leg, _capsule(0.078, 0.24), dark, Vector3(0, -0.11, 0))
	_add(right_leg, _sphere(0.066, 0.132, 10, 5), steel, Vector3(0, -0.235, 0))
	_add(right_leg, _capsule(0.068, 0.22), dark, Vector3(0, -0.34, 0))
	_add(right_leg, _box(0.26, 0.15, 0.36), dark, Vector3(0, -0.435, -0.05), Vector3.ZERO, Vector3.ONE, 0.6)
	_add(right_leg, _box(0.23, 0.035, 0.12), steel, Vector3(0, -0.395, -0.16), Vector3.ZERO, Vector3.ONE, 0.4)
	_add(right_leg, _box(0.20, 0.05, 0.28), Color(0.09, 0.10, 0.12), Vector3(0, -0.50, -0.05), Vector3.ZERO, Vector3.ONE, 0.8)

	# Chest: wide rounded block, real chest plate, hazard stripe, status light.
	_add(root, _cylinder(0.235, 0.255, 0.40, 18), shell, Vector3(0, -0.06, 0), Vector3.ZERO, Vector3.ONE, 0.75)
	_add(root, _sphere(0.235, 0.30, 18, 6), shell, Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0), 0.75)
	_add(root, _cylinder(0.26, 0.25, 0.07, 18), dark, Vector3(0, -0.27, 0), Vector3.ZERO, Vector3.ONE, 0.7)
	_add(root, _box(0.30, 0.26, 0.07), plate, Vector3(0, 0.0, -0.215), Vector3.ZERO, Vector3.ONE, 0.55)
	_add(root, _box(0.24, 0.045, 0.02), hazard, Vector3(0, -0.095, -0.252), Vector3.ZERO, Vector3.ONE, 0.5, false)
	_add(root, _box(0.15, 0.09, 0.02), Color(0.10, 0.11, 0.13), Vector3(0.075, 0.09, -0.252), Vector3.ZERO, Vector3.ONE, 0.3, false)
	_add(root, _box(0.11, 0.014, 0.012), cyan, Vector3(0.075, 0.10, -0.262), Vector3.ZERO, Vector3.ONE, 0.2, false, 0.45)
	_add(root, _box(0.07, 0.014, 0.012), cyan, Vector3(0.075, 0.07, -0.262), Vector3.ZERO, Vector3.ONE, 0.2, false, 0.35)
	# Backpack battery and a coolant canister.
	_add(root, _box(0.24, 0.26, 0.11), dark, Vector3(0, 0.0, 0.17), Vector3.ZERO, Vector3.ONE, 0.65)
	_add(root, _box(0.16, 0.03, 0.02), cyan, Vector3(0, 0.09, 0.232), Vector3.ZERO, Vector3.ONE, 0.2, false, 0.40)
	_add(root, _cylinder(0.055, 0.055, 0.22, 10), steel, Vector3(0.15, -0.03, 0.16), Vector3.ZERO, Vector3.ONE, 0.4)

	# Shoulders and arms with a real elbow and a two-prong gripper.
	for side in [-1.0, 1.0]:
		_add(root, _sphere(0.10, 0.20, 12, 6), steel, Vector3(side * 0.275, 0.14, 0), Vector3.ZERO, Vector3(1.05, 0.92, 1.0), 0.5)
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.285, 0.11, 0))
	_add(left_arm, _capsule(0.058, 0.19), shell, Vector3(0, -0.09, 0))
	_add(left_arm, _sphere(0.062, 0.124, 10, 5), steel, Vector3(0, -0.20, 0))
	_add(left_arm, _capsule(0.052, 0.17), shell, Vector3(0, -0.30, 0))
	_add(left_arm, _box(0.085, 0.075, 0.06), dark, Vector3(0, -0.40, 0), Vector3.ZERO, Vector3.ONE, 0.45)
	_add(left_arm, _box(0.026, 0.095, 0.026), dark, Vector3(-0.028, -0.46, -0.012), Vector3(0.25, 0, 0), Vector3.ONE, 0.4)
	_add(left_arm, _box(0.026, 0.095, 0.026), dark, Vector3(0.028, -0.46, 0.012), Vector3(-0.25, 0, 0), Vector3.ONE, 0.4)

	var right_arm := _pivot(root, "RightArm", Vector3(0.285, 0.11, 0))
	_add(right_arm, _capsule(0.058, 0.19), shell, Vector3(0, -0.09, 0))
	_add(right_arm, _sphere(0.062, 0.124, 10, 5), steel, Vector3(0, -0.20, 0))
	_add(right_arm, _capsule(0.052, 0.17), shell, Vector3(0, -0.30, 0))
	_add(right_arm, _box(0.085, 0.075, 0.06), dark, Vector3(0, -0.40, 0), Vector3.ZERO, Vector3.ONE, 0.45)
	_add(right_arm, _box(0.026, 0.095, 0.026), dark, Vector3(-0.028, -0.46, -0.012), Vector3(0.25, 0, 0), Vector3.ONE, 0.4)
	_add(right_arm, _box(0.026, 0.095, 0.026), dark, Vector3(0.028, -0.46, 0.012), Vector3(-0.25, 0, 0), Vector3.ONE, 0.4)

	# Neck and head. Dark visor glass with two lit eyes inside it.
	_add(root, _cylinder(0.065, 0.075, 0.06, 12), steel, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3.ONE, 0.45)
	var head := _pivot(root, "Head", Vector3(0, 0.29, 0))
	_add(head, _sphere(0.175, 0.36, 16, 8), shell, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1.04, 0.94, 0.98))
	_add(head, _box(0.27, 0.115, 0.07), Color(0.09, 0.10, 0.12), Vector3(0, 0.07, -0.125), Vector3.ZERO, Vector3.ONE, 0.25, false)
	_add(head, _box(0.28, 0.018, 0.075), steel, Vector3(0, 0.135, -0.125), Vector3.ZERO, Vector3.ONE, 0.4, false)
	var eyes := _pivot(head, "Eyes", Vector3(0, 0.075, -0.163))
	var glints: Array = []
	glints.append(_mood_eye(eyes, Vector3(-0.058, 0, 0), 0.021, Color(0.24, 0.34, 0.40)))
	glints.append(_mood_eye(eyes, Vector3(0.058, 0, 0), 0.021, Color(0.24, 0.34, 0.40)))
	# Ear caps and a hard hat brim.
	_add(head, _cylinder(0.05, 0.05, 0.03, 12), dark, Vector3(-0.168, 0.07, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.5)
	_add(head, _cylinder(0.05, 0.05, 0.03, 12), dark, Vector3(0.168, 0.07, 0), Vector3(0, 0, PI * 0.5), Vector3.ONE, 0.5)
	_add(head, _cylinder(0.178, 0.16, 0.055, 16), plate, Vector3(0, 0.20, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.02), 0.55)
	_add(head, _box(0.19, 0.022, 0.09), plate, Vector3(0, 0.182, -0.16), Vector3(-0.18, 0, 0), Vector3.ONE, 0.55, false)
	var antenna := _pivot(head, "Antenna", Vector3(0.085, 0.235, 0.02))
	_add(antenna, _cylinder(0.012, 0.016, 0.17), steel, Vector3(0, 0.085, 0), Vector3.ZERO, Vector3.ONE, 0.4)
	_add(antenna, _sphere(0.042, 0.084, 10, 5), cyan, Vector3(0, 0.18, 0), Vector3.ZERO, Vector3.ONE, 0.2, false, 0.5)

	return {
		"head": head,
		"eyes": eyes,
		"glints": glints,
		"antenna": antenna,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

## Rusty: a scavenger built out of scrap. Same barrel body as Bolt so the pair
## reads as one family, then dented, welded and mismatched: one big goggle and
## one small, a hook arm, a bent aerial, one heavy boot and one thin leg.
static func _build_rusty(root: MeshInstance3D, base: Color) -> Dictionary:
	var shell := base.lightened(0.02)
	var plate := base.lightened(0.16)
	var rust := base.darkened(0.40).lerp(Color(0.32, 0.14, 0.08), 0.55)
	var dark := Color(0.15, 0.13, 0.12)
	var cream := Color(0.74, 0.70, 0.60)
	var ink := Color(0.09, 0.07, 0.06)
	var brass := Color(0.40, 0.31, 0.16)
	var scarf := Color(0.32, 0.15, 0.14)
	var amber := Color(0.54, 0.38, 0.15)

	# Hips, so the legs meet the body instead of hanging under it.
	_add(root, _box(0.28, 0.15, 0.20), dark, Vector3(0, -0.34, 0), Vector3.ZERO, Vector3.ONE, 0.75)
	_add(root, _sphere(0.075, 0.15, 10, 5), rust, Vector3(0, -0.34, -0.10), Vector3.ZERO, Vector3(1.6, 0.8, 0.5), 0.85)

	# Legs: one heavy boot, one thin leg.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.12, -0.40, 0))
	_add(left_leg, _capsule(0.072, 0.24), rust, Vector3(0, -0.11, 0))
	_add(left_leg, _sphere(0.07, 0.14, 10, 5), dark, Vector3(0, -0.235, 0))
	_add(left_leg, _capsule(0.06, 0.22), rust, Vector3(0, -0.34, 0))
	_add(left_leg, _sphere(0.115, 0.23, 12, 6), brass, Vector3(0, -0.435, -0.05), Vector3.ZERO, Vector3(1.1, 0.6, 1.55))
	_add(left_leg, _box(0.20, 0.05, 0.32), dark, Vector3(0, -0.485, -0.06), Vector3.ZERO, Vector3.ONE, 0.85)

	var right_leg := _pivot(root, "RightLeg", Vector3(0.115, -0.44, 0))
	_add(right_leg, _capsule(0.065, 0.28), rust, Vector3(0, -0.13, 0))
	_add(right_leg, _sphere(0.06, 0.12, 10, 5), dark, Vector3(0, -0.29, 0))
	_add(right_leg, _sphere(0.10, 0.20, 12, 6), ink, Vector3(0, -0.45, -0.05), Vector3.ZERO, Vector3(1.05, 0.62, 1.55))

	# Barrel torso, dented and welded, with the same chest plate as Bolt.
	_add(root, _cylinder(0.225, 0.245, 0.40, 18), shell, Vector3(0, -0.06, 0), Vector3.ZERO, Vector3.ONE, 0.8)
	_add(root, _sphere(0.225, 0.28, 18, 6), shell, Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0), 0.8)
	_add(root, _cylinder(0.25, 0.24, 0.07, 18), rust, Vector3(0, -0.27, 0), Vector3.ZERO, Vector3.ONE, 0.85)
	_add(root, _box(0.30, 0.26, 0.07), plate, Vector3(0, 0.0, -0.215), Vector3.ZERO, Vector3.ONE, 0.75)
	_add(root, _box(0.16, 0.10, 0.02), rust, Vector3(-0.06, -0.05, -0.252), Vector3(0, 0, 0.22), Vector3.ONE, 0.9, false)
	_add(root, _box(0.09, 0.07, 0.02), rust, Vector3(0.08, 0.06, -0.252), Vector3(0, 0, -0.15), Vector3.ONE, 0.9, false)
	for i in 4:
		_add(root, _sphere(0.013, 0.026, 6, 3), brass, Vector3(-0.12 + i * 0.08, 0.10, -0.252), Vector3.ZERO, Vector3.ONE, 0.5, false)
	# Scarf collar, knot and hanging tail.
	_add(root, _torus(0.15, 0.215, 18, 8), scarf, Vector3(0, 0.19, 0), Vector3(PI * 0.5, 0, 0.05), Vector3.ONE, 0.95)
	_add(root, _box(0.10, 0.10, 0.07), scarf, Vector3(0.07, 0.15, -0.16), Vector3(0, 0, -0.35), Vector3.ONE, 0.95, false)
	_add(root, _box(0.075, 0.20, 0.03), scarf, Vector3(0.13, 0.03, -0.10), Vector3(0.1, 0, -0.2), Vector3.ONE, 0.95, false)
	# Backpack: a brass crate and a coiled hose.
	_add(root, _box(0.22, 0.24, 0.12), brass, Vector3(-0.02, -0.02, 0.19), Vector3(0, 0.08, 0.1), Vector3.ONE, 0.6)
	_add(root, _torus(0.045, 0.08, 12, 6), dark, Vector3(0.10, 0.08, 0.23), Vector3(PI * 0.5, 0.3, 0), Vector3.ONE, 0.7)

	# Head: a dented can with welded goggles, one eye bigger than the other.
	var head := _pivot(root, "Head", Vector3(0, 0.30, 0))
	_add(head, _sphere(0.16, 0.34, 16, 8), shell, Vector3(0, 0.09, 0), Vector3(0, 0, -0.06), Vector3(1.1, 0.92, 1.0))
	_add(head, _box(0.09, 0.035, 0.02), rust, Vector3(-0.085, 0.235, -0.075), Vector3(0, 0, 0.3), Vector3.ONE, 0.9, false)
	_add(head, _cylinder(0.088, 0.088, 0.06, 14), brass, Vector3(-0.07, 0.115, -0.13), Vector3(PI * 0.5, 0, 0.06), Vector3.ONE, 0.45)
	_add(head, _cylinder(0.058, 0.058, 0.055, 12), brass, Vector3(0.08, 0.085, -0.14), Vector3(PI * 0.5, 0, -0.08), Vector3.ONE, 0.45)
	var eyes := _pivot(head, "Eyes", Vector3(0, 0.105, -0.15))
	var glints: Array = []
	glints.append(_mood_eye(eyes, Vector3(-0.07, 0.01, 0), 0.030, Color(0.30, 0.26, 0.20)))
	glints.append(_mood_eye(eyes, Vector3(0.08, -0.02, 0.005), 0.019, Color(0.30, 0.26, 0.20)))
	_add(head, _box(0.13, 0.025, 0.03), ink, Vector3(-0.07, 0.205, -0.15), Vector3(0, 0, 0.26), Vector3.ONE, 0.9, false)
	_add(head, _box(0.09, 0.022, 0.03), ink, Vector3(0.08, 0.155, -0.155), Vector3(0, 0, -0.3), Vector3.ONE, 0.9, false)
	_add(head, _sphere(0.05, 0.10, 10, 5), ink, Vector3(0.0, -0.02, -0.145), Vector3(0, 0, 0.2), Vector3(1.5, 0.5, 0.6), 0.8, false)
	_add(head, _box(0.036, 0.042, 0.02), cream, Vector3(0.045, -0.012, -0.165), Vector3(0, 0, 0.1), Vector3.ONE, 0.4, false)
	for i in 3:
		_add(head, _box(0.06, 0.011, 0.011), ink, Vector3(-0.135, 0.135 + i * 0.038, -0.075), Vector3(0, 0.5, 0.4), Vector3.ONE, 0.9, false)
	var antenna := _pivot(head, "Antenna", Vector3(0.08, 0.23, 0.03))
	_add(antenna, _cylinder(0.011, 0.015, 0.14), brass, Vector3(0.02, 0.07, 0), Vector3(0, 0, -0.3), Vector3.ONE, 0.5)
	_add(antenna, _cylinder(0.009, 0.011, 0.08), brass, Vector3(0.05, 0.15, 0), Vector3(0, 0, -0.9), Vector3.ONE, 0.5)
	_add(antenna, _sphere(0.04, 0.08, 10, 5), amber, Vector3(0.09, 0.18, 0), Vector3.ZERO, Vector3.ONE, 0.2, false, 0.45)

	# Arms: one long hook arm, one short clamp arm.
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.27, 0.10, 0))
	_add(left_arm, _sphere(0.09, 0.18, 12, 6), brass, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0), 0.5)
	_add(left_arm, _capsule(0.062, 0.22), shell, Vector3(-0.025, -0.13, 0), Vector3(0, 0, -0.12))
	_add(left_arm, _sphere(0.06, 0.12, 10, 5), rust, Vector3(-0.05, -0.25, 0))
	_add(left_arm, _capsule(0.055, 0.18), shell, Vector3(-0.07, -0.35, -0.01), Vector3(0, 0, -0.08))
	_add(left_arm, _torus(0.05, 0.08, 12, 6), brass, Vector3(-0.085, -0.45, -0.02), Vector3(0, 0, 0.3), Vector3.ONE, 0.45)
	_add(left_arm, _cone(0.024, 0.10), cream, Vector3(-0.07, -0.51, -0.02), Vector3(0, 0, 3.5), Vector3.ONE, 0.4)

	var right_arm := _pivot(root, "RightArm", Vector3(0.27, 0.10, 0))
	_add(right_arm, _sphere(0.085, 0.17, 12, 6), brass, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0), 0.5)
	_add(right_arm, _capsule(0.065, 0.20), shell, Vector3(0.02, -0.11, 0), Vector3(0, 0, 0.1))
	_add(right_arm, _sphere(0.058, 0.116, 10, 5), rust, Vector3(0.04, -0.22, 0))
	_add(right_arm, _box(0.08, 0.08, 0.07), rust, Vector3(0.05, -0.30, 0), Vector3.ZERO, Vector3.ONE, 0.6)
	_add(right_arm, _box(0.026, 0.10, 0.028), brass, Vector3(0.028, -0.36, -0.014), Vector3(0.3, 0, 0), Vector3.ONE, 0.4)
	_add(right_arm, _box(0.026, 0.10, 0.028), brass, Vector3(0.072, -0.36, 0.014), Vector3(-0.3, 0, 0), Vector3.ONE, 0.4)

	return {
		"head": head,
		"eyes": eyes,
		"glints": glints,
		"antenna": antenna,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

# ---------------------------------------------------------------- monsters

## The Watcher: a hunched, gaunt stalker. One huge eye under a heavy bony hood,
## a needle grin, long arms that hang near the floor and a spined back.
static func _build_watcher(root: MeshInstance3D, base: Color) -> Dictionary:
	var hide_col := base.darkened(0.45).lerp(Color(0.14, 0.12, 0.12), 0.45)
	var bone := Color(0.44, 0.39, 0.30)
	var belly := Color(0.14, 0.11, 0.11)
	var ink := Color(0.05, 0.03, 0.03)
	var cream := Color(0.72, 0.68, 0.55)
	var claw := Color(0.30, 0.26, 0.21)
	var gum := Color(0.30, 0.07, 0.08)
	var glow := Color(1.0, 0.45, 0.12)

	# Legs: digitigrade, clawed.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.16, -0.34, 0.0))
	_add(left_leg, _capsule(0.088, 0.32), hide_col, Vector3(0, -0.15, 0.03), Vector3(-0.12, 0, 0))
	_add(left_leg, _sphere(0.072, 0.144, 10, 5), hide_col, Vector3(0, -0.31, 0.05))
	_add(left_leg, _capsule(0.062, 0.30), hide_col, Vector3(0, -0.47, -0.02), Vector3(0.14, 0, 0))
	_add(left_leg, _sphere(0.058, 0.116, 10, 5), hide_col, Vector3(0, -0.62, -0.04))
	_add(left_leg, _sphere(0.078, 0.156, 12, 6), hide_col, Vector3(0, -0.67, -0.13), Vector3.ZERO, Vector3(1.0, 0.5, 2.0))
	for i in 3:
		_add(left_leg, _cone(0.026, 0.16), claw, Vector3((i - 1) * 0.055, -0.70, -0.26), Vector3(-1.42, 0, 0), Vector3.ONE, 0.4)

	var right_leg := _pivot(root, "RightLeg", Vector3(0.16, -0.34, 0.0))
	_add(right_leg, _capsule(0.088, 0.32), hide_col, Vector3(0, -0.15, 0.03), Vector3(-0.12, 0, 0))
	_add(right_leg, _sphere(0.072, 0.144, 10, 5), hide_col, Vector3(0, -0.31, 0.05))
	_add(right_leg, _capsule(0.062, 0.30), hide_col, Vector3(0, -0.47, -0.02), Vector3(0.14, 0, 0))
	_add(right_leg, _sphere(0.058, 0.116, 10, 5), hide_col, Vector3(0, -0.62, -0.04))
	_add(right_leg, _sphere(0.078, 0.156, 12, 6), hide_col, Vector3(0, -0.67, -0.13), Vector3.ZERO, Vector3(1.0, 0.5, 2.0))
	for i in 3:
		_add(right_leg, _cone(0.026, 0.16), claw, Vector3((i - 1) * 0.055, -0.70, -0.26), Vector3(-1.42, 0, 0), Vector3.ONE, 0.4)

	# Gaunt ribbed torso, hunched forward over the hips.
	_add(root, _sphere(0.36, 0.80, 18, 9), hide_col, Vector3(0, -0.01, 0.03), Vector3(-0.12, 0, 0), Vector3(1.05, 1.22, 0.88))
	_add(root, _sphere(0.22, 0.46, 14, 7), belly, Vector3(0, -0.12, -0.20), Vector3(-0.12, 0, 0), Vector3(0.8, 1.05, 0.34), 0.6)
	for i in 3:
		_add(root, _torus(0.225, 0.30, 18, 6), bone, Vector3(0, -0.17 + i * 0.14, 0.02), Vector3(PI * 0.5 - 0.12, 0, 0), Vector3(0.92, 1.0, 0.8), 0.55, false)
	for side in [-1.0, 1.0]:
		_add(root, _sphere(0.13, 0.26, 10, 5), hide_col, Vector3(side * 0.26, 0.24, 0.10), Vector3(0, 0, side * 0.34), Vector3(1.0, 0.8, 1.15))
	# Spines down the back.
	for i in 6:
		_add(root, _cone(0.042 - i * 0.004, 0.20 - i * 0.012), bone, Vector3(0, -0.14 + i * 0.12, 0.24), Vector3(0.95, 0, 0), Vector3.ONE, 0.5)
	# Tattered cloth around the waist.
	for i in 4:
		_add(root, _box(0.08, 0.26, 0.02), Color(0.13, 0.11, 0.10), Vector3(-0.15 + i * 0.10, -0.32, -0.16 + 0.03 * i), Vector3(0.1, 0, 0.14 * (i - 1.5)), Vector3.ONE, 1.0, false)

	# Long arms hanging near the floor.
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.31, 0.22, 0.0))
	_add(left_arm, _sphere(0.09, 0.18, 10, 5), hide_col, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
	_add(left_arm, _capsule(0.056, 0.36), hide_col, Vector3(-0.02, -0.19, 0.02), Vector3(0, 0, -0.07))
	_add(left_arm, _sphere(0.055, 0.11, 10, 5), hide_col, Vector3(-0.03, -0.38, 0.02))
	_add(left_arm, _capsule(0.045, 0.34), hide_col, Vector3(-0.04, -0.55, 0.0), Vector3(0.05, 0, -0.04))
	_add(left_arm, _sphere(0.058, 0.116, 10, 5), hide_col, Vector3(-0.05, -0.73, -0.01))
	for i in 3:
		_add(left_arm, _cone(0.023, 0.20), claw, Vector3(-0.05 + (i - 1) * 0.05, -0.82, -0.06), Vector3(-0.3, 0, 0.08 * (i - 1)), Vector3.ONE, 0.35)

	var right_arm := _pivot(root, "RightArm", Vector3(0.31, 0.22, 0.0))
	_add(right_arm, _sphere(0.09, 0.18, 10, 5), hide_col, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
	_add(right_arm, _capsule(0.056, 0.36), hide_col, Vector3(0.02, -0.19, 0.02), Vector3(0, 0, 0.07))
	_add(right_arm, _sphere(0.055, 0.11, 10, 5), hide_col, Vector3(0.03, -0.38, 0.02))
	_add(right_arm, _capsule(0.045, 0.34), hide_col, Vector3(0.04, -0.55, 0.0), Vector3(0.05, 0, 0.04))
	_add(right_arm, _sphere(0.058, 0.116, 10, 5), hide_col, Vector3(0.05, -0.73, -0.01))
	for i in 3:
		_add(right_arm, _cone(0.023, 0.20), claw, Vector3(0.05 + (i - 1) * 0.05, -0.82, -0.06), Vector3(-0.3, 0, 0.08 * (i - 1)), Vector3.ONE, 0.35)

	# Head: long skull tipped forward, one huge eye under a bony hood.
	var head := _pivot(root, "Head", Vector3(0, 0.42, -0.02))
	head.rotation.x = 0.12
	_add(head, _sphere(0.27, 0.56, 18, 9), hide_col, Vector3(0, 0.22, -0.06), Vector3(0.05, 0, 0), Vector3(0.82, 1.0, 1.2))
	_add(head, _sphere(0.19, 0.38, 12, 6), hide_col.lightened(0.08), Vector3(0, 0.30, -0.22), Vector3.ZERO, Vector3(0.92, 0.86, 0.62), 0.55, false)
	# Eye socket, eyeball, slit pupil.
	_add(head, _torus(0.15, 0.21, 18, 6), bone, Vector3(0, 0.34, -0.27), Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.9), 0.4)
	_add(head, _sphere(0.17, 0.34, 18, 9), Color(0.90, 0.88, 0.76), Vector3(0, 0.34, -0.28), Vector3.ZERO, Vector3(1.0, 1.0, 0.78), 0.14, false)
	var eye_pupil := _pivot(head, "EyePupil", Vector3(0, 0.34, -0.40))
	_add(eye_pupil, _sphere(0.068, 0.136, 14, 7), glow, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.5), 0.1, false, 1.2)
	_add(eye_pupil, _box(0.02, 0.11, 0.02), ink, Vector3(0, 0, -0.045), Vector3.ZERO, Vector3.ONE, 0.2, false)
	_add(eye_pupil, _sphere(0.018, 0.036, 8, 4), Color(1, 1, 1), Vector3(0.042, 0.048, -0.05), Vector3.ZERO, Vector3(1, 1, 0.5), 0.1, false, 0.7)
	# Heavy bony hood over the eye. monster.gd drives this pivot's y (0.45 - 0.54).
	var eyelid := _pivot(head, "Eyelid", Vector3(0, 0.54, -0.22))
	_add(eyelid, _sphere(0.20, 0.40, 16, 8), hide_col, Vector3(0, -0.145, -0.05), Vector3(0.20, 0, 0), Vector3(1.0, 0.5, 0.92), 0.6, false)
	for i in 3:
		_add(eyelid, _cone(0.011, 0.04), claw, Vector3(-0.08 + i * 0.08, -0.215, -0.16), Vector3(-1.6, 0, 0), Vector3.ONE, 0.45, false)
	# Horns sweeping back off the skull.
	for side in [-1.0, 1.0]:
		_add(head, _cone(0.048, 0.34), bone, Vector3(side * 0.16, 0.46, 0.04), Vector3(0.85, 0, side * 0.5), Vector3.ONE, 0.45)
		_add(head, _cone(0.03, 0.16), bone, Vector3(side * 0.21, 0.30, -0.06), Vector3(0.2, 0, side * 1.2), Vector3.ONE, 0.45)
	# Needle grin: a dark cavity with teeth top and bottom on a chomping jaw.
	_add(head, _box(0.30, 0.11, 0.12), ink, Vector3(0, 0.01, -0.20), Vector3.ZERO, Vector3.ONE, 0.9, false)
	for i in 6:
		_add(head, _cone(0.016, 0.10), cream, Vector3(-0.115 + i * 0.046, 0.05, -0.235), Vector3(PI, 0, 0), Vector3.ONE, 0.3, false)
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.05, -0.20))
	_add(jaw, _sphere(0.15, 0.30, 14, 7), hide_col, Vector3(0, -0.06, -0.02), Vector3.ZERO, Vector3(0.95, 0.38, 0.85), 0.65)
	_add(jaw, _box(0.26, 0.035, 0.13), gum, Vector3(0, 0.01, -0.06), Vector3.ZERO, Vector3.ONE, 0.5, false)
	for i in 6:
		_add(jaw, _cone(0.014, 0.085), cream, Vector3(-0.115 + i * 0.046, 0.03, -0.06), Vector3.ZERO, Vector3.ONE, 0.3, false)

	return {
		"head": head,
		"eye_pupil": eye_pupil,
		"eyelid": eyelid,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

## The Listener: squat, blind and all ears, with a round maw of inward teeth and
## arms long enough to drag on the floor.
static func _build_listener(root: MeshInstance3D, base: Color) -> Dictionary:
	# A thing that lives in a wall and listens. Bone and dirt, not a colour: the
	# body only keeps a trace of whatever the level tinted it with, so it belongs
	# to the building instead of standing out of it.
	var hide_col := Color(0.33, 0.32, 0.29).lerp(base, 0.14)
	var bone := Color(0.46, 0.43, 0.36)
	var membrane := Color(0.22, 0.21, 0.20)
	var ink := Color(0.035, 0.035, 0.035)
	var tooth := Color(0.58, 0.54, 0.44)
	var claw := Color(0.24, 0.22, 0.19)
	var glow := Color(0.86, 0.52, 0.18)

	# Legs: thin and long, bent under a narrow body.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.15, -0.40, 0.0))
	_add(left_leg, _capsule(0.062, 0.34), hide_col, Vector3(0, -0.15, 0.0), Vector3(0, 0, -0.08))
	_add(left_leg, _sphere(0.055, 0.11, 8, 4), hide_col, Vector3(0, -0.32, -0.02))
	_add(left_leg, _capsule(0.045, 0.32), hide_col, Vector3(0, -0.50, 0.03), Vector3(0.2, 0, 0))
	_add(left_leg, _box(0.11, 0.05, 0.22), hide_col, Vector3(0, -0.68, -0.05))
	for i in 3:
		_add(left_leg, _cone(0.018, 0.09), claw, Vector3((i - 1) * 0.045, -0.70, -0.17),
			Vector3(-1.45, 0, 0), Vector3.ONE, 0.4)
	var right_leg := _pivot(root, "RightLeg", Vector3(0.15, -0.40, 0.0))
	_add(right_leg, _capsule(0.062, 0.34), hide_col, Vector3(0, -0.15, 0.0), Vector3(0, 0, 0.08))
	_add(right_leg, _sphere(0.055, 0.11, 8, 4), hide_col, Vector3(0, -0.32, -0.02))
	_add(right_leg, _capsule(0.045, 0.32), hide_col, Vector3(0, -0.50, 0.03), Vector3(0.2, 0, 0))
	_add(right_leg, _box(0.11, 0.05, 0.22), hide_col, Vector3(0, -0.68, -0.05))
	for i in 3:
		_add(right_leg, _cone(0.018, 0.09), claw, Vector3((i - 1) * 0.045, -0.70, -0.17),
			Vector3(-1.45, 0, 0), Vector3.ONE, 0.4)

	# A narrow ribbed trunk, hunched over its own hips.
	_add(root, _sphere(0.30, 0.78, 16, 8), hide_col, Vector3(0, 0.06, 0.04),
		Vector3(-0.20, 0, 0), Vector3(0.78, 1.18, 0.74))
	for i in 4:
		_add(root, _torus(0.155, 0.20, 16, 6), hide_col.darkened(0.10),
			Vector3(0, -0.10 + i * 0.10, 0.02), Vector3(PI * 0.5 - 0.20, 0, 0),
			Vector3(0.92, 1.0, 0.76), 0.8, false)
	# Spines along the back, so a silhouette against a lit wall is wrong.
	for i in 5:
		_add(root, _cone(0.030, 0.11), bone, Vector3(0, 0.0 + i * 0.09, 0.23 - i * 0.015),
			Vector3(0.95, 0, 0), Vector3.ONE, 0.5)

	# A long, narrow skull tipped forward and to one side.
	var head := _pivot(root, "Head", Vector3(0, 0.44, -0.06))
	head.rotation.x = 0.16
	head.rotation.z = 0.10
	_add(head, _sphere(0.24, 0.60, 16, 8), hide_col, Vector3(0, 0.20, -0.02),
		Vector3(0, 0, 0), Vector3(0.72, 1.10, 1.05))
	_add(head, _box(0.22, 0.20, 0.18), hide_col.darkened(0.05), Vector3(0, 0.02, -0.04),
		Vector3(0.1, 0, 0))
	# Ears: long torn membranes lying back along the skull, not round dishes.
	var left_ear := _pivot(head, "LeftEar", Vector3(-0.16, 0.30, 0.02))
	_add(left_ear, _sphere(0.26, 0.52, 12, 6), membrane, Vector3(-0.10, 0.02, 0.10),
		Vector3(0.0, 0.25, 0.55), Vector3(0.22, 1.0, 0.85), 0.85, false)
	_add(left_ear, _sphere(0.22, 0.44, 10, 5), hide_col.darkened(0.12),
		Vector3(-0.09, 0.02, 0.09), Vector3(0.0, 0.25, 0.55), Vector3(0.16, 0.95, 0.80), 0.8, false)
	for i in 3:
		_add(left_ear, _cone(0.014, 0.09), bone, Vector3(-0.13, 0.26 - i * 0.12, 0.10),
			Vector3(-1.4, 0, 0.5), Vector3.ONE, 0.45, false)
	var right_ear := _pivot(head, "RightEar", Vector3(0.16, 0.30, 0.02))
	_add(right_ear, _sphere(0.26, 0.52, 12, 6), membrane, Vector3(0.10, 0.02, 0.10),
		Vector3(0.0, -0.25, -0.55), Vector3(0.22, 1.0, 0.85), 0.85, false)
	_add(right_ear, _sphere(0.22, 0.44, 10, 5), hide_col.darkened(0.12),
		Vector3(0.09, 0.02, 0.09), Vector3(0.0, -0.25, -0.55), Vector3(0.16, 0.95, 0.80), 0.8, false)
	for i in 3:
		_add(right_ear, _cone(0.014, 0.09), bone, Vector3(0.13, 0.26 - i * 0.12, 0.10),
			Vector3(-1.4, 0, -0.5), Vector3.ONE, 0.45, false)

	# No eyes to look at you with: two sunken slits with a dim ember inside. The
	# ember is the tell (slice 1), the socket is not a face.
	_add(head, _box(0.10, 0.05, 0.06), ink, Vector3(-0.075, 0.20, -0.20), Vector3(0, 0, 0.10))
	_add(head, _box(0.10, 0.05, 0.06), ink, Vector3(0.075, 0.19, -0.20), Vector3(0, 0, -0.10))
	var eye_pupil := _pivot(head, "EyePupil", Vector3(0, 0.20, -0.21))
	_add(eye_pupil, _box(0.055, 0.018, 0.02), glow, Vector3(-0.075, 0, 0), Vector3(0, 0, 0.10),
		Vector3.ONE, 0.2, false, 1.1)
	_add(eye_pupil, _box(0.045, 0.016, 0.02), glow, Vector3(0.075, -0.01, 0), Vector3(0, 0, -0.10),
		Vector3.ONE, 0.2, false, 0.9)

	# The seam: a long split down the face with nothing grinning out of it.
	_add(head, _box(0.022, 0.34, 0.06), ink, Vector3(0, -0.02, -0.215), Vector3(0.06, 0, 0),
		Vector3.ONE, 0.95, false)
	_add(head, _box(0.05, 0.30, 0.05), hide_col.darkened(0.18), Vector3(0, -0.02, -0.17),
		Vector3(0.06, 0, 0), Vector3.ONE, 0.9, false)
	for i in 2:
		_add(head, _cone(0.008, 0.05), tooth, Vector3(0.0, 0.10 - float(i) * 0.20, -0.225),
			Vector3(PI, 0, 0), Vector3.ONE, 0.35, false)
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.20, -0.16))
	_add(jaw, _box(0.13, 0.06, 0.14), hide_col.darkened(0.08), Vector3(0, -0.02, -0.04),
		Vector3(0.08, 0, 0))

	# Arms long enough to drag, thin enough to look starved.
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.28, 0.16, 0.0))
	_add(left_arm, _sphere(0.075, 0.15, 8, 4), hide_col, Vector3.ZERO, Vector3.ZERO,
		Vector3(0.9, 1.0, 0.9))
	_add(left_arm, _capsule(0.045, 0.40), hide_col, Vector3(-0.03, -0.22, 0.01), Vector3(0, 0, -0.08))
	_add(left_arm, _sphere(0.045, 0.09, 8, 4), hide_col, Vector3(-0.05, -0.43, 0.01))
	_add(left_arm, _capsule(0.036, 0.38), hide_col, Vector3(-0.07, -0.63, -0.01), Vector3(0.08, 0, -0.04))
	_add(left_arm, _box(0.09, 0.09, 0.06), hide_col, Vector3(-0.08, -0.84, -0.02))
	for i in 4:
		_add(left_arm, _capsule(0.012, 0.14), claw,
			Vector3(-0.08 + (float(i) - 1.5) * 0.03, -0.93, -0.03), Vector3(0.1, 0, 0.05 * float(i) - 0.07))
	var right_arm := _pivot(root, "RightArm", Vector3(0.28, 0.16, 0.0))
	_add(right_arm, _sphere(0.075, 0.15, 8, 4), hide_col, Vector3.ZERO, Vector3.ZERO,
		Vector3(0.9, 1.0, 0.9))
	_add(right_arm, _capsule(0.045, 0.40), hide_col, Vector3(0.03, -0.22, 0.01), Vector3(0, 0, 0.08))
	_add(right_arm, _sphere(0.045, 0.09, 8, 4), hide_col, Vector3(0.05, -0.43, 0.01))
	_add(right_arm, _capsule(0.036, 0.38), hide_col, Vector3(0.07, -0.63, -0.01), Vector3(0.08, 0, 0.04))
	_add(right_arm, _box(0.09, 0.09, 0.06), hide_col, Vector3(0.08, -0.84, -0.02))
	for i in 4:
		_add(right_arm, _capsule(0.012, 0.14), claw,
			Vector3(0.08 + (float(i) - 1.5) * 0.03, -0.93, -0.03), Vector3(0.1, 0, 0.05 * float(i) - 0.07))

	return {
		"head": head,
		"left_ear": left_ear,
		"right_ear": right_ear,
		"eye_pupil": eye_pupil,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

# ------------------------------------------------------------- brute / swarm

## THE BRUTE. A slab of shoulders with the head sunk between them, knuckles near
## the floor and a spine ridge that reads as a sawtooth against a lit wall. It has
## no face to read, which is the point: the only thing it tells you is where its
## weight is going.
static func _build_brute(root: MeshInstance3D, base: Color) -> Dictionary:
	var hide_col := Color(0.16, 0.14, 0.13).lerp(base.darkened(0.62), 0.35)
	var plate := hide_col.lightened(0.06)
	var bone := Color(0.38, 0.33, 0.26)
	var ink := Color(0.03, 0.03, 0.03)
	var ember := Color(1.0, 0.24, 0.10)

	# Legs like pillars, feet flat and wide.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.30, -0.30, 0.0))
	_add(left_leg, _cylinder(0.17, 0.20, 0.62, 10), hide_col, Vector3(0, -0.28, 0.0))
	_add(left_leg, _sphere(0.20, 0.40, 10, 5), hide_col, Vector3(0, -0.58, 0.0), Vector3.ZERO, Vector3(1.0, 0.7, 1.0))
	_add(left_leg, _box(0.40, 0.14, 0.56), hide_col, Vector3(0, -0.70, -0.06))
	for i in 3:
		_add(left_leg, _cone(0.03, 0.10), bone, Vector3((i - 1) * 0.11, -0.74, -0.32), Vector3(-1.5, 0, 0), Vector3.ONE, 0.4)
	var right_leg := _pivot(root, "RightLeg", Vector3(0.30, -0.30, 0.0))
	_add(right_leg, _cylinder(0.17, 0.20, 0.62, 10), hide_col, Vector3(0, -0.28, 0.0))
	_add(right_leg, _sphere(0.20, 0.40, 10, 5), hide_col, Vector3(0, -0.58, 0.0), Vector3.ZERO, Vector3(1.0, 0.7, 1.0))
	_add(right_leg, _box(0.40, 0.14, 0.56), hide_col, Vector3(0, -0.70, -0.06))
	for i in 3:
		_add(right_leg, _cone(0.03, 0.10), bone, Vector3((i - 1) * 0.11, -0.74, -0.32), Vector3(-1.5, 0, 0), Vector3.ONE, 0.4)

	# Torso: a wide, hunched slab. Wider than it is deep, so the profile is a wall.
	_add(root, _sphere(0.46, 0.92, 16, 8), hide_col, Vector3(0, 0.10, 0.04), Vector3(-0.14, 0, 0), Vector3(1.5, 1.15, 0.86))
	_add(root, _box(0.92, 0.50, 0.52), plate, Vector3(0, 0.16, -0.12), Vector3(-0.12, 0, 0), Vector3.ONE, 0.9)
	_add(root, _sphere(0.30, 0.60, 12, 6), hide_col, Vector3(0, -0.16, 0.10), Vector3.ZERO, Vector3(1.4, 0.9, 1.0))
	# Shoulder pads the size of a person's chest.
	for side in [-1.0, 1.0]:
		_add(root, _sphere(0.27, 0.54, 12, 6), plate, Vector3(side * 0.60, 0.34, 0.0), Vector3(0, 0, side * 0.30), Vector3(1.15, 0.85, 1.05))
	# Spine ridge: sawtooth plates, readable at a distance in silhouette.
	for i in 6:
		_add(root, _cone(0.055 - i * 0.004, 0.26 - i * 0.02), bone, Vector3(0, 0.30 + i * 0.10, 0.30 - i * 0.02), Vector3(1.15, 0, 0), Vector3.ONE, 0.5)
	# Chest cavity glow: the tell. Builds through the wind-up, flares on the lunge.
	_add(root, _sphere(0.14, 0.28, 10, 5), ember, Vector3(0, 0.12, -0.36), Vector3.ZERO, Vector3(1.5, 1.0, 0.5), 0.6, false, 0.35)

	# Head: a low, forward lump with no jaw to speak of. Two ember slits only.
	var head := _pivot(root, "Head", Vector3(0, 0.46, -0.10))
	head.rotation.x = 0.22
	_add(head, _sphere(0.24, 0.48, 14, 7), hide_col, Vector3(0, 0.0, -0.06), Vector3.ZERO, Vector3(1.25, 0.75, 1.0))
	_add(head, _box(0.40, 0.12, 0.20), hide_col.darkened(0.25), Vector3(0, -0.06, -0.22), Vector3.ZERO, Vector3.ONE, 0.95)
	for side in [-1.0, 1.0]:
		_add(head, _box(0.10, 0.035, 0.04), ember, Vector3(side * 0.12, 0.04, -0.24), Vector3(0, 0, side * 0.12), Vector3.ONE, 0.4, false, 0.9)
		_add(head, _cone(0.035, 0.16), bone, Vector3(side * 0.20, 0.10, -0.10), Vector3(0.4, 0, side * 1.0), Vector3.ONE, 0.45)
	var eyelid := _pivot(head, "Eyelid", Vector3(0, 0.10, -0.18))
	_add(eyelid, _box(0.44, 0.06, 0.06), hide_col.darkened(0.3), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, 0.95, false)
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.10, -0.16))
	_add(jaw, _sphere(0.14, 0.28, 10, 5), ink, Vector3(0, -0.02, -0.06), Vector3.ZERO, Vector3(1.3, 0.5, 0.7), 0.9, false)

	# Arms down to the knuckles. These are what hit you.
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.66, 0.28, 0.0))
	_add(left_arm, _capsule(0.13, 0.44), hide_col, Vector3(0, -0.24, 0.02), Vector3(0.06, 0, 0.04))
	_add(left_arm, _sphere(0.13, 0.26, 10, 5), hide_col, Vector3(0, -0.48, 0.02))
	_add(left_arm, _capsule(0.115, 0.44), hide_col, Vector3(0, -0.70, -0.02), Vector3(-0.10, 0, 0.02))
	_add(left_arm, _sphere(0.16, 0.32, 10, 5), hide_col, Vector3(0, -0.94, -0.06), Vector3.ZERO, Vector3(1.1, 0.9, 1.0))
	for i in 3:
		_add(left_arm, _cone(0.032, 0.14), bone, Vector3((i - 1) * 0.08, -1.02, -0.14), Vector3(-1.2, 0, 0), Vector3.ONE, 0.4)
	var right_arm := _pivot(root, "RightArm", Vector3(0.66, 0.28, 0.0))
	_add(right_arm, _capsule(0.13, 0.44), hide_col, Vector3(0, -0.24, 0.02), Vector3(0.06, 0, -0.04))
	_add(right_arm, _sphere(0.13, 0.26, 10, 5), hide_col, Vector3(0, -0.48, 0.02))
	_add(right_arm, _capsule(0.115, 0.44), hide_col, Vector3(0, -0.70, -0.02), Vector3(-0.10, 0, -0.02))
	_add(right_arm, _sphere(0.16, 0.32, 10, 5), hide_col, Vector3(0, -0.94, -0.06), Vector3.ZERO, Vector3(1.1, 0.9, 1.0))
	for i in 3:
		_add(right_arm, _cone(0.032, 0.14), bone, Vector3((i - 1) * 0.08, -1.02, -0.14), Vector3(-1.2, 0, 0), Vector3.ONE, 0.4)

	return {
		"head": head,
		"eyelid": eyelid,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}


## THE SWARM. One of the small ones: low to the floor, six legs, a single
## horizontal eye slit that catches the light when it turns. It reads as "a lot
## of them" the moment you see two.
static func _build_swarm(root: MeshInstance3D, base: Color) -> Dictionary:
	var hide_col := Color(0.14, 0.13, 0.12).lerp(base.darkened(0.55), 0.30)
	var chitin := hide_col.lightened(0.10)
	var ink := Color(0.03, 0.03, 0.03)
	var ember := Color(1.0, 0.62, 0.22)

	_add(root, _sphere(0.19, 0.38, 12, 6), hide_col, Vector3(0, 0.20, 0.02), Vector3.ZERO, Vector3(1.0, 0.72, 1.35))
	for i in 3:
		_add(root, _torus(0.13 - i * 0.012, 0.19 - i * 0.012, 12, 4), chitin, Vector3(0, 0.22, 0.06 + i * 0.11), Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.7), 0.7, false)
	# Six legs, splayed. Two pivots so monster.gd can scuttle them.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.14, 0.16, 0.0))
	var right_leg := _pivot(root, "RightLeg", Vector3(0.14, 0.16, 0.0))
	for i in 3:
		var z := -0.10 + i * 0.12
		_add(left_leg, _capsule(0.022, 0.20), ink, Vector3(-0.10, -0.05, z), Vector3(0, 0, 0.9), Vector3.ONE, 0.6)
		_add(left_leg, _capsule(0.018, 0.16), ink, Vector3(-0.18, -0.13, z), Vector3(0, 0, 0.35), Vector3.ONE, 0.6)
		_add(right_leg, _capsule(0.022, 0.20), ink, Vector3(0.10, -0.05, z), Vector3(0, 0, -0.9), Vector3.ONE, 0.6)
		_add(right_leg, _capsule(0.018, 0.16), ink, Vector3(0.18, -0.13, z), Vector3(0, 0, -0.35), Vector3.ONE, 0.6)
	# Head with one horizontal slit.
	var head := _pivot(root, "Head", Vector3(0, 0.24, -0.22))
	_add(head, _sphere(0.12, 0.24, 10, 5), chitin, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.25, 0.85, 1.1))
	_add(head, _box(0.20, 0.022, 0.03), ember, Vector3(0, 0.02, -0.10), Vector3.ZERO, Vector3.ONE, 0.4, false, 1.1)
	for side in [-1.0, 1.0]:
		_add(head, _cone(0.014, 0.12), ink, Vector3(side * 0.06, 0.06, -0.14), Vector3(-0.5, 0, side * 0.35), Vector3.ONE, 0.6)
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.04, -0.06))
	_add(jaw, _cone(0.03, 0.10), ink, Vector3(0, 0, -0.04), Vector3(-1.57, 0, 0), Vector3.ONE, 0.7, false)
	_add(root, _cone(0.03, 0.26), chitin, Vector3(0, 0.22, 0.26), Vector3(-1.2, 0, 0), Vector3.ONE, 0.7)
	return {
		"head": head,
		"jaw": jaw,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}


## THE MIMIC. It copies a crew silhouette, badly. A copy that is a head too
## tall, hunched over arms that reach past its knees, a head that is a wedge
## instead of a ball, no mouth to smile with and two dead lamps where the eyes
## should be. At distance it reads as one of the crew - that is the trick - but
## nothing about it is friendly up close.
static func _build_mimic(root: MeshInstance3D, base: Color) -> Dictionary:
	var shell := base.darkened(0.45)
	var panel := base.darkened(0.62)
	var strap := Color(0.16, 0.15, 0.14)
	var ink := Color(0.05, 0.04, 0.04)
	var dead := Color(0.30, 0.28, 0.24)

	# Legs: long, thin, knees that bend the wrong way.
	var left_leg := _pivot(root, "LeftLeg", Vector3(-0.14, -0.30, 0.0))
	_add(left_leg, _capsule(0.062, 0.40), shell, Vector3(0, -0.20, 0.02), Vector3(-0.18, 0, 0))
	_add(left_leg, _sphere(0.058, 0.116, 10, 5), shell, Vector3(0, -0.40, -0.03))
	_add(left_leg, _capsule(0.048, 0.40), shell, Vector3(0, -0.60, 0.04), Vector3(0.22, 0, 0))
	_add(left_leg, _box(0.13, 0.06, 0.24), panel, Vector3(0, -0.80, -0.06))
	var right_leg := _pivot(root, "RightLeg", Vector3(0.14, -0.30, 0.0))
	_add(right_leg, _capsule(0.062, 0.40), shell, Vector3(0, -0.20, 0.02), Vector3(-0.18, 0, 0))
	_add(right_leg, _sphere(0.058, 0.116, 10, 5), shell, Vector3(0, -0.40, -0.03))
	_add(right_leg, _capsule(0.048, 0.40), shell, Vector3(0, -0.60, 0.04), Vector3(0.22, 0, 0))
	_add(right_leg, _box(0.13, 0.06, 0.24), panel, Vector3(0, -0.80, -0.06))

	# A narrow ribbed trunk, too small for the limbs, hunched over the hips.
	_add(root, _sphere(0.28, 0.72, 16, 8), shell, Vector3(0, 0.10, 0.02),
		Vector3(-0.24, 0, 0), Vector3(0.86, 1.34, 0.70))
	for i in 4:
		_add(root, _torus(0.135, 0.175, 16, 6), panel, Vector3(0, -0.10 + i * 0.11, 0.03),
			Vector3(PI * 0.5 - 0.24, 0, 0), Vector3(0.90, 1.0, 0.72), 0.7, false)
	# The one crew thing it kept: a chest panel and a shoulder strap.
	_add(root, _box(0.20, 0.16, 0.03), panel, Vector3(0, 0.20, -0.19), Vector3(-0.22, 0, 0))
	_add(root, _box(0.06, 0.50, 0.03), strap, Vector3(0.10, 0.16, -0.17), Vector3(-0.24, 0, 0.28))

	# Arms: past the knees, four fingers, hanging dead.
	var left_arm := _pivot(root, "LeftArm", Vector3(-0.26, 0.30, 0.0))
	_add(left_arm, _sphere(0.075, 0.15, 10, 5), shell, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.1, 0.9))
	_add(left_arm, _capsule(0.048, 0.52), shell, Vector3(-0.03, -0.28, 0.01), Vector3(0, 0, -0.08))
	_add(left_arm, _sphere(0.048, 0.096, 8, 4), shell, Vector3(-0.05, -0.54, 0.0))
	_add(left_arm, _capsule(0.038, 0.50), shell, Vector3(-0.07, -0.80, -0.02), Vector3(0.06, 0, -0.03))
	_add(left_arm, _box(0.10, 0.10, 0.06), shell, Vector3(-0.08, -1.06, -0.03))
	for i in 4:
		_add(left_arm, _capsule(0.014, 0.16), dead,
			Vector3(-0.08 + (float(i) - 1.5) * 0.035, -1.16, -0.04), Vector3(0.1, 0, 0.04 * float(i) - 0.06))
	var right_arm := _pivot(root, "RightArm", Vector3(0.26, 0.30, 0.0))
	_add(right_arm, _sphere(0.075, 0.15, 10, 5), shell, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 1.1, 0.9))
	_add(right_arm, _capsule(0.048, 0.52), shell, Vector3(0.03, -0.28, 0.01), Vector3(0, 0, 0.08))
	_add(right_arm, _sphere(0.048, 0.096, 8, 4), shell, Vector3(0.05, -0.54, 0.0))
	_add(right_arm, _capsule(0.038, 0.50), shell, Vector3(0.07, -0.80, -0.02), Vector3(0.06, 0, 0.03))
	_add(right_arm, _box(0.10, 0.10, 0.06), shell, Vector3(0.08, -1.06, -0.03))
	for i in 4:
		_add(right_arm, _capsule(0.014, 0.16), dead,
			Vector3(0.08 + (float(i) - 1.5) * 0.035, -1.16, -0.04), Vector3(0.1, 0, 0.04 * float(i) - 0.06))

	# Head: a wedge tipped down, not a ball. No mouth to smile with.
	var head := _pivot(root, "Head", Vector3(0, 0.52, -0.06))
	head.rotation.x = 0.30
	_add(head, _sphere(0.17, 0.34, 14, 7), shell, Vector3(0, 0.06, 0.0),
		Vector3.ZERO, Vector3(0.78, 1.0, 1.05))
	_add(head, _box(0.20, 0.10, 0.26), shell, Vector3(0, 0.19, -0.10), Vector3(0.18, 0, 0))
	_add(head, _box(0.13, 0.05, 0.16), panel, Vector3(0, 0.25, -0.13), Vector3(0.18, 0, 0))
	# A vertical seam where a mouth would be. Nothing to grin with.
	_add(head, _box(0.012, 0.16, 0.02), ink, Vector3(0, 0.04, -0.19), Vector3(0, 0, 0.0))
	# Two dead lamps set wide and high, mismatched, no catchlight.
	_add(head, _sphere(0.052, 0.104, 10, 5), dead, Vector3(-0.115, 0.14, -0.15),
		Vector3.ZERO, Vector3(1.0, 1.0, 0.55), 0.25, false)
	_add(head, _sphere(0.038, 0.076, 10, 5), dead, Vector3(0.10, 0.17, -0.16),
		Vector3.ZERO, Vector3(1.0, 1.0, 0.55), 0.25, false)
	_add(head, _sphere(0.020, 0.040, 8, 4), ink, Vector3(-0.115, 0.14, -0.19))
	_add(head, _sphere(0.016, 0.032, 8, 4), ink, Vector3(0.10, 0.17, -0.19))
	var eye_pupil := _pivot(head, "EyePupil", Vector3(0, 0.15, -0.20))
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.02, -0.10))
	_add(jaw, _box(0.15, 0.05, 0.18), shell, Vector3(0, -0.05, -0.06), Vector3(0.1, 0, 0))

	return {
		"head": head,
		"eye_pupil": eye_pupil,
		"jaw": jaw,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_leg": left_leg,
		"right_leg": right_leg,
	}

## Kill every emissive part under a body and push the lit ones towards a dull
## red, so a copied silhouette never glows like the thing it is copying.
static func _dead_eyes(root: Node3D) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mesh := child as MeshInstance3D
			if mesh.material_override is StandardMaterial3D:
				var mat := mesh.material_override as StandardMaterial3D
				if mat.emission_enabled:
					mat.emission_enabled = true
					mat.albedo_color = Color(0.20, 0.05, 0.05)
					mat.emission = Color(0.55, 0.06, 0.04)
					mat.emission_energy_multiplier = 0.12
		if child.get_child_count() > 0:
			_dead_eyes(child)


# ---------------------------------------------------------------- monster extras

static func _add_tail(root: Node3D, base: Color, watcher: bool) -> void:
	var hide_col := base.darkened(0.2)
	var tip := base.darkened(0.05).lerp(Color(0.75, 0.70, 0.60), 0.3)
	if watcher:
		_add(root, _cylinder(0.022, 0.085, 0.5, 8), hide_col, Vector3(0, -0.28, 0.52), Vector3(1.15, 0, 0), Vector3.ONE, 0.8, false)
		_add(root, _cone(0.05, 0.16), tip, Vector3(0, -0.44, 0.70), Vector3(2.2, 0, 0), Vector3.ONE, 0.5, false)
	else:
		_add(root, _cylinder(0.03, 0.09, 0.34, 8), hide_col, Vector3(0, -0.34, 0.42), Vector3(1.3, 0, 0), Vector3.ONE, 0.8, false)
		_add(root, _sphere(0.055, 0.11, 8, 4), tip, Vector3(0, -0.42, 0.56), Vector3.ZERO, Vector3.ONE, 0.6, false)

static func _add_egyptian(rig: Dictionary, root: Node3D, watcher: bool) -> void:
	var gold := Color(1.0, 0.79, 0.28)
	var teal := Color(0.16, 0.62, 0.58)
	var lapis := Color(0.2, 0.3, 0.62)
	_add(root, _cylinder(0.30, 0.50, 0.14, 16), gold, Vector3(0, 0.36, 0.02), Vector3.ZERO, Vector3.ONE, 0.45)
	_add(root, _cylinder(0.32, 0.44, 0.04, 16), lapis, Vector3(0, 0.44, 0.02), Vector3.ZERO, Vector3.ONE, 0.5, false)
	var head: Node3D = rig.get("head")
	if head == null:
		return
	if watcher:
		_add(head, _box(0.52, 0.10, 0.13), gold, Vector3(0, 0.50, -0.28), Vector3.ZERO, Vector3.ONE, 0.4)
		for side in [-1.0, 1.0]:
			_add(head, _box(0.15, 0.46, 0.14), teal, Vector3(side * 0.27, 0.18, 0.04), Vector3(0, 0, side * 0.06), Vector3.ONE, 0.85)
			for i in 3:
				_add(head, _box(0.16, 0.055, 0.15), gold, Vector3(side * 0.27, 0.34 - i * 0.13, 0.04), Vector3(0, 0, side * 0.06), Vector3.ONE, 0.45, false)
		_add(head, _cylinder(0.13, 0.22, 0.18, 10), gold, Vector3(0, 0.62, 0.06), Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _cone(0.05, 0.18), teal, Vector3(0, 0.74, 0.02), Vector3(-0.3, 0, 0), Vector3.ONE, 0.5, false)
	else:
		_add(head, _box(0.56, 0.12, 0.11), gold, Vector3(0, 0.44, -0.26), Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _box(0.58, 0.045, 0.12), teal, Vector3(0, 0.51, -0.25), Vector3.ZERO, Vector3.ONE, 0.5, false)
		for ear_key in ["left_ear", "right_ear"]:
			var ear: Node3D = rig.get(ear_key)
			if ear == null:
				continue
			_add(ear, _box(0.26, 0.09, 0.30), gold, Vector3(0, 0.26, 0), Vector3.ZERO, Vector3.ONE, 0.4, false)
			_add(ear, _box(0.28, 0.035, 0.32), teal, Vector3(0, 0.32, 0), Vector3.ZERO, Vector3.ONE, 0.5, false)
		_add(head, _cylinder(0.12, 0.20, 0.15, 10), gold, Vector3(0, 0.56, 0.04), Vector3.ZERO, Vector3.ONE, 0.4)
		_add(head, _sphere(0.05, 0.10, 8, 4), teal, Vector3(0, 0.66, -0.02), Vector3.ZERO, Vector3.ONE, 0.4, false)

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

## A smaller, darker eye than the toy one, with a glint that is not lit by the
## room at all: buddy.gd raises the glint's emission only when the light drops,
## so in daylight there is no sparkle and in the dark there is one faint point.
static func _mood_eye(root: Node3D, pos: Vector3, size: float, iris: Color) -> MeshInstance3D:
	var eye := _add(root, _sphere(size, size * 1.85, 10, 5), iris, pos,
		Vector3.ZERO, Vector3(1.0, 1.0, 0.7), 0.42, false)
	eye.add_to_group("buddy_eye")
	var pupil := size * 0.60
	_add(root, _sphere(pupil, pupil * 1.8, 8, 4), Color(0.03, 0.035, 0.04),
		pos + Vector3(0, 0, -size * 0.60), Vector3.ZERO, Vector3(1, 1, 0.6), 0.30, false)
	var glint := _add(root, _sphere(size * 0.24, size * 0.48, 8, 4),
		Color(0.74, 0.79, 0.86), pos + Vector3(size * 0.30, size * 0.26, -size * 0.66),
		Vector3.ZERO, Vector3.ONE, 0.10, false, 0.001)
	var mat := glint.material_override as StandardMaterial3D
	if mat != null:
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.0
	glint.add_to_group("buddy_glint")
	return glint

static func _add(root: Node3D, part_mesh: Mesh, color: Color, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE, rough := 0.95,
		shadows := true, emit := 0.0, metal := 0.0) -> MeshInstance3D:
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

static func _cone(radius: float, height: float, segments := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	return m

static func _torus(inner: float, outer: float, rings := 16, segments := 6) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = rings
	m.ring_segments = segments
	return m

# ---------------------------------------------------------------- buddy gear

## What a buddy wears once he has earned it. `tier` is his level (1-5): every
## step adds one visible piece, so two screenshots of the same buddy at
## different levels are recognisably different people.
##
##   2  a gold collar round the neck
##   3  a rank badge on the chest plate
##   4  a service cap with a lit lamp on the front
##   5  a field rig: two charged canisters on the back and a glow over the head
##
## Returns the nodes it made so the caller can strip them and dress again when a
## level changes mid-run.
static func dress_buddy(root: Node3D, rig: Dictionary, tier: int, rusty: bool,
		base: Color) -> Array:
	var made: Array = []
	if tier < 2:
		return made
	var gold := Color(1.0, 0.78, 0.30)
	var trim := Color(0.62, 0.94, 1.0) if not rusty else Color(1.0, 0.86, 0.55)
	var dark := Color(0.14, 0.14, 0.17)
	var steel := Color(0.52, 0.55, 0.60)

	# 2 - collar: a bright ring where the neck meets the chest.
	if tier >= 2:
		var collar := _add(root, _torus(0.105, 0.165, 18, 6), gold,
			Vector3(0, 0.245, 0), Vector3.ZERO, Vector3.ONE, 0.35, false, 0.35, 0.6)
		made.append(collar)

	# 3 - rank badge: a plate and a chevron on the chest plate.
	if tier >= 3:
		var badge := _add(root, _box(0.13, 0.10, 0.022), gold,
			Vector3(-0.055, -0.02, -0.262), Vector3.ZERO, Vector3.ONE, 0.3, false, 0.9, 0.5)
		made.append(badge)
		made.append(_add(root, _box(0.095, 0.018, 0.012), Color(1.0, 0.97, 0.85),
			Vector3(-0.055, -0.005, -0.276), Vector3.ZERO, Vector3.ONE, 0.2, false, 1.6, 0.0))
		made.append(_add(root, _box(0.07, 0.016, 0.012), Color(1.0, 0.97, 0.85),
			Vector3(-0.055, -0.035, -0.276), Vector3.ZERO, Vector3.ONE, 0.2, false, 1.6, 0.0))
		# Shoulder flash on the same side, so it reads from behind too.
		made.append(_add(root, _box(0.06, 0.02, 0.10), trim,
			Vector3(0.275, 0.205, 0), Vector3.ZERO, Vector3.ONE, 0.4, false, 0.7))

	# 4 - service cap with a lamp on the brow.
	if tier >= 4:
		var head: Node3D = rig.get("head", root)
		made.append(_add(head, _cylinder(0.20, 0.185, 0.075, 18), dark,
			Vector3(0, 0.235, 0), Vector3.ZERO, Vector3.ONE, 0.7))
		made.append(_add(head, _cylinder(0.205, 0.205, 0.016, 18), gold,
			Vector3(0, 0.198, 0), Vector3.ZERO, Vector3.ONE, 0.35, false, 0.4, 0.6))
		made.append(_add(head, _box(0.30, 0.024, 0.11), dark,
			Vector3(0, 0.196, -0.13), Vector3(-0.16, 0, 0), Vector3.ONE, 0.8, false))
		var lamp := _add(head, _sphere(0.032, 0.064, 10, 5), Color(1.0, 0.95, 0.78),
			Vector3(0, 0.225, -0.20), Vector3.ZERO, Vector3.ONE, 0.15, false, 2.4)
		made.append(lamp)

	# 5 - field rig: two charged canisters and a soft glow over the head.
	if tier >= 5:
		for side in [-1.0, 1.0]:
			made.append(_add(root, _cylinder(0.048, 0.048, 0.27, 10), steel,
				Vector3(side * 0.115, 0.02, 0.245), Vector3.ZERO, Vector3.ONE, 0.35, false, 0.0, 0.7))
			made.append(_add(root, _sphere(0.032, 0.064, 8, 4), trim,
				Vector3(side * 0.115, 0.17, 0.245), Vector3.ZERO, Vector3.ONE, 0.2, false, 2.2))
		made.append(_add(root, _box(0.20, 0.035, 0.05), gold,
			Vector3(0, 0.155, 0.19), Vector3.ZERO, Vector3.ONE, 0.3, false, 0.6, 0.4))
		var halo := OmniLight3D.new()
		halo.light_color = trim
		halo.light_energy = 0.9
		halo.omni_range = 2.2
		halo.position = Vector3(0, 1.35, 0)
		halo.name = "RankGlow"
		root.add_child(halo)
		made.append(halo)
	return made
