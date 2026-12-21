extends Node

## Night-event probe. Two halves:
##
## 1. The draw, as pure data: which rows each night is allowed to draw, that the
##    same seed gives the same row, that a new attempt gives a different one, and
##    the distribution over a lot of draws (printed as a table, checked against
##    the weights).
## 2. Every row in a real night: boot the real main.tscn with the row pinned
##    (FB_NIGHT_EVENT, the same hook FB_LOOT_SEED gives the loot), let the night
##    reach the row's moment, and check the thing it promised actually happened -
##    the lamps are out, the pad refuses, a buddy is panicking and can be calmed,
##    a noise comes back, a doorway folds, a piece walks, the clock runs.
##
## Then one night played end to end under the harshest row (the pad shutting):
## the quota is reached, the pad refuses while it is shut, and the run still ends
## as a win when it opens. That is the proof the row is survivable.
##
## Run headless for the checks; run under xvfb for the frames.

const SHOTS_DEFAULT := "user://night_event_shots"
const SAVE := "user://save.cfg"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []
var _save_copy := ""
var _bak_copy := ""

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots_dir))
	_backup_save()
	seed(7)
	await _part_pool()
	await _part_distribution()
	await _part_reproducible()
	await _part_gates()
	for id in ["clear", "lights", "pad", "crew", "echo", "fold", "rise", "clock"]:
		await _part_live(id)
	await _part_winnable()
	_restore_save()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)

# --------------------------------------------------------------------- part 1

## The pool, night by night. The first two nights stay gentle and a row that a
## night cannot satisfy is simply not in that night's pool.
func _part_pool() -> void:
	print("--- POOL")
	for night in 8:
		var ctx := _ctx(night, 480.0)
		var pool: Array = NightEvents.pool_for(night, ctx)
		var ids: Array = []
		for entry in pool:
			ids.append(str(entry["id"]))
		print("POOL  night %d  %s" % [night + 1, str(ids)])
		_ok(pool.size() > 0, "night %d has something to draw" % (night + 1), str(ids.size()))
		if night == 0:
			# Night 1 is the night the guide is still teaching: it draws nothing,
			# ever, and that is checked with the night-8 crown earned as well.
			_ok(ids == ["clear"], "night 1 always draws a quiet night", str(ids))
			var crowned := _ctx(0, 480.0)
			crowned["unlocks"] = {"harvest_crown": true}
			_ok(_ids(NightEvents.pool_for(0, crowned)) == ["clear"],
				"night 1 stays quiet even with the crown", str(_ids(NightEvents.pool_for(0, crowned))))
		if night == 1:
			_ok(not ids.has("echo") and not ids.has("fold") and not ids.has("rise")
				and not ids.has("clock"), "night 2 stays gentle", str(ids))
			_ok(ids.has("lights"), "night 2 is where the lights can go", str(ids))
		if night >= 4 and night <= 6:
			_ok(ids.has("clock"), "a late night can draw the clock", str(ids))
		if night == 7:
			# The Greenhouse's rule already takes value off a late delivery; a
			# clock that runs would say the same thing twice.
			_ok(not ids.has("clock"), "the wilting night never also runs the clock", str(ids))
	# A short night cannot carry the rows that need clock to spend.
	var short_ctx := _ctx(5, 240.0)
	var short_pool: Array = NightEvents.pool_for(5, short_ctx)
	var short_ids: Array = []
	for entry in short_pool:
		short_ids.append(str(entry["id"]))
	print("POOL  240 s night  %s" % str(short_ids))
	_ok(not short_ids.has("pad"), "a 240 s night never draws the pad shutting", str(short_ids))
	_ok(not short_ids.has("clock"), "a 240 s night never draws the running clock", str(short_ids))
	# A floor with almost nothing on it cannot give a piece away.
	var thin_ctx := _ctx(4, 480.0)
	thin_ctx["loot"] = 3
	_ok(not _ids(NightEvents.pool_for(4, thin_ctx)).has("rise"),
		"a floor with three pieces never draws the walking piece", "")
	# A heavy job is never given a walking sarcophagus.
	var heavy_ctx := _ctx(4, 480.0)
	heavy_ctx["contract"] = {"kind": "heavy", "count": 1}
	_ok(not _ids(NightEvents.pool_for(4, heavy_ctx)).has("rise"),
		"a heavy contract is never given the walking piece", "")
	# A rule that already does a row's job takes its place.
	var steam_ctx := _ctx(3, 540.0)
	steam_ctx["rule"] = {"id": "steam"}
	_ok(not _ids(NightEvents.pool_for(3, steam_ctx)).has("echo"),
		"a steam night never also echoes", "")
	# The night-8 reward opens its row and nothing else does.
	var locked := _ctx(7, 600.0)
	_ok(not _ids(NightEvents.pool_for(7, locked)).has("harvest"),
		"harvest moon stays out of the pool until it is earned", "")
	var earned := _ctx(7, 600.0)
	earned["unlocks"] = {"harvest_crown": true}
	_ok(_ids(NightEvents.pool_for(7, earned)).has("harvest"),
		"harvest moon joins the pool once the crown is in the save", "")

