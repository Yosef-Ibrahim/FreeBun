extends Node

## The contract board: three side jobs are pinned up before a run, the player
## takes one, and it is settled on the run summary - paid when it is met, lost
## when it is not. Nothing here can make a run unwinnable: a contract never
## touches the quota, the clock, the monster waves or the loot.
##
## Everything is per run and lives in memory only. The wallet is the reward, so
## no contract is ever written to save.cfg.
##
## The board itself (scripts/contract_board.gd) is only the physical face of
## this data: it asks for three offers, and taking a card calls `take()`.
##
## One rule keeps offers honest: every template is checked against the night's
## real loot census, so "deliver 3 statues" is never offered on a map that does
## not hold three statues.

signal changed

## The whole catalogue, in the order the board likes to read it.
const TEMPLATES := ["boxes", "statues", "value", "halftime", "nodamage", "heavy", "scarab"]

## How many cards the board pins up.
const OFFER_COUNT := 3

## The three cards on the board for the run that is about to start.
var offers: Array = []
## The card the player took, still waiting for the run to begin.
var taken: Dictionary = {}
## Which night/run the current offers were built for ("night|runs|day").
var offer_key := ""

## The run's own copy. Captured once when the scene loads, so reloading the
## scene for a retry cannot resurrect a contract that was already played.
var run_contract: Dictionary = {}
var progress := 0
var target := 1
var banked := 0
var damaged := false

var _last_ids: Array = []


# ------------------------------------------------------------------ offers

## Every template that is legal on this night, built into concrete contracts.
func legal_pool(level_index: int, census: Dictionary) -> Array:
	var pool: Array = []
	for id in TEMPLATES:
		var contract := _build(id, level_index, census)
		if not contract.is_empty():
			pool.append(contract)
	return pool


## Three legal offers, chosen deterministically. Same night, same run count and
## same seed always produce the same board; a new run reshuffles it.
func offers_for(level_index: int, census: Dictionary, seed_value: int = 0) -> Array:
	var pool := legal_pool(level_index, census)
	if pool.size() <= OFFER_COUNT:
		return pool
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (level_index + 1) + seed_value * 104729
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	var picked: Array = pool.slice(0, OFFER_COUNT)
	# Two runs of the same night should not hand back the identical board.
	if _ids(picked) == _last_ids:
		picked = pool.slice(1, OFFER_COUNT + 1)
	return picked


## Builds the board for this night if it is not already up. `runs` and `day`
## only feed the shuffle, so the offers change from run to run.
func ensure_offers(level_index: int, census: Dictionary, runs: int, day: int) -> Array:
	var key := "%d|%d|%d" % [level_index, runs, day]
	if key == offer_key and offers.size() == OFFER_COUNT:
		return offers
	if key != offer_key:
		# A pick made for another night is not this night's contract.
		taken = {}
	offer_key = key
	offers = offers_for(level_index, census, runs * 31 + day)
	_last_ids = _ids(offers)
	changed.emit()
	return offers


## The player took a card. Stored with the night it belongs to, so a later map
## change cannot carry an illegal job onto another level.
func take(contract: Dictionary, level_index: int = -1) -> void:
	taken = contract.duplicate(true)
	taken["level_index"] = level_index
	changed.emit()


func skip() -> void:
	taken = {}
	changed.emit()


## Called once when a run's scene loads: hands over the pending pick and clears
## it, so a retry of the same scene starts with no contract.
func take_for_run(level_index: int = -1) -> Dictionary:
	var pick := {}
	if not taken.is_empty():
		var belongs := int(taken.get("level_index", -1))
		if level_index < 0 or belongs < 0 or belongs == level_index:
			pick = taken.duplicate(true)
			pick.erase("level_index")
	taken = {}
	offers = []
	offer_key = ""
	return pick


# ------------------------------------------------------------------ the run

## Starts tracking a contract for this run.
func begin(contract: Dictionary) -> void:
	run_contract = contract.duplicate(true)
	progress = 0
	target = maxi(int(run_contract.get("count", 1)), 1)
	if str(run_contract.get("kind", "")) == "value":
		target = maxi(int(run_contract.get("target", 1)), 1)
	banked = 0
	damaged = false
	changed.emit()


func has_contract() -> bool:
	return not run_contract.is_empty()


## One loot body landed on the pad. Counts it if the contract is about counts,
## banks its value if the contract is about money.
func note_delivery(body: Node) -> void:
	if run_contract.is_empty() or body == null or not is_instance_valid(body):
		return
	var kind := str(run_contract.get("kind", ""))
	var display := str(body.get("display_name"))
	if kind == "value":
		var value := 0
		if body.has_method("get_value"):
			value = int(body.get_value())
		banked += maxi(value, 0)
		changed.emit()
		return
	var hit := false
	match kind:
		"boxes":
			hit = display == "Box" or display == "Biting Box"
		"statues":
			hit = display.contains("Statue")
		"scarab":
			hit = display.contains("Scarab")
		"heavy":
			hit = int(body.get("required_carriers")) > 1
		_:
			hit = false
	if not hit:
		return
	progress += 1
	changed.emit()


func note_damage() -> void:
	if damaged:
		return
	damaged = true
	changed.emit()


