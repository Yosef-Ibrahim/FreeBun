extends CharacterBody3D

signal health_changed(hp: float, max_hp: float)
signal hidden_changed(is_hidden: bool)
signal crouch_changed(is_crouching: bool)
signal talked
signal damaged(amount: float)
signal respawn_tick(seconds_left: float)
signal flashlight_changed(enabled: bool)
signal energy_changed(energy: float, max_energy: float)

@export var walk_speed := 5.0
@export var sprint_speed := 7.0
@export var mouse_sensitivity := 0.002
@export var max_hp := 100.0
@export var gravity := 9.8
@export var respawn_delay := 3.0
@export var debris_count := 6
@export var talk_noise_radius := 26.0
## How loud a footstep is to anything hunting by ear. Walking is under the
## brute's threshold, a sprint is over it, and crouching is nearly silent: this
## is the whole decision the sound monsters are built around.
@export var step_noise_walk := 15.0
@export var step_noise_sprint := 24.0
@export var step_noise_crouch := 6.0
@export var step_noise_carry_bonus := 4.0
@export var talk_cooldown := 2.5
@export var hide_crouch := 0.85
@export var step_distance := 2.2
@export var crouch_drop := 0.55
@export var crouch_speed_mult := 0.5
@export var crouch_step_mult := 1.7
@export var max_energy := 100.0
@export var sprint_drain := 12.0
@export var energy_regen := 4.0

var hp := 100.0
var energy := 100.0
var alive := true
var spawn_position := Vector3.ZERO
var grabber
var head_base_y := 1.55
var death_tween: Tween
var hidden := false
var crouching := false
var hide_spot = null
var aimed_hide_spot = null
var hide_entry_point := Vector3.ZERO
var talk_timer := 0.0
var step_accum := 0.0
var steps: Footsteps
var sprint_active := false
## Crouch as a single press: the state a toggle keeps between presses.
var crouch_active := false
var flashlight_on := true
var bob_time := 0.0
var shake_timer := 0.0
var shake_strength := 0.0
var throw_recoil := 0.0
var left_base_pos := Vector3.ZERO
var right_base_pos := Vector3.ZERO
var controls_enabled := true
var speed_multiplier := 1.0
## Set by game_manager from the chosen difficulty (1.0 = baseline damage).
var damage_taken_multiplier := 1.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var viewmodel: Node3D = $Head/Camera3D/Viewmodel
@onready var left_hand: Node3D = $Head/Camera3D/Viewmodel/LeftHand
@onready var right_hand: Node3D = $Head/Camera3D/Viewmodel/RightHand
@onready var grab_ray: RayCast3D = $Head/GrabRay

func _ready() -> void:
	grabber = $Grabber
	steps = Footsteps.new()
	steps.step_distance = step_distance
	steps.crouch_mult = crouch_step_mult
	steps.walk_volume_db = -18.0
	steps.crouch_volume_db = -28.0
	steps.sprint_volume_db = -14.0
	steps.stepped.connect(_on_step_noise)
	add_child(steps)
	# The hands are authored at real scale, then pulled in a little so they sit
	# in the bottom corners instead of eating the middle of the screen.
	viewmodel.scale = Vector3(0.74, 0.74, 0.74)
	HandKit.build(left_hand, -1.0)
	HandKit.build(right_hand, 1.0)
	spawn_position = global_position
	head_base_y = head.position.y
	left_base_pos = left_hand.position
	right_base_pos = right_hand.position
	hp = max_hp
	energy = max_energy
	_apply_settings()
	Settings.settings_changed.connect(_apply_settings)
	health_changed.emit(hp, max_hp)
	energy_changed.emit(energy, max_energy)

func _apply_settings() -> void:
	mouse_sensitivity = Settings.mouse_sensitivity
	if camera != null:
		camera.fov = Settings.fov

func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	viewmodel.visible = enabled

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if not alive or hidden:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if grabber.is_holding():
				throw_recoil = 1.0
			grabber.throw_item()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			grabber.toggle()
		return

	if event is InputEventMouseMotion and alive:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-event.relative.x * mouse_sensitivity)
			var y_sign := -1.0 if Settings.invert_y else 1.0
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity * y_sign, -1.4, 1.4)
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
	elif event.is_action_pressed("flashlight") and alive:
		_toggle_flashlight()
	elif Settings.is_toggle("sprint") and event.is_action_pressed("sprint") and alive:
		sprint_active = not sprint_active
	elif Settings.is_toggle("crouch") and event.is_action_pressed("crouch") and alive:
		crouch_active = not crouch_active