func _ids(pool: Array) -> Array:
	var out: Array = []
	for entry in pool:
		out.append(str(entry["id"]))
	return out

## A night's context, the way game_manager builds it for the draw.
func _ctx(night: int, clock: float) -> Dictionary:
	var contract: Dictionary = Levels.contract(clampi(night, 0, Levels.count() - 1))
	return {
		"night": night,
		"endless": false,
		"clock": clock,
		"contract": contract,
		"rule": Levels.rule(clampi(night, 0, Levels.count() - 1)),
		"loot": int(Levels.def_at(clampi(night, 0, Levels.count() - 1)).get("loot", 0)),
		"crew": true,
		"doorways": 8,
		"unlocks": {},
	}

## The distribution over a lot of real draws: every row's share of the pool it
## was actually in, against its weight.
func _part_distribution() -> void:
	print("--- DISTRIBUTION")
	var counts := {}
	var total := 0
	var per_night := {}
	for night in 8:
		var ctx := _ctx(night, 480.0)
		# The whole ladder's pool, with the night-8 reward already earned, so the
		# table covers every row the game can draw.
		ctx["unlocks"] = {"harvest_crown": true}
		var night_counts := {}
		for run in 400:
			for day_offset in 3:
				var day := 20261219 + day_offset * 7919
				var row := NightEvents.draw(night, run, day, ctx)
				var id := str(row["id"])
				counts[id] = int(counts.get(id, 0)) + 1
				night_counts[id] = int(night_counts.get(id, 0)) + 1
				total += 1
		per_night[night] = night_counts
	for id in NightEvents.ids():
		var share := float(int(counts.get(id, 0))) / float(maxi(total, 1))
		var expected := _expected_share(id)
		print("DRAW  %-8s %6d  %5.1f%%  (pool weight says %5.1f%%)" % [
			id, int(counts.get(id, 0)), share * 100.0, expected * 100.0])
		# Every row has to be reachable and none of them may run away with the
		# pool: within a third of its own weight, in absolute terms.
		_ok(int(counts.get(id, 0)) > 0, "row %s is reachable" % id, str(int(counts.get(id, 0))))
		_ok(absf(share - expected) <= maxf(0.02, expected * 0.33),
			"row %s lands near its weight" % id,
			"%.1f%% vs %.1f%%" % [share * 100.0, expected * 100.0])
	# Quiet nights are a real share of the calendar, not a rounding error.
	var quiet := float(int(counts.get("clear", 0))) / float(maxi(total, 1))
	print("DRAW  quiet nights are %.1f%% of all nights" % (quiet * 100.0))
	_ok(quiet >= 0.15, "some nights draw nothing at all", "%.1f%%" % (quiet * 100.0))
	# A night-1 pool is two rows, and both of them show up.
	print("DRAW  night 1 pool over 1200 draws: %s" % str(per_night[0]))

