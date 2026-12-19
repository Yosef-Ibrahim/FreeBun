extends CharacterBody3D

enum Role { WATCHER, LISTENER, COLLECTOR, STALKER, PATROLLER }
enum Look { DEFAULT, EGYPTIAN }
## Stalker only: what it is doing about the smell of your loot.
enum Hunt { IDLE, ALERT, HUNT, LOST }

signal interest_started(monster, what: String)
signal interest_lost(monster)

@export var role: Role = Role.WATCHER
@export var look: Look = Look.DEFAULT
@export var display_name := "MONSTER"
@export var body_color := Color(0.7, 0.18, 0.14)
@export var sight_range := 12.0
@export var hearing_range := 0.0
@export var move_speed := 2.5
@export var wander_speed := 1.2
@export var wander_radius := 8.0
@export var roam_whole_map := true
@export var roam_min_distance := 6.0
@export var roam_max_distance := 30.0
@export var investigate_speed := 2.2
@export var investigate_duration := 7.0
@export var touch_damage := 25.0
@export var touch_range := 1.7
@export var stun_duration := 4.0
@export var stun_hit_speed := 6.0
@export var dance_chance := 0.25
@export var trip_chance := 0.35
@export var taunt_interval := 5.0
@export var turn_speed := 7.0
@export var crouch_sight_mult := 0.55

## How dangerous the night is, 0 (night 1, forgiving) to 1 (last night).
@export var tension := 0.0

# --- value hunter (Role.STALKER) ------------------------------------------
## Loot value that wakes it up. High on early nights, low later.
@export var scent_threshold := 160.0
## How far it can smell carried loot, through walls included.
@export var scent_range := 9.0
## The reaction window: how long the telegraph runs before it moves at you.
@export var reaction_window := 2.6
@export var stalk_speed := 2.9
## How long it keeps sniffing after the loot is banked or dropped.
@export var interest_lost_after := 1.4
@export var sniff_damage := 16.0

# --- patroller (Role.PATROLLER) -------------------------------------------
@export var patrol_speed := 2.0
@export var patrol_pause := 1.6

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
var idle_timer := 0.0
var idle_spin := 0.0
var roam_speed_now := 1.2
var collector_scan := 0.0
var collector_cd := 0.0
var collector_target = null
var collector_nest := Vector3.ZERO

var hunt_state := Hunt.IDLE
var hunt_timer := 0.0
var lost_timer := 0.0
var scent_target = null
var scent_value := 0
var sniff_glow: OmniLight3D = null
var sniff_eyes: Array[MeshInstance3D] = []
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var patrol_wait := 0.0
var patrol_lamp: SpotLight3D = null

@onready var ray: RayCast3D = $Eye/Ray
@onready var hitbox: Area3D = $Hitbox
@onready var body_mesh: MeshInstance3D = $Mesh
@onready var nav_agent: NavigationAgent3D = $NavAgent

var nav_ok := false
var nav_timer := 0.0
var nav_goal := Vector3.ZERO
var rig: Dictionary = {}
var voice: MonsterVoice
var anim_time := 0.0
var walk_phase := 0.0
var chomp_timer := 0.0

func _ready() -> void:
	voice = MonsterVoice.new()
	voice.name = "Voice"
	add_child(voice)
	voice.setup(int(display_name.hash() & 0x7fffffff))
	home = global_position
	collector_nest = home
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
	tag.position = Vector3(0.0, 2.6, 0.0)
	add_child(tag)

func _build_look() -> void:
	rig = ClayKit.build_monster(body_mesh, role != Role.LISTENER, body_color,
		look == Look.EGYPTIAN)
	if role == Role.COLLECTOR:
		_build_sack()

