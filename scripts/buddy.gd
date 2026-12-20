extends CharacterBody3D

signal comment(text: String)
## Experience from doing the job. The game manager owns the ledger and the save;
## the buddy only says what it just did.
signal xp_earned(id: String, amount: int, reason: String)

enum State { FOLLOW, FETCH, CARRY, ASSIST, ASSIST_CARRY, STAY, DISTRACT, FLEE, PANIC }
enum Style { BOLT, RUSTY }

@export var buddy_name := "Bolt"
## Which row of Crew.DEFS this body answers to: "bolt" or "rusty".
@export var buddy_id := "bolt"
@export var style: Style = Style.BOLT
## Deep, dusty blue. Not the toy blue it shipped with: the buddy is the same
## machine, standing in the same bad light as everything else.
@export var body_color := Color(0.17, 0.26, 0.38, 1)
@export var follow_distance := 3.0
@export var move_speed := 4.2
@export var carry_speed := 3.0
@export var carry_follow := 10.0
@export var carry_damping := 12.0
@export var max_carry_force := 3000.0
@export var search_radius := 22.0
@export var assist_radius := 18.0
@export var turn_speed := 8.0
@export var fear_radius := 9.0
@export var fear_cooldown := 12.0
@export var distract_range := 4.5
@export var distract_noise_radius := 30.0
@export var max_energy := 100.0
@export var energy_gift := 25.0
@export var energy_gift_cost := 30.0
@export var energy_regen := 5.0
@export var gift_cooldown := 14.0
@export var gift_range := 4.5
## How close a loose item has to be before he grabs it. A level raises it.
@export var pickup_reach := 1.8

var state: int = State.FOLLOW
## Earned progress. Level 1 is exactly the buddy the game shipped with.
var level := 1
var xp := 0
## The nodes a level added to the model, so a level change can re-dress cleanly.
var _gear: Array = []
var _distract_awarded := false
## The posture of somebody who has been on shift too long: the body never square
## to the floor and the head carried a little low and off to one side. Set per
## style in _ready; the idle animation sways around these, never back to zero.
var body_tilt := 0.055
var head_tilt_x := 0.10
var head_tilt_z := 0.05
## How bright the eye glint is right now, 0 in any kind of light.
var _glint := 0.0
var _gauge := LightGauge.new()
var _gauge_level: Node
var player
var target_loot = null
var held = null
var pad_position := Vector3.ZERO
var scan_timer := 0.0
var assist_scan := 0.0
var talk_timer := 9.0
var energy := 100.0
var gift_timer := 0.0
var regen_mult := 1.0
var route: Array = []
var route_index := 0
var route_timer := 0.0
var nav_ok := false
var nav_timer := 0.0
var nav_goal := Vector3.ZERO
var active_destination := Vector3.ZERO
var has_destination := false
var sidestep_timer := 0.0
var progress_timer := 0.0
var steps: Footsteps
var progress_anchor := Vector3.ZERO
## Seconds this body has spent walking on top of something instead of the floor.
var off_ground_timer := 0.0
## Seconds of this night this buddy has spent out of the player's hands (panics).
var away_total := 0.0
## A short burst after he comes back: the crew getting one of its own back is
## supposed to feel like relief, not like a resume.
var wind_left := 0.0
const WIND_SECONDS := 6.0
const WIND_SPEED := 1.18
## How far the current job started from its target, so the panel can show a
## bar that actually fills as he closes the distance.
var job_span := 0.0
## Seconds this job has gone without real progress, and the last thing that
## went wrong, so a failure is the buddy's story and not a silent freeze.
var stall := 0.0
var last_fail := ""
var last_fail_timer := 0.0
## A delivery just landed and he is walking back. The row has to agree with the
## bark that is still on screen, or the two read as a contradiction.
var delivered_beat := 0.0
var sidestep_dir := Vector3.ZERO
var stuck_cycles := 0
var fear_cd := 0.0
var double_warn_cd := 0.0
var flee_timer := 0.0
## Seconds left on a night-event panic. Zero means he is himself.
var panic_left := 0.0
## How long this panic was meant to last, so the bolt at its start is timed from
## the panic and not from the player's position.
var panic_total := 0.0
var flee_from = null
var flee_return: int = State.FOLLOW
var distract_target = null
var distract_noise := 0.0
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

## The name plate ("Rusty - Lv 3"). It is the tag you read across a room, so it
## keeps its full size until it is close; from there it shrinks in step with the
## distance, which caps how big it can get on screen instead of letting a buddy
## standing next to the camera swallow the view with it. Then it fades out and
## hides before he is near enough to put a letter over the HUD.
const PLATE_FULL_DISTANCE := 4.0
const PLATE_MIN_SCALE := 0.30
const PLATE_FADE_FROM := 3.6
const PLATE_GONE_AT := 2.2
const PLATE_ALPHA := 0.9

func _ready() -> void:
	add_to_group("buddy")
	progress_anchor = global_position
	energy = max_energy
	steps = Footsteps.new()
	steps.buddy = true
	steps.spatial = true
	steps.step_distance = 2.0
	steps.walk_volume_db = -17.0
	add_child(steps)
	base_mesh_y = mesh.position.y
	if style == Style.RUSTY:
		body_tilt = 0.075
		head_tilt_x = 0.14
		head_tilt_z = -0.07
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color
	mat.roughness = 0.95
	mesh.material_override = mat
	_build_look()
	_refresh_name()
	var zones := get_tree().get_nodes_in_group("extraction")
	if zones.size() > 0:
		pad_position = zones[0].global_position