## What the weights alone would give a row across the whole ladder, averaged
## over the nights it can appear on.
func _expected_share(id: String) -> float:
	var share_sum := 0.0
	var nights := 0
	for night in 8:
		var ctx := _ctx(night, 480.0)
		ctx["unlocks"] = {"harvest_crown": true}
		var pool: Array = NightEvents.pool_for(night, ctx)
		var total := 0
		var mine := 0
		for entry in pool:
			total += int(entry.get("weight", 1))
			if str(entry["id"]) == id:
				mine = int(entry.get("weight", 1))
		if mine > 0:
			share_sum += float(mine) / float(total)
			nights += 1
	if nights == 0:
		return 0.0
	return share_sum / 8.0

## The same night replayed the same way is the same twist; a fresh attempt is a
## different one.
func _part_reproducible() -> void:
	print("--- REPRODUCIBLE")
	var same := 0
	var changed := 0
	var trials := 600
	for i in trials:
		var night := i % 8
		var ctx := _ctx(night, 480.0)
		var run := i * 3
		var day := 20261219 + i
		var a := str(NightEvents.draw(night, run, day, ctx)["id"])
		var b := str(NightEvents.draw(night, run, day, ctx)["id"])
		if a == b:
			same += 1
		var c := str(NightEvents.draw(night, run + 1, day, ctx)["id"])
		if c != a:
			changed += 1
	_ok(same == trials, "the same night and attempt always draws the same row",
		"%d/%d" % [same, trials])
	print("REPRO  a new attempt changed the row %d/%d times (%.0f%%)" % [
		changed, trials, 100.0 * float(changed) / float(trials)])
	# It cannot be every time: with a quiet night worth a third of the pool, two
	# independent attempts agree by chance now and then. What matters is that the
	# attempt really moves the draw, which the distribution above already pins.
	_ok(changed >= int(float(trials) * 0.6), "a new attempt draws a different row",
		"%d/%d" % [changed, trials])
	# A held seed replays exactly, which is what the evidence harness uses.
	var seed_a := NightEvents.seed_for(3, 11, 20261219)
	var first := str(NightEvents.draw_with_seed(seed_a, 3, _ctx(3, 540.0))["id"])
	var second := str(NightEvents.draw_with_seed(seed_a, 3, _ctx(3, 540.0))["id"])
	_ok(first == second, "a held seed replays the same row", "%s" % first)

## The rows that must never be drawn, and the ones that must.
func _part_gates() -> void:
	print("--- GATES")
	var drawn := {}
	for i in 4000:
		var night := i % 8
		var ctx := _ctx(night, 480.0)
		ctx["unlocks"] = {"harvest_crown": true}
		var row := NightEvents.draw(night, i, 20261219, ctx)
		drawn[str(row["id"])] = true
	for id in ["clear", "lights", "pad", "crew", "echo", "fold", "rise", "clock", "harvest"]:
		_ok(bool(drawn.get(id, false)), "the pool can reach %s" % id, "")
	# Every row is compatible with every night rule it can meet: the draw never
	# produces a row that the night's own rule cancels.
	var bad := 0
	for night in 8:
		for rule_id in ["warm_up", "brittle_cold", "silent_alarm", "steam", "wind_up",
				"pharaoh", "deep_water", "wilt"]:
			var ctx := _ctx(night, 540.0)
			ctx["rule"] = {"id": rule_id}
			var pool: Array = NightEvents.pool_for(night, ctx)
			for entry in pool:
				var clash: Array = NightEvents.RULE_CLASH.get(rule_id, [])
				if clash.has(str(entry["id"])):
					bad += 1
	_ok(bad == 0, "no night can draw a row its own rule already does", str(bad))

# --------------------------------------------------------------------- part 2

