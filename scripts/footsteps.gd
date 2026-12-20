class_name Footsteps
extends Node

## Distance-driven footstep emitter shared by the player and both buddies.
##
## Every instance keeps its own stride accumulator, its own small pool of
## players (so overlapping steps never cut each other off) and its own memory of
## the last variant it used, so a walk never machine-guns the same sample twice.

## Fires on every stride that actually plays a sample, so the body that owns this
## emitter can turn a step into a noise event for the monsters that listen.
signal stepped(crouching: bool, carried_mass: float, speed: float)

@export var step_distance := 2.2
@export var crouch_mult := 1.7
@export var walk_volume_db := -18.0
@export var crouch_volume_db := -28.0
@export var sprint_volume_db := -14.0
## Mass (kg) at which a carried item switches the walk to the heavy set.
@export var carry_mass := 8.0
## Buddy steps are lighter, higher and positional; the player's are not.
@export var buddy := false
@export var spatial := false
## The floor the body is walking on. "concrete" is the game's original step set;
## anything else swaps in that surface's own samples (metal plate, standing
## water, boards, stone), so the room changes under your feet as well as in the
## mix. A set that has no samples falls back to the concrete ones.
@export var floor_set := "concrete"

const VARIANTS := 6
const CARRY_VARIANTS := 4
const BUDDY_VARIANTS := 3
const FLOOR_VARIANTS := 3

var _accum := 0.0
var _last := -1
var _players: Array[Node] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var pool := 3
	for i in pool:
		var p: Node
		if spatial:
			var p3 := AudioStreamPlayer3D.new()
			p3.bus = "SFX"
			p3.unit_size = 3.0
			p3.max_distance = 22.0
			p3.volume_db = -2.0
			p = p3
		else:
			var p2 := AudioStreamPlayer.new()
			p2.bus = "SFX"
			p = p2
		add_child(p)
		_players.append(p)


## Call once per physics frame with the body's horizontal speed and stance.
func update(delta: float, speed: float, on_floor: bool, crouching: bool, carried_mass: float) -> void:
	if not on_floor or speed < 1.0 or _players.is_empty():
		return
	_accum += speed * delta
	var stride := step_distance * (crouch_mult if crouching else 1.0)
	if _accum < stride:
		return
	_accum = 0.0
	_play(crouching, carried_mass, speed)


func _play(crouching: bool, carried_mass: float, speed: float) -> void:
	var prefix := "step_"
	var count := VARIANTS
	if buddy:
		prefix = "step_buddy_"
		count = BUDDY_VARIANTS
	elif carried_mass >= carry_mass:
		prefix = "step_carry_"
		count = CARRY_VARIANTS
	elif floor_set != "" and floor_set != "concrete" and Sfx.stream("step_%s_1" % floor_set) != null:
		prefix = "step_%s_" % floor_set
		count = FLOOR_VARIANTS
	var index := _pick(count)
	var sound_name := "%s%d" % [prefix, index + 1]
	var stream: AudioStream = Sfx.stream(sound_name)
	if stream == null:
		return
	var db := walk_volume_db
	if crouching:
		db = crouch_volume_db
	elif speed > 6.0:
		db = sprint_volume_db
	if buddy:
		db -= 3.0
	if carried_mass >= carry_mass and not crouching:
		db += 3.0
	stepped.emit(crouching, carried_mass, speed)
	var player: Node = _players[_next]
	_next = (_next + 1) % _players.size()
	player.set("stream", stream)
	player.set("pitch_scale", randf_range(0.94, 1.07))
	player.set("volume_db", db)
	player.call("play")
	AudioDirector.note_step(db)


## Random variant that never repeats the previous one.
func _pick(count: int) -> int:
	if count <= 1:
		return 0
	var index := randi() % count
	if index == _last:
		index = (index + 1 + (randi() % (count - 1))) % count
	_last = index
	return index
