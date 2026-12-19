class_name NightEvents

## The pool a night's twist is drawn from, and the rules for which row a given
## night is allowed to draw.
##
## One night, one row, and some nights draw nothing at all: a pool where every
## night is special stops being special. Night 1 draws nothing, ever: it is the
## night the opening story and the first hints are still teaching, and a blackout
## landing on top of "this is how you hold a box" is how a first night goes
## wrong. The twist starts on night 2. The draw is a pure function of
## (night, run, day) plus the night's own job, so the same night replayed the
## same way is the same twist, a fresh attempt is a different one, and the title
## screen can say what tonight is before the player presses Play.
##
## What a row may promise:
##   * it changes something real in the room - a light goes out, the pad shuts,
##     a buddy cracks, a doorway folds - never a colour or a number on a label;
##   * it never removes value from the night and never closes the pad for good,
##     so the quota stays reachable;
##   * it is gated by night, so the first two nights stay gentle;
##   * it is refused when it cannot be satisfied together with the night's own
##     job (`compatible`), so a contract is never made impossible by the draw.
##
## The runner (`night_event_runner.gd`) is what makes the row happen. This file
## only decides *which* row, and says how to describe it.

const CLEAR := "clear"
## One row per night. Two at once is how events cancel each other out.
const MAX_PER_NIGHT := 1
## A row with fewer loose pieces than this on the floor cannot do its thing.
const MIN_LOOSE_FOR_RISE := 4

const POOL := [
	{
		"id": "clear",
		"name": "Quiet Night",
		"line": "Nothing extra tonight. The house, the quota, and whatever is already in here.",
		"tag": "none",
		"min_night": 0,
		"weight": 30,
	},
	{
		"id": "lights",
		"name": "The Lights Go",
		"line": "Partway through, the ceiling lamps die room by room. What you carry is what you see by. The pad keeps its own glow.",
		"tag": "dark",
		"min_night": 1,
		"weight": 12,
	},
	{
		"id": "pad",
		"name": "The Pad Shuts",
		"line": "In the last stretch the pad goes dead for half a minute. It takes nothing until it comes back. Hold what you have and stay alive.",
		"tag": "pad",
		"min_night": 1,
		"weight": 10,
		"needs": {"min_clock": 300.0},
	},
	{
		"id": "crew",
		"name": "The Crew Breaks",
		"line": "One of the boys will crack partway through: he drops what he is carrying and will not take an order. Walk to him and talk him down.",
		"tag": "crew",
		"min_night": 1,
		"weight": 11,
		"needs": {"crew": true},
	},
	{
		"id": "echo",
		"name": "The House Echoes",
		"line": "Every sound you make comes back a second later from somewhere else. Going quiet after you have been loud does not save you.",
		"tag": "sound",
		"min_night": 2,
		"weight": 9,
	},
	{
		"id": "fold",
		"name": "The Hall Folds",
		"line": "Two doorways are the same doorway tonight. Walk into one and you come out of the other.",
		"tag": "shape",
		"min_night": 3,
		"weight": 9,
		"needs": {"doorways": 2},
	},
	{
		"id": "rise",
		"name": "One Of Them Gets Up",
		"line": "Halfway through, the best thing on the pad stands up and walks off into the dark. It is still worth what it was worth. Go and get it.",
		"tag": "loot",
		"min_night": 3,
		"weight": 9,
		"needs": {"loot": MIN_LOOSE_FOR_RISE},
	},
	{
		"id": "clock",
		"name": "The Clock Runs",
		"line": "Halfway through, the clock runs half again as fast for forty-five seconds. The pad does not wait for you.",
		"tag": "time",
		"min_night": 4,
		"weight": 9,
		"needs": {"min_clock": 330.0},
	},
	{
		"id": "harvest",
		"name": "Harvest Moon",
		"line": "The house wakes twenty seconds late and the waves come slower. A calmer night to haul on.",
		"tag": "calm",
		"min_night": 1,
		"weight": 6,
		"requires": "harvest_crown",
		"first_delay": 20.0,
		"gap": 1.25,
	},
]

## Night rules that already do a row's job. Drawing the row on top would say the
## same thing twice, so those pairs are refused: no two events that cancel.
const RULE_CLASH := {
	"steam": ["echo"],
	"silent_alarm": ["echo"],
	"wilt": ["clock"],
}

static func by_id(id: String) -> Dictionary:
	for entry in POOL:
		if str(entry["id"]) == id:
			return entry.duplicate(true)
	return {}

