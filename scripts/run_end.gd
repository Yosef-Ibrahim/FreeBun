extends CanvasLayer

## The result screen: the night's intake ledger.
##
## He asked for the full-screen result screens real horror games use, not a
## popup with a heading and a row of buttons. What is on the screen comes from
## the references he sent: HELLBREAK's banner heading over three ruled columns
## with one CONTINUE at the foot, and EVIL DEAD's idea that the screen is an
## object - the page fills the frame, is torn at the top, is punched and stitched
## where it came out of the file, and runs off the bottom edge under one lamp.
## The room behind it is the game's own concrete, so the sheet reads as something
## lying on the table in the building, not a window over the game.
##
## Columns, left to right: what the pad took (THE HAUL), what the night was (THE
## NIGHT), what it did to the book (THE BOOK). Every number the old panel showed
## is still here, plus the time spent in the building; the sentences that used to
## be one paragraph under the numbers are the page's remarks.
##
## The one action that moves the game on is the only filled surface on the page.
## Shop, Museum, Prep Hub, Main Menu and Quit are flat words underneath it, so
## they stay reachable without competing for the eye.

signal shop_requested
signal museum_requested
signal main_menu_requested
signal hub_requested
signal endless_requested

const INK := Color(0.115, 0.100, 0.082)
const INK_SOFT := Color(0.295, 0.265, 0.215)
const INK_DIM := Color(0.430, 0.395, 0.335)
const BRASS_INK := Color(0.400, 0.285, 0.095)
const SAGE_INK := Color(0.125, 0.300, 0.200)
const RUST_INK := Color(0.500, 0.150, 0.100)

const WIN_PLATE := Color(0.080, 0.130, 0.100, 0.96)
const LOSS_PLATE := Color(0.180, 0.075, 0.055, 0.96)

@onready var ledger_label: Label = $Page/Root/Head/Ledger
@onready var meta_label: Label = $Page/Root/Head/Meta
@onready var banner: PanelContainer = $Page/Root/Banner
@onready var outcome_label: Label = $Page/Root/Banner/Margin/Row/Words/Outcome
@onready var sub_label: Label = $Page/Root/Banner/Margin/Row/Words/Sub
@onready var stamp_plate: Panel = $Page/Root/Banner/Margin/Row/Stamp/Plate
@onready var stamp_word: Label = $Page/Root/Banner/Margin/Row/Stamp/Word
@onready var col1: VBoxContainer = $Page/Root/Scroll/Body/Cols/ColWrap1/Col1
@onready var col2: VBoxContainer = $Page/Root/Scroll/Body/Cols/ColWrap2/Col2
@onready var col3: VBoxContainer = $Page/Root/Scroll/Body/Cols/ColWrap3/Col3
@onready var remarks: Label = $Page/Root/Remarks
@onready var retry_button: Button = $Page/Root/Actions/PrimaryRow/Retry
@onready var shop_button: Button = $Page/Root/Actions/Links/Shop
@onready var museum_button: Button = $Page/Root/Actions/Links/Museum
@onready var hub_button: Button = $Page/Root/Actions/Links/Hub
@onready var menu_button: Button = $Page/Root/Actions/Links/MainMenu
@onready var quit_button: Button = $Page/Root/Actions/Links/Quit
@onready var stamp_label: Label = $Page/Root/Foot/Stamp
@onready var key_chip: Button = $Page/Root/Foot/KeyChip

## Guards against double clicks / repeated signals while the screen closes.
var _locked := false
## True while the screen is showing an endless run, so Retry means "go again".
var _endless_active := false

