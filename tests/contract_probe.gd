extends Node

## Contract board probe. Drives the real room, the real save and the real run:
##
##  1. every night offers three contracts, and every offer is one the night's
##     own loot can actually satisfy (counts checked against the level's census)
##  2. a night that cannot hold the job is never offered it - the impossible
##     guard, run against a deliberately thin census
##  3. the same night and run count always offer the same three cards; a new run
##     reshuffles them
##  4. the door in the prep hub walks the player into the room (screenshots of
##     the three offers, a focused card and the taken board)
##  5. taking a card records it, stamps TAKEN, stamps the other two PASSED, and
##     survives the scene reload into the run (the real "Start Next Run" path)
##  6. meeting the job pays the bonus into the wallet at the summary; missing it
##     pays nothing and says so; the run's quota is untouched either way
##
## Run with a display (xvfb-run) so the screenshots are real frames.

const SHOTS_DEFAULT := "/tmp/fbcontracts"

var main
var shots_dir := SHOTS_DEFAULT
var fails: Array[String] = []

## The card this probe takes at the board, and the number printed on it.
var card_index := -1
var promised_id := ""
var promised_title := ""
var promised_kind := ""
var promised_bonus := 0
var promised_count := 1
var promised_target := 0


func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else SHOTS_DEFAULT
	DirAccess.make_dir_recursive_absolute(shots_dir)
	seed(7)
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	_write_save(0, 500)
	await _boot()
	_offers_phase()
	_impossible_guard_phase()
	_determinism_phase()
	await _board_phase()
	await _settle_met_phase()
	await _settle_missed_phase()
	await _nodamage_phase()
	_clock_and_value_phase()
	_report()
	get_tree().quit(0 if fails.is_empty() else 1)


# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ok(condition: bool, label: String, detail := "") -> void:
	if condition:
		print("PASS  %s  %s" % [label, detail])
	else:
		fails.append(label)
		print("FAIL  %s  %s" % [label, detail])


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, shot_name])
	print("SHOT  %s/%s.png  (%dx%d)" % [shots_dir, shot_name, img.get_width(), img.get_height()])

func _ledger_text() -> String:
	var parts: Array[String] = [main.run_end.outcome_label.text, main.run_end.sub_label.text,
		main.run_end.remarks.text]
	for column in [main.run_end.col1, main.run_end.col2, main.run_end.col3]:
		for child in column.find_children("*", "Label", true, false):
			parts.append((child as Label).text)
	return " | ".join(parts)


