extends RigidBody3D

@export var tow_distance := 2.7
@export var tow_follow := 9.0
@export var tow_damping := 9.0
@export var max_tow_force := 6000.0
@export var tow_speed_mult := 0.85
@export var yaw_stiffness := 26.0
@export var wheel_radius := 0.34
@export var unload_radius := 3.2
@export var unload_cooldown := 0.8
@export var trail_sample_distance := 0.3

const TRAIL_LIMIT := 64

var towing := false
var tow_player = null
var delivery_zone: Area3D = null
var _unload_timer := 0.0
var _trail: Array[Vector3] = []

@onready var wheels: Array = [
	$Mesh/WheelFL, $Mesh/WheelFR, $Mesh/WheelBL, $Mesh/WheelBR
]

func _ready() -> void:
	add_to_group("cart")
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.size() > 0 and zones[0] is Area3D:
		delivery_zone = zones[0]

func _physics_process(delta: float) -> void:
	_spin_wheels(delta)
	_unload_timer = maxf(_unload_timer - delta, 0.0)
	if _unload_timer <= 0.0 and _on_delivery_pad():
		_unload_cargo()
	if not towing:
		return
	if not is_instance_valid(tow_player):
		_stop_tow_internal()
		return
	_record_trail()
	_apply_tow_force()

func start_tow(player) -> bool:
	if towing:
		return false
	towing = true
	tow_player = player
	if tow_player != null:
		tow_player.speed_multiplier = tow_speed_mult
	_trail.clear()
	_record_trail()
	Sfx.play("pickup", 0.8, -10.0)
	return true

func stop_tow() -> void:
	if not towing:
		return
	_stop_tow_internal()
	Sfx.play("drop", 0.9, -8.0)

func _stop_tow_internal() -> void:
	if is_instance_valid(tow_player):
		tow_player.speed_multiplier = 1.0
	tow_player = null
	towing = false
	_trail.clear()

func _record_trail() -> void:
	if not is_instance_valid(tow_player):
		return
	var point: Vector3 = tow_player.global_position
	point.y = 0.0
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(point) >= trail_sample_distance:
		_trail.append(point)
		if _trail.size() > TRAIL_LIMIT:
			_trail.pop_front()

# Follow the player's actual walked path (like a real trailer) so the cart
# lines up with doorways instead of cutting the corner behind them.
func _trail_point_behind(distance: float) -> Vector3:
	var need := distance
	var cursor: Vector3 = tow_player.global_position
	cursor.y = 0.0
	for i in range(_trail.size() - 1, -1, -1):
		var point: Vector3 = _trail[i]
		var step := cursor.distance_to(point)
		if step >= need:
			if step < 0.001:
				return point
			return cursor + (point - cursor) * (need / step)
		need -= step
		cursor = point
	var back: Vector3 = -tow_player.global_transform.basis.z
	back.y = 0.0
	if back.length() < 0.01:
		back = Vector3.FORWARD
	return cursor - back.normalized() * need

func _apply_tow_force() -> void:
	var target := _trail_point_behind(tow_distance)
	target.y = global_position.y
	var to_target := target - global_position
	to_target.y = 0.0
	var desired := to_target * tow_follow
	var flat_velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var force := (desired - flat_velocity) * tow_damping * mass
	if force.length() > max_tow_force:
		force = force.normalized() * max_tow_force
	apply_central_force(force)

	var yaw_error := wrapf(tow_player.global_rotation.y - global_rotation.y, -PI, PI)
	var torque_y := (yaw_error * yaw_stiffness - angular_velocity.y * 4.0) * mass
	apply_torque(Vector3(0.0, clampf(torque_y, -9000.0, 9000.0), 0.0))

func _on_delivery_pad() -> bool:
	if delivery_zone == null:
		return false
	if not is_instance_valid(delivery_zone):
		delivery_zone = null
		return false
	var pad := delivery_zone.global_position
	return absf(global_position.x - pad.x) <= unload_radius \
		and absf(global_position.z - pad.z) <= unload_radius \
		and absf(global_position.y - pad.y) < 1.0

func _unload_cargo() -> void:
	var cargo: Array = []
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node) or node.get("delivered"):
			continue
		if (node.get("carriers") as Array).size() > 0:
			continue
		var local: Vector3 = to_local(node.global_position)
		if absf(local.x) > 0.8 or absf(local.z) > 1.15:
			continue
		if local.y < 0.2 or local.y > 1.9:
			continue
		cargo.append(node)
	if cargo.is_empty():
		return

	var pad: Vector3 = delivery_zone.global_position
	var away := pad - global_position
	away.y = 0.0
	if away.length() < 0.3:
		away = global_transform.basis.x
	away.y = 0.0
	away = away.normalized()
	var side := Vector3(-away.z, 0.0, away.x)
	for i in cargo.size():
		var row := int(i / 4)
		var col := i % 4
		var row_count := mini(4, cargo.size() - row * 4)
		var along := 1.5 + float(row) * 0.75
		var lateral := (float(col) - (float(row_count) - 1.0) * 0.5) * 1.0
		var slot: Vector3 = pad + away * along + side * lateral
		slot.x = clampf(slot.x, pad.x - 2.4, pad.x + 2.4)
		slot.z = clampf(slot.z, pad.z - 2.4, pad.z + 2.4)
		slot.y = pad.y + 0.7
		var item: RigidBody3D = cargo[i]
		item.global_position = slot
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
		item.set("delivered", true)
		item.set("claimed_by", null)
	_unload_timer = unload_cooldown
	Sfx.play("deliver", 1.05, -7.0)

func _spin_wheels(delta: float) -> void:
	var forward := -global_transform.basis.z
	var speed := linear_velocity.dot(forward)
	for wheel in wheels:
		if wheel != null and is_instance_valid(wheel):
			wheel.rotate_object_local(Vector3.UP, speed * delta / wheel_radius)
