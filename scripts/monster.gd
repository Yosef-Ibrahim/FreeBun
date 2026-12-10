extends CharacterBody3D

enum Role { WATCHER, LISTENER }

@export var role: Role = Role.WATCHER
@export var display_name := "MONSTER"
@export var body_color := Color(0.7, 0.18, 0.14)
@export var sight_range := 12.0
@export var hearing_range := 0.0
@export var move_speed := 2.5
@export var wander_speed := 1.2
@export var wander_radius := 8.0
@export var investigate_speed := 2.2
@export var investigate_duration := 7.0
@export var touch_damage := 25.0
@export var touch_range := 1.7
@export var stun_duration := 4.0
@export var stun_hit_speed := 6.0
@export var dance_chance := 0.25
@export var trip_chance := 0.35
@export var taunt_interval := 5.0

var player
var daze_timer := 0.0
var emote_timer := 0.0
var dance_timer := 0.0
var sulk_timer := 0.0
var spot_cooldown := 0.0
var taunt_timer := 0.0
var trip_cooldown := 0.0
var touch_cooldown := 0.0
var home := Vector3.ZERO
var wander_target := Vector3.ZERO
var wander_timer := 0.0
var wall_timer := 0.0
var bounce_time := 0.0
var was_chasing := false
var base_mesh_y := 1.1
var emote_label: Label3D
var chase_stuck := 0.0
var sidestep_time := 0.0
var sidestep_dir := Vector3.ZERO
var investigate_timer := 0.0
var investigate_pos := Vector3.ZERO
var sniffed := false

@onready var ray: RayCast3D = $Eye/Ray
@onready var hitbox: Area3D = $Hitbox
@onready var body_mesh: MeshInstance3D = $Mesh

func _ready() -> void:
	home = global_position
	wander_target = home
	base_mesh_y = body_mesh.position.y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color
	mat.roughness = 0.95
	body_mesh.material_override = mat
	_build_look()
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	_build_emote()
	_build_name_tag()
	NoiseBus.noise_made.connect(_on_noise_made)

func _build_emote() -> void:
	emote_label = Label3D.new()
	emote_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	emote_label.no_depth_test = true
	emote_label.font_size = 96
	emote_label.pixel_size = 0.006
	emote_label.outline_size = 18
	emote_label.modulate = Color(1.0, 0.92, 0.3)
	emote_label.position = Vector3(0.0, 2.85, 0.0)
	emote_label.text = ""
	emote_label.visible = false
	add_child(emote_label)

func _build_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = display_name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 56
	tag.pixel_size = 0.004
	tag.outline_size = 12
	tag.modulate = body_color.lightened(0.45)
	tag.position = Vector3(0.0, 3.35, 0.0)
	add_child(tag)

func _build_look() -> void:
	ClayKit.build_monster(body_mesh, role == Role.WATCHER, body_color)

func _on_noise_made(position: Vector3, loudness: float, source: Node) -> void:
	if role != Role.LISTENER or source == self:
		return
	if daze_timer > 0.0:
		return
	var heard_range := minf(hearing_range, loudness)
	if global_position.distance_to(position) > heard_range:
		return
	investigate_pos = position
	investigate_timer = investigate_duration
	sniffed = false
	if not was_chasing:
		_emote("I HEAR YOU!", 1.6)
		Sfx.play("honk", 1.5, -16.0)

func _physics_process(delta: float) -> void:
	touch_cooldown = maxf(touch_cooldown - delta, 0.0)
	trip_cooldown = maxf(trip_cooldown - delta, 0.0)
	spot_cooldown = maxf(spot_cooldown - delta, 0.0)
	investigate_timer = maxf(investigate_timer - delta, 0.0)

	if emote_timer > 0.0:
		emote_timer -= delta
		if emote_timer <= 0.0:
			emote_label.visible = false

	if player == null:
		return

	if daze_timer > 0.0:
		daze_timer -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		if daze_timer <= 0.0:
			body_mesh.scale = Vector3.ONE
			body_mesh.rotation.z = 0.0
		return

	if dance_timer > 0.0:
		dance_timer -= delta
		bounce_time += delta
		velocity = Vector3.ZERO
		body_mesh.position.y = base_mesh_y + absf(sin(bounce_time * 9.0)) * 0.3
		rotation.y += delta * 5.0
		move_and_slide()
		if dance_timer <= 0.0:
			body_mesh.position.y = base_mesh_y
		return

	if sulk_timer > 0.0:
		sulk_timer -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		return

	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var distance: float = to_player.length()
	if _can_see_player():
		if not was_chasing:
			was_chasing = true
			_on_spot()
		taunt_timer -= delta
		if taunt_timer <= 0.0:
			taunt_timer = taunt_interval
			_emote("NOM NOM", 0.9)
			Sfx.play("honk", randf_range(1.15, 1.35), -14.0)
		if sidestep_time > 0.0:
			sidestep_time -= delta
			velocity = sidestep_dir * move_speed
		else:
			velocity = to_player.normalized() * move_speed
		move_and_slide()
		_face_velocity()
		if sidestep_time <= 0.0:
			if velocity.length() < 0.2:
				chase_stuck += delta
				if chase_stuck >= 0.8:
					chase_stuck = 0.0
					sidestep_time = 0.6
					var side := to_player.normalized().cross(Vector3.UP).normalized()
					sidestep_dir = side * (1.0 if randf() < 0.5 else -1.0)
					_emote("BONK!", 0.8)
					Sfx.play("trip", 1.2, -12.0)
			else:
				chase_stuck = maxf(chase_stuck - delta, 0.0)
		if distance <= touch_range and touch_cooldown <= 0.0:
			touch_cooldown = 1.0
			player.take_damage(touch_damage)
	else:
		if was_chasing:
			was_chasing = false
			_start_sulk()
			return
		if role == Role.LISTENER and investigate_timer > 0.0:
			_investigate()
			return
		_wander(delta)