# A loot sack + gold strap so the Collector reads instantly on the map.
func _build_sack() -> void:
	var sack := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.4
	sphere.height = 0.9
	sphere.radial_segments = 12
	sphere.rings = 6
	sack.mesh = sphere
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.33, 0.23, 0.13)
	cloth.roughness = 1.0
	sack.material_override = cloth
	sack.position = Vector3(0.0, 0.62, 0.55)
	body_mesh.add_child(sack)
	var strap := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.3
	torus.outer_radius = 0.4
	torus.rings = 16
	torus.ring_segments = 8
	strap.mesh = torus
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.75, 0.25)
	gold.metallic = 0.6
	gold.roughness = 0.35
	strap.material_override = gold
	strap.position = Vector3(0.0, 0.72, 0.25)
	strap.rotation.x = deg_to_rad(78.0)
	body_mesh.add_child(strap)
	for i in 3:
		var coin := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.09
		disc.bottom_radius = 0.09
		disc.height = 0.025
		disc.radial_segments = 10
		coin.mesh = disc
		coin.material_override = gold
		coin.position = Vector3(-0.18 + 0.18 * i, 1.02, 0.48 + 0.05 * i)
		body_mesh.add_child(coin)

# ------------------------------------------------------------ role kits

## Turn this body into one of the night's specials. Called by game_manager
## before the waves start, so the roster stays the same monsters with a
## different job.
func assign_role(new_role: int, tension_value: float) -> void:
	role = new_role
	tension = clampf(tension_value, 0.0, 1.0)
	match role:
		Role.STALKER:
			scent_threshold = lerpf(160.0, 60.0, tension)
			scent_range = lerpf(9.0, 19.0, tension)
			reaction_window = lerpf(2.6, 1.0, tension)
			stalk_speed = lerpf(2.9, 4.4, tension)
			move_speed = stalk_speed
			wander_speed = maxf(wander_speed, 1.5)
			interest_lost_after = lerpf(2.2, 1.1, tension)
			sniff_damage = lerpf(10.0, 18.0, tension)
			_build_scent_kit()
		Role.PATROLLER:
			patrol_speed = lerpf(2.0, 2.9, tension)
			move_speed = maxf(move_speed, patrol_speed)
			_build_patrol_kit()

# A gold sniff-glow and two lit eyes: the light is the telegraph, so a player
# who is not looking at the monster still sees something turn its way.
func _build_scent_kit() -> void:
	if sniff_glow != null:
		return
	sniff_glow = OmniLight3D.new()
	sniff_glow.name = "ScentGlow"
	sniff_glow.light_color = Color(1.0, 0.78, 0.32)
	sniff_glow.light_energy = 0.0
	sniff_glow.omni_range = 5.5
	sniff_glow.position = Vector3(0.0, 2.15, 0.0)
	add_child(sniff_glow)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.075
		sphere.height = 0.15
		sphere.radial_segments = 8
		sphere.rings = 4
		eye.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.86, 0.42)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.74, 0.26)
		mat.emission_energy_multiplier = 0.0
		eye.material_override = mat
		eye.position = Vector3(0.17 * side, 1.72, -0.52)
		body_mesh.add_child(eye)
		sniff_eyes.append(eye)

func _build_patrol_kit() -> void:
	if patrol_lamp != null:
		return
	patrol_lamp = SpotLight3D.new()
	patrol_lamp.name = "PatrolLamp"
	patrol_lamp.light_color = Color(1.0, 0.92, 0.78)
	patrol_lamp.light_energy = 2.2
	patrol_lamp.spot_range = 14.0
	patrol_lamp.spot_angle = 26.0
	patrol_lamp.spot_attenuation = 1.1
	patrol_lamp.position = Vector3(0.0, 1.9, -0.4)
	patrol_lamp.rotation.x = deg_to_rad(-12.0)
	add_child(patrol_lamp)
	_build_patrol_route()

