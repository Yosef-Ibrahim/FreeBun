extends CanvasLayer

## The HUD recedes in the dark.
##
## In a blackout the panels used to be the brightest thing on screen: white cards
## lighting the room while the room itself was black, so the darkness the night
## was selling never landed and the player's eye went to the numbers instead of
## the room. Now the HUD follows the light. When the room goes dark the panels
## fade to near-invisible, and they come back on their own the moment something
## needs the player: damage, a delivery reaching the pad, the clock running out,
## the pad shutting, a monster closing in, or any key press.
##
## It reads the level's own lights through `LightGauge`, so a blackout, a dead
## room and a corridor between two lamps all read the same way. The fade is
## smoothed and thresholded, never stepped: it has to feel like the game looking
## away, not like a UI bug.

@onready var damage_flash: ColorRect = $DamageFlash
@onready var run_value: Label = $Ledger/VBox/RunRow/RunValue
@onready var quota_label: Label = $Ledger/VBox/RunRow/Quota
@onready var run_bar: ProgressBar = $Ledger/VBox/RunBar
@onready var run_label: Label = $Ledger/VBox/RunRow/RunLabel
@onready var money_label: Label = $Ledger/VBox/WalletRow/Money
@onready var timer_label: Label = $TimeStack/TimeChip/Timer
@onready var pad_compass: Label = $TimeStack/PadChip/PadCompass
@onready var objective_label: Label = $TimeStack/Objective
@onready var fps_label: Label = $FPSLabel
@onready var hp_bar: ProgressBar = $HPanel/VBox/HPBar
@onready var hp_label: Label = $HPanel/VBox/HPRow/HPLabel
@onready var energy_bar: ProgressBar = $HPanel/VBox/EnergyBar
@onready var energy_label: Label = $HPanel/VBox/EnergyRow/EnergyLabel
@onready var supplies_label: Label = $HPanel/VBox/Supplies
@onready var item_popup: Label = $ItemPopup
@onready var energy_note: Label = $EnergyNote
@onready var mic_chip: Label = $MicChip
@onready var carry_panel: PanelContainer = $CarryPanel
@onready var carry_label: Label = $CarryPanel/CarryLabel
@onready var flashlight_label: Label = $FlashlightLabel
@onready var prompt_label: Label = $Prompt
@onready var subtitle_panel: PanelContainer = $SubtitlePanel
@onready var subtitle_label: Label = $SubtitlePanel/Subtitle
@onready var hidden_panel: PanelContainer = $HiddenPanel
@onready var crouch_panel: PanelContainer = $CrouchPanel
@onready var threat_label: Label = $ThreatPanel/VBox/Threat
@onready var respawn_panel: PanelContainer = $RespawnPanel
@onready var respawn_label: Label = $RespawnPanel/Label
@onready var difficulty_chip: Label = $DifficultyChip
@onready var delivery_popup: Label = $DeliveryPopup
@onready var bolt_label: Label = $BuddyPanel/VBox/Bolt
@onready var rusty_label: Label = $BuddyPanel/VBox/Rusty

## Night ladder line: night number, map rule, pressure and haul chain. Built in
## code so the HUD scene keeps its current node list.
var night_chip: Label
var night_panel: PanelContainer
## Tonight's twist: the card that is shown once as the night opens, and the live
## note under the night chip while it is doing something. Both are built the
## first time they are needed, so a night with nothing drawn costs nothing.
var _event_card: PanelContainer
var _event_kicker: Label
var _event_title: Label
var _event_line: Label
var _event_note: Label
var _event_card_time := 0.0
## One row per buddy in the crew panel, built in code so the HUD scene keeps its
## node list: a drawn state pip, the name and level, what he is doing and why,
## how far he still has to go, and the experience bar under all of it.
var _crew_rows: Dictionary = {}

