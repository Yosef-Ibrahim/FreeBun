extends CanvasLayer

## Between-run preparation hub: supplies, buddy chat, map/difficulty and a clear
## start button. Every number shown comes from the saved game state.

signal buy_requested(id: String)
signal start_requested
signal maps_requested
signal upgrades_requested
signal museum_requested
signal contracts_requested
signal endless_requested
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
@onready var museum_button: Button = $Panel/VBox/Buttons2/Museum
@onready var contracts_button: Button = $Panel/VBox/Buttons2/Contracts
@onready var endless_button: Button = $Panel/VBox/Buttons2/Endless
@onready var start_button: Button = $Panel/VBox/Buttons2/Start

var _rows: Dictionary = {}
## The crew strip: a small lit 3D portrait of each buddy at his earned level,
## built the first time the hub opens and re-dressed when a level changes.
var _crew_strip: HBoxContainer
var _portraits: Dictionary = {}
var _crew_built := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	back_button.pressed.connect(_on_back)
	settings_button.pressed.connect(_on_settings)
	upgrades_button.pressed.connect(_on_upgrades)
	maps_button.pressed.connect(_on_maps)
	museum_button.pressed.connect(_on_museum)
	contracts_button.pressed.connect(_on_contracts)
	endless_button.pressed.connect(_on_endless)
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
	endless_button.text = Endless.entry_text()
	_build_rows()
	_build_crew_strip()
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
	_refresh_crew(state)
	var buddies: Array = state.get("buddies", [])
	if buddies.size() >= 1:
		bolt_talk.text = "Talk to Bolt   ·   %s   (%d%%)" % [str(buddies[0].get("status", "idle")), int(buddies[0].get("energy", 100))]
	if buddies.size() >= 2:
		rusty_talk.text = "Talk to Rusty   ·   %s   (%d%%)" % [str(buddies[1].get("status", "idle")), int(buddies[1].get("energy", 100))]

## ---------------------------------------------------------------- crew strip

## One card per buddy, right above the buttons: a lit 3D portrait at his earned
## level, what that level gives him, and his own Talk button. The body in the
## frame is the same rig the run uses, dressed by the same ClayKit call, so a
## level that changes his gear in a run changes it here too.
func _build_crew_strip() -> void:
	if _crew_built:
		return
	_crew_built = true
	_crew_strip = HBoxContainer.new()
	_crew_strip.name = "CrewStrip"
	_crew_strip.add_theme_constant_override("separation", 12)
	_crew_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	var box: VBoxContainer = $Panel/VBox
	box.add_child(_crew_strip)
	box.move_child(_crew_strip, mini(bolt_talk.get_parent().get_index(), box.get_child_count() - 1))
	# The talk buttons move into the cards, so the row that held them goes away
	# and the supply list keeps its room.
	var talk_row: Control = bolt_talk.get_parent()
	_crew_strip.add_child(_build_portrait("bolt", bolt_talk))
	_crew_strip.add_child(_build_portrait("rusty", rusty_talk))
	talk_row.visible = false

