extends StaticBody3D

var occupant: Node = null

func get_hide_point() -> Vector3:
	return global_position + Vector3(0, 0.05, 0)

func get_exit_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.5 + Vector3(0, 0.05, 0)

func occupy(who: Node) -> void:
	occupant = who

func release() -> void:
	occupant = null
