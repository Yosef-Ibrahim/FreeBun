extends CanvasLayer

## The opening story: why anyone is in this building.
##
## Six cards, two Arabic lines each with one English line under them. It plays
## on every launch - after the engine's own splash, before the game - and it is
## replayable from the main menu. It runs over the live menu camera (the real
## level, the real dim light) and closes on the hall, so the last card hands the
## player the game instead of dropping them into a menu with no reason to press
## anything.
##
## Skipping is one key, from the first frame: Esc closes the whole story and goes
## wherever it was going to end up anyway - into the run on a launch, back to the
## menu on a replay. The button says so, so nobody has to guess.
##
## Nothing here builds at scene load: the node is only instantiated when the
## story is actually about to play, and it advances on a timer driven by
## `_process` (not a Tween) so it keeps running while the menu tree is paused.

signal finished(start_run: bool)

## One card, six cards: 39 s if nobody touches anything, well under a minute.
const CARD_SECONDS := 6.5

const CARDS := [
	{
		"kicker": "THE BUILDING",
		"ar1": "المبنى ده مش بتاعك. اتبنى قبل ما تتولد، وفيه حاجة ساكنة جواه من ساعتها.",
		"ar2": "إحنا بناخد منه، وهو بياخد مننا.",
		"en": "This building is not yours. It was here before you were born, and something has lived in it since. We take from it. It takes from us.",
		"sfx": "sting_start",
		"tint": Color(0.016, 0.02, 0.024),
	},
	{
		"kicker": "THE SCALE",
		"ar1": "البساط الأخضر ميزان، مش باب نجاة.",
		"ar2": "اللي تحطه عليه بيتوزن، والبيت بياخد نصيبه. تطلع الليلة ناقص، ياخد الفرق منك.",
		"en": "The green pad is a scale, not a way out. What you put on it gets weighed, and the house takes its share. Come up short and it takes the difference out of you.",
		"sfx": "heart_1",
		"tint": Color(0.02, 0.019, 0.024),
	},
	{
		"kicker": "THE CLOCK",
		"ar1": "الساعة مش بتعد الوقت، بتعد فرصك.",
		"ar2": "لما تخلص، الأبواب بتقفل. اللي يفضل جوّه مبيطلعش.",
		"en": "The clock is not counting time, it is counting your chances. When it runs out the doors close, and whoever is still inside does not come out.",
		"sfx": "sting_final_minute",
		"tint": Color(0.028, 0.018, 0.018),
	},
	{
		"kicker": "THE BUDDIES",
		"ar1": "بولت ورستي طين زيك. سبقوك المكان ده، وعارفينه أكتر منك.",
		"ar2": "بيشيلوا معاك، وبيسمعوا أحسن منك. خليهم قريب، ولو خفت خلّيهم يستنّوا.",
		"en": "Bolt and Rusty are clay, like you. They were here before you and they know it better. They carry with you and they hear better than you. Keep them close, and when you are scared tell them to hold.",
		"sfx": "boing",
		"tint": Color(0.02, 0.022, 0.022),
	},
	{
		"kicker": "WHAT LIVES HERE",
		"ar1": "فيه اللي بيشوفك، وفيه اللي بيسمعك، وفيه اللي بياخد اللي تسيبه على الأرض.",
		"ar2": "متجري. اختفي، واسكت.",
		"en": "One of them sees you. One of them hears you. One takes whatever you leave on the floor. Do not run. Hide, and be quiet.",
		"sfx": "growl_1",
		"tint": Color(0.032, 0.016, 0.016),
	},
	{
		"kicker": "THE HALL",
		"ar1": "كل حاجة تطلّعها من هنا ليها رف في الردهة، وعليه اسم الليلة واسمك.",
		"ar2": "البيت بياخد اللي بتجيبه... وبيفتكر إنك جبته. ابدأ.",
		"en": "Everything you carry out gets a shelf in the hall, with the night's name and yours on it. The house keeps what you bring, and it remembers that you brought it. Go.",
		"sfx": "sting_success",
		"tint": Color(0.014, 0.026, 0.022),
	},
]

## The first launch hands the game over on the last card; a replay goes back to
## the menu the player came from.
var start_on_finish := true
var card_index := -1
var _time := 0.0
var _closed := false
var _fade := 0.0

