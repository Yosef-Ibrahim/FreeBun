extends CanvasLayer

## The opening: the story as a film, played once and then never again.
##
## It runs on the first launch of a profile, before anything else, and it ends
## in one place only: the title menu. Enter, Space, Esc or a click ends it
## early, and every one of them lands on the same menu - there is no route back
## into the film from anywhere in the game.
##
## Nothing here asks the player to read. The film carries the story; the only
## words on screen are the one-line skip hint, and it leaves after a few
## seconds so it is never sitting on top of the shot.

signal finished

const FILM := preload("res://assets/video/opening.ogv")
const HINT_SECONDS := 6.0

var _closed := false
var _time := 0.0

@onready var film: VideoStreamPlayer = $Film
@onready var hint: Label = $Hint

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hint.add_theme_color_override("font_color", Color(UITheme.DIM.r, UITheme.DIM.g, UITheme.DIM.b, 0.9))
	hint.add_theme_font_size_override("font_size", 13)
	hint.modulate.a = 0.0
	film.stream = FILM
	film.volume_db = -4.0
	film.finished.connect(_close)
	film.play()

## The film's own clock, not a tween: it keeps running while the menu tree is
## paused, and it is the only thing that decides when this is over.
func _process(delta: float) -> void:
	if _closed:
		return
	_time += delta
	var target := 0.8 if _time < HINT_SECONDS else 0.0
	hint.modulate.a = move_toward(hint.modulate.a, target, delta * 2.5)
	# A stream that cannot play (a headless run, a missing file) must not hold
	# the game on a black screen: it ends itself like a finished film.
	if _time > 0.6 and not film.is_playing():
		_close()

func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	var skip := event.is_action_pressed("pause")
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			skip = true
	if event is InputEventMouseButton and event.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_close()

func is_playing() -> bool:
	return not _closed and film != null and film.is_playing()

func position_seconds() -> float:
	return float(film.stream_position) if film != null else 0.0

func _close() -> void:
	if _closed:
		return
	_closed = true
	if film != null:
		film.stop()
	finished.emit()
	queue_free()