func _build_look() -> void:
	rig = ClayKit.build_buddy(mesh, style == Style.RUSTY, body_color)
	_dress()

## The eye glint only exists in the dark. In any kind of light the eyes are two
## dark points and nothing else; when the room goes, one small cold point comes
## up on each eye, which is what makes them read as a person in the dark instead
## of a pair of holes. The gauge counts the player's own torch, so shining a
## light on a buddy puts his glint out.
func _update_glint(delta: float) -> void:
	var scene := get_tree().current_scene
	if _gauge_level != scene:
		_gauge_level = scene
		_gauge.bind(scene)
	_gauge.tick(delta)
	var lit: float = _gauge.sample(mesh.global_position + Vector3.UP * 0.9)
	var target := 0.85 if lit < 0.34 else 0.0
	_glint = move_toward(_glint, target, delta * 2.2)
	for node in (rig.get("glints", []) as Array):
		if not is_instance_valid(node):
			continue
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = _glint

## Puts the earned gear on the body. Level 1 wears nothing extra, so a fresh
## save looks exactly like the game did before levels existed.
func _dress() -> void:
	for node in _gear:
		if is_instance_valid(node):
			node.queue_free()
	_gear.clear()
	_gear = ClayKit.dress_buddy(mesh, rig, level, style == Style.RUSTY, body_color)

## Places the name plate for this frame: full size at conversation distance,
## smaller as he closes in, gone once he is beside the camera. Runs every physics
## frame, so it also holds while the body is moved by a test.
func _update_name_plate() -> void:
	if name_label == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		name_label.visible = true
		name_label.modulate.a = PLATE_ALPHA
		name_label.scale = Vector3.ONE
		return
	var dist := cam.global_position.distance_to(name_label.global_position)
	# Cap the size on screen: past PLATE_FULL_DISTANCE the plate is at full size,
	# and inside it the plate shrinks with the distance, so the angle it takes up
	# stops growing instead of blowing up.
	name_label.scale = Vector3.ONE * clampf(dist / PLATE_FULL_DISTANCE, PLATE_MIN_SCALE, 1.0)
	# Fade on the way in, and hide completely before it can reach the HUD.
	var near := clampf((dist - PLATE_GONE_AT) / maxf(PLATE_FADE_FROM - PLATE_GONE_AT, 0.01), 0.0, 1.0)
	name_label.modulate.a = PLATE_ALPHA * near
	name_label.visible = near > 0.01


func _refresh_name() -> void:
	if name_label == null:
		return
	if level <= 1:
		name_label.text = buddy_name
	else:
		name_label.text = "%s · Lv %d" % [buddy_name, level]

## Applies a saved (or just earned) level. Stats move by the difference between
## the two levels, never by re-scaling from scratch, so shop upgrades and night
## perks already applied to this body stay applied.
func set_progress(new_level: int, new_xp: int, announce := false) -> void:
	var target := clampi(new_level, 1, Crew.MAX_LEVEL)
	var old := level
	level = target
	xp = maxi(0, new_xp)
	if level != old:
		_apply_level_delta(old, level)
		_dress()
		_refresh_name()
		if announce:
			_say("%s: Level %d! Got %s, boss." % [buddy_name, level, Crew.gear_line(level)])
			Sfx.play("deposit_high", 1.35, -6.0)

func _apply_level_delta(old_level: int, new_level: int) -> void:
	var before := Crew.deltas(buddy_id, old_level)
	var after := Crew.deltas(buddy_id, new_level)
	var energy_before := float(before.get("max_energy", 0.0))
	var energy_after := float(after.get("max_energy", 0.0))
	for key in after:
		var delta := float(after[key]) - float(before.get(key, 0.0))
		if is_zero_approx(delta):
			continue
		match key:
			"move_speed":
				move_speed = maxf(0.5, move_speed + delta)
			"carry_speed":
				carry_speed = maxf(0.5, carry_speed + delta)
			"max_carry_force":
				max_carry_force = maxf(200.0, max_carry_force + delta)
			"search_radius":
				search_radius = maxf(4.0, search_radius + delta)
			"pickup_reach":
				pickup_reach = clampf(pickup_reach + delta, 0.8, 4.0)
			"max_energy":
				max_energy = maxf(20.0, max_energy + delta)
			"energy_gift":
				energy_gift = maxf(5.0, energy_gift + delta)
			"energy_gift_cost":
				energy_gift_cost = maxf(5.0, energy_gift_cost + delta)
			"gift_cooldown":
				gift_cooldown = maxf(2.0, gift_cooldown + delta)
			"regen_mult":
				regen_mult = maxf(0.2, regen_mult + delta)
			"fear_radius":
				fear_radius = maxf(1.5, fear_radius + delta)
			"fear_cooldown":
				fear_cooldown = maxf(2.0, fear_cooldown + delta)
			"distract_noise_radius":
				distract_noise_radius = maxf(5.0, distract_noise_radius + delta)
			"distract_range":
				distract_range = maxf(2.0, distract_range + delta)
			"assist_radius":
				assist_radius = maxf(4.0, assist_radius + delta)
	# A bigger tank arrives full: the level should feel like a gift, not a drain.
	if not is_zero_approx(energy_after - energy_before):
		energy = clampf(energy + (energy_after - energy_before), 0.0, max_energy)