## The pip beside a name is drawn, not typed. A symbol that has to exist in the
## font is a symbol that goes missing on someone else's machine, and this panel
## has to read at a glance on every machine the game ships to.
class CrewPip extends Control:
	var shape := "dot"
	var tone := Color(0.7, 0.78, 0.9)

	func _init() -> void:
		custom_minimum_size = Vector2(15, 15)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(new_shape: String, new_tone: Color) -> void:
		if new_shape == shape and new_tone.is_equal_approx(tone):
			return
		shape = new_shape
		tone = new_tone
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.40
		match shape:
			"arrow":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(r, 0.0), c + Vector2(-r * 0.7, -r),
					c + Vector2(-r * 0.7, r)]), tone)
			"back":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r, 0.0), c + Vector2(r * 0.7, -r),
					c + Vector2(r * 0.7, r)]), tone)
			"plus":
				draw_rect(Rect2(c + Vector2(-r, -r * 0.32), Vector2(r * 2.0, r * 0.64)), tone)
				draw_rect(Rect2(c + Vector2(-r * 0.32, -r), Vector2(r * 0.64, r * 2.0)), tone)
			"square":
				draw_rect(Rect2(c - Vector2(r * 0.78, r * 0.78), Vector2(r * 1.56, r * 1.56)), tone)
			"ring":
				draw_arc(c, r, 0.0, TAU, 22, tone, 2.2)
			"bolt":
				draw_polyline(PackedVector2Array([
					c + Vector2(r * 0.3, -r), c + Vector2(-r * 0.5, r * 0.1),
					c + Vector2(r * 0.1, r * 0.1), c + Vector2(-r * 0.3, r)]), tone, 2.0)
			"cross":
				draw_line(c + Vector2(-r, -r), c + Vector2(r, r), tone, 2.4)
				draw_line(c + Vector2(r, -r), c + Vector2(-r, r), tone, 2.4)
			_:
				draw_circle(c, r * 0.72, tone)

## Shape and colour per state. Two channels, so the panel still reads for a
## player who cannot tell the colours apart.
const CREW_SHAPES := {
	"follow": "dot", "delivered": "dot", "fetch": "arrow", "carry": "square", "assist": "plus",
	"lift": "plus", "stay": "ring", "distract": "bolt", "flee": "back",
	"panic": "cross",
}
const CREW_TONES := {
	"follow": Color(0.62, 0.70, 0.82),
	"delivered": Color(0.55, 0.95, 0.65),
	"fetch": Color(1.0, 0.78, 0.42),
	"carry": Color(0.55, 0.95, 0.65),
	"assist": Color(0.50, 0.88, 1.0),
	"lift": Color(0.50, 0.88, 1.0),
	"stay": Color(0.68, 0.68, 0.74),
	"distract": Color(0.86, 0.62, 1.0),
	"flee": Color(1.0, 0.58, 0.34),
	"panic": Color(1.0, 0.36, 0.34),
}
## The colour a row wears for a moment when a buddy comes back to the crew.
const CREW_RELIEF := Color(0.55, 1.0, 0.62)

## --- the dark ------------------------------------------------------------
## What the HUD fades to when nothing needs the player and the room is black.
const DARK_ALPHA := 0.07
## How long a nudge keeps the HUD up. Long enough to read a line, short enough
## that the room gets the screen back.
const ATTENTION_SECONDS := 2.8
## Per second, toward the dark and back. Falling is slow and gentle, rising is
## quick: the HUD never lags behind something that needs you.
const FADE_OUT_RATE := 1.15
const FADE_IN_RATE := 5.0
## A spoken line keeps this much of its brightness when the panels are gone.
const SUBTITLE_FLOOR := 0.7
## Below DARK_AT the room counts as dark for the HUD, above LIT_AT it counts as
## lit. The gap is the hysteresis that stops a lamp flickering the whole HUD.
const DARK_AT := 0.30
const LIT_AT := 0.55
## A monster this close is a reason for the HUD to be readable, whatever it is
## doing. Further out, only one that has actually noticed you counts: a monster
## wandering the next room is not something to light the screen for.
const MONSTER_NEAR := 9.0
const MONSTER_HUNTING := 30.0

## Evidence hook: turn the fade off to photograph the old, always-bright HUD.
var dark_fade := true
var _gauge := LightGauge.new()
var _level_ref: Node
var _player_ref: Node3D
var _light01 := 1.0
var _attention := 1.0
var _hud_alpha := 1.0
var _dark_poll := 0.0
var _monster_near := false
var _low_time := false
## Nodes that animate their own modulate.a. They multiply by `_hud_alpha`
## themselves, so the two never fight over the same property.
var _own_alpha: Dictionary = {}