func _write_save(level_index: int, wallet: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("progress", "money", wallet)
	cfg.set_value("progress", "quota", 100)
	cfg.set_value("progress", "level_index", level_index)
	cfg.save("user://save.cfg")


## Adds a fresh Main under the root and makes it the current scene, so a real
## "Start Next Run" reload can replace it without taking this probe with it.
func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	# root is still setting up children while this probe's _ready runs.
	get_tree().root.add_child.call_deferred(main)
	await _frames(3)
	get_tree().current_scene = main
	await _frames(40)


## The game's own start path: unpause and reload the scene.
func _reload_run() -> void:
	var before = get_tree().current_scene
	main._on_hub_start()
	var guard := 0
	while guard < 600:
		await _frames(2)
		guard += 2
		var scene = get_tree().current_scene
		if scene != null and is_instance_valid(scene) and scene != before and scene.is_inside_tree():
			break
	main = get_tree().current_scene
	await _frames(30)


func _boxes(count: int) -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(node):
			continue
		if str(node.get("display_name")) == "Box":
			out.append(node)
		if out.size() >= count:
			break
	return out


## Puts one loot body on the pad the way a carry would, and waits for the area
## to notice it.
func _deliver(body: Node3D, offset: Vector3) -> void:
	var pad: Vector3 = main.zone.global_position
	body.global_position = pad + Vector3(0.0, 1.4, 0.0) + offset
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	await _frames(20)


## Ends the run by standing on the pad, exactly as a player does.
func _extract() -> void:
	main.player.global_position = main.zone.global_position + Vector3(0.0, 1.2, 0.0)
	var guard := 0
	while guard < 300 and not main._run_finalized:
		await _frames(4)
		guard += 4


func _use_contract(contract: Dictionary) -> void:
	Contracts.take(contract, main.level_index)


## The first offered card this probe can actually finish in a run.
func _pick_card_for_run(offers: Array) -> int:
	for want in ["boxes", "statues", "value"]:
		for i in offers.size():
			if str(offers[i].get("kind", "")) == want:
				return i
	return -1


## Finishes the job that was taken, whatever it is, the way a player would.
func _finish_contract() -> void:
	match promised_kind:
		"boxes", "statues", "scarab", "heavy":
			var want := promised_count
			var got := 0
			for node in get_tree().get_nodes_in_group("loot"):
				if got >= want:
					break
				if not is_instance_valid(node):
					continue
				var matches := false
				if promised_kind == "heavy":
					matches = int(node.get("required_carriers")) > 1
				elif promised_kind == "boxes":
					matches = str(node.get("display_name")) == "Box"
				elif promised_kind == "statues":
					matches = str(node.get("display_name")).contains("Statue")
				else:
					matches = str(node.get("display_name")).contains("Scarab")
				if not matches:
					continue
				await _deliver(node, Vector3(-1.0 + 2.0 * float(got), 0.0, 0.0))
				got += 1
		"value":
			var banked := 0
			for node in get_tree().get_nodes_in_group("loot"):
				if Contracts.banked >= promised_target:
					break
				if not is_instance_valid(node):
					continue
				await _deliver(node, Vector3(-1.0 + 2.0 * float(banked), 0.0, 0.0))
				banked += 1
		_:
			pass


# ------------------------------------------------------------------ phases

func _offers_phase() -> void:
	var nights_ok := 0
	for night in Levels.count():
		var census: Dictionary = main._level_census(night)
		var offers: Array = Contracts.offers_for(night, census, 3)
		var ids: Array = []
		var legal := true
		for offer in offers:
			ids.append(str(offer.get("id", "")))
			var counts: Dictionary = census.get("counts", {})
			match str(offer.get("kind", "")):
				"boxes":
					var boxes := int(counts.get("Box", 0)) + int(counts.get("Biting Box", 0))
					legal = legal and int(offer.get("count", 0)) <= boxes
				"statues":
					legal = legal and int(offer.get("count", 0)) <= int(counts.get("Statue", 0))
				"scarab":
					legal = legal and int(counts.get("Golden Scarab", 0)) >= 1
				"heavy":
					legal = legal and int(census.get("heavy", 0)) >= 1
				"value":
					legal = legal and int(offer.get("target", 0)) <= int(census.get("value", 0))
		var distinct: bool = ids.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2]
		print("NIGHT %d  census loot=%d value=$%d heavy=%d  offers=%s" % [
			night + 1, int(census.get("total", 0)), int(census.get("value", 0)),
			int(census.get("heavy", 0)), str(ids)])
		_ok(distinct and legal, "night %d offers three distinct, satisfiable contracts" % (night + 1),
			str(ids))
		if distinct and legal:
			nights_ok += 1
	_ok(nights_ok == Levels.count(), "every night on the ladder offers a legal board",
		"%d/%d" % [nights_ok, Levels.count()])
	var pool: Array = Contracts.legal_pool(0, main._level_census(0))
	_ok(pool.size() >= Contracts.OFFER_COUNT, "the opener has a pool deep enough for three cards",
		"%d templates legal" % pool.size())


func _impossible_guard_phase() -> void:
	# A map with two crates, one vase, one statue and nothing heavy.
	var thin := {"total": 4, "value": 120, "heavy": 0,
		"counts": {"Box": 2, "Vase": 1, "Statue": 1}}
	var pool: Array = Contracts.legal_pool(1, thin)
	var kinds: Array = []
	for offer in pool:
		kinds.append(str(offer.get("kind", "")))
	_ok(not kinds.has("statues"), "a map with one statue is never offered a statue run", str(kinds))
	_ok(not kinds.has("heavy"), "a map with nothing heavy is never offered a team lift", str(kinds))
	_ok(not kinds.has("scarab"), "a map with no scarab is never offered the scarab", str(kinds))
	var offers: Array = Contracts.offers_for(1, thin, 5)
	_ok(offers.size() == 3, "the thin map still fills three cards", "%d" % offers.size())
	var bad := 0
	for offer in offers:
		if str(offer.get("kind", "")) == "boxes" and int(offer.get("count", 0)) > 2:
			bad += 1
	_ok(bad == 0, "no card asks for more crates than the map holds", "")
	# A night with three statues is the reason the guard matters: 4 is legal
	# there, 4 is not on the opener's three.
	var opener: Dictionary = main._level_census(0)
	var statue_offers := 0
	for offer in Contracts.legal_pool(0, opener):
		if str(offer.get("kind", "")) == "statues":
			statue_offers += 1
	_ok(statue_offers == 1, "the opener offers exactly one statue job sized to its three statues",
		"%d" % statue_offers)