## Says what the buddy just did, for the ledger in the game manager.
func _award(reason: String) -> void:
	var amount := Crew.award(reason)
	if amount > 0:
		xp_earned.emit(buddy_id, amount, reason)

## True while a small energy hand-off must wait. Fetching, carrying light loot
## and following are fine: the spark is a quick gesture and the buddy keeps
## walking. Team lifts, distracting and fleeing are not fine.
func is_busy() -> bool:
	return state == State.ASSIST or state == State.ASSIST_CARRY \
		or state == State.DISTRACT or state == State.FLEE

func can_give_energy(target) -> bool:
	if target == null or not is_instance_valid(target) or not bool(target.get("alive")):
		return false
	if is_busy() or gift_timer > 0.0:
		return false
	if energy < energy_gift_cost:
		return false
	if global_position.distance_to(target.global_position) > gift_range:
		return false
	var ratio: float = target.call("energy_ratio")
	return ratio < 0.95

## Hands a spark to the player. The energy arrives with a visible arc so the
## transfer reads as teamwork, not a menu button.
func give_energy(target) -> bool:
	if not can_give_energy(target):
		return false
	energy -= energy_gift_cost
	gift_timer = gift_cooldown
	var line := "%s: Take a spark, boss!" % buddy_name
	if style == Style.RUSTY:
		line = "%s: Here, hold still. Don't fry your bolts." % buddy_name
	_say(line)
	_spawn_energy_arc(target)
	_award("spark")
	return true

func _spawn_energy_arc(target) -> void:
	var arc := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.26
	sphere.radial_segments = 8
	sphere.rings = 4
	arc.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 1.0, 0.78)
	mat.emission_enabled = true
	mat.emission = Color(0.30, 0.95, 0.70)
	mat.emission_energy_multiplier = 3.0
	arc.material_override = mat
	get_parent().add_child(arc)
	arc.global_position = hold_point.global_position + Vector3.UP * 0.6
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.8)
	light.light_energy = 2.0
	light.omni_range = 3.5
	arc.add_child(light)
	Sfx.play("pickup", 1.5, -12.0)
	var tw := create_tween()
	# Chat can pause the tree; the spark must still travel and land.
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(arc, "global_position", target.get_sight_point(), 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if is_instance_valid(target):
			target.add_energy(energy_gift)
		if is_instance_valid(arc):
			arc.queue_free()
	)

func energy_percent() -> int:
	return int(round(energy / maxf(max_energy, 0.001) * 100.0))

## Short, honest HUD text for the current state.
func status_text() -> String:
	match state:
		State.FOLLOW:
			return "Following"
		State.FETCH:
			return "Fetching"
		State.CARRY:
			return "Carrying to pad"
		State.ASSIST:
			return "Coming to help"
		State.ASSIST_CARRY:
			return "Team lift"
		State.STAY:
			return "Guarding"
		State.DISTRACT:
			return "Distracting"
		State.FLEE:
			return "Running away!"
		State.PANIC:
			return "PANICKED  %d" % int(ceil(maxf(panic_left, 0.0)))
	return "Idle"

## Drops cargo, forgets its task and any loot claim (run end / scene reload).
func release_all() -> void:
	energy = max_energy
	gift_timer = 0.0
	_drop_for_command()
	distract_target = null
	flee_timer = 0.0
	panic_left = 0.0
	state = State.FOLLOW
	route.clear()
	route_index = 0

func _exit_tree() -> void:
	if target_loot != null and is_instance_valid(target_loot) and target_loot.get("claimed_by") == self:
		target_loot.set("claimed_by", null)
	target_loot = null

func _physics_process(delta: float) -> void:
	_update_name_plate()
	_update_glint(delta)
	if player == null:
		return
	fear_cd = maxf(fear_cd - delta, 0.0)
	wind_left = maxf(wind_left - delta, 0.0)
	last_fail_timer = maxf(last_fail_timer - delta, 0.0)
	delivered_beat = maxf(delivered_beat - delta, 0.0)
	double_warn_cd = maxf(double_warn_cd - delta, 0.0)
	gift_timer = maxf(gift_timer - delta, 0.0)
	energy = minf(energy + energy_regen * regen_mult * delta, max_energy)
	talk_timer -= delta
	if talk_timer <= 0.0:
		talk_timer = randf_range(14.0, 22.0)
		_say("%s: %s" % [buddy_name, lines[randi() % lines.size()]])

	if held != null:
		_apply_carry_force()

	if state != State.FLEE and state != State.ASSIST_CARRY and state != State.DISTRACT \
			and state != State.PANIC:
		_check_fear()

	var before := global_position
	match state:
		State.FOLLOW:
			_state_follow(delta)
		State.FETCH:
			_state_fetch(delta)
		State.CARRY:
			_state_carry(delta)
		State.ASSIST:
			_state_assist(delta)
		State.ASSIST_CARRY:
			_state_assist_carry(delta)
		State.STAY:
			velocity = Vector3.ZERO
			move_and_slide()
		State.DISTRACT:
			_state_distract(delta)
		State.FLEE:
			_state_flee(delta)
		State.PANIC:
			_state_panic(delta)

	_face_motion(delta, global_position - before)
	_update_progress(delta)
	_separate_from_buddies()
	_animate_rig(delta)
	_update_steps(delta)