var subtitle_timer := 0.0
var objective_timer := 0.0
var flash_alpha := 0.0
var delivery_timer := 0.0
var item_timer := 0.0
const ENERGY_NOTE_TIME := 6.0
var energy_note_timer := 0.0
var _last_pad_value := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_settings()
	Settings.settings_changed.connect(_apply_settings)
	_build_night_chip()
	_build_crew_rows()
	_own_alpha = {
		delivery_popup: true, item_popup: true, objective_label: true,
		energy_note: true,
		# A bark is a voice, not a panel: the line stays readable in the dark
		# while everything else stays out of the way.
		subtitle_panel: true,
	}
	_apply_hud_alpha()

func _build_night_chip() -> void:
	# A dark chip, not bare text: the strip sits over bright walls and lights.
	night_panel = PanelContainer.new()
	night_panel.name = "NightPanel"
	night_panel.theme_type_variation = "Chip"
	night_panel.anchor_left = 1.0
	night_panel.anchor_right = 1.0
	# Below the centre column's objective block on purpose: the objective can be
	# a long line at the most dramatic moment of the night ("FINAL HAUL - one
	# last push pays +20% per delivery"), and a right-aligned chip that shares
	# its row eats the end of it. The chip starts under the objective instead.
	night_panel.offset_top = 142.0
	night_panel.offset_bottom = 166.0
	night_panel.offset_right = -24.0
	night_panel.offset_left = -24.0
	night_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night_panel.visible = false

	night_chip = Label.new()
	night_chip.name = "NightChip"
	night_chip.theme_type_variation = "Micro"
	night_chip.add_theme_color_override("font_color", UITheme.BRASS_HI)
	night_chip.text = ""
	night_panel.add_child(night_chip)
	add_child(night_panel)

## Night number + map rule + live pressure. Empty string hides the line.
func set_night(text: String) -> void:
	if night_chip == null:
		return
	night_chip.text = text
	night_panel.visible = text != ""
	if text == "":
		return
	# The chip hugs its text and stays pinned to the right edge.
	var width: float = night_panel.get_combined_minimum_size().x
	night_panel.offset_left = night_panel.offset_right - width

## Tonight's twist, in the game's own voice, the moment the night opens. The
## card is a plan the player can make, not a trap: it says what is about to
## happen and how to get through it, and then it gets out of the way.
func show_night_event(title: String, line: String) -> void:
	_ensure_event_card()
	if _event_card == null:
		return
	_event_kicker.text = "TONIGHT"
	_event_title.text = title.to_upper()
	_event_line.text = line
	_event_card.visible = true
	_event_card.modulate.a = 0.0
	_event_card_time = 11.0
	nudge_attention(ATTENTION_SECONDS)

## True while tonight's card still owns the top of the screen. The first-run
## guide asks this before it says anything: one card at a time, the night's
## first, the lesson after it.
func night_card_busy() -> bool:
	return _event_card_time > 0.0

## The one-line live note under the night chip ("PAD SHUT 12", "CREW PANIC 9").
## An empty string hides it.
func set_event_note(text: String) -> void:
	if text != "":
		nudge_attention()
	_ensure_event_note()
	if _event_note == null:
		return
	_event_note.text = text
	_event_note.visible = text != ""

func _ensure_event_note() -> void:
	if _event_note != null and is_instance_valid(_event_note):
		return
	_event_note = Label.new()
	_event_note.name = "EventNote"
	_event_note.theme_type_variation = "Micro"
	_event_note.add_theme_color_override("font_color", UITheme.BRASS_HI)
	_event_note.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05, 0.95))
	_event_note.add_theme_constant_override("outline_size", 5)
	_event_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_event_note.anchor_left = 1.0
	_event_note.anchor_right = 1.0
	_event_note.offset_left = -420.0
	_event_note.offset_right = -24.0
	_event_note.offset_top = 168.0
	_event_note.offset_bottom = 190.0
	_event_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_note.visible = false
	add_child(_event_note)