## A fixed circuit around the room's doorways. The same skeleton every map
## shares, so the patrol is learnable: it sweeps the tight lane, not the wide one.
func _build_patrol_route() -> void:
	patrol_points = [
		Vector3(13.0, 0.1, 8.6), Vector3(6.0, 0.1, 8.6), Vector3(0.0, 0.1, 8.6),
		Vector3(-6.0, 0.1, 8.6), Vector3(-13.0, 0.1, 8.6),
		Vector3(-13.0, 0.1, 2.0), Vector3(-6.0, 0.1, 2.0), Vector3(0.0, 0.1, 2.0),
		Vector3(6.0, 0.1, 2.0), Vector3(13.0, 0.1, 2.0),
	]
	patrol_index = 0
	patrol_wait = 0.0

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

	if role == Role.COLLECTOR:
		_collector_process(delta)
		_animate_rig(delta)
		return

	if role == Role.STALKER:
		_stalker_process(delta)
		_animate_rig(delta)
		return

	if role == Role.PATROLLER:
		_patroller_process(delta)
		_animate_rig(delta)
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
			chomp_timer = 0.7
			_emote("NOM NOM", 0.9)
			Sfx.play("honk", randf_range(1.15, 1.35), -14.0)
		if sidestep_time > 0.0:
			sidestep_time -= delta
			velocity = sidestep_dir * move_speed
			move_and_slide()
		else:
			_move_to(player.global_position, move_speed, delta)
		_face_velocity()
		if sidestep_time <= 0.0:
			if velocity.length() < 0.2:
				chase_stuck += delta
				if chase_stuck >= 0.8:
					chase_stuck = 0.0
					sidestep_time = 0.6
					sidestep_dir = _slide_dir(to_player)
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
		if investigate_timer > 0.0:
			# Listeners reach this from noise; watchers only when a buddy lures them.
			_investigate(delta)
			_animate_rig(delta)
			return
		_wander(delta)
	_animate_rig(delta)

func _can_see_player() -> bool:
	if player == null or player.hidden:
		return false
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var reach := sight_range
	if player.get("crouching") == true:
		reach *= crouch_sight_mult
	if to_player.length() > reach:
		return false
	return _has_line_of_sight()

func _investigate(delta: float) -> void:
	var to_point: Vector3 = investigate_pos - global_position
	to_point.y = 0.0
	if to_point.length() > 1.2:
		_move_to(investigate_pos, investigate_speed, delta)
	else:
		velocity = Vector3.ZERO
		move_and_slide()
		if not sniffed:
			sniffed = true
			_emote("SNIFF SNIFF", 1.8)
			Sfx.play("honk", 1.6, -16.0)
	_face_velocity()

# Buddy distraction: walk toward this point for a few seconds instead of the
# player's last known position.
func lure_to(position: Vector3, seconds := 5.0) -> void:
	investigate_pos = position
	investigate_timer = maxf(investigate_timer, seconds)
	sniffed = false

# ---------------------------------------------------------------- collector

func _collector_process(delta: float) -> void:
	collector_cd = maxf(collector_cd - delta, 0.0)
	if collector_target != null:
		_collector_seek(delta)
		return
	_wander(delta)
	collector_scan -= delta
	if collector_scan > 0.0 or collector_cd > 0.0:
		return
	collector_scan = 1.2
	var loot = _find_steal_target()
	if loot != null:
		collector_target = loot
		_emote("SHINY!", 1.4)

func _collector_seek(delta: float) -> void:
	if not is_instance_valid(collector_target):
		collector_target = null
		return
	if bool(collector_target.get("delivered")):
		collector_target = null
		return
	if (collector_target.get("carriers") as Array).size() > 0:
		collector_target = null
		return
	if collector_target.get("claimed_by") != null:
		collector_target = null
		return
	var to_loot: Vector3 = collector_target.global_position - global_position
	to_loot.y = 0.0
	if to_loot.length() < 1.7:
		_steal(collector_target)
		return
	if to_loot.length() > 26.0:
		collector_target = null
		return
	_move_to(collector_target.global_position, move_speed * 1.1, delta)
	_face_velocity()

