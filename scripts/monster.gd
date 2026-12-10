extends CharacterBody3D

@export var chase_range := 12.0
@export var move_speed := 2.5
@export var wander_speed := 1.2
@export var wander_radius := 8.0
@export var touch_damage := 25.0
@export var touch_range := 1.7
@export var stun_duration := 4.0
@export var stun_hit_speed := 6.0

var player
var stunned := false
var touch_cooldown := 0.0
var home := Vector3.ZERO
var wander_target := Vector3.ZERO
var wander_timer := 0.0

@onready var ray: RayCast3D = $Eye/Ray
@onready var hitbox: Area3D = $Hitbox
@onready var body_mesh: MeshInstance3D = $Mesh

func _ready() -> void:
	home = global_position
	wander_target = home
	hitbox.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	touch_cooldown = maxf(touch_cooldown - delta, 0.0)

	if player == null or stunned:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() <= chase_range and _has_line_of_sight():
		velocity = to_player.normalized() * move_speed
		move_and_slide()
		_face_velocity()
		if to_player.length() <= touch_range and touch_cooldown <= 0.0:
			touch_cooldown = 1.0
			player.take_damage(touch_damage)
	else:
		_wander(delta)

func _wander(delta: float) -> void:
	wander_timer -= delta
	if wander_timer <= 0.0:
		wander_timer = randf_range(3.0, 6.0)
		wander_target = home + Vector3(
			randf_range(-wander_radius, wander_radius), 0.0,
			randf_range(-wander_radius, wander_radius)
		)
	var to_target: Vector3 = wander_target - global_position
	to_target.y = 0.0
	if to_target.length() > 0.6:
		velocity = to_target.normalized() * wander_speed
	else:
		velocity = Vector3.ZERO
	move_and_slide()
	_face_velocity()

func _face_velocity() -> void:
	if velocity.length() > 0.2:
		rotation.y = atan2(-velocity.x, -velocity.z)

func _has_line_of_sight() -> bool:
	ray.target_position = ray.to_local(player.global_position + Vector3(0.0, 1.2, 0.0))
	ray.force_raycast_update()
	return not ray.is_colliding()

func _on_hitbox_body_entered(body: Node3D) -> void:
	if not body is RigidBody3D:
		return
	var rb := body as RigidBody3D
	if rb.linear_velocity.length() >= stun_hit_speed:
		_stun()

func _stun() -> void:
	if stunned:
		return
	stunned = true
	body_mesh.scale = Vector3(1.25, 0.55, 1.25)
	await get_tree().create_timer(stun_duration).timeout
	body_mesh.scale = Vector3.ONE
	stunned = false
