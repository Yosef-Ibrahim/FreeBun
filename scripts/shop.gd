extends CanvasLayer

signal purchase_requested(id: String)
signal start_requested
signal back_requested

var money := 0
var upgrade_levels: Dictionary = {}
var rows: Dictionary = {}

@onready var wallet_label: Label = $Panel/VBox/Wallet
@onready var items_box: VBoxContainer = $Panel/VBox/Scroll/Items
@onready var back_button: Button = $Panel/VBox/Buttons/Back
@onready var start_button: Button = $Panel/VBox/Buttons/Start

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.apply_to($Panel)
	back_button.pressed.connect(_on_back_pressed)
	start_button.pressed.connect(_on_start_pressed)
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()

func open(wallet: int, levels: Dictionary, start_text := "Start Next Run") -> void:
	money = wallet
	upgrade_levels = levels
	start_button.text = start_text
	for id in Upgrades.DEFS:
		_build_row(id)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _build_row(id: String) -> void:
	if rows.has(id):
		return
	var def: Dictionary = Upgrades.DEFS[id]

	var row := HBoxContainer.new()
	row.theme_type_variation = "InstrumentRow"

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.theme_type_variation = "InstrumentCompactStack"

	var title := Label.new()
	title.text = str(def["name"])
	title.theme_type_variation = "InstrumentValue"
	info.add_child(title)

	var desc := Label.new()
	desc.text = str(def["desc"])
	desc.theme_type_variation = "InstrumentNotice"
	info.add_child(desc)

	var effects := Label.new()
	effects.theme_type_variation = "InstrumentTeal"
	info.add_child(effects)
	row.add_child(info)

	var level_label := Label.new()
	level_label.custom_minimum_size = Vector2(110, 0)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.theme_type_variation = "InstrumentBody"
	row.add_child(level_label)

	var buy_button := Button.new()
	buy_button.custom_minimum_size = Vector2(170, 46)
	buy_button.theme_type_variation = "InstrumentButton"
	buy_button.pressed.connect(_on_buy_pressed.bind(id))
	row.add_child(buy_button)

	items_box.add_child(row)
	rows[id] = {"level": level_label, "buy": buy_button, "effects": effects}

func _refresh() -> void:
	wallet_label.text = "Wallet  $%d" % money
	for id in rows:
		var level: int = int(upgrade_levels.get(id, 0))
		var def: Dictionary = Upgrades.DEFS[id]
		var max_level: int = int(def["max_level"])
		var row: Dictionary = rows[id]
		var level_label: Label = row["level"]
		var buy_button: Button = row["buy"]
		var effects_label: Label = row["effects"]
		level_label.text = "Lv %d / %d" % [level, max_level]
		var owned := Upgrades.effect_text(id, level)
		if level >= max_level:
			effects_label.text = "Permanent · maxed: %s" % owned
			buy_button.text = "MAXED"
			buy_button.disabled = true
		else:
			var cost := Upgrades.cost_for(id, level)
			var next := Upgrades.effect_text(id, level + 1)
			effects_label.text = "Permanent · now: %s  →  next: %s" % [owned, next]
			buy_button.text = ("Buy  $%d" % cost) if money >= cost else ("Need $%d" % (cost - money))
			buy_button.disabled = money < cost

func _on_buy_pressed(id: String) -> void:
	purchase_requested.emit(id)

func _on_back_pressed() -> void:
	Sfx.play("menu", 0.95, -10.0)
	back_requested.emit()

func _on_start_pressed() -> void:
	Sfx.play("menu", 1.1, -8.0)
	start_requested.emit()