func _build_portrait(id: String, talk: Button) -> Control:
	var rusty := id == "rusty"
	var base := Color(0.92, 0.55, 0.16) if rusty else Color(0.25, 0.55, 0.95)
	var card := PanelContainer.new()
	card.name = "%sPortrait" % id.capitalize()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.85)
	style.border_color = Color(1.0, 0.82, 0.36, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var viewport := SubViewport.new()
	viewport.name = "%sViewport" % id.capitalize()
	viewport.size = Vector2i(132, 150)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)

	var world := Node3D.new()
	world.name = "Stage"
	viewport.add_child(world)

	var pedestal := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.50
	disc.bottom_radius = 0.56
	disc.height = 0.10
	disc.radial_segments = 24
	pedestal.mesh = disc
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.16, 0.17, 0.20)
	stone.roughness = 0.9
	pedestal.material_override = stone
	pedestal.position = Vector3(0, 0.05, 0)
	world.add_child(pedestal)

	var mesh := MeshInstance3D.new()
	mesh.name = "Body"
	mesh.position = Vector3(0, 0.9, 0)
	# The rig faces -Z; the camera looks down -Z, so turn him to face us.
	mesh.rotation.y = PI
	world.add_child(mesh)
	var rig := ClayKit.build_buddy(mesh, rusty, base)
	var gear := ClayKit.dress_buddy(mesh, rig, 1, rusty, base)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.92, 0.80)
	key.rotation = Vector3(-0.5, 0.7, 0)
	world.add_child(key)
	var fill := OmniLight3D.new()
	fill.light_energy = 1.8
	fill.omni_range = 4.0
	fill.light_color = Color(0.72, 0.86, 1.0)
	fill.position = Vector3(-0.9, 1.7, 1.1)
	world.add_child(fill)
	var rim := OmniLight3D.new()
	rim.light_energy = 1.2
	rim.omni_range = 3.5
	rim.light_color = Color(1.0, 0.78, 0.42)
	rim.position = Vector3(0.8, 1.2, -1.0)
	world.add_child(rim)

	var camera := Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.22, 2.05), Vector3(0.0, 0.98, 0.0), Vector3.UP)
	camera.current = true

	var frame := TextureRect.new()
	frame.custom_minimum_size = Vector2(132, 150)
	frame.texture = viewport.get_texture()
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 2)
	row.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66))
	column.add_child(title)

	var status := Label.new()
	status.name = "Status"
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86))
	column.add_child(status)

	var progress := Label.new()
	progress.name = "Progress"
	progress.add_theme_font_size_override("font_size", 12)
	progress.add_theme_color_override("font_color", Color(0.62, 0.86, 0.72))
	column.add_child(progress)

	var gear_label := Label.new()
	gear_label.name = "Gear"
	gear_label.add_theme_font_size_override("font_size", 12)
	gear_label.add_theme_color_override("font_color", Color(0.74, 0.78, 0.86))
	gear_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gear_label.custom_minimum_size = Vector2(196, 0)
	column.add_child(gear_label)

	# The buddy's own talk button, moved out of the old shared row.
	var holder: Control = talk.get_parent()
	if holder != null:
		holder.remove_child(talk)
	talk.custom_minimum_size = Vector2(0, 34)
	talk.add_theme_font_size_override("font_size", 15)
	talk.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_child(talk)

	_portraits[id] = {
		"viewport": viewport, "mesh": mesh, "rig": rig, "gear": gear,
		"title": title, "status": status, "progress": progress,
		"gear_label": gear_label, "level": 1, "rusty": rusty, "base": base,
	}
	return card

## Re-dresses a portrait when the saved level has moved.
func _dress_portrait(id: String, level: int) -> void:
	var portrait: Dictionary = _portraits.get(id, {})
	if portrait.is_empty():
		return
	if int(portrait["level"]) == level and level > 1:
		return
	for node in portrait["gear"]:
		if is_instance_valid(node):
			node.queue_free()
	portrait["gear"] = ClayKit.dress_buddy(portrait["mesh"], portrait["rig"], level,
		bool(portrait["rusty"]), portrait["base"])
	portrait["level"] = level

func _refresh_crew(state: Dictionary) -> void:
	var rows: Array = state.get("crew", [])
	if rows.is_empty():
		rows = state.get("buddies", [])
	for row in rows:
		var id := str(row.get("id", ""))
		if id == "" or not _portraits.has(id):
			continue
		var level := int(row.get("level", 1))
		var xp := int(row.get("xp", 0))
		var portrait: Dictionary = _portraits[id]
		(portrait["title"] as Label).text = "%s  ·  Lv %d" % [Crew.name_of(id), level]
		(portrait["status"] as Label).text = "%s  ·  %d%% energy" % [
			str(row.get("status", "idle")), int(row.get("energy", 100))]
		(portrait["progress"] as Label).text = "%s  ·  %s" % [
			Crew.xp_text(xp), Crew.next_text(xp)]
		(portrait["gear_label"] as Label).text = "wearing %s" % Crew.gear_line(level)
		_dress_portrait(id, level)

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

## The endless door: the mode that opens once the ladder is finished. The
## button says what it is and what the record is, locked or not.
func _on_endless() -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	endless_requested.emit()

## Said out loud instead of a silent no-op when the mode is still locked.
func show_locked_note(text: String) -> void:
	status_label.text = text
	Sfx.play("ui_click", 0.9, -12.0)

## The contract board: the other door out of the prep hub.
func _on_contracts() -> void:
	Sfx.play("ui_open", 1.0, -10.0)
	visible = false
	contracts_requested.emit()

## The door into the museum: the prep hub is where you walk in from.
func _on_museum() -> void:
	Sfx.play("ui_open", 0.95, -10.0)
	visible = false
	museum_requested.emit()

func _on_start() -> void:
	Sfx.play("ui_click", 1.1, -8.0)
	start_requested.emit()

func _on_chat(index: int) -> void:
	Sfx.play("ui_click", 1.0, -10.0)
	visible = false
	chat_requested.emit(index)
