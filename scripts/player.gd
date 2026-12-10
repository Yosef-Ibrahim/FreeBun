extends CharacterBody3D

signal health_changed(hp: float, max_hp: float)
signal hidden_changed(is_hidden: bool)
signal talked

@export var walk_speed := 5.0
@export var sprint_speed := 7.0
@export var mouse_sensitivity := 0.002
@export var max_hp := 100.0
@export var gravity := 9.8
@export var respawn_delay := 3.0
@export var debris_count := 6
@export var talk_noise_radius := 26.0
@export var talk_cooldown := 2.5
@export var hide_crouch := 0.85

var hp := 100.0
var alive := true
var spawn_position := Vector3.ZERO
var grabber
var head_base_y := 1.55
var death_tween: Tween
var hidden := false
var hide_spot = null
var aimed_hide_spot = null
var talk_timer := 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var grab_ray: RayCast3D = $Head/GrabRay

func _ready() -> void:
	grabber = $Grabber
	spawn_position = global_position
	head_base_y = head.position.y
	hp = max_hp
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health_changed.emit(hp, max_hp)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if not alive:
			return
		if hidden:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			grabber.throw_item()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			grabber.toggle()
		return

	if event is InputEventMouseMotion and alive:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-event.relative.x * mouse_sensitivity)
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity, -1.4, 1.4)
		return

	if event.is_action_pressed("grab") and alive:
		if hidden:
			exit_hide()
		elif aimed_hide_spot != null and not grabber.is_holding():
			enter_hide(aimed_hide_spot)
		else:
			grabber.toggle()
	elif event.is_action_pressed("drop") and alive:
		if hidden:
			exit_hide()
		else:
			grabber.drop()
	elif event.is_action_pressed("talk") and alive:
		_talk()
	elif event.is_action_pressed("pause"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	talk_timer = maxf(talk_timer - delta, 0.0)
	if not alive:
		return
	if hidden:
		velocity = Vector3.ZERO
		return
	aimed_hide_spot = _find_aimed_hide_spot()
	if not is_on_floor():
		velocity.y -= gravity * delta
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

func _find_aimed_hide_spot() -> Node:
	if grabber.is_holding():
		return null
	grab_ray.force_raycast_update()
	var collider := grab_ray.get_collider()
	if collider is Node and (collider as Node).is_in_group("hide_spots"):
		return collider as Node
	return null

func enter_hide(spot) -> void:
	if spot.occupant != null:
		return
	hidden = true
	hide_spot = spot
	grabber.drop()
	velocity = Vector3.ZERO
	global_position = spot.get_hide_point()
	rotation.y = spot.global_rotation.y + PI
	head.position.y = head_base_y - hide_crouch
	spot.occupy(self)
	Sfx.play("drop", 1.5, -14.0)
	hidden_changed.emit(true)

func exit_hide() -> void:
	global_position = hide_spot.get_exit_point()
	hide_spot.release()
	hide_spot = null
	hidden = false
	head.position.y = head_base_y
	hidden_changed.emit(false)

func _talk() -> void:
	if talk_timer > 0.0:
		return
	talk_timer = talk_cooldown
	Sfx.play("talk", randf_range(0.95, 1.1), -8.0)
	NoiseBus.emit_noise(global_position, talk_noise_radius, self)
	talked.emit()

func take_damage(amount: float) -> void:
	if not alive:
		return
	hp = maxf(hp - amount, 0.0)
	health_changed.emit(hp, max_hp)
	Sfx.play("hurt", randf_range(0.9, 1.1), -6.0)
	if hp <= 0.0:
		_die()

func _die() -> void:
	alive = false
	if hidden:
		exit_hide()
	grabber.drop()
	Sfx.play("death", 1.0, -4.0)
	_spawn_debris()
	_tumble_camera()
	await get_tree().create_timer(respawn_delay).timeout
	_reset_camera()
	global_position = spawn_position
	velocity = Vector3.ZERO
	hp = max_hp
	alive = true
	health_changed.emit(hp, max_hp)

func _spawn_debris() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	for i in debris_count:
		var rb := RigidBody3D.new()
		rb.collision_layer = 1
		rb.collision_mask = 1
		rb.mass = 0.4
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.08, 0.16)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		ball.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.72, 0.76, 0.82)
		mat.metallic = 0.6
		mat.roughness = 0.35
		ball.material_override = mat
		rb.add_child(ball)
		var shape := CollisionShape3D.new()
		var sphere_shape := SphereShape3D.new()
		sphere_shape.radius = sphere.radius
		shape.shape = sphere_shape
		rb.add_child(shape)
		root.add_child(rb)
		rb.global_position = global_position + Vector3(
			randf_range(-0.3, 0.3), randf_range(0.4, 1.4), randf_range(-0.3, 0.3)
		)
		rb.apply_central_impulse(Vector3(
			randf_range(-3.0, 3.0), randf_range(2.0, 6.0), randf_range(-3.0, 3.0)
		) * 0.5)
		rb.angular_velocity = Vector3(
			randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)
		)
		get_tree().create_timer(5.0).timeout.connect(rb.queue_free)

func _tumble_camera() -> void:
	if death_tween != null and death_tween.is_valid():
		death_tween.kill()
	death_tween = create_tween()
	death_tween.set_parallel(true)
	death_tween.tween_property(head, "position:y", 0.35, 0.5).set_ease(Tween.EASE_OUT)
	death_tween.tween_property(camera, "rotation:z", 1.15, 0.55)
	death_tween.tween_property(camera, "rotation:x", -0.45, 0.55)

func _reset_camera() -> void:
	if death_tween != null and death_tween.is_valid():
		death_tween.kill()
	head.position.y = head_base_y
	head.rotation.x = 0.0
	camera.rotation = Vector3.ZERO