func _can_see_player() -> bool:
	if player == null or player.hidden:
		return false
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > sight_range:
		return false
	return _has_line_of_sight()

func _investigate() -> void:
	var to_point: Vector3 = investigate_pos - global_position
	to_point.y = 0.0
	if to_point.length() > 1.2:
		velocity = to_point.normalized() * investigate_speed
	else:
		velocity = Vector3.ZERO
		if not sniffed:
			sniffed = true
			_emote("SNIFF SNIFF", 1.8)
			Sfx.play("honk", 1.6, -16.0)
	move_and_slide()
	_face_velocity()

func _wander(delta: float) -> void:
	wander_timer -= delta
	if wander_timer <= 0.0:
		wander_timer = randf_range(3.0, 6.0)
		wander_target = home + Vector3(
			randf_range(-wander_radius, wander_radius), 0.0,
			randf_range(-wander_radius, wander_radius)
		)
		wall_timer = 0.0
		if randf() < dance_chance:
			dance_timer = 1.4
			bounce_time = 0.0
			_emote("LA LA LA", 1.2)
			Sfx.play("dance", 1.0, -12.0)
			return

	var to_target: Vector3 = wander_target - global_position
	to_target.y = 0.0
	if to_target.length() > 0.6:
		velocity = to_target.normalized() * wander_speed
	else:
		velocity = Vector3.ZERO
	move_and_slide()
	_face_velocity()

	var hit_wall := false
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision != null and absf(collision.get_normal().y) < 0.5:
			hit_wall = true
			break
	if hit_wall:
		wall_timer += delta
		if wall_timer >= 0.9:
			_bonk()
	else:
		wall_timer = 0.0

func _face_velocity() -> void:
	if velocity.length() > 0.2:
		rotation.y = atan2(-velocity.x, -velocity.z)

func _has_line_of_sight() -> bool:
	ray.target_position = ray.to_local(player.global_position + Vector3(0.0, 1.2, 0.0))
	ray.force_raycast_update()
	return not ray.is_colliding()

func _on_spot() -> void:
	if spot_cooldown > 0.0:
		return
	spot_cooldown = 8.0
	_emote("HONK!", 1.0)
	Sfx.play("honk", randf_range(0.9, 1.1), -8.0)
	var tw := create_tween()
	tw.tween_property(body_mesh, "rotation:z", 0.35, 0.08)
	tw.tween_property(body_mesh, "rotation:z", -0.35, 0.12)
	tw.tween_property(body_mesh, "rotation:z", 0.0, 0.08)

func _start_sulk() -> void:
	sulk_timer = 1.4
	rotation.y += PI
	_emote("hmph", 1.2)
	Sfx.play("sulk", 1.0, -10.0)

func _bonk() -> void:
	wander_timer = randf_range(3.0, 6.0)
	wander_target = home + Vector3(
		randf_range(-wander_radius, wander_radius), 0.0,
		randf_range(-wander_radius, wander_radius)
	)
	_daze(1.2, "??", "trip")

func _daze(duration: float, text: String, sound: String) -> void:
	daze_timer = maxf(daze_timer, duration)
	dance_timer = 0.0
	sulk_timer = 0.0
	body_mesh.position.y = base_mesh_y
	body_mesh.scale = Vector3(1.35, 0.45, 1.35)
	_emote(text, duration)
	Sfx.play(sound, randf_range(0.9, 1.1), -8.0)

func _emote(text: String, seconds := 1.2) -> void:
	emote_label.text = text
	emote_label.visible = true
	emote_timer = seconds

func _on_hitbox_body_entered(body: Node3D) -> void:
	if not body is RigidBody3D:
		return
	var rb := body as RigidBody3D
	if rb.linear_velocity.length() >= stun_hit_speed:
		_stun()
	elif trip_cooldown <= 0.0 and daze_timer <= 0.0 and randf() < trip_chance:
		trip_cooldown = 4.0
		_daze(1.4, "OW!", "trip")

func _stun() -> void:
	if daze_timer > 0.0:
		return
	_daze(stun_duration, "BONK!", "boing")