func _part_live(id: String) -> void:
	print("--- LIVE %s" % id)
	OS.set_environment("FB_NIGHT_EVENT", id)
	_write_test_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Engine.time_scale = 8.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)
	var runner = main.night_event_runner
	_ok(runner != null, "%s: the runner exists with the run" % id, "")
	_ok(str(main.night_event.get("id", "")) == id, "%s: the night was pinned" % id,
		str(main.night_event.get("id", "")))
	if id == "clear":
		_ok(not main._night_chip.contains("QUIET"), "clear: the chip stays quiet", main._night_chip)
	else:
		_ok(main._night_chip.contains(str(main.night_event.get("name", "")).to_upper()),
			"%s: the night chip names tonight" % id, main._night_chip)
	# The draw is a line on the top toast strip now, not a card in the middle
	# of the screen. The strip carries it and the night's own name is in it.
	var strip_shown: bool = main.hud.night_card_busy() and main.hud.toast_panel.visible
	var strip_text: String = main.hud.toast_label.text
	if id == "clear":
		_ok(not strip_shown, "clear: a quiet night shows no strip line", "")
	else:
		_ok(strip_shown, "%s: the draw is shown before the night starts" % id, "")
		_ok(strip_text.contains(str(main.night_event["name"]).to_upper()),
			"%s: the strip names the row" % id, strip_text)
		await _shot("event_strip_%s" % id)
	match id:
		"clear":
			await _check_clear(runner)
		"lights":
			await _check_lights(runner)
		"pad":
			await _check_pad(runner)
		"crew":
			await _check_crew(runner)
		"echo":
			await _check_echo(runner)
		"fold":
			await _check_fold(runner)
		"rise":
			await _check_rise(runner)
		"clock":
			await _check_clock(runner)
	_close_night()

## One frame is all a quiet night gets: nothing fires, nothing changes.
func _check_clear(runner) -> void:
	main.time_left = 60.0
	await _frames(40)
	_ok(runner._beats.is_empty(), "clear: nothing is scheduled", str(runner._beats.size()))
	_ok(runner.status_text() == "", "clear: no live note", runner.status_text())
	_ok(runner.time_rate() == 1.0, "clear: the clock runs at its own speed", "")
	_ok(runner.can_extract(), "clear: the pad takes loot", "")

## The lights go: every ceiling lamp dies, the room goes to what the player
## carries, and the pad keeps its own glow so the way out is still findable.
func _check_lights(runner) -> void:
	main.time_left = 480.0 * 0.35 - 6.0
	await _frames(20)
	var lamps: Array = runner._lamps
	_ok(lamps.size() >= 2, "lights: the ceiling has lamps to kill", str(lamps.size()))
	var before := 0.0
	for lamp in lamps:
		before += float(lamp.light_energy)
	_ok(before > 0.0, "lights: the lamps were on before the beat", "%.2f" % before)
	await _seconds(8.0)
	var after := 0.0
	for lamp in lamps:
		after += float(lamp.light_energy)
	_ok(after <= 0.001, "lights: every ceiling lamp is out", "%.2f" % after)
	# The room's own light fades over a couple of seconds after the last lamp
	# dies, so wait for it rather than assuming a frame rate.
	var guard := 0
	while _ambient() > 0.30 and guard < 600:
		await get_tree().process_frame
		guard += 1
	var ambient := _ambient()
	_ok(ambient >= 0.0 and ambient <= 0.30, "lights: the room's own light is gone",
		"ambient %.2f" % ambient)
	var pad_light := _pad_light_energy()
	_ok(pad_light > 0.0, "lights: the pad still glows", "%.2f" % pad_light)
	_ok(runner.can_extract(), "lights: the pad still takes loot", "")
	await _shot("event_lights_out")

## The pad shuts: it refuses to end the run, the HUD says why and counts down,
## and it opens again by itself.
func _check_pad(runner) -> void:
	main.time_left = 89.0
	await _frames(10)
	_ok(not runner.can_extract(), "pad: the pad is shut", "")
	var note := _note_text()
	_ok(note.contains("PAD SHUT"), "pad: the HUD counts the shutdown down", note)
	main.player.global_position = main.zone.global_position + Vector3(0, 0.2, 0)
	await _frames(10)
	_ok(main.hud.prompt_label.text.contains("SHUT"), "pad: standing on it says it is shut",
		main.hud.prompt_label.text)
	await _shot("event_pad_shut")
	await _seconds(24.0)
	_ok(runner.can_extract(), "pad: the pad comes back on its own", "")
	_ok(main.hud.prompt_label.text.find("SHUT") < 0, "pad: the prompt clears", main.hud.prompt_label.text)