func _ensure_event_card() -> void:
	if _event_card != null and is_instance_valid(_event_card):
		return
	_event_card = PanelContainer.new()
	_event_card.name = "NightEventCard"
	_event_card.theme_type_variation = "Card"
	_event_card.anchor_left = 0.5
	_event_card.anchor_right = 0.5
	_event_card.offset_left = -300.0
	_event_card.offset_right = 300.0
	_event_card.offset_top = 198.0
	_event_card.offset_bottom = 198.0
	_event_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_card.visible = false

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_event_card.add_child(box)

	_event_kicker = Label.new()
	_event_kicker.theme_type_variation = "Micro"
	_event_kicker.add_theme_color_override("font_color", UITheme.BRASS)
	_event_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_event_kicker)

	_event_title = Label.new()
	_event_title.theme_type_variation = "Value"
	_event_title.add_theme_color_override("font_color", UITheme.BONE)
	_event_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_event_title)

	_event_line = Label.new()
	_event_line.theme_type_variation = "MonoSmall"
	_event_line.add_theme_color_override("font_color", UITheme.MUTED)
	_event_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_line.custom_minimum_size = Vector2(540, 0)
	box.add_child(_event_line)

	add_child(_event_card)

## The level this HUD belongs to, and the body the light is judged at.
func bind_level(level: Node, player_node: Node3D) -> void:
	_level_ref = level
	_player_ref = player_node
	_gauge.bind(level)
	_light01 = 1.0
	_attention = 1.0
	_hud_alpha = 1.0
	_dark_poll = 0.0
	_monster_near = false
	_low_time = false
	_apply_hud_alpha()

## Keep the HUD readable for a moment. Every reason to look at the screen goes
## through here.
func nudge_attention(seconds := ATTENTION_SECONDS) -> void:
	_attention = maxf(_attention, seconds)

## 0 (nothing on the HUD) .. 1 (fully there). Probe and screenshot hook.
func hud_alpha() -> float:
	return _hud_alpha

## The room's light as the HUD sees it. Probe hook.
func light_level() -> float:
	return _light01

func _apply_settings() -> void:
	fps_label.visible = Settings.show_fps
	flashlight_label.visible = Settings.show_hints
	if not Settings.subtitles:
		subtitle_panel.visible = false
		subtitle_label.text = ""
	if not Settings.show_hints:
		objective_label.text = ""
	subtitle_label.add_theme_font_size_override("font_size", Settings.subtitle_size)

## 1240 -> "$1,240". Every money figure on the HUD goes through this.
static func _money(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-$" if value < 0 else "$") + out

## Any key press is the player asking to see the screen again.
func _input(event: InputEvent) -> void:
	if not dark_fade:
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		nudge_attention()
	elif event is InputEventMouseButton and event.pressed:
		nudge_attention()

func _apply_hud_alpha() -> void:
	for child in get_children():
		if child is Control and not _own_alpha.has(child):
			(child as Control).modulate.a = _hud_alpha

func set_money(value: int) -> void:
	money_label.text = _money(value)

func set_quota(value: int) -> void:
	quota_label.text = "/ " + _money(value)

func set_difficulty(difficulty_name: String, adapted: bool) -> void:
	difficulty_chip.text = difficulty_name.to_upper()
	if adapted:
		difficulty_chip.text += "  ·  HELP ON"

## Shows a small "+$X delivered" pulse when the pad value goes up.
func on_pad_value_changed(value: int, note := "") -> void:
	if value > _last_pad_value:
		nudge_attention()
		delivery_popup.text = "+%s reached the pad" % _money(value - _last_pad_value)
		if note != "":
			delivery_popup.text += "   ·   " + note
		delivery_popup.modulate.a = 1.0
		delivery_timer = 1.8
	_last_pad_value = value

## Builds the crew panel: one three-line row per buddy. The scene owns the two
## name labels and the panel; everything around them is made here so the row can
## grow without a scene edit for every field.
func _build_crew_rows() -> void:
	if not _crew_rows.is_empty():
		return
	var panel: PanelContainer = $BuddyPanel
	# Two three-line rows need room; the panel grows upward, away from HP.
	panel.offset_top -= 64.0
	var box: VBoxContainer = $BuddyPanel/VBox
	box.add_theme_constant_override("separation", 5)
	for row in [["bolt", bolt_label, Color(0.45, 0.78, 1.0)],
			["rusty", rusty_label, Color(1.0, 0.72, 0.35)]]:
		var id := str(row[0])
		var label: Label = row[1]
		var tint: Color = row[2]

		var head := HBoxContainer.new()
		head.name = "%sHead" % id.capitalize()
		head.add_theme_constant_override("separation", 6)
		var pip := CrewPip.new()
		pip.name = "Pip"
		head.add_child(pip)
		label.get_parent().remove_child(label)
		head.add_child(label)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var meters := Label.new()
		meters.name = "Meters"
		meters.add_theme_font_size_override("font_size", 12)
		meters.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
		meters.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(meters)
		box.add_child(head)

		var why := Label.new()
		why.name = "Why"
		why.add_theme_font_size_override("font_size", 11)
		why.add_theme_color_override("font_color", Color(0.66, 0.72, 0.80))
		why.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(why)

		var line := HBoxContainer.new()
		line.name = "%sXP" % id.capitalize()
		line.add_theme_constant_override("separation", 6)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 5)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = 0.0
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.10)
		back.set_corner_radius_all(3)
		var fill := StyleBoxFlat.new()
		fill.bg_color = tint
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background", back)
		bar.add_theme_stylebox_override("fill", fill)
		line.add_child(bar)
		var count := Label.new()
		count.add_theme_font_size_override("font_size", 11)
		count.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.custom_minimum_size = Vector2(58, 0)
		count.text = ""
		line.add_child(count)
		box.add_child(line)

		_crew_rows[id] = {
			"pip": pip, "name": label, "meters": meters, "why": why,
			"bar": bar, "count": count, "tint": tint,
			"key": "follow", "relief": 0.0,
		}