func _state_follow(delta: float) -> void:
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.5
		_set_destination(player.global_position)
	if global_position.distance_to(player.global_position) <= follow_distance:
		velocity = Vector3.ZERO
		move_and_slide()
	else:
		_move_along_route(_pace(move_speed), delta)

	assist_scan -= delta
	if assist_scan <= 0.0:
		assist_scan = 0.5
		var heavy = _find_heavy_assist()
		if heavy != null:
			target_loot = heavy
			_set_destination(heavy.global_position)
			state = State.ASSIST
			return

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
		if int(node.get("required_carriers")) > 1:
			continue
		if node.delivered or node.carrier != null:
			continue
		if node.claimed_by != null and node.claimed_by != self and is_instance_valid(node.claimed_by):
			continue
		var d: float = player.global_position.distance_squared_to(node.global_position)
		if d < best_dist and global_position.distance_to(node.global_position) < 30.0:
			best_dist = d
			best = node
	return best

func _find_heavy_assist():
	if player == null or held != null or not player.alive:
		return null
	var grabber = player.grabber
	if grabber == null or not is_instance_valid(grabber) or grabber.held == null:
		return null
	var loot = grabber.held
	if not is_instance_valid(loot) or int(loot.get("required_carriers")) <= 1:
		return null
	if bool(loot.call("is_fully_carried")):
		return null
	if global_position.distance_to(player.global_position) > assist_radius:
		return null
	return loot

func _state_fetch(delta: float) -> void:
	if not is_instance_valid(target_loot):
		_abort_fetch()
		return
	if target_loot.delivered or (target_loot.carrier != null and target_loot.carrier != self):
		_abort_fetch()
		return
	assist_scan -= delta
	if assist_scan <= 0.0:
		assist_scan = 0.5
		var heavy = _find_heavy_assist()
		if heavy != null:
			_abort_fetch()
			target_loot = heavy
			_set_destination(heavy.global_position)
			state = State.ASSIST
			return
	if global_position.distance_to(target_loot.global_position) < pickup_reach:
		_pick_up(target_loot)
		return
	if player != null and global_position.distance_to(player.global_position) > 28.0:
		# The leash, not a failure. He walks back to the player and says nothing:
		# a buddy who barked every time he wandered too far would be noise, and
		# the panel would spend the night reading like a list of complaints.
		_abort_fetch()
		return
	_move_along_route(_pace(move_speed), delta)

## Gives the job back to the player instead of standing there with it. This is
## the difference between a buddy that failed and a game that froze: he says
## what went wrong, he puts the thing down, and he comes back to you.
func _fail_job(reason: String) -> void:
	last_fail = reason
	last_fail_timer = 7.0
	stall = 0.0
	job_span = 0.0
	if state == State.CARRY and held != null:
		var what := _loot_name(held)
		if held.has_method("remove_carrier"):
			held.call("remove_carrier", self)
		held = null
		route.clear()
		route_index = 0
		has_destination = false
		state = State.FOLLOW
		_say("%s: I'm stuck with the %s. Take it, boss - I can't get it through." % [buddy_name, what])
		return
	var what := _loot_name(target_loot)
	_abort_fetch()
	_say("%s: I can't get to the %s from here - it's wedged." % [buddy_name, what])

func _loot_name(body) -> String:
	if body != null and is_instance_valid(body):
		var name_text := str(body.get("display_name"))
		if name_text != "":
			return name_text.to_lower()
	return "thing"

## A fixed key per state, so the crew panel can pick a shape and a colour
## without matching on prose.
func status_key() -> String:
	if delivered_beat > 0.0 and state == State.FOLLOW:
		return "delivered"
	match state:
		State.FOLLOW:
			return "follow"
		State.FETCH:
			return "fetch"
		State.CARRY:
			return "carry"
		State.ASSIST:
			return "assist"
		State.ASSIST_CARRY:
			return "lift"
		State.STAY:
			return "stay"
		State.DISTRACT:
			return "distract"
		State.FLEE:
			return "flee"
		State.PANIC:
			return "panic"
	return "follow"

## What he is doing and why, in the player's words, for the line under his name.
func status_detail() -> String:
	if delivered_beat > 0.0 and state == State.FOLLOW:
		return "delivered - heading back"
	if last_fail_timer > 0.0 and last_fail != "":
		return "gave up: %s" % last_fail
	match state:
		State.FOLLOW:
			if player != null and global_position.distance_to(player.global_position) > follow_distance + 1.0:
				return "catching up"
			return "at your back"
		State.FETCH:
			return "after the %s" % _loot_name(target_loot)
		State.CARRY:
			return "%s to the pad" % _loot_name(held)
		State.ASSIST:
			return "coming to help"
		State.ASSIST_CARRY:
			return "team lift"
		State.STAY:
			return "holding this spot"
		State.DISTRACT:
			return "making noise"
		State.FLEE:
			return "backing off"
		State.PANIC:
			return "spooked"
	return ""

## Metres that matter for what he is doing, or -1 when a distance is not the
## point (guarding, panicking).
func status_meters() -> float:
	match state:
		State.FOLLOW:
			return global_position.distance_to(player.global_position) if player != null else -1.0
		State.FETCH:
			return global_position.distance_to(target_loot.global_position) if is_instance_valid(target_loot) else -1.0
		State.CARRY:
			return global_position.distance_to(pad_position)
	return -1.0