func _steal(loot) -> void:
	var nest := collector_nest + Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var snapped := NavigationServer3D.map_get_closest_point(map, Vector3(nest.x, global_position.y, nest.z))
		nest = Vector3(snapped.x, 0.0, snapped.z)
	loot.global_position = Vector3(nest.x, 0.8, nest.z)
	loot.linear_velocity = Vector3.ZERO
	loot.angular_velocity = Vector3.ZERO
	loot.set("claimed_by", null)
	loot.set("carrier", null)
	collector_target = null
	collector_cd = 4.0
	_emote("MINE MINE MINE", 1.8)
	Sfx.play("honk", 0.85, -5.0)
	NoiseBus.emit_noise(nest, 18.0, self)

func _find_steal_target():
	var best = null
	var best_d := 24.0 * 24.0
	var pad_pos = null
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.size() > 0 and zones[0] is Node3D:
		pad_pos = zones[0].global_position
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node):
			continue
		if bool(node.get("delivered")):
			continue
		if (node.get("carriers") as Array).size() > 0:
			continue
		if node.get("claimed_by") != null:
			continue
		if node.global_position.y > 1.6:
			continue
		# Never re-steal the pile it already stacked at its own nest.
		var to_nest := Vector2(node.global_position.x - collector_nest.x, node.global_position.z - collector_nest.z)
		if to_nest.length() < 3.0:
			continue
		if pad_pos != null:
			var flat := Vector2(node.global_position.x - pad_pos.x, node.global_position.z - pad_pos.z)
			if flat.length() < 5.0:
				continue
		if _loot_caged(node):
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _loot_caged(item) -> bool:
	for cart in get_tree().get_nodes_in_group("cart"):
		if cart.has_method("is_protected") and cart.is_protected(item):
			return true
	return false

func _wander(delta: float) -> void:
	if idle_timer > 0.0:
		idle_timer -= delta
		velocity = Vector3.ZERO
		rotation.y += idle_spin * delta
		move_and_slide()
		if idle_timer <= 0.0:
			_pick_wander_target()
		return

	var to_target: Vector3 = wander_target - global_position
	to_target.y = 0.0
	if to_target.length() > 0.7:
		_move_to(wander_target, roam_speed_now, delta)
	else:
		velocity = Vector3.ZERO
		move_and_slide()
		if randf() < 0.55:
			idle_timer = randf_range(0.4, 1.4)
			idle_spin = randf_range(-1.4, 1.4)
		else:
			_pick_wander_target()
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

func _pick_wander_target() -> void:
	idle_timer = 0.0
	wander_target = _choose_wander_target()
	roam_speed_now = clampf(wander_speed * randf_range(0.85, 1.5), 0.8, 2.6)
	if randf() < dance_chance:
		dance_timer = 1.4
		bounce_time = 0.0
		_emote("LA LA LA", 1.2)
		Sfx.play("dance", 1.0, -12.0)

func _choose_wander_target() -> Vector3:
	if roam_whole_map and _nav_ready():
		var map := get_world_3d().navigation_map
		for i in 12:
			var p := NavigationServer3D.map_get_random_point(map, 1, true)
			if p == Vector3.ZERO:
				break
			p.y = global_position.y
			var d := p.distance_to(global_position)
			if d >= roam_min_distance and d <= roam_max_distance:
				return p
	var angle := randf() * TAU
	var dist := sqrt(randf()) * wander_radius
	return home + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)

func _face_velocity() -> void:
	if velocity.length() > 0.2:
		var target_yaw := atan2(-velocity.x, -velocity.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(turn_speed * float(get_physics_process_delta_time()), 1.0))