## One crew row, from what the buddy says about himself. Everything here is
## already true on the body: nothing in this panel is invented for the HUD.
func set_crew_row(id: String, info: Dictionary) -> void:
	var row: Dictionary = _crew_rows.get(id, {})
	if row.is_empty():
		return
	var level := int(info.get("level", 0))
	var key := str(info.get("key", "follow"))
	var away := float(info.get("away", 0.0))
	var name_text := str(info.get("name", id.capitalize()))
	var line := name_text
	if level > 0:
		line += " · L%d" % level
	var energy := int(info.get("energy", -1))
	if energy >= 0:
		line += "  %d%%" % energy
	(row["name"] as Label).text = line

	var tone: Color = CREW_TONES.get(key, CREW_TONES["follow"])
	var pip: CrewPip = row["pip"]
	pip.set_state(str(CREW_SHAPES.get(key, "dot")), tone)

	# A buddy who just came back is worth a green beat: the crew getting one of
	# its own back should read as relief, not as a line quietly changing.
	if str(row["key"]) == "panic" and key != "panic":
		row["relief"] = 1.6
	row["key"] = key

	# The right-hand slot is one thing on every row: how far away the thing that
	# matters is. A countdown is the one case where the number is not a distance,
	# so it says so in words instead of borrowing the same column bare.
	var meters := float(info.get("meters", -1.0))
	var right := ""
	if key == "panic" and away > 0.0:
		right = "out %ds" % int(ceil(away))
	elif meters >= 0.0:
		right = "%d m" % int(round(meters))
	(row["meters"] as Label).text = right
	(row["meters"] as Label).add_theme_color_override("font_color", tone if key == "panic" else Color(0.74, 0.80, 0.88))

	var why: Label = row["why"]
	var detail := str(info.get("detail", ""))
	if key == "panic":
		detail = "out of the night - walk to him"
	why.text = detail
	why.add_theme_color_override("font_color", tone)

	# The bar under a row always means the same thing: this buddy's experience.
	# It used to turn into his current job whenever he had one, which made the
	# same pixels mean two things and left "24/60" sitting next to "catching up".
	var progress := Crew.xp_progress(int(info.get("xp", 0)))
	var bar: ProgressBar = row["bar"]
	var count: Label = row["count"]
	var span := int(progress["span"])
	if span <= 0:
		bar.max_value = 1.0
		bar.value = 1.0
		count.text = "MAX"
	else:
		bar.max_value = float(span)
		bar.value = float(int(progress["into"]))
		count.text = "%d/%d XP" % [int(progress["into"]), span]