func _physics_process(delta: float) -> void:
	talk_timer = maxf(talk_timer - delta, 0.0)
	throw_recoil = maxf(throw_recoil - delta * 5.5, 0.0)
	if shake_timer > 0.0:
		shake_timer = maxf(shake_timer - delta, 0.0)

	if not controls_enabled or not alive:
		return
	if hidden:
		velocity = Vector3.ZERO
		_update_viewmodel(delta, false, false)
		return
	aimed_hide_spot = _find_aimed_hide_spot()
	if not is_on_floor():
		velocity.y -= gravity * delta
	var want_crouch := (crouch_active if Settings.is_toggle("crouch") \
		else Input.is_action_pressed("crouch")) and is_on_floor()
	if want_crouch != crouching:
		crouching = want_crouch
		crouch_changed.emit(crouching)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if input_dir.length() < 0.1 and Settings.is_toggle("sprint"):
		sprint_active = false
	var sprinting := false
	if not crouching:
		sprinting = sprint_active if Settings.is_toggle("sprint") else Input.is_action_pressed("sprint")
	# Sprint burns energy. Empty tank means a walk until it recovers a little.
	var moving := input_dir.length() > 0.1
	if sprinting and moving and is_on_floor():
		energy = maxf(energy - sprint_drain * delta, 0.0)
		if energy <= 0.0:
			sprinting = false
		energy_changed.emit(energy, max_energy)
	elif energy < max_energy:
		energy = minf(energy + energy_regen * delta, max_energy)
		energy_changed.emit(energy, max_energy)
	if sprinting and energy <= 0.5:
		sprinting = false
	var speed := (sprint_speed if sprinting else walk_speed) * speed_multiplier
	if crouching:
		speed *= crouch_speed_mult
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
	_update_stance(delta)
	_play_footsteps(delta)
	_update_viewmodel(delta, Vector2(velocity.x, velocity.z).length() > 0.4, sprinting)
	_update_camera_fx(delta)

func _update_stance(delta: float) -> void:
	var target := head_base_y - (crouch_drop if crouching else 0.0)
	head.position.y = lerpf(head.position.y, target, minf(delta * 12.0, 1.0))

func _update_viewmodel(delta: float, moving: bool, sprinting: bool) -> void:
	var speed_mult := 13.5 if sprinting else 8.5
	if moving and is_on_floor():
		bob_time += delta * speed_mult
	else:
		bob_time += delta * 2.0

	var motion_ok := Settings.head_bob and not Settings.reduced_motion
	var bob_amp := (0.024 if sprinting else 0.014) if (moving and motion_ok) else 0.004
	if crouching:
		bob_amp *= 0.55
	var bob_x := cos(bob_time * 0.5) * bob_amp
	var bob_y := absf(sin(bob_time)) * bob_amp

	var hold_reach := Vector3(0.06, 0.06, -0.14) if grabber.is_holding() else Vector3.ZERO
	var recoil_vec := Vector3(0.0, 0.04, -0.16) * sin(throw_recoil * PI)

	var l_target := left_base_pos + Vector3(bob_x, bob_y, 0.0) + Vector3(hold_reach.x, hold_reach.y, hold_reach.z) + recoil_vec
	var r_target := right_base_pos + Vector3(bob_x, bob_y, 0.0) + Vector3(-hold_reach.x, hold_reach.y, hold_reach.z) + recoil_vec
	left_hand.position = left_hand.position.lerp(l_target, minf(delta * 14.0, 1.0))
	right_hand.position = right_hand.position.lerp(r_target, minf(delta * 14.0, 1.0))

	var target_pitch := 0.25 if grabber.is_holding() else 0.0
	left_hand.rotation.x = lerpf(left_hand.rotation.x, target_pitch - throw_recoil * 0.45, minf(delta * 12.0, 1.0))
	right_hand.rotation.x = lerpf(right_hand.rotation.x, target_pitch - throw_recoil * 0.45, minf(delta * 12.0, 1.0))

func _update_camera_fx(_delta: float) -> void:
	if not alive:
		return
	var cam_offset := Vector3.ZERO
	if Settings.head_bob and not Settings.reduced_motion and is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.4:
		cam_offset.y = sin(bob_time * 2.0) * 0.028
	if Settings.screen_shake and not Settings.reduced_motion and shake_timer > 0.0:
		var mag := shake_strength * (shake_timer / 0.35)
		cam_offset += Vector3(randf_range(-mag, mag), randf_range(-mag, mag), 0.0)
	camera.position = cam_offset

## Every step is a noise event, so a monster that hunts by sound can be beaten by
## standing still. Crouching is quiet, a sprint carries, and a heavy load on your
## hands makes even a walk audible.
func _on_step_noise(was_crouching: bool, carried_mass: float, speed: float) -> void:
	var loudness := step_noise_walk
	if was_crouching:
		loudness = step_noise_crouch
	elif speed > 6.0:
		loudness = step_noise_sprint
	if carried_mass >= 8.0:
		loudness += step_noise_carry_bonus
	NoiseBus.emit_noise(global_position, loudness, self)