# Sidestep along the blocking surface instead of a random left/right flip
# that can make a chase look like spinning in place.
func _slide_dir(forward: Vector3) -> Vector3:
	forward.y = 0.0
	if forward.length() < 0.05:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var normal := Vector3.ZERO
	for i in get_slide_collision_count():
		normal += get_slide_collision(i).get_normal()
	normal.y = 0.0
	if normal.length() > 0.01:
		normal = normal.normalized()
		var tangent := forward - normal * forward.dot(normal)
		if tangent.length() > 0.1:
			return tangent.normalized()
		return normal.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
	return forward.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)

## Walk toward `goal` using the baked navmesh, with a direct-steering fallback
## for the first frames (or if the target is off the mesh).
func _move_to(goal: Vector3, speed: float, delta: float) -> void:
	if not _nav_ready():
		_direct_move(goal, speed)
		return
	nav_timer -= delta
	if nav_timer <= 0.0 or nav_goal.distance_to(goal) > 1.0:
		nav_timer = 0.25
		nav_goal = goal
		nav_agent.target_position = goal
	if nav_agent.is_navigation_finished() or nav_agent.get_current_navigation_path().size() < 2:
		_direct_move(goal, speed)
		return
	var step: Vector3 = nav_agent.get_next_path_position() - global_position
	step.y = 0.0
	if step.length() < 0.05:
		velocity = Vector3.ZERO
	else:
		velocity = step.normalized() * speed
	move_and_slide()

func _direct_move(goal: Vector3, speed: float) -> void:
	var dir: Vector3 = goal - global_position
	dir.y = 0.0
	velocity = dir.normalized() * speed if dir.length() > 0.15 else Vector3.ZERO
	move_and_slide()

func _nav_ready() -> bool:
	if nav_ok:
		return true
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		nav_ok = true
	return nav_ok

func _has_line_of_sight() -> bool:
	var target: Vector3 = player.global_position + Vector3(0.0, 1.2, 0.0)
	if player.has_method("get_sight_point"):
		target = player.get_sight_point()
	ray.target_position = ray.to_local(target)
	ray.force_raycast_update()
	return not ray.is_colliding()

func _on_spot() -> void:
	if voice != null:
		voice.alert()
	if spot_cooldown > 0.0:
		return
	spot_cooldown = 8.0
	chomp_timer = 0.55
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
	wander_target = _choose_wander_target()
	roam_speed_now = wander_speed * randf_range(0.9, 1.4)
	wall_timer = 0.0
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

func is_chasing() -> bool:
	if role == Role.STALKER:
		return hunt_state == Hunt.HUNT or hunt_state == Hunt.ALERT
	return was_chasing and daze_timer <= 0.0 and sulk_timer <= 0.0

# ---------------------------------------------------------- value hunter

## What the crew is carrying right now, the richest holder wins.
func _scent_of(who) -> int:
	if who == null or not is_instance_valid(who):
		return 0
	var held = null
	var grabber = who.get("grabber")
	if grabber != null:
		held = grabber.get("held")
	if held == null:
		held = who.get("held")
	if held == null or not is_instance_valid(held):
		return 0
	if not held.has_method("get_value"):
		return 0
	return int(held.call("get_value"))

## The player is the one it follows. A buddy carrying something rich gets a
## warning from the crew instead: a buddy that is hunted just runs, which reads
## as broken AI rather than as pressure.
func _richest_carrier() -> Dictionary:
	var best := {"node": null, "value": 0, "dist": 999.0}
	var carriers: Array = []
	if player != null and is_instance_valid(player):
		carriers.append(player)
	for who in carriers:
		var value := _scent_of(who)
		if value <= 0:
			continue
		var d: float = global_position.distance_to(who.global_position)
		if d > scent_range:
			continue
		if value > int(best["value"]):
			best = {"node": who, "value": value, "dist": d}
	return best

