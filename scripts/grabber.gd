extends Node3D

@export var throw_impulse := 8.0
@export var hold_follow := 12.0
@export var hold_damping := 10.0
@export var max_force := 4000.0

var player
var held: RigidBody3D = null
var aimed: RigidBody3D = null
var towing_cart: RigidBody3D = null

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
	if towing_cart != null:
		if not is_instance_valid(towing_cart) or not bool(towing_cart.get("towing")):
			towing_cart = null
			player.speed_multiplier = 1.0
		aimed = null
		return
	if held != null:
		_apply_hold_force()
		aimed = null
	else:
		ray.force_raycast_update()
		aimed = ray.get_collider() as RigidBody3D

func _apply_hold_force() -> void:
	if not is_instance_valid(held):
		held = null
		player.speed_multiplier = 1.0
		return
	var required: int = int(held.get("required_carriers"))
	var team_held := required > 1 and (held.get("carriers") as Array).size() >= 2
	if team_held:
		player.speed_multiplier = 0.82
		return
	var to_target := hold_point.global_position - held.global_position
	var desired_velocity := to_target * hold_follow
	var force := (desired_velocity - held.linear_velocity) * hold_damping * held.mass
	var limit := max_force
	if required > 1:
		force *= 0.55
		limit *= 0.5
		player.speed_multiplier = 0.62
	else:
		player.speed_multiplier = 1.0
	if force.length() > limit:
		force = force.normalized() * limit
	held.apply_central_force(force)

func is_holding() -> bool:
	return held != null or towing_cart != null

func toggle() -> void:
	if towing_cart != null:
		drop()
	elif held != null:
		drop()
	else:
		_try_grab()

func _try_grab() -> void:
	ray.force_raycast_update()
	var body := ray.get_collider() as RigidBody3D
	if body == null:
		return
	if body.has_method("start_tow"):
		if bool(body.call("start_tow", player)):
			towing_cart = body
			player.speed_multiplier = float(body.get("tow_speed_mult"))
			aimed = null
		return
	if not body.is_in_group("loot"):
		return
	if not bool(body.call("add_carrier", player, hold_point, hold_follow, hold_damping, max_force)):
		return
	held = body
	aimed = null
	AudioDirector.grab_sound(body.mass)

func throw_item() -> void:
	if towing_cart != null:
		return
	if held == null:
		return
	if int(held.get("required_carriers")) > 1:
		return
	var body := held
	_release()
	var direction := -camera.global_transform.basis.z
	body.apply_central_impulse(direction * throw_impulse * body.mass)
	Sfx.play("throw", randf_range(0.95, 1.1), -6.0)

func drop() -> void:
	if towing_cart != null:
		_stop_tow()
		return
	if held != null:
		AudioDirector.drop_sound(held.mass)
	_release()

func _stop_tow() -> void:
	if towing_cart != null and is_instance_valid(towing_cart):
		towing_cart.call("stop_tow")
	towing_cart = null
	player.speed_multiplier = 1.0

func _release() -> void:
	if held != null:
		if held.has_method("remove_carrier"):
			held.call("remove_carrier", player)
		else:
			held.remove_collision_exception_with(player)
			held.carrier = null
		held = null
	player.speed_multiplier = 1.0
	aimed = null