func _determinism_phase() -> void:
	var census: Dictionary = main._level_census(2)
	var a: Array = Contracts.offers_for(2, census, 4)
	var b: Array = Contracts.offers_for(2, census, 4)
	var same := true
	for i in a.size():
		same = same and str(a[i].get("id", "")) == str(b[i].get("id", ""))
	_ok(same, "the same night and run count offer the same three cards", "")
	var seen: Array = []
	for run in range(1, 7):
		var ids: Array = []
		for offer in Contracts.offers_for(2, census, run):
			ids.append(str(offer.get("id", "")))
		var key := "|".join(ids)
		if not seen.has(key):
			seen.append(key)
	_ok(seen.size() >= 2, "a new run reshuffles the board", "%d distinct boards in 6 runs" % seen.size())


func _board_phase() -> void:
	_ok(not main.contract_board.is_built(), "the room is not built at scene load", "")
	main._open_hub("menu")
	await _frames(10)
	_ok(main.hub.visible, "the prep hub is open", "")
	_ok(main.hub.contracts_button.text == "Contract Board", "the hub carries the contract door",
		main.hub.contracts_button.text)
	await _shot("hub_contract_board_door")

	main.hub.contracts_button.pressed.emit()
	await _frames(30)
	_ok(main.contract_board.visible, "the door walks you into the contract room", "")
	_ok(main.contract_board.is_built(), "the room builds on first entry", "")
	_ok(main.player.camera.current, "the player camera is the one inside the room", "")
	_ok(not main.hub.visible, "the hub screen is gone once you are in the room", "")
	_ok(main.contract_board.cards.size() == 3, "three cards are pinned to the board",
		"%d" % main.contract_board.cards.size())
	var titles: Array = []
	for i in main.contract_board.cards.size():
		titles.append(main.contract_board.card_title(i))
	print("BOARD  cards=%s  night=%s" % [str(titles), main.contract_board.night_label.text])
	_ok(main.contract_board.card_state(0) == "open", "the first card starts open", "")
	await _shot("board_three_offers")

	var clock: float = float(main.time_left)
	# The card this probe takes is the card the run plays, so the amount on it
	# is the amount the run must promise and pay. Pick one the probe can finish.
	card_index = _pick_card_for_run(main.contract_board.offers)
	_ok(card_index >= 0, "the board offers a job this run can finish", "%d" % card_index)
	var promised: Dictionary = main.contract_board.offers[card_index]
	promised_id = str(promised.get("id", ""))
	promised_title = str(promised.get("title", ""))
	promised_kind = str(promised.get("kind", ""))
	promised_bonus = int(promised.get("bonus", 0))
	promised_count = maxi(int(promised.get("count", 1)), 1)
	promised_target = int(promised.get("target", 0))
	print("PROMISE  card=%d %s (%s) bonus=+$%d count=%d target=%d" % [
		card_index, promised_title, promised_kind, promised_bonus, promised_count, promised_target])
	_ok(main.contract_board.cards[card_index]["bonus_label"].text == "+$%d" % promised_bonus,
		"the number printed on the card is the offer's number",
		main.contract_board.cards[card_index]["bonus_label"].text)

	main.contract_board.focus_card(card_index)
	await _frames(14)
	_ok(main.contract_board.focused_index() == card_index, "walking up to a card focuses it", "")
	_ok(main.contract_board.card_status(card_index) == "[E] TAKE",
		"the focused card offers the key", main.contract_board.card_status(card_index))
	await _shot("board_card_focused")

	# The real key path: E through the viewport, not a direct call.
	var event := InputEventAction.new()
	event.action = "grab"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(10)
	_ok(str(Contracts.taken.get("id", "")) == promised_id, "taking a card records it",
		"taken=%s wanted=%s" % [str(Contracts.taken.get("id", "")), promised_id])
	_ok(int(Contracts.taken.get("bonus", 0)) == promised_bonus,
		"the recorded card carries the offer's bonus, unchanged",
		"$%d" % int(Contracts.taken.get("bonus", 0)))
	_ok(main.contract_board.card_state(card_index) == "taken", "the taken card reads as taken", "")
	_ok(main.contract_board.card_status(card_index) == "TAKEN", "the taken card is stamped TAKEN",
		main.contract_board.card_status(card_index))
	var passed := 0
	for i in main.contract_board.cards.size():
		if i != card_index and main.contract_board.card_state(i) == "passed":
			passed += 1
	_ok(passed == 2, "the other cards read as passed", "%d" % passed)
	_ok(main.contract_board.picked_label.text.contains("+$%d" % promised_bonus),
		"the room says what was taken and what it pays",
		main.contract_board.picked_label.text)
	await _shot("board_taken")

	# The same board from the doorway, so the taken state reads in the room.
	main.player.global_position = main.contract_board.entrance_position()
	main.player.rotation.y = 0.0
	await _frames(8)
	await _shot("board_taken_from_entrance")

	await _frames(40)
	_ok(is_equal_approx(main.time_left, clock), "no run clock ticks at the board", "")
	_ok(not main.running, "no run is live while you are at the board", "")

	# Out through the door, the way a player leaves.
	main.player.global_position = main.contract_board.door_position() + Vector3(0.0, 1.2, 0.0)
	var guard := 0
	while not main.hub.visible and guard < 300:
		await _frames(5)
		guard += 5
	_ok(main.hub.visible, "walking through the door puts you back in the prep hub",
		"%d frames" % guard)
	_ok(not main.contract_board.visible, "the room closes behind you", "")