func _ready() -> void:
	shop_button.pressed.connect(_on_shop_pressed)
	museum_button.pressed.connect(_on_museum_pressed)
	hub_button.pressed.connect(_on_hub_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	key_chip.pressed.connect(_on_key_pressed)
	for button in [shop_button, museum_button, hub_button, menu_button, quit_button]:
		_quiet(button)
	stamp_label.text = BuildInfo.stamp()
	key_chip.text = "KEY  %s" % BuildInfo.key()
	key_chip.tooltip_text = "Copy this build's key. It names the exact build, nothing to type in."
	visibility_changed.connect(func() -> void:
		if visible:
			unlock()
	)
	visible = false

## One quiet word: no plate, no border, ink that only darkens under the pointer.
func _quiet(button: Button) -> void:
	button.add_theme_color_override("font_color", INK_SOFT)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_font_size_override("font_size", 13)

func _on_key_pressed() -> void:
	DisplayServer.clipboard_set(BuildInfo.key())
	Sfx.play("ui_click", 1.05, -12.0)
	key_chip.text = "COPIED  %s" % BuildInfo.key()
	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(key_chip):
		key_chip.text = "KEY  %s" % BuildInfo.key()

# ---------------------------------------------------------------- the page

## `result` comes from game_manager._end_run(): only real, calculated values.
func show_result(result: Dictionary) -> void:
	_locked = false
	_set_buttons_disabled(false)
	_endless_active = not result.get("endless", {}).is_empty()
	if _endless_active:
		_fill_endless(result)
	else:
		_fill_ladder(result)
	visible = true
	retry_button.grab_focus()

func _fill_ladder(result: Dictionary) -> void:
	var success := bool(result.get("success", false))
	var earned := int(result.get("earned", 0))
	var quota := int(result.get("quota", 0))
	var items := int(result.get("items", 0))
	var new_exhibits := int(result.get("museum_new", 0))
	var paid: Dictionary = result.get("paid", {})
	var bonus := maxi(int(paid.get("total", earned)) - earned, 0)
	var played: Dictionary = result.get("night_played", {})
	var contract: Dictionary = result.get("contract", {})

	ledger_label.text = "FREE BUN  ·  NIGHT LEDGER"
	var number := int(played.get("number", 0))
	var of := int(played.get("of", 0))
	meta_label.text = "NIGHT %02d / %02d  ·  %s" % [number, of,
		str(result.get("difficulty", "Standard")).to_upper()]

	_outcome(success, "EXTRACTED" if success else "QUOTA MISSED")
	if success:
		sub_label.text = "Quota met. The night is cleared and the next one is open."
	else:
		if items > 0:
			sub_label.text = "Not enough value reached the pad. The %d item%s you did land are in the museum." % [
				items, "" if items == 1 else "s"]
		else:
			sub_label.text = "Not enough value reached the pad. Nothing was added to the museum."
	_stamp(success, "CLEARED" if success else "SHORT  $%s" % _money(quota - earned))

	# --- column one: what the pad took
	_head(col1, "THE HAUL")
	_big(col1, "DELIVERED", "$%s" % _money(earned), BRASS_INK)
	_row(col1, "Quota target", "$%s" % _money(quota), INK)
	if success:
		_row(col1, "Over quota", "+$%s" % _money(earned - quota), SAGE_INK)
	else:
		_row(col1, "Short by", "$%s" % _money(quota - earned), RUST_INK)
	_row(col1, "Items on the pad", "%d" % items, INK)
	if bonus > 0:
		_row(col1, "Bonus paid", "+$%s" % _money(bonus), BRASS_INK if success else INK_DIM)

	# --- column two: what the night was
	_head(col2, "THE NIGHT")
	_row(col2, "Room", str(played.get("title", "")), INK)
	_row(col2, "Rules", str(played.get("rule", "")), INK_SOFT)
	_row(col2, "Time inside", _clock(float(result.get("time", 0.0))), INK)
	if bool(contract.get("taken", false)):
		var met := bool(contract.get("met", false))
		var paid_text := "missed"
		var paid_ink := RUST_INK
		if met and success:
			paid_text = "met  +$%s" % _money(int(contract.get("paid", 0)))
			paid_ink = SAGE_INK
		elif met:
			paid_text = "met, unpaid"
		_row(col2, str(contract.get("title", "Contract")), paid_text, paid_ink)
	else:
		_row(col2, "Contract", "none taken", INK_DIM)
	if bool(result.get("ladder_cleared", false)):
		_row(col2, "Ladder", "cleared", BRASS_INK)
	elif str(result.get("next_title", "")) != "":
		_row(col2, "Next night", str(result.get("next_title", "")), INK)
		_row(col2, "Next quota", "$%s" % _money(int(result.get("next_quota", 0))), INK)

	# --- column three: what it did to the book
	_head(col3, "THE BOOK")
	_big(col3, "WALLET AFTER", "$%s" % _money(int(result.get("wallet", 0))), INK)
	_row(col3, "Museum", ("+%d new" % new_exhibits) if new_exhibits > 0 else "no new items",
		SAGE_INK if new_exhibits > 0 else INK_DIM)
	var career: Dictionary = result.get("career", {})
	if not career.is_empty():
		_row(col3, "Runs · clears", "%d · %d" % [int(career.get("runs", 0)),
			int(career.get("wins", 0))], INK_SOFT)
		_row(col3, "Lifetime banked", "$%s" % _money(int(career.get("lifetime", 0))), INK)
	_show_unlock(result)
	_show_crew(result)

	remarks.text = _ladder_remarks(result)
	remarks.visible = remarks.text != ""
	shop_button.visible = success
	retry_button.text = "NEXT NIGHT" if success else "TRY AGAIN"

func _fill_endless(result: Dictionary) -> void:
	var endless: Dictionary = result.get("endless", {})
	var banked := bool(result.get("success", false))
	var reached := int(endless.get("reached", 1))
	var new_best := bool(endless.get("new_best", false))

	ledger_label.text = "FREE BUN  ·  ENDLESS LEDGER"
	meta_label.text = "DESCENT  ·  %s" % str(result.get("difficulty", "Standard")).to_upper()
	_outcome(banked, "BANKED" if banked else "RUN OVER")
	if banked:
		sub_label.text = "You cashed out on cycle %d. The next descent starts again at cycle 1." % reached
	else:
		sub_label.text = "The run ended on cycle %d. Everything you banked before it is in your wallet." % reached
	_stamp(banked, "BANKED" if banked else "LOST")

	_head(col1, "THE DESCENT")
	_big(col1, "BANKED THIS RUN", "$%s" % _money(int(result.get("earned", 0))), BRASS_INK)
	_row(col1, "Cycle reached", "%d" % reached, INK)
	_row(col1, "Cycles cleared", "%d" % int(endless.get("cleared", 0)), INK)
	_row(col1, "Time inside", _clock(float(result.get("time", 0.0))), INK)

	_head(col2, "THE RECORD")
	_big(col2, "BEST CYCLE", "%d" % int(endless.get("best_cycle", 0)),
		BRASS_INK if new_best else INK)
	_row(col2, "Best banked", "$%s" % _money(int(endless.get("best_earned", 0))), INK)
	_row(col2, "Last run", "cycle %d  ·  $%s" % [int(endless.get("last_cycle", 0)),
		_money(int(endless.get("last_earned", 0)))], INK_SOFT)
	_row(col2, "Runs played", "%d" % int(endless.get("runs", 0)), INK_SOFT)

	_head(col3, "THE BOOK")
	_big(col3, "WALLET AFTER", "$%s" % _money(int(result.get("wallet", 0))), INK)
	_row(col3, "Museum", "+%d new" % int(result.get("museum_new", 0)), INK_SOFT)
	var career: Dictionary = result.get("career", {})
	if not career.is_empty():
		_row(col3, "Runs · clears", "%d · %d" % [int(career.get("runs", 0)),
			int(career.get("wins", 0))], INK_SOFT)
		_row(col3, "Lifetime banked", "$%s" % _money(int(career.get("lifetime", 0))), INK)
	if new_best:
		_card(col3, "NEW BEST", "CYCLE %d  ·  $%s" % [int(endless.get("best_cycle", 0)),
			_money(int(endless.get("best_earned", 0)))],
			"That is the number to beat. Every cleared cycle banks straight into the wallet.",
			BRASS_INK)
	_show_crew(result)

	remarks.text = _endless_remarks(result)
	remarks.visible = remarks.text != ""
	shop_button.visible = true
	retry_button.text = "GO AGAIN"

## Banner plate, word colour and the stamp all follow the outcome.
func _outcome(success: bool, word: String) -> void:
	outcome_label.text = word
	var style: StyleBoxFlat = banner.get_theme_stylebox("panel")
	style.bg_color = WIN_PLATE if success else LOSS_PLATE
	style.border_color = Color(0.784, 0.627, 0.353, 0.55) if success else Color(0.62, 0.28, 0.20, 0.55)

## A rubber stamp, set slightly crooked over the right end of the banner.
func _stamp(success: bool, word: String) -> void:
	stamp_word.text = word
	# Pale ink, because the stamp is pressed into the dark plate rather than onto
	# the paper: sage for a clear, rust for a miss.
	var ink := Color(0.74, 0.88, 0.70, 0.92) if success else Color(0.96, 0.72, 0.58, 0.92)
	stamp_word.add_theme_color_override("font_color", ink)
	var plate: StyleBoxFlat = stamp_plate.get_theme_stylebox("panel")
	plate.border_color = Color(ink.r, ink.g, ink.b, 0.6)

func _ladder_remarks(result: Dictionary) -> String:
	var notes: Array[String] = []
	var success := bool(result.get("success", false))
	var paid: Dictionary = result.get("paid", {})
	var contract: Dictionary = result.get("contract", {})
	var extra := int(paid.get("rule", 0)) + int(paid.get("chain", 0)) + int(paid.get("streak", 0)) \
		+ int(paid.get("contract", 0)) + int(paid.get("board", 0)) \
		+ int(paid.get("ladder", 0)) + int(paid.get("idol", 0))
	if bool(contract.get("taken", false)) and bool(contract.get("met", false)) and not success:
		notes.append("The contract was met, but the run failed, so its $%d was lost." % int(contract.get("bonus", 0)))
	elif bool(contract.get("taken", false)) and not bool(contract.get("met", false)):
		notes.append("The contract was missed: %s. Its $%d stays on the board." % [
			str(contract.get("progress", "")), int(contract.get("bonus", 0))])
	if not success and extra > 0:
		notes.append("You were $%d short, and $%d in bonus went with it." % [
			maxi(int(result.get("quota", 0)) - int(result.get("earned", 0)), 0), extra])
	if success:
		notes.append("Saved: money, museum, unlocks, quota growth and the next night.")
	else:
		notes.append("Kept: museum exhibits. Not kept: money, quota progress, level progress.")
	if bool(result.get("ladder_cleared", false)):
		notes.append("LADDER CLEARED - all %d nights done, +$%d, and the ladder restarts at The Storage with a bigger quota." % [
			Levels.count(), int(paid.get("ladder", 0))])
	var crew_rows: Array = result.get("crew", {}).get("rows", [])
	if not crew_rows.is_empty():
		var crew_parts: Array[String] = []
		for row in crew_rows:
			crew_parts.append("%s Lv %d · %s" % [str(row.get("name", "")),
				int(row.get("level", 1)), Crew.xp_text(int(row.get("xp", 0)))])
		notes.append("Crew: %s." % " · ".join(crew_parts))
	var next_note := str(result.get("next_note", ""))
	if next_note != "":
		notes.append(next_note)
	return "  ".join(notes)

func _endless_remarks(result: Dictionary) -> String:
	var endless: Dictionary = result.get("endless", {})
	var notes: Array[String] = []
	if bool(endless.get("new_best", false)):
		notes.append("New best: cycle %d, $%d banked in one run." % [
			int(endless.get("best_cycle", 0)), int(endless.get("best_earned", 0))])
	else:
		notes.append("Best stands at cycle %d · $%d. You reached cycle %d." % [
			int(endless.get("best_cycle", 0)), int(endless.get("best_earned", 0)),
			int(endless.get("reached", 1))])
	notes.append("Every cleared cycle banks straight into the wallet; the cycle you lose pays nothing.")
	var crew_rows: Array = result.get("crew", {}).get("rows", [])
	if not crew_rows.is_empty():
		var crew_parts: Array[String] = []
		for row in crew_rows:
			crew_parts.append("%s Lv %d · %s" % [str(row.get("name", "")),
				int(row.get("level", 1)), Crew.xp_text(int(row.get("xp", 0)))])
		notes.append("Crew: %s." % " · ".join(crew_parts))
	return "  ".join(notes)

# ------------------------------------------------------------- column pieces

func _clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _head(box: VBoxContainer, text: String) -> void:
	_clear(box)
	var label := Label.new()
	label.text = text
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", INK_SOFT)
	box.add_child(label)
	var rule := ColorRect.new()
	rule.color = Color(INK.r, INK.g, INK.b, 0.30)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

func _big(box: VBoxContainer, caption: String, value: String, color: Color) -> void:
	var cap := Label.new()
	cap.text = caption
	cap.clip_text = true
	cap.add_theme_font_size_override("font_size", 11)
	cap.add_theme_color_override("font_color", INK_SOFT)
	box.add_child(cap)
	var label := Label.new()
	label.text = value
	label.clip_text = true
	label.theme_type_variation = "Value"
	label.add_theme_font_size_override("font_size", 31)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)