## How far through the current job he is, 0 to 1. Fetch and carry only: the
## jobs that have a beginning and an end the player can watch.
func job_progress() -> float:
	if job_span <= 0.05:
		return 0.0
	match state:
		State.FETCH:
			if not is_instance_valid(target_loot):
				return 0.0
			return clampf(1.0 - global_position.distance_to(target_loot.global_position) / job_span, 0.0, 1.0)
		State.CARRY:
			return clampf(1.0 - global_position.distance_to(pad_position) / job_span, 0.0, 1.0)
	return 0.0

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
	if not bool(held.call("add_carrier", self, hold_point, carry_follow, carry_damping, max_carry_force)):
		held = null
		_abort_fetch()
		return
	target_loot = null
	job_span = maxf(global_position.distance_to(pad_position), 1.0)
	stall = 0.0
	_set_destination(pad_position)
	state = State.CARRY
	Sfx.play("pickup", 1.15, -12.0)
	_say("%s: Got it. I'm taking this one to the pad." % buddy_name)

func _state_carry(delta: float) -> void:
	if held == null or not is_instance_valid(held):
		held = null
		route.clear()
		route_index = 0
		has_destination = false
		state = State.FOLLOW
		return
	if global_position.distance_to(pad_position) < 2.0:
		_deliver()
		return
	_move_along_route(_pace(_carry_move_speed()), delta)

func _carry_move_speed() -> float:
	if held == null:
		return carry_speed
	var weight_factor := clampf(1.0 - held.mass * 0.02, 0.5, 1.0)
	return carry_speed * weight_factor

func _deliver() -> void:
	if held != null:
		if held.has_method("remove_carrier"):
			held.call("remove_carrier", self)
		else:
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
		delivered_beat = 2.5
		_award("delivery")
		var tw := create_tween()
		tw.tween_property(self, "hop_offset", 0.38, 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "hop_offset", 0.0, 0.18).set_ease(Tween.EASE_IN)

func _state_assist(delta: float) -> void:
	if not is_instance_valid(target_loot):
		_abort_assist()
		return
	var loot = target_loot
	var grabber = player.grabber if player != null else null
	if grabber == null or not is_instance_valid(grabber) or grabber.held != loot:
		_abort_assist()
		return
	if bool(loot.call("is_fully_carried")):
		_abort_assist()
		return
	if global_position.distance_to(loot.global_position) < pickup_reach:
		_attach_assist(loot)
		return
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.4
		_set_destination(loot.global_position)
	_move_along_route(move_speed, delta)

func _attach_assist(loot) -> void:
	held = loot
	if not bool(held.call("add_carrier", self, hold_point, carry_follow, carry_damping, max_carry_force)):
		held = null
		_abort_assist()
		return
	target_loot = null
	state = State.ASSIST_CARRY
	Sfx.play("pickup", 1.1, -12.0)
	_say("%s: I got the other side! Lift together!" % buddy_name)
	_award("team_lift")

func _state_assist_carry(delta: float) -> void:
	if not is_instance_valid(held) or player == null or not player.alive:
		_detach_assist()
		return
	var grabber = player.grabber
	if grabber == null or not is_instance_valid(grabber) or grabber.held != held:
		_detach_assist()
		return
	if not bool(held.call("is_fully_carried")):
		_detach_assist()
		return
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.4
		_set_destination(player.global_position)
	if global_position.distance_to(player.global_position) > follow_distance:
		_move_along_route(move_speed, delta)
	else:
		velocity = Vector3.ZERO
		move_and_slide()

func _detach_assist() -> void:
	if held != null and is_instance_valid(held):
		if held.has_method("remove_carrier"):
			held.call("remove_carrier", self)
		else:
			held.remove_collision_exception_with(self)
			held.carrier = null
	held = null
	target_loot = null
	route.clear()
	route_index = 0
	has_destination = false
	state = State.FOLLOW
	if player != null:
		_set_destination(player.global_position)

func _abort_assist() -> void:
	target_loot = null
	route.clear()
	route_index = 0
	has_destination = false
	state = State.FOLLOW
	if player != null:
		_set_destination(player.global_position)

# ---------------------------------------------------------------- night panic

## A night event cracks him open: he drops what he carries, runs, and will not
## take an order until the timer runs out or somebody walks up and talks him
## down. Nothing here is a permanent state: `calm()` and the timer both end it.
func panic(seconds: float) -> void:
	if state == State.PANIC:
		panic_left = maxf(panic_left, seconds)
		return
	# A trained buddy is not braver in the abstract: he is out of the player's
	# hands for less of the night. That is the level doing something the player
	# can feel, without touching a monster.
	panic_left = maxf(seconds, 1.0) * Crew.panic_scale(level)
	panic_total = panic_left
	_drop_for_command()
	distract_target = null
	flee_timer = 0.0
	flee_from = null
	state = State.PANIC
	route.clear()
	route_index = 0
	has_destination = false
	_say("%s: No - no no no - I'm not going back in there!" % buddy_name)

## The player reached him. He comes back fast instead of at the end of the timer.
func calm() -> void:
	if state != State.PANIC:
		return
	panic_left = minf(panic_left, 1.2)
	_say("%s: ...okay. Okay. I'm here." % buddy_name)

func is_panicking() -> bool:
	return state == State.PANIC