## Older call shape, kept so nothing that still speaks it breaks: name, state
## word, warm (Rusty), energy, level, xp.
func set_buddy_status(name_text: String, status_text: String, warm: bool,
		energy_percent := -1, level := -1, xp := 0) -> void:
	var id := "rusty" if warm else "bolt"
	set_crew_row(id, {
		"name": name_text, "level": level, "xp": xp, "energy": energy_percent,
		"key": "follow", "detail": status_text, "meters": -1.0,
	})

## How many of the crew are actually on the floor tonight. The panel says it out
## loud when one of them is not: losing a buddy has to be visible, not a row that
## quietly stopped moving.
func set_crew_count(on_floor: int, total: int) -> void:
	var cap: Label = $BuddyPanel/VBox/CrewCap
	var text := "CREW  ·  %d/%d" % [on_floor, total]
	if on_floor < total:
		text = "CREW  ·  %d/%d ON THE FLOOR" % [on_floor, total]
	if cap.text == text:
		return
	cap.text = text
	cap.add_theme_color_override("font_color",
		Color(1.0, 0.55, 0.5) if on_floor < total else Color(0.62, 0.66, 0.72))

## Ages the green relief beat back to the row's own colour.
func _tick_crew_rows(delta: float) -> void:
	for id in _crew_rows:
		var row: Dictionary = _crew_rows[id]
		var relief := float(row.get("relief", 0.0))
		if relief <= 0.0:
			continue
		relief = maxf(relief - delta, 0.0)
		row["relief"] = relief
		var why: Label = row["why"]
		var tone: Color = CREW_TONES.get(str(row["key"]), CREW_TONES["follow"])
		why.add_theme_color_override("font_color", tone.lerp(CREW_RELIEF, relief / 1.6))

func set_energy(energy: float, max_energy: float) -> void:
	energy_bar.max_value = maxf(max_energy, 1.0)
	energy_bar.value = clampf(energy, 0.0, max_energy)
	energy_label.text = "%d / %d" % [int(round(energy)), int(round(max_energy))]
	energy_label.modulate = Color(1.0, 0.55, 0.5) if energy <= max_energy * 0.2 else Color(1, 1, 1)

## Energy feedback that stays long enough to read. Used for the hand-off
## result and for the reason a buddy refused.
func show_energy_note(text: String) -> void:
	energy_note.text = text
	energy_note.modulate.a = 1.0
	energy_note_timer = ENERGY_NOTE_TIME

## Short, non-blocking line for item / energy feedback.
func show_item(text: String) -> void:
	item_popup.text = text
	item_popup.modulate.a = 1.0
	item_timer = 1.8

func set_supplies(medkits: int, batteries: int) -> void:
	if medkits <= 0 and batteries <= 0:
		supplies_label.text = "NO SUPPLIES"
		return
	supplies_label.text = "[R]  MED KIT x%d   ·   BATTERY x%d" % [medkits, batteries]

func set_mic_active(active: bool) -> void:
	mic_chip.visible = active

func set_run_progress(value: int, quota: int) -> void:
	run_bar.max_value = maxf(float(quota), 1.0)
	run_bar.value = clampf(float(value), 0.0, run_bar.max_value)
	run_value.text = _money(value)
	if value >= quota:
		run_label.text = "READY TO EXTRACT"
		run_label.modulate = Color(0.396, 0.647, 0.549)
	else:
		run_label.text = "TO GO  %s" % _money(quota - value)
		run_label.modulate = Color(1, 1, 1)

func set_time(time: float) -> void:
	var total := int(ceil(time))
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]
	_low_time = total <= 60
	if total <= 30:
		timer_label.modulate = Color(0.725, 0.361, 0.275)
	elif total <= 60:
		timer_label.modulate = Color(0.878, 0.737, 0.486)
	else:
		timer_label.modulate = Color(1, 1, 1)

