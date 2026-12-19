extends CanvasLayer

## Between-run preparation hub: supplies, buddy chat, map/difficulty and a clear
## start button. Every number shown comes from the saved game state.

signal buy_requested(id: String)
signal start_requested
signal maps_requested
signal upgrades_requested
signal settings_requested
signal chat_requested(buddy_index: int)
signal back_requested

@onready var status_label: Label = $Panel/VBox/Status
@onready var cards_box: VBoxContainer = $Panel/VBox/Scroll/Cards
@onready var bolt_talk: Button = $Panel/VBox/BuddyRow/BoltTalk
@onready var rusty_talk: Button = $Panel/VBox/BuddyRow/RustyTalk
@onready var back_button: Button = $Panel/VBox/Buttons/Back
@onready var settings_button: Button = $Panel/VBox/Buttons/Settings
@onready var upgrades_button: Button = $Panel/VBox/Buttons/Upgrades
@onready var maps_button: Button = $Panel/VBox/Buttons/Maps
@onready var start_button: Button = $Panel/VBox/Buttons/Start

var _rows: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	back_button.pressed.connect(_on_back)
	settings_button.pressed.connect(_on_settings)
	upgrades_button.pressed.connect(_on_upgrades)
	maps_button.pressed.connect(_on_maps)
	start_button.pressed.connect(_on_start)
	bolt_talk.pressed.connect(func() -> void: _on_chat(0))
	rusty_talk.pressed.connect(func() -> void: _on_chat(1))

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_back()

## `state`: wallet, inventory, hp, max_hp, energy, max_energy, map, difficulty,
## quota, buddies ([{name, energy, status}]).
func open(state: Dictionary) -> void:
	_build_rows()
	refresh(state)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	start_button.grab_focus()

func refresh(state: Dictionary) -> void:
	status_label.text = "%s   ·   %s\nWallet $%d   ·   HP %d/%d   ·   Energy %d/%d   ·   Quota $%d" % [
		str(state.get("map", "The Storage")), str(state.get("difficulty", "Standard")),
		int(state.get("wallet", 0)), int(state.get("hp", 100)), int(state.get("max_hp", 100)),
		int(state.get("energy", 100)), int(state.get("max_energy", 100)), int(state.get("quota", 100)),
	]
	var inventory: Dictionary = state.get("inventory", {})
	for id in _rows:
		var row: Dictionary = _rows[id]
		var owned := int(inventory.get(id, 0))
		var max_stack := Supplies.max_stack(id)
		var label: Label = row["owned"]
		label.text = "Owned %d / %d" % [owned, max_stack]
		var buy: Button = row["buy"]
		var price := Supplies.price_of(id)
		if owned >= max_stack:
			buy.text = "STACK FULL"
			buy.disabled = true
		elif int(state.get("wallet", 0)) < price:
			buy.text = "Need $%d" % (price - int(state.get("wallet", 0)))
			buy.disabled = true
		else:
			buy.text = "Buy  $%d" % price
			buy.disabled = false
	var perks: Array = state.get("perks", [])
	if not perks.is_empty():
		status_label.text += "\nNight rewards  ·  %d/%d   ·   %s" % [
			int(state.get("unlocks", 0)), int(state.get("unlock_total", 0)),
			str(perks[0])]
	var buddies: Array = state.get("buddies", [])
	if buddies.size() >= 1:
		bolt_talk.text = "Talk to Bolt   ·   %s   (%d%%)" % [str(buddies[0].get("status", "idle")), int(buddies[0].get("energy", 100))]
	if buddies.size() >= 2:
		rusty_talk.text = "Talk to Rusty   ·   %s   (%d%%)" % [str(buddies[1].get("status", "idle")), int(buddies[1].get("energy", 100))]

func _build_rows() -> void:
	if not _rows.is_empty():
		return
	var station_titles := {
		"infirmary": "INFIRMARY  ·  health and armour",
		"charging": "CHARGING BAY  ·  energy",
		"prep": "PREP  ·  next-run bonuses",
		"buddies": "BUDDY CORNER  ·  team support",
	}
	var order := ["infirmary", "charging", "prep", "buddies"]
	for station in order:
		var header := Label.new()
		header.text = str(station_titles.get(station, station.to_upper()))
		header.add_theme_font_size_override("font_size", 12)
		header.add_theme_color_override("font_color", Color(0.55, 0.64, 0.76))
		cards_box.add_child(header)
		for id in Supplies.DEFS:
			if str(Supplies.def(id).get("station", "")) == station:
				cards_box.add_child(_make_row(id))

func _make_row(id: String) -> Control:
	var def: Dictionary = Supplies.def(id)
	var panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)

	var title := Label.new()
	title.text = str(def.get("name", id))
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(1.0, 0.89, 0.6))
	info.add_child(title)

	var effect := Label.new()
	effect.text = str(def.get("effect", ""))
	effect.add_theme_font_size_override("font_size", 13)
	effect.add_theme_color_override("font_color", Color(0.68, 0.82, 0.75))
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(effect)

	var owned := Label.new()
	owned.custom_minimum_size = Vector2(120, 0)
	owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	owned.add_theme_font_size_override("font_size", 15)
	owned.add_theme_color_override("font_color", Color(0.78, 0.83, 0.9))
	row.add_child(owned)

	var buy := Button.new()
	buy.custom_minimum_size = Vector2(150, 46)
	buy.add_theme_font_size_override("font_size", 17)
	buy.pressed.connect(func() -> void:
		Sfx.play("ui_click", 1.05, -10.0)
		buy_requested.emit(id)
	)
	row.add_child(buy)

	_rows[id] = {"owned": owned, "buy": buy}
	return panel

func _on_back() -> void:
	Sfx.play("ui_click", 0.95, -10.0)
	visible = false
	back_requested.emit()

func _on_settings() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	settings_requested.emit()

func _on_upgrades() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	upgrades_requested.emit()

func _on_maps() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	maps_requested.emit()

func _on_start() -> void:
	Sfx.play("ui_click", 1.1, -8.0)
	start_requested.emit()

func _on_chat(index: int) -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	chat_requested.emit(index)
