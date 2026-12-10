extends CharacterBody3D

signal comment(text: String)

enum State { FOLLOW, FETCH, CARRY }
enum Style { BOLT, RUSTY }

@export var buddy_name := "Bolt"
@export var style: Style = Style.BOLT
@export var body_color := Color(0.25, 0.55, 0.95, 1)
@export var follow_distance := 3.0
@export var move_speed := 4.2
@export var carry_speed := 3.0
@export var carry_follow := 10.0
@export var carry_damping := 12.0
@export var max_carry_force := 3000.0
@export var search_radius := 22.0

var state: int = State.FOLLOW
var player
var target_loot = null
var held = null
var pad_position := Vector3.ZERO
var scan_timer := 0.0
var talk_timer := 9.0
var route: Array = []
var route_index := 0
var route_timer := 0.0
var nav_ok := false
var nav_timer := 0.0
var nav_goal := Vector3.ZERO
var active_destination := Vector3.ZERO
var has_destination := false
var stuck_timer := 0.0
var sidestep_timer := 0.0
var sidestep_dir := Vector3.ZERO
var rig: Dictionary = {}
var anim_time := 0.0
var walk_phase := 0.0
var blink_timer := 2.4
var base_mesh_y := 0.9
var hop_offset := 0.0
var lines := [
	"This place smells like expired batteries.",
	"If it's shiny, it's expensive. Probably.",
	"I heard something. That was me. Sorry.",
	"Don't drop the expensive one. Or do. I'm not your boss.",
	"The green pad. We walk to the green pad. Together.",
]

@onready var mesh: MeshInstance3D = $Mesh
@onready var hold_point: Marker3D = $HoldPoint
@onready var nav_agent: NavigationAgent3D = $NavAgent
@onready var name_label: Label3D = $NameLabel

func _ready() -> void:
	base_mesh_y = mesh.position.y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color
	mat.roughness = 0.95
	mesh.material_override = mat
	_build_look()
	name_label.text = buddy_name
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.size() > 0:
		pad_position = zones[0].global_position

func _build_look() -> void:
	rig = ClayKit.build_buddy(mesh, style == Style.RUSTY, body_color)

func _physics_process(delta: float) -> void:
	if player == null:
		return
	talk_timer -= delta
	if talk_timer <= 0.0:
		talk_timer = randf_range(14.0, 22.0)
		_say("%s: %s" % [buddy_name, lines[randi() % lines.size()]])

	if held != null:
		_apply_carry_force()

	match state:
		State.FOLLOW:
			_state_follow(delta)
		State.FETCH:
			_state_fetch(delta)
		State.CARRY:
			_state_carry(delta)

	_face_velocity()
	_animate_rig(delta)

func _state_follow(delta: float) -> void:
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.5
		_set_destination(player.global_position)
	if global_position.distance_to(player.global_position) <= follow_distance:
		velocity = Vector3.ZERO
		move_and_slide()
	else:
		_move_along_route(move_speed, delta)

	scan_timer -= delta
	if scan_timer <= 0.0:
		scan_timer = 1.0
		var found = _find_loot()
		if found != null:
			target_loot = found
			target_loot.claimed_by = self
			_set_destination(found.global_position)
			state = State.FETCH

func _find_loot():
	var best = null
	var best_dist := search_radius * search_radius
	for node in get_tree().get_nodes_in_group("loot"):
		if node.delivered or node.carrier != null:
			continue
		if node.claimed_by != null and node.claimed_by != self and is_instance_valid(node.claimed_by):
			continue
		var d: float = player.global_position.distance_squared_to(node.global_position)
		if d < best_dist and global_position.distance_to(node.global_position) < 30.0:
			best_dist = d
			best = node
	return best