## True when the job's condition is already satisfied (a success is still
## needed before any money moves).
func condition_met(time_left: float, run_length: float) -> bool:
	if run_contract.is_empty():
		return false
	match str(run_contract.get("kind", "")):
		"halftime":
			return time_left >= run_length * 0.5
		"nodamage":
			return not damaged
		"value":
			return banked >= target
		_:
			return progress >= target


## Settles the contract at the end of a run. `paid` is what the wallet really
## gets: a job met on a failed run pays nothing, same as the rest of the bonus.
func settle(success: bool, time_left: float, run_length: float) -> Dictionary:
	var result := {"taken": not run_contract.is_empty()}
	if run_contract.is_empty():
		return result
	var kind := str(run_contract.get("kind", ""))
	var met := condition_met(time_left, run_length)
	# "Beat the half" and "clean hands" are about clearing the quota, so a
	# failed run cannot meet them however the clock or the health bar looks.
	if not success and (kind == "halftime" or kind == "nodamage"):
		met = false
	var bonus := int(run_contract.get("bonus", 0))
	result["id"] = str(run_contract.get("id", ""))
	result["kind"] = kind
	result["title"] = str(run_contract.get("title", ""))
	result["text"] = str(run_contract.get("text", ""))
	result["bonus"] = bonus
	result["met"] = met
	result["success"] = success
	result["paid"] = bonus if (met and success) else 0
	result["progress"] = progress_text()
	return result


func progress_text() -> String:
	if run_contract.is_empty():
		return ""
	match str(run_contract.get("kind", "")):
		"value":
			return "$%d / $%d" % [banked, target]
		"halftime":
			return "clock"
		"nodamage":
			return "clean" if not damaged else "hit"
		_:
			return "%d / %d" % [progress, target]


## Short tail for the night chip: what he is chasing, without a new panel.
func chip_suffix() -> String:
	if run_contract.is_empty():
		return ""
	var kind := str(run_contract.get("kind", ""))
	match kind:
		"value":
			return "  ·  CONTRACT $%d/$%d" % [banked, target]
		"halftime":
			return "  ·  CONTRACT: BEAT THE HALF"
		"nodamage":
			return "  ·  CONTRACT: NO DAMAGE" if not damaged else "  ·  CONTRACT: HIT"
		_:
			if progress >= target:
				return "  ·  CONTRACT DONE"
			return "  ·  CONTRACT %d/%d" % [progress, target]


# ------------------------------------------------------------------ templates

## One concrete contract for this night, or {} when the night cannot support it.
func _build(id: String, night: int, census: Dictionary) -> Dictionary:
	var counts: Dictionary = census.get("counts", {})
	var boxes := int(counts.get("Box", 0)) + int(counts.get("Biting Box", 0))
	var statues := int(counts.get("Statue", 0))
	var scarabs := int(counts.get("Golden Scarab", 0))
	var heavy := int(census.get("heavy", 0))
	var worth := int(census.get("value", 0))
	match id:
		"boxes":
			var n := 2 + (1 if night >= 3 else 0)
			if boxes < n:
				return {}
			return {"id": "boxes%d" % n, "kind": "boxes", "count": n,
				"bonus": 55 + 12 * night, "title": "CRATES OUT",
				"line": "Put %d crates on the green pad." % n,
				"text": "%d boxes" % n}
		"statues":
			var n := 4 if night >= 1 else 3
			if statues < n:
				return {}
			return {"id": "statues%d" % n, "kind": "statues", "count": n,
				"bonus": 75 + 14 * night, "title": "STATUE RUN",
				"line": "Deliver %d statues to the pad." % n,
				"text": "%d statues" % n}
		"value":
			var want := int(round(float(worth) * 0.45 / 10.0)) * 10
			if worth <= 0 or want < 50:
				return {}
			return {"id": "value%d" % want, "kind": "value", "count": 0,
				"target": want, "bonus": 60 + 12 * night, "title": "FULL POCKETS",
				"line": "Bank $%d of loot in one run." % want,
				"text": "$%d banked" % want}
		"halftime":
			return {"id": "halftime", "kind": "halftime", "count": 1,
				"bonus": 85 + 15 * night, "title": "BEAT THE HALF",
				"line": "Clear the quota with half the clock left.",
				"text": "beat the half"}
		"nodamage":
			return {"id": "nodamage", "kind": "nodamage", "count": 1,
				"bonus": 95 + 16 * night, "title": "CLEAN HANDS",
				"line": "Clear the quota without taking a hit.",
				"text": "no damage"}
		"heavy":
			if heavy < 1:
				return {}
			return {"id": "heavy", "kind": "heavy", "count": 1,
				"bonus": 120 + 12 * night, "title": "TEAM LIFT",
				"line": "Deliver a piece that needs both hands.",
				"text": "a heavy piece"}
		"scarab":
			if scarabs < 1:
				return {}
			return {"id": "scarab", "kind": "scarab", "count": 1,
				"bonus": 150 + 12 * night, "title": "THE SCARAB",
				"line": "Deliver a Golden Scarab to the pad.",
				"text": "a Golden Scarab"}
	return {}


func _ids(list: Array) -> Array:
	var out: Array = []
	for entry in list:
		out.append(str((entry as Dictionary).get("id", "")))
	return out
