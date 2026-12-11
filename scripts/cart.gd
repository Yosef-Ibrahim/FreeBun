extends RigidBody3D

@export var tow_distance := 2.7
@export var tow_follow := 9.0
@export var tow_damping := 9.0
@export var max_tow_force := 6000.0
@export var max_tow_speed := 6.0
@export var tow_speed_mult := 0.85
@export var yaw_stiffness := 26.0
@export var wheel_radius := 0.34
@export var unload_radius := 3.2
@export var unload_cooldown := 0.8
@export var trail_sample_distance := 0.3
@export var stuck_speed := 0.15
@export var stuck_time := 0.55
@export var slide_assist_force := 2600.0
@export var escape_time := 3.0
@export var tow_side_blend_speed := 4.0
@export var lane_shift_max := 1.2

const TRAIL_LIMIT := 64

var towing := false
var tow_player = null
var cage_active := false
var delivery_zone: Area3D = null
var _unload_timer := 0.0
var _trail: Array[Vector3] = []
var _stuck_timer := 0.0
var _wall_normal := Vector3.ZERO
var _warp_pending := false
var _warp_target := Vector3.ZERO
var _warp_yaw := 0.0
var _travel_dir := Vector3.FORWARD
var _side := 1.0
var _side_target := 1.0
var _side_timer := 0.0
var _avoid_dir := Vector3.ZERO
var _avoid_strength := 0.0
var warp_count := 0

@onready var wheels: Array = [
	$Mesh/WheelFL, $Mesh/WheelFR, $Mesh/WheelBL, $Mesh/WheelBR
]

func _ready() -> void:
	add_to_group("cart")
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.size() > 0 and zones[0] is Area3D:
		delivery_zone = zones[0]

func apply_upgrades(wheels_level: int, cage: bool, lamp: bool) -> void:
	if wheels_level > 0:
		max_tow_force *= 1.0 + 0.08 * wheels_level
		max_tow_speed *= 1.0 + 0.03 * wheels_level
	if cage:
		cage_active = true
		_build_cage()
	if lamp:
		_build_lamp()

# The Collector cannot yank loot that rests in a caged cart bed.
func is_protected(item: Node3D) -> bool:
	if not cage_active or item == null:
		return false
	var local: Vector3 = to_local(item.global_position)
	return absf(local.x) <= 0.95 and absf(local.z) <= 1.35 \
		and local.y >= 0.0 and local.y <= 2.2

func _build_cage() -> void:
	var mesh_root: Node3D = $Mesh
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.34, 0.38)
	metal.metallic = 0.65
	metal.roughness = 0.35
	var bar := CylinderMesh.new()
	bar.top_radius = 0.03
	bar.bottom_radius = 0.03
	bar.height = 0.95
	bar.radial_segments = 8
	for x in [-0.55, 0.55]:
		for z in [-0.9, 0.9]:
			var post := MeshInstance3D.new()
			post.mesh = bar
			post.material_override = metal
			post.position = Vector3(x, 1.34, z)
			mesh_root.add_child(post)
		for z in [-0.45, 0.0, 0.45]:
			var mid := MeshInstance3D.new()
			mid.mesh = bar
			mid.material_override = metal
			mid.position = Vector3(x, 1.34, z)
			mesh_root.add_child(mid)
	var frame := BoxMesh.new()
	frame.size = Vector3(1.16, 0.05, 0.05)
	var frame_long := BoxMesh.new()
	frame_long.size = Vector3(0.05, 0.05, 1.9)
	for z in [-0.9, 0.9]:
		var rail := MeshInstance3D.new()
		rail.mesh = frame
		rail.material_override = metal
		rail.position = Vector3(0.0, 1.82, z)
		mesh_root.add_child(rail)
	for x in [-0.55, 0.55]:
		var rail := MeshInstance3D.new()
		rail.mesh = frame_long
		rail.material_override = metal
		rail.position = Vector3(x, 1.82, 0.0)
		mesh_root.add_child(rail)

func _build_lamp() -> void:
	var mesh_root: Node3D = $Mesh
	var light := SpotLight3D.new()
	light.position = Vector3(0.0, 1.62, -1.55)
	light.rotation.x = -0.55
	light.light_color = Color(1.0, 0.86, 0.6)
	light.light_energy = 3.0
	light.spot_range = 11.0
	light.spot_angle = 38.0
	light.shadow_enabled = false
	mesh_root.add_child(light)
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	sphere.radial_segments = 8
	sphere.rings = 4
	bulb.mesh = sphere
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.9, 0.65)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.78, 0.42)
	glow.emission_energy_multiplier = 1.6
	bulb.material_override = glow
	bulb.position = Vector3(0.0, 1.6, -1.52)
	mesh_root.add_child(bulb)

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
	_stuck_timer = 0.0
	_side = 1.0
	_side_target = 1.0
	_side_timer = 0.0
	_avoid_dir = Vector3.ZERO
	_avoid_strength = 0.0
	_travel_dir = _facing_dir()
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
	_stuck_timer = 0.0
	_side = 1.0
	_side_target = 1.0
	_avoid_dir = Vector3.ZERO
	_avoid_strength = 0.0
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

func _facing_dir() -> Vector3:
	var f: Vector3 = -tow_player.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

# Direction of travel from the last metre of walked path, so the cart works
# whether it is pushed ahead of the player or pulled behind them.
func _update_travel_dir() -> void:
	var p: Vector3 = tow_player.global_position
	p.y = 0.0
	var ref := _trail_point_behind(1.2)
	var d: Vector3 = p - ref
	d.y = 0.0
	if d.length() > 0.35:
		_travel_dir = d.normalized()