func set_pad_compass(player_node: Node3D, pad_pos: Vector3) -> void:
	if player_node == null:
		return
	var to_pad := pad_pos - player_node.global_position
	to_pad.y = 0.0
	var dist := to_pad.length()
	if dist < 3.0:
		pad_compass.text = "ON THE PAD"
		return
	var fwd := -player_node.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := player_node.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var dir := to_pad.normalized()
	var f_dot := fwd.dot(dir)
	var r_dot := right.dot(dir)
	var arrow := "↑"
	if absf(r_dot) > absf(f_dot) * 1.4:
		arrow = "→" if r_dot > 0.0 else "←"
	elif f_dot < -0.5:
		arrow = "↓"
	elif r_dot > 0.35:
		arrow = "↗"
	elif r_dot < -0.35:
		arrow = "↖"
	pad_compass.text = "PAD  %dm %s" % [int(round(dist)), arrow]

func set_hp(hp: float, max_hp: float) -> void:
	hp_bar.max_value = maxf(max_hp, 1.0)
	hp_bar.value = clampf(hp, 0.0, max_hp)
	hp_label.text = "%d / %d" % [maxi(int(ceil(hp)), 0), int(max_hp)]
	hp_label.modulate = Color(0.725, 0.361, 0.275) if hp <= max_hp * 0.3 else Color(1, 1, 1)

func trigger_damage_flash() -> void:
	flash_alpha = 0.42
	nudge_attention(3.4)

func set_respawn_countdown(seconds_left: float) -> void:
	if seconds_left > 0.05:
		respawn_panel.visible = true
		respawn_label.text = "REBOOTING  %.1fs" % seconds_left
	else:
		respawn_panel.visible = false

func set_flashlight(on: bool) -> void:
	flashlight_label.text = "[F] LIGHT %s   ·   [ESC] PAUSE" % ("ON" if on else "OFF")

func set_carry(text: String) -> void:
	carry_label.text = text
	carry_panel.visible = text != ""

func set_prompt(text: String) -> void:
	prompt_label.text = text

func set_hidden(is_hidden: bool) -> void:
	hidden_panel.visible = is_hidden
	if is_hidden:
		crouch_panel.visible = false

func set_crouched(is_crouching: bool) -> void:
	crouch_panel.visible = is_crouching and not hidden_panel.visible

func set_threat(active: int, total: int) -> void:
	threat_label.text = "%d / %d" % [active, total]
	if active >= 3:
		threat_label.modulate = Color(0.725, 0.361, 0.275)
	elif active >= 2:
		threat_label.modulate = Color(0.878, 0.737, 0.486)
	else:
		threat_label.modulate = Color(0.396, 0.647, 0.549)

func set_objective(text: String, seconds := 8.0) -> void:
	if not Settings.show_hints:
		objective_label.text = ""
		return
	objective_label.text = text
	objective_label.modulate.a = _hud_alpha
	objective_timer = seconds
	nudge_attention(seconds)

func show_subtitle(text: String) -> void:
	if not Settings.subtitles:
		return
	subtitle_label.text = text
	subtitle_panel.visible = true
	subtitle_timer = 4.0
	subtitle_panel.modulate.a = maxf(_hud_alpha, SUBTITLE_FLOOR)

func _process(delta: float) -> void:
	_tick_crew_rows(delta)
	_update_darkness(delta)
	if Settings.show_fps:
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()

	if flash_alpha > 0.0:
		flash_alpha = maxf(flash_alpha - delta * 1.4, 0.0)
		damage_flash.color.a = flash_alpha

	if subtitle_timer > 0.0:
		subtitle_timer -= delta
		# The line stays readable in the dark - a buddy talking to you is a voice,
		# not a panel - but at three quarters it is no longer the brightest thing
		# in a black room.
		subtitle_panel.modulate.a = minf(subtitle_timer / 0.6, 1.0) * maxf(_hud_alpha, SUBTITLE_FLOOR)
		if subtitle_timer <= 0.0:
			subtitle_label.text = ""
			subtitle_panel.visible = false

	if objective_timer > 0.0:
		objective_timer -= delta
		if objective_timer < 2.0:
			objective_label.modulate.a = maxf(objective_timer / 2.0, 0.0) * _hud_alpha
		if objective_timer <= 0.0:
			objective_label.text = ""

	if delivery_timer > 0.0:
		delivery_timer -= delta
		delivery_popup.modulate.a = clampf(delivery_timer / 0.6, 0.0, 1.0) * _hud_alpha
		if delivery_timer <= 0.0:
			delivery_popup.text = ""

	if item_timer > 0.0:
		item_timer -= delta
		item_popup.modulate.a = clampf(item_timer / 0.6, 0.0, 1.0) * _hud_alpha
		if item_timer <= 0.0:
			item_popup.text = ""

	if _event_card_time > 0.0 and _event_card != null and is_instance_valid(_event_card):
		_event_card_time -= delta
		_event_card.modulate.a = minf(_event_card.modulate.a + delta * 3.0, 1.0)
		if _event_card_time < 1.2:
			_event_card.modulate.a = clampf(_event_card_time / 1.2, 0.0, 1.0)
		_event_card.modulate.a *= _hud_alpha
		if _event_card_time <= 0.0:
			_event_card.visible = false

	if energy_note_timer > 0.0:
		energy_note_timer -= delta
		energy_note.modulate.a = clampf(energy_note_timer / 0.8, 0.0, 1.0) * _hud_alpha
		if energy_note_timer <= 0.0:
			energy_note.text = ""


