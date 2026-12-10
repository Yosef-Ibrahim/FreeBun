extends CharacterBody3D

signal health_changed(hp: float, max_hp: float)

@export var walk_speed := 5.0
@export var sprint_speed := 7.0
@export var mouse_sensitivity := 0.002
@export var max_hp := 100.0
@export var gravity := 9.8
@export var respawn_delay := 3.0

var hp := 100.0
var alive := true
var spawn_position := Vector3.ZERO
var grabber

@onready var head: Node3D = $Head

func _ready() -> void:
	grabber = $Grabber
	spawn_position = global_position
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
		grabber.toggle()
	elif event.is_action_pressed("drop") and alive:
		grabber.drop()
	elif event.is_action_pressed("pause"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

func take_damage(amount: float) -> void:
	if not alive:
		return
	hp = maxf(hp - amount, 0.0)
	health_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die()

func _die() -> void:
	alive = false
	grabber.drop()
	await get_tree().create_timer(respawn_delay).timeout
	global_position = spawn_position
	velocity = Vector3.ZERO
	hp = max_hp
	alive = true
	health_changed.emit(hp, max_hp)