func _state_panic(delta: float) -> void:
	away_total += delta
	panic_left -= delta
	if panic_left <= 0.0:
		panic_left = 0.0
		state = State.FOLLOW
		route.clear()
		route_index = 0
		wind_left = WIND_SECONDS
		if player != null:
			_set_destination(player.global_position)
		_say("%s: I'm back. I'm back. Let's just finish the night." % buddy_name)
		Sfx.play("pickup", 1.3, -8.0)
		return
	# A player who walks up to him stops him where he stands: the way out of a
	# panic has to be walkable, not a chase. He still backs away from a monster.
	var threat = _nearest_monster(30.0)
	# The first two and a half seconds he bolts, wherever the player is standing:
	# a panic that starts already calm is not a thing that happened.
	var bolting := (panic_total - panic_left) < 2.5
	var near_player: bool = not bolting and player != null and is_instance_valid(player) \
		and global_position.distance_to(player.global_position) <= 4.5
	if near_player:
		# The player's hand on his shoulder is the thing that stops him, monster
		# or no monster: a panic the player cannot physically reach is a bug.
		velocity = Vector3.ZERO
		move_and_slide()
		return
	var from: Vector3 = player.global_position if player != null else global_position
	if threat != null:
		from = threat.global_position
	var away: Vector3 = global_position - from
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.5
		_set_destination(global_position + away.normalized() * 5.0)
	# Slower than a sprint, so the player can always catch him.
	_move_along_route(move_speed * 1.05, delta)

# ---------------------------------------------------------------- player orders

func command_fetch(loot) -> bool:
	if state == State.PANIC:
		_say("%s: I can't - I can't hear you -" % buddy_name)
		return false
	if state == State.CARRY or state == State.ASSIST_CARRY:
		return false
	if loot == null or not is_instance_valid(loot) or not loot.is_in_group("loot"):
		return false
	if bool(loot.get("delivered")) or loot.get("carrier") != null:
		return false
	if loot.get("claimed_by") != null and loot.get("claimed_by") != self:
		return false
	if int(loot.get("required_carriers")) > 1:
		return false
	_drop_for_command()
	target_loot = loot
	loot.claimed_by = self
	job_span = maxf(global_position.distance_to(loot.global_position), 1.0)
	stall = 0.0
	_set_destination(loot.global_position)
	state = State.FETCH
	_say("%s: Fetching %s!" % [buddy_name, str(loot.get("display_name"))])
	return true

func command_stay() -> void:
	if state == State.PANIC:
		_say("%s: I can't - I can't hear you -" % buddy_name)
		return
	if state == State.CARRY or state == State.ASSIST_CARRY:
		_say("%s: Busy with this one first!" % buddy_name)
		return
	_drop_for_command()
	distract_target = null
	has_destination = false
	state = State.STAY
	velocity = Vector3.ZERO
	_say("%s: Fine. Guarding this spot." % buddy_name)

func command_distract(monster) -> bool:
	if state == State.PANIC:
		_say("%s: I can't - I can't hear you -" % buddy_name)
		return false
	if monster == null or not is_instance_valid(monster):
		return false
	if state == State.CARRY or state == State.ASSIST_CARRY or state == State.FLEE:
		return false
	_drop_for_command()
	distract_target = monster
	distract_noise = 0.0
	_distract_awarded = false
	state = State.DISTRACT
	_say("%s: Hey! Over here, big ugly!" % buddy_name)
	return true

func command_regroup() -> void:
	if state == State.PANIC:
		_say("%s: I can't - I can't hear you -" % buddy_name)
		return
	if state == State.CARRY or state == State.ASSIST_CARRY:
		_say("%s: Delivering first, then I'm on my way!" % buddy_name)
		return
	distract_target = null
	flee_timer = 0.0
	_drop_for_command()
	if player != null:
		_set_destination(player.global_position)
	state = State.FOLLOW
	_say("%s: Right behind you!" % buddy_name)

func _drop_for_command() -> void:
	if target_loot != null and is_instance_valid(target_loot) and target_loot.claimed_by == self:
		target_loot.claimed_by = null
	target_loot = null
	if held == null:
		return
	if is_instance_valid(held):
		if held.has_method("remove_carrier"):
			held.call("remove_carrier", self)
		else:
			held.remove_collision_exception_with(self)
			held.carrier = null
		held.claimed_by = null
	held = null
	route.clear()
	route_index = 0
	has_destination = false

# ---------------------------------------------------------------- fear

func _check_fear() -> void:
	if fear_cd > 0.0:
		return
	var threat = _nearest_monster(fear_radius)
	if threat != null:
		_get_scared(threat)
		return
	_warn_about_double()

## A buddy walking past the mimic says the one thing that gives it away: it is
## standing still, and it is not one of them.
func _warn_about_double() -> void:
	if double_warn_cd > 0.0:
		return
	for node in get_tree().get_nodes_in_group("monster"):
		if not is_instance_valid(node) or int(node.get("role")) != 7:
			continue
		if bool(node.call("is_revealed")):
			continue
		if global_position.distance_to(node.global_position) > 9.0:
			continue
		double_warn_cd = 20.0
		_say("%s: Boss... that one hasn't moved once. Is that you?" % buddy_name)
		return