## A one-off camera shake for something enormous landing nearby.
func shake(amount: float) -> void:
	shake_timer = maxf(shake_timer, 0.35)
	shake_strength = maxf(shake_strength, amount)

func _play_footsteps(delta: float) -> void:
	if steps == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	steps.update(delta, speed, is_on_floor(), crouching, carried_mass())

## Mass of what the hands are holding, so the stride can get heavier.
func carried_mass() -> float:
	if grabber == null or grabber.held == null or not is_instance_valid(grabber.held):
		return 0.0
	return float(grabber.held.mass)

func _toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	flashlight.visible = flashlight_on
	Sfx.play("flashlight", 1.0 if flashlight_on else 0.85, -10.0)
	flashlight_changed.emit(flashlight_on)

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
	hide_entry_point = global_position
	hidden = true
	crouch_active = false
	if crouching:
		crouching = false
		crouch_changed.emit(false)
	hide_spot = spot
	grabber.drop()
	velocity = Vector3.ZERO
	global_position = spot.get_hide_point()
	rotation.y = spot.global_rotation.y + PI
	head.position.y = head_base_y - hide_crouch
	spot.occupy(self)
	Sfx.play("hide_in", 1.0, -10.0)
	hidden_changed.emit(true)

## Leave the crate at the first free stand point. The old code always used one
## fixed point, so a crate against a wall or another prop put the player inside
## solid geometry, where he could not move.
func exit_hide() -> void:
	if hide_spot == null or not is_instance_valid(hide_spot):
		hide_spot = null
		hidden = false
		head.position.y = head_base_y
		return
	var spot = hide_spot
	global_position = _free_stand_point(spot)
	spot.release()
	hide_spot = null
	hidden = false
	velocity = Vector3.ZERO
	head.position.y = head_base_y
	Sfx.play("hide_out", 1.0, -10.0)
	hidden_changed.emit(false)

## First of these that fits the player capsule without touching the world.
func _free_stand_point(spot) -> Vector3:
	var origin: Vector3 = spot.global_position
	var options: Array = [hide_entry_point]
	options.append(spot.get_exit_point())
	for i in 4:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.5)
		options.append(origin + dir * 1.8 + Vector3(0, 0.05, 0))
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	for point in options:
		var p: Vector3 = point
		if p.distance_to(origin) < 1.2:
			continue
		query.transform = Transform3D(Basis(), Vector3(p.x, p.y + 0.95, p.z))
		if space.intersect_shape(query, 1).is_empty():
			return p
	return spot.get_exit_point()

# Monsters raycast at this point, so crouching behind cover actually hides you.
func get_sight_point() -> Vector3:
	return head.global_position

func _talk() -> void:
	if talk_timer > 0.0:
		return
	talk_timer = talk_cooldown
	Sfx.play("talk", randf_range(0.95, 1.1), -8.0)
	NoiseBus.emit_noise(global_position, talk_noise_radius, self)
	talked.emit()

## Buddy energy transfer / batteries share this entry point.
func add_energy(amount: float) -> float:
	var before := energy
	energy = clampf(energy + amount, 0.0, max_energy)
	energy_changed.emit(energy, max_energy)
	return energy - before

func energy_ratio() -> float:
	return energy / maxf(max_energy, 0.001)

func heal(amount: float) -> float:
	if not alive:
		return 0.0
	var before := hp
	hp = clampf(hp + amount, 0.0, max_hp)
	health_changed.emit(hp, max_hp)
	return hp - before

func take_damage(amount: float) -> void:
	if not alive:
		return
	if crouching:
		crouching = false
		crouch_active = false
		crouch_changed.emit(false)
	var applied := maxf(amount * damage_taken_multiplier, 0.0)
	hp = maxf(hp - applied, 0.0)
	shake_timer = 0.35
	shake_strength = 0.08
	health_changed.emit(hp, max_hp)
	damaged.emit(applied)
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
	var remaining := respawn_delay
	while remaining > 0.0:
		respawn_tick.emit(remaining)
		var step := minf(0.2, remaining)
		await get_tree().create_timer(step).timeout
		remaining -= step
	respawn_tick.emit(0.0)
	_reset_camera()
	global_position = spawn_position
	velocity = Vector3.ZERO
	hp = max_hp
	alive = true
	health_changed.emit(hp, max_hp)
	energy = maxf(energy, max_energy * 0.35)
	energy_changed.emit(energy, max_energy)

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
	camera.position = Vector3.ZERO