static func name_of(id: String) -> String:
	var entry := by_id(id)
	return str(entry.get("name", "Quiet Night"))

static func line_of(id: String) -> String:
	var entry := by_id(id)
	return str(entry.get("line", ""))

static func ids() -> Array:
	var out: Array = []
	for entry in POOL:
		out.append(str(entry["id"]))
	return out

## The seed a night draws on: the night, the attempt and the day, mixed so two
## neighbouring attempts do not land on neighbouring rows.
static func seed_for(night: int, run_index: int, day: int) -> int:
	var mixed := night * 7919 + run_index * 104729 + day * 31 + 17
	return absi(mixed * 2654435761) % 2147483647 + 1

## True when this row may be drawn on this night at all.
##
## `ctx` carries what the draw is allowed to know before the level is built:
##   night     the 0-based ladder index (or the endless depth - 1)
##   clock     the run's length in seconds
##   contract  the night's own job, from Levels.DEFS
##   rule      the night's rule id
##   loot      how many pieces the floor holds
##   crew      whether the run has buddies
##   doorways  how many doorways the floor has
##   unlocks   the save's permanent unlocks (for rows a night reward opens)
static func compatible(entry: Dictionary, night: int, ctx: Dictionary) -> bool:
	if night < int(entry.get("min_night", 0)):
		return false
	var need := str(entry.get("requires", ""))
	if need != "" and not bool(ctx.get("unlocks", {}).get(need, false)):
		return false
	var needs: Dictionary = entry.get("needs", {})
	if bool(needs.get("crew", false)) and not bool(ctx.get("crew", true)):
		return false
	if needs.has("doorways") and int(ctx.get("doorways", 0)) < int(needs["doorways"]):
		return false
	if needs.has("loot") and int(ctx.get("loot", 0)) < int(needs["loot"]):
		return false
	if needs.has("min_clock") and float(ctx.get("clock", 0.0)) < float(needs["min_clock"]):
		return false
	# A rule that already does this row's job takes its place.
	var rule_raw = ctx.get("rule", "")
	var rule_id := str(rule_raw.get("id", "")) if rule_raw is Dictionary else str(rule_raw)
	var clash: Array = RULE_CLASH.get(rule_id, [])
	if clash.has(str(entry["id"])):
		return false
	# The job in hand: an event may move a piece, but it may never take away the
	# only piece the night's contract asks for.
	if str(entry["id"]) == "rise" and not _rise_is_safe(ctx):
		return false
	return true

## The rise row moves a piece; it never destroys one, so the night's job stays
## possible as long as the piece can be picked up and carried back. The one job
## it is refused for is a heavy piece: a two-person sarcophagus getting up and
## walking away would be a joke at the player's expense, not a twist.
static func _rise_is_safe(ctx: Dictionary) -> bool:
	var contract: Dictionary = ctx.get("contract", {})
	if contract.is_empty():
		return true
	return str(contract.get("kind", "items")) != "heavy"

## Every row this night is allowed to draw, in pool order.
static func pool_for(night: int, ctx: Dictionary) -> Array:
	var out: Array = []
	for entry in POOL:
		if compatible(entry, night, ctx):
			out.append(entry)
	return out

## The row tonight draws. Deterministic in (night, run_index, day, ctx).
static func draw(night: int, run_index: int, day: int, ctx: Dictionary) -> Dictionary:
	return draw_with_seed(seed_for(night, run_index, day), night, ctx)

## The same draw from a seed somebody already holds, for the evidence harness
## and for anything that has to replay a night exactly.
static func draw_with_seed(seed_value: int, night: int, ctx: Dictionary) -> Dictionary:
	var pool := pool_for(night, ctx)
	if pool.is_empty():
		return by_id(CLEAR)
	var total := 0
	for entry in pool:
		total += maxi(int(entry.get("weight", 1)), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(seed_value, 1)
	var pick := rng.randi_range(1, total)
	for entry in pool:
		pick -= maxi(int(entry.get("weight", 1)), 1)
		if pick <= 0:
			return entry.duplicate(true)
	return pool[pool.size() - 1].duplicate(true)

## The line the title screen and the night's own card both show.
static func headline(entry: Dictionary) -> String:
	if entry.is_empty() or str(entry.get("id", CLEAR)) == CLEAR:
		return "TONIGHT: a quiet night"
	return "TONIGHT: %s" % str(entry.get("name", ""))
