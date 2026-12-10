extends Node3D

@export var throw_impulse := 8.0
@export var hold_follow := 12.0
@export var hold_damping := 10.0
@export var max_force := 4000.0

var player
var held: RigidBody3D = null
var aimed: RigidBody3D = null

var camera: Camera3D
var hold_point: Node3D
var ray: RayCast3D

func _ready() -> void:
	player = get_parent()
	var head: Node = get_parent().get_node("Head")
	camera = head.get_node("Camera3D")
	hold_point = head.get_node("HoldPoint")
	ray = head.get_node("GrabRay")

func _physics_process(_delta: float) -> void:
	if held != null:
		_apply_hold_force()
		aimed = null
	else:
		ray.force_raycast_update()
		aimed = ray.get_collider() as RigidBody3D

func _apply_hold_force() -> void:
	if not is_instance_valid(held):
		held = null
		return
	var to_target := hold_point.global_position - held.global_position
	var desired_velocity := to_target * hold_follow
	var force := (desired_velocity - held.linear_velocity) * hold_damping * held.mass
	if force.length() > max_force:
		force = force.normalized() * max_force
	held.apply_central_force(force)

func is_holding() -> bool:
	return held != null

func toggle() -> void:
	if held != null:
		drop()
	else:
		_try_grab()

func _try_grab() -> void:
	ray.force_raycast_update()
	var body := ray.get_collider() as RigidBody3D
	if body == null or body.carrier != null:
		return
	held = body
	held.carrier = player
	held.claimed_by = null
	held.add_collision_exception_with(player)
	Sfx.play("pickup", 0.85, -10.0)

func throw_item() -> void:
	if held == null:
		return
	var body := held
	_release()
	var direction := -camera.global_transform.basis.z
	body.apply_central_impulse(direction * throw_impulse * body.mass)
	Sfx.play("throw", randf_range(0.95, 1.1), -6.0)

func drop() -> void:
	if held != null:
		Sfx.play("drop", 1.0, -8.0)
	_release()

func _release() -> void:
	if held != null:
		held.remove_collision_exception_with(player)
		held.carrier = null
		held = null
	aimed = null