## The rule that turns a carry into a decision: this body follows whoever
## smells richest, telegraphs first, and forgets you the moment you bank it.
func _stalker_process(delta: float) -> void:
	var richest := _richest_carrier()
	scent_target = richest["node"]
	scent_value = int(richest["value"])
	var rich := scent_value > 0 and scent_value >= int(scent_threshold)

	if hunt_state == Hunt.ALERT:
		hunt_timer -= delta
		was_chasing = true
		velocity = Vector3.ZERO
		move_and_slide()
		if scent_target != null and is_instance_valid(scent_target):
			_face_point(scent_target.global_position)
		_set_glow(0.9 + 0.5 * sin(anim_time * 9.0))
		if not rich:
			_start_lost()
		elif hunt_timer <= 0.0:
			hunt_state = Hunt.HUNT
			_emote("MINE!", 1.2)
			Sfx.play("honk", 0.8, -6.0)
			NoiseBus.emit_noise(global_position, 10.0, self)
		return

	if hunt_state == Hunt.HUNT:
		was_chasing = true
		if not rich or scent_target == null or not is_instance_valid(scent_target):
			lost_timer += delta
			_set_glow(0.5)
			if lost_timer >= interest_lost_after:
				_start_lost()
			else:
				velocity = Vector3.ZERO
				move_and_slide()
			return
		lost_timer = 0.0
		_set_glow(1.15)
		var to_target: Vector3 = scent_target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() <= touch_range and touch_cooldown <= 0.0:
			touch_cooldown = 2.6
			_sniff_hit(scent_target)
			return
		_move_to(scent_target.global_position, stalk_speed, delta)
		_face_velocity()
		return

	# IDLE / LOST: wander, but keep sniffing.
	_set_glow(0.0)
	if rich:
		_begin_alert()
		return
	if hunt_state == Hunt.LOST:
		lost_timer -= delta
		if lost_timer > 0.0:
			velocity = Vector3.ZERO
			move_and_slide()
			return
		hunt_state = Hunt.IDLE
	_wander(delta)

func _begin_alert() -> void:
	hunt_state = Hunt.ALERT
	hunt_timer = reaction_window
	lost_timer = 0.0
	was_chasing = true
	chomp_timer = 0.6
	_emote("SNIFF...", 1.1)
	if voice != null:
		voice.alert()
		voice.interest(1.0)
	AudioDirector.duck(1.8)
	Sfx.play("honk", randf_range(1.15, 1.3), -9.0)
	interest_started.emit(self, "loot")

func _start_lost() -> void:
	hunt_state = Hunt.LOST
	lost_timer = interest_lost_after
	was_chasing = false
	_set_glow(0.0)
	if voice != null:
		voice.interest(0.0)
	_emote("hmph", 1.4)
	Sfx.play("sulk", 1.1, -12.0)
	interest_lost.emit(self)

## It does not eat you: it knocks the loot out of your hands. That is the cost
## of the carry, and dropping it on purpose is a real answer.
func _sniff_hit(who) -> void:
	chomp_timer = 0.7
	_emote("MINE!", 1.4)
	Sfx.play("honk", 0.75, -4.0)
	if who.has_method("take_damage"):
		who.call("take_damage", sniff_damage)
	var grabber = who.get("grabber")
	if grabber != null and grabber.has_method("drop"):
		grabber.call("drop")
	elif who.get("held") != null and who.has_method("release_all"):
		who.call("release_all")
	_start_lost()

func _set_glow(energy: float) -> void:
	if sniff_glow != null:
		sniff_glow.light_energy = energy
	for eye in sniff_eyes:
		if is_instance_valid(eye) and eye.material_override is StandardMaterial3D:
			(eye.material_override as StandardMaterial3D).emission_energy_multiplier = 1.6 if energy > 0.0 else 0.0

func _face_point(point: Vector3) -> void:
	var to_point: Vector3 = point - global_position
	to_point.y = 0.0
	if to_point.length() < 0.05:
		return
	var target_yaw := atan2(-to_point.x, -to_point.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(turn_speed * float(get_physics_process_delta_time()), 1.0))

# --------------------------------------------------------------- patroller