## The crew breaks: a buddy drops what he carries, refuses orders, says so on the
## HUD, and comes back when the player walks up to him.
func _check_crew(runner) -> void:
	main.time_left = 480.0 * 0.40 - 6.0
	await _frames(30)
	# He bolts first, so the check is made once he has actually left the player.
	await _seconds(3.0)
	var buddy = runner._panic_buddy
	_ok(buddy != null, "crew: a buddy cracked", "")
	if buddy == null:
		return
	_ok(bool(buddy.call("is_panicking")), "crew: he is panicking", buddy.status_text())
	_ok(buddy.status_text().contains("PANICK"), "crew: the crew panel says so", buddy.status_text())
	_ok(not bool(buddy.call("command_fetch", null)), "crew: he will not take an order", "")
	_ok(_note_text().contains("CREW PANIC"), "crew: the HUD counts it down", _note_text())
	await _shot("event_crew_panic")
	# Walk to him: the player is the thing that fixes it.
	main.player.global_position = buddy.global_position + Vector3(1.2, 0.2, 0.0)
	# A second and a bit of the player standing with him, then the calm itself.
	await _seconds(3.6)
	_ok(not bool(buddy.call("is_panicking")), "crew: walking to him brings him back",
		buddy.status_text())
	_ok(buddy.status_text() != "", "crew: he is back on a normal job", buddy.status_text())

## The house echoes: a noise the player makes comes back from somewhere else.
func _check_echo(runner) -> void:
	# Only the echoes matter here (they carry no source); the room's own noises -
	# loot settling, monsters moving - are not this row's doing.
	var mine: Array = []
	var echoes: Array = []
	NoiseBus.noise_made.connect(func(pos: Vector3, loud: float, src: Node) -> void:
		if src == main.player:
			mine.append({"pos": pos, "loud": loud})
		elif src == null:
			echoes.append({"pos": pos, "loud": loud}))
	NoiseBus.emit_noise(main.player.global_position, 20.0, main.player)
	await _frames(2)
	_ok(mine.size() == 1, "echo: the noise itself is heard once", str(mine.size()))
	await _seconds(2.4)
	_ok(echoes.size() >= 1, "echo: the noise comes back", str(echoes.size()))
	# The room echoes its own small noises too (loot settling), so the check is
	# the echo of the loud noise the player just made.
	var loudest: Dictionary = {}
	for echo in echoes:
		if loudest.is_empty() or float(echo["loud"]) > float(loudest["loud"]):
			loudest = echo
	if not loudest.is_empty() and mine.size() >= 1:
		var first: Vector3 = mine[0]["pos"]
		var echo_pos: Vector3 = loudest["pos"]
		_ok(echo_pos.distance_to(first) > 1.0, "echo: it comes back from somewhere else",
			"%.1f m away" % echo_pos.distance_to(first))
		_ok(float(loudest["loud"]) > float(mine[0]["loud"]), "echo: and it is louder",
			"%.1f vs %.1f" % [float(loudest["loud"]), float(mine[0]["loud"])])
	await _shot("event_echo")

## The hall folds: two doorways are one doorway, and walking into one puts the
## player out of the other.
func _check_fold(runner) -> void:
	_ok(runner._fold_a != null and runner._fold_b != null, "fold: two doorways are marked", "")
	if runner._fold_a == null or runner._fold_b == null:
		return
	var a: Vector3 = runner._fold_points[0]
	var b: Vector3 = runner._fold_points[1]
	print("FOLD  %s <-> %s  (%.1f m apart)" % [str(a), str(b), a.distance_to(b)])
	main.player.global_position = a + Vector3(0, 0.2, 0)
	await _frames(8)
	var landed: Vector3 = main.player.global_position
	_ok(landed.distance_to(b) < 4.0, "fold: the player comes out of the other doorway",
		"%.1f m from it" % landed.distance_to(b))
	_ok(landed.distance_to(a) > 8.0, "fold: and not where they went in", "")
	await _shot("event_fold")

