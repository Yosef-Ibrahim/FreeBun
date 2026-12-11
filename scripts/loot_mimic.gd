extends "res://scripts/loot.gd"

## One ordinary-looking box in every level is actually a mimic. The first
## player who carries it for a moment gets bitten; after that it calms down
## into a tamed (still valuable) curiosity.

@export var bite_delay := 1.2
@export var bite_damage := 10.0
@export var bite_noise := 24.0

var tamed := false
var _carry_time := 0.0
var _face_parts: Array = []

func _ready() -> void:
	super._ready()
	_build_face()

func _build_face() -> void:
	var mesh := get_node_or_null("Mesh")
	if mesh == null:
		return
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.10, 0.08, 0.06)
	ink.roughness = 0.8
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.98, 0.95, 0.86)
	cream.roughness = 0.6
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.085
		eye_mesh.height = 0.17
		eye_mesh.radial_segments = 10
		eye_mesh.rings = 5
		eye.mesh = eye_mesh
		eye.material_override = cream
		eye.position = Vector3(0.17 * side, 0.14, -0.33)
		mesh.add_child(eye)
		_face_parts.append(eye)
		var pupil := MeshInstance3D.new()
		var pupil_mesh := SphereMesh.new()
		pupil_mesh.radius = 0.045
		pupil_mesh.height = 0.09
		pupil_mesh.radial_segments = 8
		pupil_mesh.rings = 4
		pupil.mesh = pupil_mesh
		pupil.material_override = ink
		pupil.position = Vector3(0.17 * side, 0.14, -0.40)
		mesh.add_child(pupil)
		_face_parts.append(pupil)
	for i in 4:
		var tooth := MeshInstance3D.new()
		var tooth_mesh := BoxMesh.new()
		tooth_mesh.size = Vector3(0.08, 0.12, 0.05)
		tooth.mesh = tooth_mesh
		tooth.material_override = cream
		tooth.position = Vector3(-0.24 + 0.16 * i, -0.16, -0.36)
		mesh.add_child(tooth)
		_face_parts.append(tooth)

func _process(delta: float) -> void:
	if tamed:
		return
	var carrier_player = null
	for c in carriers:
		if c != null and is_instance_valid(c) and c.is_in_group("player"):
			carrier_player = c
			break
	if carrier_player == null:
		_carry_time = maxf(_carry_time - delta * 2.0, 0.0)
		angular_velocity.z = lerpf(angular_velocity.z, 0.0, minf(delta * 8.0, 1.0))
		return
	_carry_time += delta
	angular_velocity.z = sin(_carry_time * 34.0) * 1.2
	if _carry_time >= bite_delay:
		_bite(carrier_player)

func _bite(carrier_player) -> void:
	tamed = true
	display_name = "Tamed Biting Box"
	angular_velocity.z = 0.0
	Sfx.play("honk", 0.8, -3.0)
	NoiseBus.emit_noise(global_position, bite_noise, self)
	var holders: Array = carriers.duplicate()
	if carrier_player.grabber != null and carrier_player.grabber.held == self:
		carrier_player.grabber.drop()
	for c in holders:
		if carriers.has(c) and is_instance_valid(c):
			remove_carrier(c)
	if carrier_player.has_method("take_damage"):
		carrier_player.take_damage(bite_damage)
	var away: Vector3 = global_position - carrier_player.global_position
	away.y = 0.4
	apply_central_impulse((away.normalized() + Vector3(0.0, 0.3, 0.0)) * 2.4)
	for part in _face_parts:
		if is_instance_valid(part) and part.material_override is StandardMaterial3D:
			(part.material_override as StandardMaterial3D).albedo_color = Color(0.45, 0.9, 0.55)