func _state_fetch(delta: float) -> void:
	if not is_instance_valid(target_loot):
		_abort_fetch()
		return
	if target_loot.delivered or (target_loot.carrier != null and target_loot.carrier != self):
		_abort_fetch()
		return
	if global_position.distance_to(target_loot.global_position) < 1.8:
		_pick_up(target_loot)
		return
	if player != null and global_position.distance_to(player.global_position) > 28.0:
		_abort_fetch()
		return
	_move_along_route(move_speed, delta)

func _abort_fetch() -> void:
	if target_loot != null and is_instance_valid(target_loot) and target_loot.claimed_by == self:
		target_loot.claimed_by = null
	target_loot = null
	route.clear()
	route_index = 0
	has_destination = false
	state = State.FOLLOW

func _pick_up(body) -> void:
	held = body
	held.carrier = self
	held.claimed_by = null
	held.add_collision_exception_with(self)
	target_loot = null
	_set_destination(pad_position)
	state = State.CARRY
	Sfx.play("pickup", 1.15, -12.0)
	_say("%s: Got it. I'm taking this one to the pad." % buddy_name)

func _state_carry(delta: float) -> void:
	if held != null and not is_instance_valid(held):
		held = null
		route.clear()
		route_index = 0
		has_destination = false
		state = State.FOLLOW
		return
	if global_position.distance_to(pad_position) < 2.0:
		_deliver()
		return
	_move_along_route(_carry_move_speed(), delta)

func _carry_move_speed() -> float:
	if held == null:
		return carry_speed
	var weight_factor := clampf(1.0 - held.mass * 0.02, 0.5, 1.0)
	return carry_speed * weight_factor

func _deliver() -> void:
	if held != null:
		held.remove_collision_exception_with(self)
		held.carrier = null
		held.delivered = true
		held = null
		route.clear()
		route_index = 0
		has_destination = false
		state = State.FOLLOW
		Sfx.play("deliver", 1.0, -8.0)
		_say("%s: Delivery! Pay me in batteries." % buddy_name)
		var tw := create_tween()
		tw.tween_property(self, "hop_offset", 0.38, 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "hop_offset", 0.0, 0.18).set_ease(Tween.EASE_IN)

func _set_destination(target: Vector3) -> void:
	active_destination = target
	has_destination = true
	route = NavRoute.route(global_position, target)
	route.append(target)
	route_index = 0

func _move_along_route(speed: float, delta: float) -> void:
	if sidestep_timer > 0.0:
		sidestep_timer -= delta
		velocity = sidestep_dir * speed
		move_and_slide()
		return

	var moved := false
	if has_destination and _nav_ready():
		nav_timer -= delta
		if nav_timer <= 0.0 or nav_goal.distance_to(active_destination) > 1.0:
			nav_timer = 0.25
			nav_goal = active_destination
			nav_agent.target_position = active_destination
		if not nav_agent.is_navigation_finished() and nav_agent.get_current_navigation_path().size() >= 2:
			var step: Vector3 = nav_agent.get_next_path_position() - global_position
			step.y = 0.0
			if step.length() >= 0.05:
				velocity = step.normalized() * speed
				move_and_slide()
				moved = true

	if not moved:
		while route_index < route.size() and global_position.distance_to(route[route_index]) < 1.2:
			route_index += 1
		if route_index >= route.size():
			velocity = Vector3.ZERO
			move_and_slide()
			return
		_move_toward(route[route_index], 0.0, speed)

	if velocity.length() < 0.2:
		stuck_timer += delta
		if stuck_timer >= 0.9:
			stuck_timer = 0.0
			sidestep_timer = 0.5
			var forward := (active_destination - global_position)
			forward.y = 0.0
			if forward.length() < 0.01:
				forward = Vector3.FORWARD
			var side := forward.normalized().cross(Vector3.UP).normalized()
			sidestep_dir = side * (1.0 if randf() < 0.5 else -1.0)
	else:
		stuck_timer = maxf(stuck_timer - delta, 0.0)

func _nav_ready() -> bool:
	if nav_ok:
		return true
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		nav_ok = true
	return nav_ok