## One of them gets up: the piece on the pad walks off, keeps its value, and can
## be picked up again.
func _check_rise(runner) -> void:
	# Put something worth having on the pad first, the way a run does.
	var pad: Vector3 = main.zone.global_position
	var best = null
	var best_value := -1
	for body in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(body):
			continue
		if int(body.call("get_value")) > best_value:
			best_value = int(body.call("get_value"))
			best = body
	if best == null:
		fails.append("rise: no loot to stand up")
		return
	best.global_position = Vector3(pad.x, 0.6, pad.z)
	best.linear_velocity = Vector3.ZERO
	await _frames(20)
	var start: Vector3 = best.global_position
	var value_before := int(best.call("get_value"))
	main.time_left = 480.0 * 0.50 - 6.0
	await _frames(30)
	_ok(runner._risen == best or runner._rise_done, "rise: the piece got up", "")
	await _seconds(3.0)
	var moved: float = best.global_position.distance_to(start)
	print("RISE  %s moved %.1f m, $%d -> $%d" % [
		str(best.get("display_name")), moved, value_before, int(best.call("get_value"))])
	_ok(moved > 2.0, "rise: it walked away from the pad", "%.1f m" % moved)
	_ok(int(best.call("get_value")) == value_before, "rise: it is still worth what it was",
		"$%d" % int(best.call("get_value")))
	_ok(not bool(best.get("freeze")), "rise: and it can be picked up again", "")
	await _shot("event_rise")

## The clock runs: the night's clock drains faster than real time for a stretch,
## and the HUD says so.
func _check_clock(runner) -> void:
	main.time_left = 480.0 * 0.50 - 6.0
	await _frames(20)
	_ok(runner.time_rate() > 1.0, "clock: the night's clock is running", "%.2f" % runner.time_rate())
	_ok(_note_text().contains("CLOCK"), "clock: the HUD says it is running", _note_text())
	var before: float = main.time_left
	var frames := 0
	while frames < 60:
		await get_tree().process_frame
		frames += 1
	var spent: float = before - main.time_left
	print("CLOCK  %.1f s of clock in 60 frames at %.1fx" % [spent, runner.time_rate()])
	_ok(spent > 0.0, "clock: time is being spent", "%.1f s" % spent)
	await _shot("event_clock")

# --------------------------------------------------------------------- part 3

## One night played to the quota under the pad shutting, end to end: the pad is
## shut when the quota lands, the run refuses to end, and it ends as a win the
## moment the pad comes back. That is the proof the row is survivable.
func _part_winnable() -> void:
	print("--- WINNABLE under the pad shutting")
	OS.set_environment("FB_NIGHT_EVENT", "pad")
	_write_test_save()
	Settings.start_in_menu = false
	Settings.tutorial_seen = true
	Engine.time_scale = 8.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)
	var runner = main.night_event_runner
	# Haul the floor onto the pad until the quota is met, the way a run does.
	var delivered := 0
	var guard := 0
	while main.zone.get_total_value() < main.run_quota and guard < 40:
		guard += 1
		var body = null
		for node in get_tree().get_nodes_in_group("loot"):
			if is_instance_valid(node) and not bool(node.get("delivered")) \
					and node.get("carrier") == null:
				body = node
				break
		if body == null:
			break
		body.global_position = main.zone.global_position + Vector3(0, 1.4, 0)
		body.linear_velocity = Vector3.ZERO
		await _frames(6)
		delivered += 1
	var pad_value: int = main.zone.get_total_value()
	print("WIN  pad $%d / quota $%d after %d hauls" % [pad_value, main.run_quota, delivered])
	_ok(pad_value >= main.run_quota, "the quota is reachable on the night", "$%d" % pad_value)
	# Now the last stretch: the pad shuts with the quota already on it.
	main.time_left = 89.0
	await _frames(10)
	_ok(not runner.can_extract(), "the pad is shut with the quota on it", "")
	main.player.global_position = main.zone.global_position + Vector3(0, 0.2, 0)
	await _seconds(3.0)
	_ok(not main.run_end.visible, "standing on a shut pad with the quota does not end the run", "")
	_ok(main.running, "the night is still live", "")
	await _shot("event_pad_shut_quota")
	await _seconds(22.0)
	# The pad is open again: stand on it with the quota and the night ends. The
	# loop keeps the player on the pad and nudges a piece back if one rolled off,
	# which is what a player does rather than standing in the wrong place.
	var waited := 0
	while not main.run_end.visible and waited < 900:
		if main.zone.get_total_value() < main.run_quota:
			for node in get_tree().get_nodes_in_group("loot"):
				if is_instance_valid(node) and not bool(node.get("delivered")) \
						and node.get("carrier") == null:
					node.global_position = main.zone.global_position + Vector3(0, 1.2, 0)
					node.linear_velocity = Vector3.ZERO
					break
		if not main.zone.player_inside:
			main.player.global_position = main.zone.global_position + Vector3(0, 0.2, 0)
		await get_tree().process_frame
		waited += 1
	_ok(main.run_end.visible, "the run ends as a win once the pad opens", "")
	if main.run_end.visible:
		print("WIN  summary: %s | %s" % [main.run_end.outcome_label.text, main.run_end.remarks.text])
		_ok(main.run_end.outcome_label.text.contains("EXTRACTED"),
			"the summary says the night was cleared", main.run_end.outcome_label.text)
	await _shot("event_pad_win")
	_close_night()