func _row(box: VBoxContainer, name_text: String, value_text: String, value_color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := Label.new()
	name_label.text = name_text
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", INK_SOFT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_stretch_ratio = 0.85
	name_label.clip_text = true
	row.add_child(name_label)
	var value := Label.new()
	value.text = value_text
	value.clip_text = true
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.size_flags_stretch_ratio = 1.15
	value.theme_type_variation = "ValueSmall"
	value.add_theme_font_size_override("font_size", 15)
	value.add_theme_color_override("font_color", value_color)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	box.add_child(row)
	var rule := ColorRect.new()
	rule.color = Color(INK.r, INK.g, INK.b, 0.13)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

## A printed box on the page, not a floating card: darker paper, hairline ink.
func _card(box: VBoxContainer, kicker_text: String, title_text: String, body_text: String,
		accent: Color) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.52, 0.47, 0.37, 0.22)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 2)
	panel.add_child(inner)
	var kicker := Label.new()
	kicker.text = kicker_text
	kicker.add_theme_font_size_override("font_size", 10)
	kicker.add_theme_color_override("font_color", accent)
	inner.add_child(kicker)
	if title_text != "":
		var title := Label.new()
		title.text = title_text
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", INK)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inner.add_child(title)
	if body_text != "":
		var body := Label.new()
		body.text = body_text
		body.add_theme_font_size_override("font_size", 11)
		body.add_theme_color_override("font_color", INK_SOFT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inner.add_child(body)
	box.add_child(panel)

func _show_unlock(result: Dictionary) -> void:
	var def: Dictionary = result.get("unlock", {})
	if def.is_empty():
		return
	var kind := str(def.get("kind", "prep"))
	var kind_word := "PREP HUB" if kind == "prep" else ("SHOP" if kind == "shop" else "NIGHT WEATHER")
	_card(col3, "NEW UNLOCK  ·  %s  ·  EXHIBIT: %s" % [kind_word,
		str(def.get("exhibit", "")).to_upper()], str(def.get("name", "")),
		str(def.get("text", "")), BRASS_INK)

func _show_crew(result: Dictionary) -> void:
	var crew: Dictionary = result.get("crew", {})
	var levels: Array = crew.get("levels", [])
	if levels.is_empty():
		return
	var lines: Array[String] = []
	for entry in levels:
		lines.append("%s reached level %d — %s" % [str(entry.get("name", "Buddy")),
			int(entry.get("to", 1)), str(entry.get("line", ""))])
	_card(col3, "CREW LEVEL UP", "", "  ".join(lines), SAGE_INK)

func _money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if value < 0 else "") + out

func _clock(seconds: float) -> String:
	var total := int(maxf(seconds, 0.0))
	return "%d:%02d" % [int(total / 60.0), total % 60]

# -------------------------------------------------------------------- buttons

## Re-enables the buttons when the screen is shown again (after Shop / Museum).
func unlock() -> void:
	_locked = false
	_set_buttons_disabled(false)

func _set_buttons_disabled(disabled: bool) -> void:
	for button in [shop_button, museum_button, hub_button, retry_button, menu_button, quit_button]:
		button.disabled = disabled

func _lock() -> bool:
	if _locked:
		return false
	_locked = true
	_set_buttons_disabled(true)
	return true

func _on_shop_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.0, -10.0)
	shop_requested.emit()

func _on_museum_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.0, -10.0)
	museum_requested.emit()

func _on_hub_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.05, -10.0)
	hub_requested.emit()

func _on_retry_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 1.1, -8.0)
	if _endless_active:
		endless_requested.emit()
		return
	Settings.start_in_menu = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	if not _lock():
		return
	Sfx.play("ui_click", 0.95, -10.0)
	visible = false
	main_menu_requested.emit()

func _on_quit_pressed() -> void:
	if not _lock():
		return
	get_tree().quit()