@onready var card: PanelContainer = $Center/Card
@onready var overlay: ColorRect = $Overlay
@onready var kicker: Label = $Center/Card/Margin/VBox/Top/Kicker
@onready var counter: Label = $Center/Card/Margin/VBox/Top/Counter
@onready var ar1: Label = $Center/Card/Margin/VBox/Ar1
@onready var ar2: Label = $Center/Card/Margin/VBox/Ar2
@onready var en: Label = $Center/Card/Margin/VBox/En
@onready var progress: ProgressBar = $Center/Card/Margin/VBox/Progress
@onready var skip_button: Button = $Center/Card/Margin/VBox/Buttons/Skip
@onready var next_button: Button = $Center/Card/Margin/VBox/Buttons/Next

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_style()
	skip_button.pressed.connect(_on_skip_pressed)
	next_button.pressed.connect(_on_next_pressed)
	show_card(0)

## Typography is set here, not in the scene, so the Arabic face and its weight
## stay in one place with the rest of the intro's look.
func _style() -> void:
	for pair in [[ar1, 34, IntroStyle.WEIGHT_STRONG], [ar2, 26, IntroStyle.WEIGHT_BODY]]:
		var label: Label = pair[0]
		label.add_theme_font_override("font", IntroStyle.arabic(int(pair[2])))
		label.add_theme_font_size_override("font_size", int(pair[1]))
		label.text_direction = Control.TEXT_DIRECTION_RTL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", 10)
		label.add_theme_color_override("font_color",
			UITheme.BONE if pair[0] == ar1 else Color(UITheme.BONE.r, UITheme.BONE.g, UITheme.BONE.b, 0.82))
	kicker.add_theme_color_override("font_color", UITheme.BRASS)
	en.add_theme_color_override("font_color", Color(UITheme.MUTED.r, UITheme.MUTED.g, UITheme.MUTED.b, 0.95))
	en.add_theme_font_size_override("font_size", 15)
	card.modulate.a = 0.0

func card_count() -> int:
	return CARDS.size()

func current() -> Dictionary:
	if card_index < 0 or card_index >= CARDS.size():
		return {}
	return CARDS[card_index]

func show_card(index: int) -> void:
	card_index = clampi(index, 0, CARDS.size() - 1)
	var data: Dictionary = CARDS[card_index]
	kicker.text = str(data["kicker"])
	counter.text = "%d / %d" % [card_index + 1, CARDS.size()]
	ar1.text = str(data["ar1"])
	ar2.text = str(data["ar2"])
	en.text = str(data["en"])
	var last := card_index == CARDS.size() - 1
	next_button.text = "ابدأ الليلة · Start the night" if last else "التالي · Next"
	progress.value = 0.0
	# The room's light changes with the card: cold for the building, red for what
	# lives in it, the pad's own green for the hall it closes on.
	var tint: Color = data.get("tint", Color(0.016, 0.02, 0.024))
	overlay.color = Color(tint.r, tint.g, tint.b, 0.86)
	_time = 0.0
	_fade = 0.0
	if not Settings.reduced_motion:
		Sfx.play(str(data["sfx"]), 1.0, -11.0)

## The probe and the menu's replay button both step the story with this.
func next_card() -> void:
	if _closed:
		return
	if card_index >= CARDS.size() - 1:
		close(start_on_finish)
	else:
		show_card(card_index + 1)

func close(start_run: bool) -> void:
	if _closed:
		return
	_closed = true
	finished.emit(start_run)
	queue_free()

func _process(delta: float) -> void:
	if _closed:
		return
	_time += delta
	_fade = minf(_fade + delta * 5.0, 1.0)
	card.modulate.a = _fade
	progress.value = clampf(_time / CARD_SECONDS, 0.0, 1.0) * 100.0
	if _time >= CARD_SECONDS:
		next_card()

func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("pause"):
		# One key, from the first frame: the whole story, straight to where it
		# was always going to end.
		get_viewport().set_input_as_handled()
		close(start_on_finish)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			next_card()

func _on_next_pressed() -> void:
	Sfx.play("ui_click", 1.05, -10.0)
	next_card()

func _on_skip_pressed() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	close(start_on_finish)