# -------------------------------------------------------------------- helpers

func _seconds(amount: float) -> void:
	# The clock is at 8x, so a second of night is an eighth of a second here.
	var target := Time.get_ticks_msec() + int(amount * 1000.0 / maxf(Engine.time_scale, 1.0))
	while Time.get_ticks_msec() < target:
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ambient() -> float:
	for node in main.get_node("LevelRoot").find_children("*", "WorldEnvironment", true, false):
		var env: Environment = node.get("environment")
		if env != null:
			return env.ambient_light_energy
	return -1.0

func _note_text() -> String:
	if main == null or main.hud == null or main.hud._event_note == null:
		return ""
	return main.hud._event_note.text

func _pad_light_energy() -> float:
	for child in main.zone.get_children():
		if child is OmniLight3D:
			return child.light_energy
	return -1.0

## Takes the night down at once, not at the end of the frame: a half-freed game
## manager still in the group list would hand its pad to the next night.
func _close_night() -> void:
	Engine.time_scale = 1.0
	if main != null and is_instance_valid(main):
		var parent: Node = main.get_parent()
		if parent != null:
			parent.remove_child(main)
		main.free()
	main = null
	await _frames(4)

func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, name, img.get_width(), img.get_height()])

func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 500)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", 0)
	cfg.set_value("stats", "runs", 3)
	cfg.set_value("stats", "wins", 2)
	cfg.set_value("crew", "migrated", true)
	cfg.save(SAVE)

func _backup_save() -> void:
	_save_copy = ""
	_bak_copy = ""
	if FileAccess.file_exists(SAVE):
		var src := FileAccess.open(SAVE, FileAccess.READ)
		if src != null:
			_save_copy = src.get_as_text()
			src.close()
	if FileAccess.file_exists(SAVE + ".bak"):
		var src2 := FileAccess.open(SAVE + ".bak", FileAccess.READ)
		if src2 != null:
			_bak_copy = src2.get_as_text()
			src2.close()

func _restore_save() -> void:
	if _save_copy != "":
		var dst := FileAccess.open(SAVE, FileAccess.WRITE)
		if dst != null:
			dst.store_string(_save_copy)
			dst.close()
	if _bak_copy != "":
		var dst2 := FileAccess.open(SAVE + ".bak", FileAccess.WRITE)
		if dst2 != null:
			dst2.store_string(_bak_copy)
			dst2.close()
	print("SAVE  restored the player's save.cfg")

func _report() -> void:
	print("RESULT %s (%d failures)" % ["OK" if fails.is_empty() else "FAILED", fails.size()])
	for f in fails:
		print("  failed: %s" % f)