func _nearest_monster(radius: float):
	var best = null
	var best_d := radius * radius
	for node in get_tree().get_nodes_in_group("monster"):
		if not is_instance_valid(node) or not bool(node.get("visible")):
			continue
		if node.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		# The Collector only grabs loot; it is not scary. Neither is the value
		# hunter: it follows the loot, not the crew, so a buddy panicking at it
		# just makes the buddy run away from the job for no reason.
		var node_role := int(node.get("role"))
		if node_role == 2 or node_role == 3:
			continue
		# The double is not feared while it is still wearing a crew shell: the
		# crew walks past it, which is the warning the player gets for free.
		if node_role == 7 and not bool(node.call("is_revealed")):
			continue
		var daze = node.get("daze_timer")
		if daze != null and float(daze) > 0.0:
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best

func _get_scared(monster) -> void:
	fear_cd = fear_cooldown
	flee_from = monster
	flee_return = State.STAY if state == State.STAY else State.FOLLOW
	_drop_for_command()
	distract_target = null
	state = State.FLEE
	flee_timer = 2.0
	_say("%s: AAAH! Not my problem!" % buddy_name)
	Sfx.play("honk", randf_range(1.3, 1.5), -7.0)

func _state_flee(delta: float) -> void:
	flee_timer -= delta
	if flee_timer <= 0.0 or not is_instance_valid(flee_from):
		flee_from = null
		state = flee_return
		if player != null:
			_set_destination(player.global_position)
		return
	var away: Vector3 = global_position - flee_from.global_position
	away.y = 0.0
	if away.length() < 0.2:
		away = Vector3.FORWARD
	_move_toward(global_position + away.normalized() * 3.0, 0.0, move_speed * 1.15)

# ---------------------------------------------------------------- distract

func _state_distract(delta: float) -> void:
	if not is_instance_valid(distract_target) or not bool(distract_target.get("visible")):
		_abort_distract()
		return
	var dist: float = global_position.distance_to(distract_target.global_position)
	if dist < 2.8:
		_get_scared(distract_target)
		return
	if dist < distract_range:
		velocity = Vector3.ZERO
		move_and_slide()
		distract_noise -= delta
		if distract_noise <= 0.0:
			distract_noise = 1.4
			Sfx.play("talk", randf_range(1.05, 1.2), -6.0)
			NoiseBus.emit_noise(global_position, distract_noise_radius, self)
			if distract_target.has_method("lure_to"):
				distract_target.call("lure_to", global_position, 4.0)
				if not _distract_awarded:
					_distract_awarded = true
					_award("distraction")
		return
	route_timer -= delta
	if route_timer <= 0.0:
		route_timer = 0.4
		_set_destination(distract_target.global_position)
	_move_along_route(move_speed * 1.05, delta)

func _abort_distract() -> void:
	distract_target = null
	if player != null:
		_set_destination(player.global_position)
	state = State.FOLLOW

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
			# No step from the navmesh and nothing left on the waypoint route,
			# but the job is not done: this is the pose that used to freeze a
			# carrying buddy on a bench for the rest of the night. Get back on
			# the floor instead of standing there.
			if has_destination and global_position.distance_to(active_destination) > 1.5:
				_step_onto_ground()
			velocity = Vector3.ZERO
			move_and_slide()
			return
		_move_toward(route[route_index], 0.0, speed)

## The closest point on the navmesh under this body, or INF when there is no
## navmesh yet. A buddy who walked onto a bench, a crate or a fallen shelf stands
## above it, and from up there the path to the pad starts nowhere.
func _ground_point() -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) <= 0:
		return Vector3(INF, INF, INF)
	return NavigationServer3D.map_get_closest_point(map, global_position)

## True when this body is standing on something well above the walkable floor.
func _off_ground() -> bool:
	var point := _ground_point()
	if point.x == INF:
		return false
	return global_position.y - point.y > 0.45

## Steps a stranded buddy back onto the navmesh: down off the prop he is
## standing on, or across to the nearest walkable point when he is inside one.
## Only ever moves him onto ground the navmesh already calls walkable, so it
## cannot put him through a wall.
func _step_onto_ground() -> bool:
	var point := _ground_point()
	if point.x == INF:
		return false
	var here := Vector3(global_position.x, point.y, global_position.z)
	var drop := global_position.y - point.y
	if drop > 0.45 or here.distance_to(point) > 0.9:
		global_position = Vector3(point.x, point.y + 0.05, point.z)
		velocity = Vector3.ZERO
		nav_goal = Vector3.ZERO
		_set_destination(active_destination)
		return true
	return false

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
	var carrier_list = held.get("carriers")
	if carrier_list is Array and not (carrier_list as Array).has(self):
		# Someone (or something) took it out of our hands.
		held = null
		state = State.FOLLOW
		return
	if int(held.get("required_carriers")) > 1 and (held.get("carriers") as Array).size() >= 2:
		return
	var to_target: Vector3 = hold_point.global_position - held.global_position
	var desired := to_target * carry_follow
	var force: Vector3 = (desired - held.linear_velocity) * carry_damping * held.mass
	if force.length() > max_carry_force:
		force = force.normalized() * max_carry_force
	held.apply_central_force(force)

## Buddy footfalls: positional, lighter than the player's, heavier when loaded.
func _update_steps(delta: float) -> void:
	if steps == null:
		return
	var mass := 0.0
	if held != null and is_instance_valid(held):
		mass = float(held.mass)
	steps.update(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), false, mass)


## Walking speed for this frame, including the short burst after a panic.
func _pace(speed: float) -> float:
	return speed * (WIND_SPEED if wind_left > 0.0 else 1.0)