## --- the dark ------------------------------------------------------------
## One poll of the room's light, then one smoothed step toward where the HUD
## should be. The attention clock is what keeps it up: it is wound by damage, a
## delivery, the last minute, a live night note, a subtitle and any key press.
func _update_darkness(delta: float) -> void:
	_attention = maxf(_attention - delta, 0.0)
	if not dark_fade:
		if not is_equal_approx(_hud_alpha, 1.0):
			_hud_alpha = 1.0
			_apply_hud_alpha()
		return
	if _level_ref == null or not is_instance_valid(_level_ref):
		return
	_dark_poll -= delta
	if _dark_poll <= 0.0:
		_dark_poll = 0.15
		_gauge.tick(0.15)
		var point := Vector3.ZERO
		if _player_ref != null and is_instance_valid(_player_ref):
			point = _player_ref.global_position + Vector3.UP * 1.5
		_light01 = _gauge.sample(point)
		_monster_near = _monster_pressing()
	var need := 0.0
	if _attention > 0.0 or _low_time or _monster_near:
		need = 1.0
	# A gap between "dark" and "lit" so a flickering lamp cannot blink the HUD.
	var lit := clampf((_light01 - DARK_AT) / maxf(LIT_AT - DARK_AT, 0.01), 0.0, 1.0)
	var visible_part := maxf(lit, need)
	var target := DARK_ALPHA + (1.0 - DARK_ALPHA) * pow(visible_part, 1.7)
	var rate := FADE_IN_RATE if target > _hud_alpha else FADE_OUT_RATE
	var next := move_toward(_hud_alpha, target, rate * delta)
	if not is_equal_approx(next, _hud_alpha):
		_hud_alpha = next
		_apply_hud_alpha()

## Is anything actually pressing on the player? Close enough to touch, or far
## enough to be hunting. Parked monsters are off the map and switched off, so
## they are skipped: they are not in the building yet.
func _monster_pressing() -> bool:
	if _player_ref == null or not is_instance_valid(_player_ref):
		return false
	for node in get_tree().get_nodes_in_group("monster"):
		if node == null or not is_instance_valid(node):
			continue
		if (node as Node).process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if not (node as Node3D).is_visible_in_tree():
			continue
		var d: float = _player_ref.global_position.distance_to((node as Node3D).global_position)
		if d <= MONSTER_NEAR:
			return true
		var voice = node.get("voice")
		if voice != null and d <= MONSTER_HUNTING and float(voice.interest_level()) >= 0.5:
			return true
	return false

## Probe hook: the distance to the closest monster that is really in the room.
func nearest_monster_distance() -> float:
	if _player_ref == null or not is_instance_valid(_player_ref):
		return 999.0
	var nearest := 999.0
	for node in get_tree().get_nodes_in_group("monster"):
		if node == null or not is_instance_valid(node):
			continue
		if (node as Node).process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if not (node as Node3D).is_visible_in_tree():
			continue
		nearest = minf(nearest, _player_ref.global_position.distance_to((node as Node3D).global_position))
	return nearest