## A predictable circuit with a lamp on it. Seeing you still starts a chase,
## but the route itself is learnable, so timing it is a skill, not a dice roll.
func _patroller_process(delta: float) -> void:
	if patrol_points.is_empty():
		_build_patrol_route()
	if _can_see_player():
		if not was_chasing:
			was_chasing = true
			_on_spot()
		_move_to(player.global_position, move_speed, delta)
		_face_velocity()
		if global_position.distance_to(player.global_position) <= touch_range and touch_cooldown <= 0.0:
			touch_cooldown = 1.0
			player.take_damage(touch_damage)
		return
	if was_chasing:
		was_chasing = false
		_start_sulk()
		return
	if patrol_wait > 0.0:
		patrol_wait -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		rotation.y += delta * 0.8
		return
	var goal: Vector3 = patrol_points[patrol_index]
	var to_goal: Vector3 = goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 1.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		patrol_wait = patrol_pause
		return
	_move_to(goal, patrol_speed, delta)
	_face_velocity()

func _animate_rig(delta: float) -> void:
	if rig.is_empty():
		return
	anim_time += delta
	chomp_timer = maxf(chomp_timer - delta, 0.0)
	var spd := Vector2(velocity.x, velocity.z).length()
	var moving := spd > 0.2
	if moving:
		walk_phase += delta * spd * 2.2
	var stride := sin(walk_phase) * (0.72 if was_chasing else 0.48) if moving else 0.0

	if daze_timer <= 0.0 and dance_timer <= 0.0:
		body_mesh.position.y = base_mesh_y + (absf(sin(walk_phase)) * 0.09 if moving else sin(anim_time * 2.0) * 0.025)

	var left_leg: Node3D = rig.get("left_leg")
	var right_leg: Node3D = rig.get("right_leg")
	if left_leg != null:
		left_leg.rotation.x = stride
	if right_leg != null:
		right_leg.rotation.x = -stride

	var left_arm: Node3D = rig.get("left_arm")
	var right_arm: Node3D = rig.get("right_arm")
	var reach := 1.15 if was_chasing else 0.0
	var arm_sway := sin(walk_phase * (1.3 if was_chasing else 1.0)) * 0.55
	if left_arm != null:
		left_arm.rotation.x = lerpf(left_arm.rotation.x, reach - arm_sway * (0.5 if was_chasing else 0.8), minf(delta * 8.0, 1.0))
	if right_arm != null:
		right_arm.rotation.x = lerpf(right_arm.rotation.x, reach + arm_sway * (0.5 if was_chasing else 0.8), minf(delta * 8.0, 1.0))

	var left_ear: Node3D = rig.get("left_ear")
	var right_ear: Node3D = rig.get("right_ear")
	var ear_perk := 0.32 if investigate_timer > 0.0 else 0.0
	var ear_flap := sin(anim_time * (9.0 if investigate_timer > 0.0 else 3.2)) * (0.18 if investigate_timer > 0.0 or moving else 0.06)
	if left_ear != null:
		left_ear.rotation.z = ear_perk + ear_flap
	if right_ear != null:
		right_ear.rotation.z = -ear_perk - ear_flap

	var eyelid: Node3D = rig.get("eyelid")
	if eyelid != null:
		eyelid.position.y = 0.45 if was_chasing else (0.42 if sulk_timer > 0.0 else 0.54)
		eyelid.rotation.z = 0.14 if was_chasing else 0.0

	var eye_pupil: Node3D = rig.get("eye_pupil")
	if eye_pupil != null:
		eye_pupil.position.x = sin(anim_time * 3.1) * (0.015 if was_chasing else 0.045)

	var jaw: Node3D = rig.get("jaw")
	if jaw != null:
		var chomp := absf(sin(anim_time * 18.0)) * 0.55 if chomp_timer > 0.0 else (0.18 if was_chasing else 0.04)
		jaw.scale.y = 1.0 + chomp
		jaw.position.y = -0.05 - chomp * 0.04