func _apply_tow_force() -> void:
	if sleeping:
		sleeping = false
	_update_travel_dir()
	var player_pos: Vector3 = tow_player.global_position
	player_pos.y = 0.0
	var flat_cart := Vector3(global_position.x, 0.0, global_position.z)
	var along := (flat_cart - player_pos).dot(_travel_dir)
	_side_timer = maxf(_side_timer - get_physics_process_delta_time(), 0.0)
	if absf(along) > 0.9 and _side_timer <= 0.0:
		var wanted := 1.0 if along > 0.0 else -1.0
		if not is_equal_approx(wanted, _side_target):
			_side_target = wanted
			_side_timer = 0.9
	_side = move_toward(_side, _side_target, get_physics_process_delta_time() * tow_side_blend_speed)

	# Pushed ahead of the player -> aim down the travel direction. Pulled
	# behind -> follow the walked path (trail) so corners and doors line up.
	var ahead := player_pos + _travel_dir * tow_distance
	var behind := _trail_point_behind(tow_distance)
	var base_target: Vector3 = behind.lerp(ahead, (_side + 1.0) * 0.5)
	base_target.y = global_position.y
	var to_target := base_target - global_position
	to_target.y = 0.0

	var flat_velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var speed := flat_velocity.length()
	if to_target.length() > 1.0 and speed < stuck_speed:
		_stuck_timer += get_physics_process_delta_time()
	else:
		_stuck_timer = 0.0
	var wedged: bool = _stuck_timer >= stuck_time and _wall_normal.length() > 0.01

	# The walked path can clip a door frame by half a metre, so once wedged
	# shift the steering line sideways until the cart is centred in the free
	# span of the opening; the shift decays after the cart is free.
	if wedged:
		var lane := _lane_offset()
		if lane != Vector3.ZERO:
			_avoid_dir = lane
	var avoid_goal := 1.0 if wedged else 0.0
	var avoid_rate := 6.0 if wedged else 0.6
	_avoid_strength = move_toward(_avoid_strength, avoid_goal,
		get_physics_process_delta_time() * avoid_rate)

	var target := base_target + _avoid_dir * _avoid_strength
	target.y = global_position.y
	var steer := target - global_position
	steer.y = 0.0

	var desired := steer.normalized() * minf(steer.length() * tow_follow, max_tow_speed)
	var force := (desired - flat_velocity) * tow_damping * mass
	if wedged:
		# Stop pressing into the jamb while unsticking; pressing it only pins
		# the cart and raises the friction the slide has to fight.
		force -= _wall_normal * force.dot(_wall_normal)
	if force.length() > max_tow_force:
		force = force.normalized() * max_tow_force
	apply_central_force(force)

	# Face the direction of travel so the cart lines up with doorways instead
	# of wrenching itself diagonally into the jamb.
	var yaw_target: float = atan2(-_travel_dir.x, -_travel_dir.z)
	var yaw_error := wrapf(yaw_target - global_rotation.y, -PI, PI)
	var torque_y := (yaw_error * yaw_stiffness - angular_velocity.y * 4.0) * mass
	apply_torque(Vector3(0.0, clampf(torque_y, -9000.0, 9000.0), 0.0))

	# While held up at a wall, drop the pull (it only grinds the corner into
	# the jamb) and push along the wall toward the lane the doorway leaves
	# open; if the cart still will not budge, hop to the walked path.
	if wedged and steer.length() > 0.01:
		var slide := _avoid_dir
		var forward := steer - _wall_normal * steer.dot(_wall_normal)
		if forward.length() > 0.01:
			slide += forward.normalized() * 0.35
		if slide.length() > 0.01:
			var assist := clampf((_stuck_timer - stuck_time) / 0.35, 0.0, 1.0)
			apply_central_force(slide.normalized() * slide_assist_force * assist)
	if _stuck_timer >= escape_time:
		_stuck_timer = 0.0
		_warp_pending = true
		_warp_target = _trail_point_behind(tow_distance * 0.75)
		_warp_target.y = global_position.y + 0.2
		_warp_yaw = atan2(-_travel_dir.x, -_travel_dir.z)
		_side = -1.0
		_side_target = -1.0
		_side_timer = 1.0
		warp_count += 1

# Lateral offset that centres the cart between the walls on either side
# (the free span of a doorway), measured by raycasts from the cart.
func _lane_offset() -> Vector3:
	var lateral := Vector3(-_wall_normal.z, 0.0, _wall_normal.x)
	if lateral.length() < 0.01:
		return Vector3.ZERO
	var u := lateral.normalized()
	var left := _space_ahead(u)
	var right := _space_ahead(-u)
	return u * clampf((left - right) * 0.5, -lane_shift_max, lane_shift_max)

func _space_ahead(dir: Vector3) -> float:
	var from := global_position + Vector3(0.0, 0.6, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 1.8, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.8
	return from.distance_to(hit["position"])

# Read wall contact normals (flattened) and apply the rescue warp safely inside
# the physics step instead of teleporting the RigidBody from _physics_process.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_wall_normal = Vector3.ZERO
	for i in state.get_contact_count():
		_wall_normal += state.get_contact_local_normal(i)
	_wall_normal.y = 0.0
	_wall_normal = _wall_normal.normalized()
	if _warp_pending:
		var t: Transform3D = state.transform
		t.origin = _warp_target
		t.basis = Basis(Vector3.UP, _warp_yaw)
		state.transform = t
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_warp_pending = false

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
