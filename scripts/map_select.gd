extends CanvasLayer

## Map picker. Shows one card per level and lets the player load any map
## from MainMenu, PauseMenu (anytime), or RunEnd.

signal map_chosen(index: int)
signal back_requested

var current_index := 0

@onready var grid: GridContainer = $Panel/VBox/Grid
@onready var hint: Label = $Panel/VBox/Hint
@onready var back_button: Button = $Panel/VBox/Buttons/Back

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	back_button.pressed.connect(_on_back_pressed)
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func open(level_index: int) -> void:
	current_index = level_index
	_rebuild()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _rebuild() -> void:
	for child in grid.get_children():
		child.queue_free()
	for i in Levels.count():
		grid.add_child(_make_card(i))

func _make_card(index: int) -> Button:
	var def: Dictionary = Levels.def_at(index)
	var color: Color = def["color"]
	var card := Button.new()
	card.custom_minimum_size = Vector2(330, 128)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.text = "%s%s\n%s\n%d loot  ·  %d monsters  ·  %s" % [
		"▶  " if index == current_index else "     ",
		str(def["name"]), str(def["tagline"]),
		int(def["loot"]), int(def["monsters"]), str(def["difficulty"]),
	]
	card.add_theme_font_size_override("font_size", 16)
	card.add_theme_color_override("font_color", Color(0.96, 0.96, 1.0))
	card.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	card.add_theme_stylebox_override("normal", _card_style(color, false, index == current_index))
	card.add_theme_stylebox_override("hover", _card_style(color, true, index == current_index))
	card.add_theme_stylebox_override("pressed", _card_style(color, true, true))
	card.pressed.connect(_on_card_pressed.bind(index))
	return card

func _card_style(color: Color, hover: bool, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.78 if not hover else 0.62)
	style.border_width_left = 6 if selected else 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = color if selected else color.darkened(0.35)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _on_card_pressed(index: int) -> void:
	Sfx.play("menu", 1.1, -8.0)
	current_index = index
	_rebuild()
	map_chosen.emit(index)

func _on_back_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	back_requested.emit()
