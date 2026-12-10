extends RigidBody3D

@export var base_value := 20
@export var display_name := "Loot"
@export var break_speed := 8.0
@export var required_carriers := 1

var integrity := 1.0
var broken := false
var carrier: Node = null
var claimed_by: Node = null
var delivered := false
var carriers: Array = []
var _carry_anchors: Dictionary = {}
var _carry_tuning: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	add_to_group("loot")

func _physics_process(_delta: float) -> void:
	if carriers.size() >= 2:
		_apply_team_force()

func _on_body_entered(_body: Node) -> void:
	var speed := linear_velocity.length()
	if speed < break_speed:
		return
	NoiseBus.emit_noise(global_position, 16.0, self)
	integrity = maxf(integrity - clampf((speed - break_speed) / 20.0, 0.05, 0.35), 0.0)
	if integrity <= 0.15 and not broken:
		broken = true
		Sfx.play("break", randf_range(0.9, 1.2), -6.0)
		var mesh := get_node_or_null("Mesh")
		if mesh != null:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.28, 0.24, 0.22)
			mesh.material_override = mat

func get_value() -> int:
	var value := int(round(base_value * integrity))
	if broken:
		value = int(round(value * 0.2))
	return value

func can_add_carrier() -> bool:
	return carriers.size() < maxi(required_carriers, 1)

func is_fully_carried() -> bool:
	return carriers.size() >= maxi(required_carriers, 1)

func carriers_needed() -> int:
	return maxi(maxi(required_carriers, 1) - carriers.size(), 0)

func add_carrier(node: Node, anchor: Node3D, follow: float, damping: float, max_force: float) -> bool:
	if carriers.has(node):
		return true
	if not can_add_carrier():
		return false
	carriers.append(node)
	carrier = node
	claimed_by = null
	_carry_anchors[node] = anchor
	_carry_tuning[node] = Vector3(follow, damping, max_force)
	if node is CollisionObject3D:
		add_collision_exception_with(node)
	return true

func remove_carrier(node: Node) -> void:
	carriers.erase(node)
	_carry_anchors.erase(node)
	_carry_tuning.erase(node)
	if is_instance_valid(node) and node is CollisionObject3D:
		remove_collision_exception_with(node)
	carrier = carriers[carriers.size() - 1] if carriers.size() > 0 else null

func _apply_team_force() -> void:
	var target := Vector3.ZERO
	var follow := 0.0
	var damping := 0.0
	var force_limit := 0.0
	var count := 0
	for node in carriers:
		if not is_instance_valid(node):
			continue
		var anchor: Node3D = _carry_anchors.get(node)
		if anchor != null and is_instance_valid(anchor):
			target += anchor.global_position
		elif node is Node3D:
			target += (node as Node3D).global_position
		var tuning: Vector3 = _carry_tuning.get(node, Vector3(11.0, 11.0, 3500.0))
		follow += tuning.x
		damping += tuning.y
		force_limit += tuning.z
		count += 1
	if count == 0:
		return
	target /= float(count)
	follow /= float(count)
	damping /= float(count)
	force_limit /= float(count)
	var desired := (target - global_position) * follow * 0.9
	var force := (desired - linear_velocity) * damping * mass
	if force.length() > force_limit * 1.7:
		force = force.normalized() * force_limit * 1.7
	apply_central_force(force)
	angular_velocity *= 0.88