func _settle_met_phase() -> void:
	# Straight from the board to the run: the card taken above is the job this
	# run plays, and the number on it is the number everything else must show.
	var quota_before: int = int(main.run_quota)
	await _reload_run()
	_ok(str(main._run_contract.get("id", "")) == promised_id,
		"the taken card survives the reload into the run", str(main._run_contract.get("id", "")))
	_ok(str(main._run_contract.get("title", "")) == promised_title,
		"the run is playing the card that was taken", str(main._run_contract.get("title", "")))
	_ok(int(main._run_contract.get("bonus", 0)) == promised_bonus,
		"the run carries the card's bonus untouched",
		"card $%d, run $%d" % [promised_bonus, int(main._run_contract.get("bonus", 0))])
	_ok(Contracts.taken.is_empty(), "the pick is spent once the run starts", "")
	_ok(main.night.contract.is_empty(), "the night's own job steps aside for the board's", "")
	_ok(is_equal_approx(main.run_quota, quota_before), "the contract does not touch the quota",
		"%d -> %d" % [quota_before, main.run_quota])

	# The HUD promises the same number the card printed.
	_ok(main.hud.item_popup.text.contains("+$%d when met" % promised_bonus),
		"the HUD promises the card's number", main.hud.item_popup.text)

	main.run_quota = 1
	var wallet_before: int = int(main.money)
	await _finish_contract()
	_ok(Contracts.condition_met(main.time_left, main.night.run_length),
		"the job's condition is met", "%s" % Contracts.progress_text())
	_ok(main.hud.night_chip.text.contains("CONTRACT"),
		"the HUD chip carries the job", main.hud.night_chip.text)
	await _shot("run_hud_contract")

	await _extract()
	_ok(main._run_finalized, "the run ends on the pad", "")
	await _frames(10)
	_ok(main.run_end.visible, "the summary is up", "")
	var contract: Dictionary = main.last_contract
	var paid: Dictionary = main.last_payout
	_ok(bool(contract.get("met", false)), "the summary settles the job as met",
		str(contract.get("progress", "")))
	_ok(int(contract.get("bonus", 0)) == promised_bonus,
		"the settlement quotes the card's number",
		"card $%d, settlement $%d" % [promised_bonus, int(contract.get("bonus", 0))])
	_ok(int(contract.get("paid", 0)) == promised_bonus, "it pays exactly the card's number",
		"paid $%d" % int(contract.get("paid", 0)))
	_ok(int(paid.get("board", 0)) == promised_bonus, "the run total carries the same number",
		"board=+$%d total=$%d" % [int(paid.get("board", 0)), int(paid.get("total", 0))])
	_ok(main.money - wallet_before == int(paid.get("total", 0)),
		"the wallet really moved by the paid total",
		"wallet +%d, total %d" % [main.money - wallet_before, int(paid.get("total", 0))])
	var summary := _ledger_text()
	_ok(summary.contains("met  +$%d" % promised_bonus),
		"the summary prints the card's number", summary)
	await _shot("run_summary_contract_met")