func _move_toward(target: Vector3, stop_distance: float, speed: float) -> void:
	var to_target: Vector3 = target - global_position
	to_target.y = 0.0
	if to_target.length() <= maxf(stop_distance, 0.01):
		velocity = Vector3.ZERO
		move_and_slide()
		return
	velocity = to_target.normalized() * speed
	move_and_slide()

# Slide along the obstacle toward the destination instead of randomly
# ping-ponging left/right (that flip-flop is what looked like spinning).
func _start_sidestep() -> void:
	if not has_destination:
		return
	stuck_cycles += 1
	sidestep_timer = 0.9
	var forward := active_destination - global_position
	forward.y = 0.0
	if forward.length() < 0.05:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var normal := _wall_normal()
	var dir := Vector3.ZERO
	if normal.length() > 0.01:
		var tangent := forward - normal * forward.dot(normal)
		if tangent.length() > 0.1:
			dir = tangent.normalized()
		else:
			dir = normal.cross(Vector3.UP).normalized()
			if dir.dot(forward) < 0.0:
				dir = -dir
	else:
		dir = forward.cross(Vector3.UP).normalized()
	sidestep_dir = dir
	if stuck_cycles >= 4:
		stuck_cycles = 0
		_recover_nudge()

func _wall_normal() -> Vector3:
	var normal := Vector3.ZERO
	for i in get_slide_collision_count():
		normal += get_slide_collision(i).get_normal()
	normal.y = 0.0
	if normal.length() < 0.01:
		return Vector3.ZERO
	return normal.normalized()

# Last resort: hop to the nearest navmesh point toward the goal so a wedged
# buddy (cart, crate, corner) never jiggles forever.
func _recover_nudge() -> void:
	var to_goal := active_destination - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.1:
		return
	var probe := global_position + to_goal.normalized() * 2.0
	var point := probe
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		point = NavigationServer3D.map_get_closest_point(map, probe)
	# Keep the navmesh height, not the height he was stuck at: holding his own y
	# is what kept a buddy on top of the bench he was wedged on.
	global_position = Vector3(point.x, point.y + 0.05, point.z)
	velocity = Vector3.ZERO
	_set_destination(active_destination)

## Face the way the body really moved. The old velocity fallback made a blocked
## buddy spin on the spot, because the intended velocity kept flipping.
func _face_motion(delta: float, moved: Vector3) -> void:
	var flat_speed := Vector3(moved.x, 0.0, moved.z).length() / maxf(delta, 0.0001)
	if flat_speed < 0.3:
		return
	var target_yaw := atan2(-moved.x, -moved.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(turn_speed * delta, 1.0))

## Stuck detection uses real displacement, not the intended velocity: a buddy
## pressed into a corner can hold full velocity while standing still.
func _update_progress(delta: float) -> void:
	# A body with a destination and no velocity at all is as stuck as one
	# grinding against a wall, and it used to be invisible here: the check
	# below skipped anything slower than half a metre a second, so a buddy
	# frozen off the navmesh never started a sidestep and never got nudged.
	var wants_to_move: bool = _is_moving_state() and has_destination \
		and global_position.distance_to(active_destination) > 1.5
	# Standing on the furniture with a job to run: a bench or a crate is not the
	# floor, and the way to the pad does not start up there. The sidestep loop
	# cannot see this, because a body up there still slides a few centimetres a
	# second and keeps resetting the stuck count.
	if wants_to_move and _off_ground():
		off_ground_timer += delta
		if off_ground_timer > 1.2:
			off_ground_timer = 0.0
			_step_onto_ground()
	else:
		off_ground_timer = 0.0
	if sidestep_timer > 0.0 or not _is_moving_state() or (velocity.length() < 0.5 and not wants_to_move):
		progress_timer = 0.0
		progress_anchor = global_position
		return
	progress_timer += delta
	if progress_timer < 0.5:
		return
	var moved := global_position.distance_to(progress_anchor)
	progress_timer = 0.0
	progress_anchor = global_position
	if moved < 0.25:
		_start_sidestep()
		if state == State.FETCH or state == State.CARRY:
			stall += 0.5
			if stall >= 12.0:
				_fail_job("stuck")
	else:
		stuck_cycles = 0
		stall = 0.0

func _is_moving_state() -> bool:
	return state == State.FOLLOW or state == State.FETCH or state == State.CARRY \
		or state == State.ASSIST or state == State.DISTRACT or state == State.FLEE

## The two buddies do not collide, so keep them from standing inside each other.
func _separate_from_buddies() -> void:
	for other in get_tree().get_nodes_in_group("buddy"):
		if other == self or not is_instance_valid(other):
			continue
		var away: Vector3 = global_position - (other as Node3D).global_position
		away.y = 0.0
		var d := away.length()
		if d < 0.001 or d >= 1.1:
			continue
		global_position += away.normalized() * minf((1.1 - d) * 0.5, 0.05)

func _say(text: String) -> void:
	comment.emit(text)

## A warning the crew shouts without being asked, e.g. when a monster turns
## toward the loot you are carrying.
func shout(text: String) -> void:
	_say("%s: %s" % [buddy_name, text])
	Sfx.play("talk", randf_range(1.0, 1.15), -12.0)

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
	mesh.rotation.z = body_tilt + (sin(walk_phase) * 0.05 if moving else 0.0)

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
		head.rotation.z = head_tilt_z + sin(anim_time * 1.6) * 0.04
		head.rotation.x = head_tilt_x + (0.08 if held != null else sin(anim_time * 2.1) * 0.03)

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