func _apply_carry_force() -> void:
	if not is_instance_valid(held):
		held = null
		return
	var to_target: Vector3 = hold_point.global_position - held.global_position
	var desired := to_target * carry_follow
	var force: Vector3 = (desired - held.linear_velocity) * carry_damping * held.mass
	if force.length() > max_carry_force:
		force = force.normalized() * max_carry_force
	held.apply_central_force(force)

func _move_toward(target: Vector3, stop_distance: float, speed: float) -> void:
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0
	if to_target.length() <= maxf(stop_distance, 0.01):
		velocity = Vector3.ZERO
		move_and_slide()
		return
	velocity = to_target.normalized() * speed
	move_and_slide()

func _face_velocity() -> void:
	if velocity.length() > 0.2:
		rotation.y = atan2(-velocity.x, -velocity.z)

func _say(text: String) -> void:
	comment.emit(text)

func _animate_rig(delta: float) -> void:
	if rig.is_empty():
		return
	anim_time += delta
	var spd := Vector2(velocity.x, velocity.z).length()
	var moving := spd > 0.25
	if moving:
		walk_phase += delta * spd * 2.5

	var stride := sin(walk_phase) * 0.65 if moving else 0.0
	var bounce := absf(sin(walk_phase)) * 0.07 if moving else sin(anim_time * 2.4) * 0.02
	mesh.position.y = base_mesh_y + bounce + hop_offset
	mesh.rotation.z = sin(walk_phase) * 0.05 if moving else 0.0

	var left_leg: Node3D = rig.get("left_leg")
	var right_leg: Node3D = rig.get("right_leg")
	if left_leg != null:
		left_leg.rotation.x = stride
	if right_leg != null:
		right_leg.rotation.x = -stride

	var left_arm: Node3D = rig.get("left_arm")
	var right_arm: Node3D = rig.get("right_arm")
	if held != null:
		var sway := sin(walk_phase * 2.0) * 0.08 if moving else sin(anim_time * 3.0) * 0.04
		if left_arm != null:
			left_arm.rotation.x = lerpf(left_arm.rotation.x, 1.35 + sway, minf(delta * 10.0, 1.0))
			left_arm.rotation.z = lerpf(left_arm.rotation.z, -0.22, minf(delta * 10.0, 1.0))
		if right_arm != null:
			right_arm.rotation.x = lerpf(right_arm.rotation.x, 1.35 - sway, minf(delta * 10.0, 1.0))
			right_arm.rotation.z = lerpf(right_arm.rotation.z, 0.22, minf(delta * 10.0, 1.0))
	else:
		if left_arm != null:
			left_arm.rotation.x = lerpf(left_arm.rotation.x, -stride * 0.8, minf(delta * 10.0, 1.0))
			left_arm.rotation.z = lerpf(left_arm.rotation.z, 0.0, minf(delta * 10.0, 1.0))
		if right_arm != null:
			right_arm.rotation.x = lerpf(right_arm.rotation.x, stride * 0.8, minf(delta * 10.0, 1.0))
			right_arm.rotation.z = lerpf(right_arm.rotation.z, 0.0, minf(delta * 10.0, 1.0))

	var head: Node3D = rig.get("head")
	if head != null:
		head.rotation.z = sin(anim_time * 1.6) * 0.04
		head.rotation.x = 0.08 if held != null else sin(anim_time * 2.1) * 0.03

	var antenna: Node3D = rig.get("antenna")
	if antenna != null:
		antenna.rotation.x = sin(anim_time * 5.0 + walk_phase) * (0.22 if moving else 0.07)
		antenna.rotation.z = cos(anim_time * 3.8) * 0.09

	var eyes: Node3D = rig.get("eyes")
	if eyes != null:
		blink_timer -= delta
		if blink_timer <= 0.0:
			blink_timer = randf_range(2.2, 4.8)
		eyes.scale.y = 0.15 if blink_timer < 0.1 else 1.0