func _settle_missed_phase() -> void:
	_use_contract({"id": "statues3", "kind": "statues", "count": 3, "bonus": 120,
		"title": "STATUE RUN", "text": "3 statues"})
	await _reload_run()
	_ok(str(main._run_contract.get("id", "")) == "statues3", "the second job loads", "")
	main.run_quota = 1
	var wallet_before: int = int(main.money)
	var boxes: Array = _boxes(1)
	await _deliver(boxes[0], Vector3.ZERO)
	_ok(Contracts.progress == 0, "a crate does not count toward statues",
		"%d/%d" % [Contracts.progress, Contracts.target])
	await _extract()
	await _frames(10)
	var contract: Dictionary = main.last_contract
	var paid: Dictionary = main.last_payout
	_ok(not bool(contract.get("met", false)), "the summary settles the job as missed", "")
	_ok(int(contract.get("paid", -1)) == 0, "a missed job pays nothing", "")
	_ok(not paid.has("board"), "no board money enters the run total", str(paid.keys()))
	var summary := _ledger_text()
	_ok(summary.contains("STATUE RUN") and summary.contains("The contract was missed"),
		"the summary says the job was missed", summary)
	print("MISSED  wallet +%d, paid total $%d, note=%s" % [
		main.money - wallet_before, int(paid.get("total", 0)), summary])


func _nodamage_phase() -> void:
	_use_contract({"id": "nodamage", "kind": "nodamage", "count": 1, "bonus": 95,
		"title": "CLEAN HANDS", "text": "no damage"})
	await _reload_run()
	_ok(str(main._run_contract.get("id", "")) == "nodamage", "the clean-hands job loads", "")
	main.run_quota = 1
	main.player.take_damage(5.0)
	await _frames(4)
	_ok(Contracts.damaged, "a hit is recorded against the job", "")
	_ok(main.hud.night_chip.text.contains("CONTRACT: HIT"),
		"the HUD chip turns to HIT", main.hud.night_chip.text)
	var boxes: Array = _boxes(1)
	await _deliver(boxes[0], Vector3.ZERO)
	await _extract()
	await _frames(10)
	_ok(not bool(main.last_contract.get("met", true)), "taking a hit fails the clean run", "")
	_ok(not main.last_payout.has("board"), "the clean-run bonus is not paid", "")


## The two conditions that need no run to prove: the clock and the bank.
func _clock_and_value_phase() -> void:
	Contracts.begin({"id": "halftime", "kind": "halftime", "count": 1, "bonus": 100,
		"title": "BEAT THE HALF", "text": "beat the half"})
	var early: Dictionary = Contracts.settle(true, 400.0, 600.0)
	var late: Dictionary = Contracts.settle(true, 120.0, 600.0)
	var failed: Dictionary = Contracts.settle(false, 400.0, 600.0)
	_ok(bool(early.get("met", false)) and int(early.get("paid", 0)) == 100,
		"clearing with half the clock left meets the half-time job", "")
	_ok(not bool(late.get("met", true)), "a slow clear misses the half-time job", "")
	_ok(not bool(failed.get("met", true)), "a failed run misses the half-time job", "")

	Contracts.begin({"id": "value300", "kind": "value", "count": 0, "target": 300,
		"bonus": 80, "title": "FULL POCKETS", "text": "$300 banked"})
	var bodies: Array = _boxes(2)
	for body in bodies:
		Contracts.note_delivery(body)
	var banked: int = int(Contracts.banked)
	_ok(banked > 0, "banking counts delivered value", "$%d" % banked)
	_ok(Contracts.chip_suffix().contains("CONTRACT $%d/" % banked),
		"the chip shows the bank against the target", Contracts.chip_suffix())
	var met_bank: Dictionary = Contracts.settle(true, 100.0, 600.0)
	_ok(bool(met_bank.get("met", true)) == (banked >= 300),
		"the bank settles at the target", "$%d of $300" % banked)


func _report() -> void:
	if fails.is_empty():
		print("RESULT OK")
	else:
		print("RESULT FAILED: %s" % ", ".join(fails))
