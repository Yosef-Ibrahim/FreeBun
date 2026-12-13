extends StaticBody3D

## A crate you can hide inside. The walls get plank lines and corner brackets so
## it reads as a wooden box, not a flat cube.

var occupant: Node = null

const WALL_INNER := 0.95
const WALL_HEIGHT := 2.2

func _ready() -> void:
	_build_planks()

func _build_planks() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.3, 0.13)
	wood.roughness = 0.95
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.34, 0.33, 0.32)
	steel.metallic = 0.65
	steel.roughness = 0.55
	for s in 4:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, s * PI * 0.5)
		var out: Vector3 = dir * 1.03
		var along := Vector3.RIGHT.rotated(Vector3.UP, s * PI * 0.5)
		for row in 3:
			var y := 0.45 + row * 0.62
			var slat := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(1.86, 0.05, 0.03)
			slat.mesh = mesh
			slat.material_override = wood
			slat.position = out + Vector3(0, y, 0)
			slat.rotation.y = atan2(-dir.x, -dir.z)
			slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(slat)
		for edge in [-0.9, 0.9]:
			var strip := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.06, WALL_HEIGHT, 0.03)
			strip.mesh = sm
			strip.material_override = steel
			strip.position = out + along * edge
			strip.rotation.y = atan2(-dir.x, -dir.z)
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(strip)
	# metal latch on the door wall
	var latch := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.26, 0.1, 0.08)
	latch.mesh = lm
	latch.material_override = steel
	latch.position = Vector3(0, 1.15, WALL_INNER + 0.09)
	add_child(latch)

func get_hide_point() -> Vector3:
	return global_position + Vector3(0, 0.05, 0)

func get_exit_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.5 + Vector3(0, 0.05, 0)

func occupy(who: Node) -> void:
	occupant = who

func release() -> void:
	occupant = null
