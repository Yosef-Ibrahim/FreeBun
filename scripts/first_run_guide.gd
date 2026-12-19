extends CanvasLayer

## The first night's teaching, one hint at a time, at the moment each thing first
## matters.
##
## Rules this file exists to keep:
##   * a hint is said once in the life of a profile and never again (`[guide]` in
##     the save, through `OnboardingState`);
##   * nothing here pauses the game or takes the mouse - the card is a sheet of
##     paper at the bottom of the screen and every input still reaches the player;
##   * one action ends the whole thing: TAB marks every remaining hint as said;
##   * it never fires in endless mode, and it never fires for a save that has
##     already played (that save arrives with every beat marked seen).
##
## It reads the run through its host (`game_manager`): position against the pad,
## the clock, what the player is holding, what the monsters are doing. It owns no
## gameplay state and never moves anything.

signal beat_fired(id: String)
signal dismissed_all

const CARD_SECONDS := 11.0
const MIN_GAP := 4.0

var host
var _active := false
var _showing := ""
var _show_time := 0.0
var _gap := 0.0
var _run_time := 0.0
var _was_running := false
var _talked := false
var _flash_used := false

@onready var card: PanelContainer = $Card
@onready var kicker: Label = $Card/Margin/VBox/Kicker
@onready var hint_key: Label = $Card/Margin/VBox/Dismiss
@onready var ar: Label = $Card/Margin/VBox/Ar
@onready var en: Label = $Card/Margin/VBox/En

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	card.visible = false
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style()

func _style() -> void:
	ar.add_theme_font_override("font", IntroStyle.arabic(IntroStyle.WEIGHT_BODY))
	ar.add_theme_font_size_override("font_size", 19)
	ar.text_direction = Control.TEXT_DIRECTION_RTL
	ar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ar.add_theme_constant_override("line_spacing", 8)
	ar.add_theme_color_override("font_color", UITheme.BONE)
	en.add_theme_font_size_override("font_size", 13)
	en.add_theme_color_override("font_color", Color(UITheme.MUTED.r, UITheme.MUTED.g, UITheme.MUTED.b, 0.95))
	kicker.add_theme_color_override("font_color", UITheme.BRASS)
	hint_key.add_theme_color_override("font_color", Color(UITheme.DIM.r, UITheme.DIM.g, UITheme.DIM.b, 0.9))

func setup(manager) -> void:
	host = manager

## Called once when a run starts. A beat that was already said, or a run the
## guide has no business in, leaves the guide silent for the whole run.
func begin_run() -> void:
	_run_time = 0.0
	_was_running = true
	_showing = ""
	_show_time = 0.0
	_gap = 0.0
	card.visible = false
	_active = _allowed()

func is_active() -> bool:
	return _active

func _allowed() -> bool:
	if host == null or not is_instance_valid(host):
		return false
	if bool(host.get("endless_mode")):
		return false
	if not Settings.show_hints:
		return false
	return not OnboardingState.guide_done()

func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	# A paused game keeps the card where it is: pausing is the player's, not ours.
	if get_tree().paused:
		return
	_watch_player()
	_gap = maxf(_gap - delta, 0.0)
	if _active:
		_tick_guide(delta)
	if _showing != "":
		_show_time += delta
		card.modulate.a = minf(card.modulate.a + delta * 4.0, 1.0)
		if _show_time >= CARD_SECONDS:
			_hide()

func _watch_player() -> void:
	var player = host.get("player")
	if player == null or not is_instance_valid(player):
		return
	if player.has_signal("talked") and not player.talked.is_connected(_on_player_talked):
		player.talked.connect(_on_player_talked)
	if player.has_signal("flashlight_changed") and not player.flashlight_changed.is_connected(_on_flashlight_changed):
		player.flashlight_changed.connect(_on_flashlight_changed)

func _on_player_talked() -> void:
	_talked = true

func _on_flashlight_changed(_enabled: bool) -> void:
	# Turning it off counts too: the lesson is the toggle, not the lamp.
	_flash_used = true

func _tick_guide(delta: float) -> void:
	var running: bool = bool(host.get("running"))
	if running and not _was_running:
		_was_running = true
		_run_time = 0.0
	if running:
		_run_time += delta
	# Tonight's twist is said first, on its own card, before the first lesson:
	# two cards fighting for the top of the screen is not teaching.
	if host.hud != null and host.hud.has_method("night_card_busy") and host.hud.night_card_busy():
		return
	if _showing != "" or _gap > 0.0:
		return
	if running and not bool(host.get("endless_mode")):
		for id in OnboardingState.BEAT_IDS:
			if id == "return" or OnboardingState.saw_beat(id):
				continue
			if _condition(id):
				_say(id)
				return
		# The hall and the board are the reason to come back, so they are taught
		# on the first night that starts after the player has finished one: the
		# run summary already showed them what they walked away with.
		if not OnboardingState.saw_beat("return") and _run_time > 3.0 \
				and int(host.get("run_stats").get("runs", 0)) >= 1:
			_say("return")

## The moment each thing first matters, in the player's own state.
func _condition(id: String) -> bool:
	var player = host.get("player")
	var zone = host.get("zone")
	if player == null or zone == null or not is_instance_valid(player):
		return false
	match id:
		"pad":
			var far: float = player.global_position.distance_to(zone.global_position)
			return far < 17.0 or _run_time > 100.0
		"clock":
			return float(host.get("time_left")) <= 120.0 and _run_time > 20.0
		"light":
			return _flash_used or _run_time > 80.0
		"weight":
			var grabber = player.get("grabber")
			if grabber == null:
				return false
			return grabber.get("held") != null or grabber.get("towing_cart") != null
		"buddies":
			# The first delivery, a moment after the run has actually started.
			return _run_time > 5.0 and int(zone.get_loot_count()) > 0
		"noise":
			if _talked:
				return true
			# The room settling at the start of a night is not a lesson; a monster
			# that has actually turned toward a noise is.
			if _run_time < 12.0:
				return false
			var monsters: Array = host.get("monsters")
			for m in monsters:
				if not is_instance_valid(m) or not m.visible:
					continue
				if m.has_method("is_chasing") and m.is_chasing():
					return true
				# A monster walking to a noise it just heard is the lesson itself.
				var listening = m.get("investigate_timer")
				if listening != null and float(listening) > 0.0:
					return true
			return false
	return false

func _say(id: String) -> void:
	var row := GuideBeats.def(id)
	if row.is_empty():
		return
	OnboardingState.mark_beat(id)
	kicker.text = str(row["kicker"])
	ar.text = str(row["ar"])
	en.text = str(row["en"])
	card.visible = true
	card.modulate.a = 0.0
	_showing = id
	_show_time = 0.0
	Sfx.play("ui_open", 1.0, -14.0)
	beat_fired.emit(id)

func _hide() -> void:
	_showing = ""
	card.visible = false
	_gap = MIN_GAP
	if OnboardingState.guide_done():
		_active = false
		_retire_line_tutorial()

## The three-step objective line is what this replaced; keep it retired.
func _retire_line_tutorial() -> void:
	Settings.tutorial_seen = true
	Settings.save()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			dismiss()

## One action, and every hint that has not been said is retired for good.
func dismiss() -> void:
	OnboardingState.dismiss_all()
	_active = false
	_showing = ""
	card.visible = false
	_retire_line_tutorial()
	dismissed_all.emit()

## The probe's entry point: say a beat now, exactly as the night would.
func force(id: String) -> void:
	_say(id)

func showing() -> String:
	return _showing
