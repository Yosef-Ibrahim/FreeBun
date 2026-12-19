extends Node3D

## The contract board, walked up to instead of read off a menu.
##
## A small room off the prep hub: a wooden board on the far wall with three
## jobs pinned to it, each under its own lamp. Walk up to a card and press E to
## take it; the card is stamped TAKEN and the other two are stamped PASSED, so
## the board always says what this run is. Walk back through the door (or Esc)
## and the prep hub is where you were.
##
## The room is built on first entry, never at scene load: a run must not pay
## frame time for a room it is not standing in (see the museum, same rule).
##
## The three offers and the taken card come from the `Contracts` singleton; this
## script only draws them and reports a take.

signal back_requested

## The room lives far under the levels so it can share the one scene with them.
const ROOM_ORIGIN := Vector3(0.0, -300.0, 0.0)

const HALF_W := 4.6
const NEAR_Z := 3.4
const FAR_Z := -3.6
const HEIGHT := 3.6
const SPAWN := Vector3(0.0, 0.15, 1.9)

const CARD_X: Array[float] = [-1.75, 0.0, 1.75]
const CARD_Y := 2.05
const CARD_W := 1.24
const CARD_H := 1.44
const BOARD_Y := 1.95
const BOARD_W := 5.8
const BOARD_H := 2.6

const DOOR_HALF := 1.2
const DOOR_H := 2.8

## How close and how square-on you have to be for a card to be yours to take.
const REACH := 3.4
const AIM := 0.42

const WOOD := Color(0.26, 0.17, 0.10)
const WOOD_DARK := Color(0.15, 0.10, 0.07)
const WALL_COLOR := Color(0.16, 0.155, 0.17)
const FLOOR_COLOR := Color(0.22, 0.19, 0.16)
const PARCHMENT := Color(0.90, 0.85, 0.70)
const PARCHMENT_DIM := Color(0.62, 0.59, 0.52)
const GOLD := Color(0.96, 0.78, 0.36)
const INK := Color(0.13, 0.10, 0.08)
const WARM := Color(1.0, 0.87, 0.64)

var player = null
var buddies: Array = []
var offers: Array = []
## One entry per card, in board order: what the probe reads instead of guessing
## at Label3D placement.
var cards: Array = []
var taken_id := ""

var title_label: Label
var night_label: Label
var hint_label: Label
var picked_label: Label

var _body: StaticBody3D
var _cards_root: Node3D
var _overlay: CanvasLayer
var _veil: ColorRect
var _materials: Dictionary = {}
var _exiting := false
var _built := false
var _focus := -1
var _fade: Tween
var _saved_flashlight := true


func _ready() -> void:
	position = ROOM_ORIGIN
	visible = false
	_build_materials()
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_cards_root = Node3D.new()
	_cards_root.name = "Cards"
	add_child(_cards_root)
	visibility_changed.connect(_on_visibility_changed)


## Called once by game_manager, after the player exists.
func setup(player_node, buddy_list: Array) -> void:
	player = player_node
	buddies = buddy_list


## Built the first time someone walks in, never before.
func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_shell()
	_build_board()
	_build_entrance()
	_build_lighting()
	_build_overlay()


func is_built() -> bool:
	return _built


# ------------------------------------------------------------------ open/close

## `offer_list` is three contract dictionaries from the Contracts singleton.
func open(offer_list: Array, night_text: String) -> void:
	_ensure_built()
	offers = offer_list.duplicate(true)
	_build_cards()
	_update_overlay(night_text)
	_exiting = false
	_focus = -1
	visible = true
	_overlay.visible = true
	if player != null:
		_saved_flashlight = bool(player.flashlight.visible)
		player.flashlight.visible = false
		player.global_position = global_position + SPAWN
		player.rotation.y = 0.0
		player.velocity = Vector3.ZERO
		player.camera.current = true
		if player.has_method("set_controls_enabled"):
			player.set_controls_enabled(true)
	_fade_in()
	Sfx.play("ui_open", 0.95, -14.0)


func close() -> void:
	visible = false
	if _overlay != null:
		_overlay.visible = false
	if player != null:
		player.flashlight.visible = _saved_flashlight


func is_open() -> bool:
	return visible


## Where the door is, in world space. Used by the transition and by probes.
func door_position() -> Vector3:
	return global_position + Vector3(0.0, 0.0, NEAR_Z - 0.15)


func entrance_position() -> Vector3:
	return global_position + SPAWN


## Stands the player square in front of one card. Index 0..2, board order.
func focus_card(index: int) -> void:
	if index < 0 or index >= cards.size() or player == null:
		return
	var x: float = CARD_X[index]
	player.global_position = global_position + Vector3(x, 0.15, FAR_Z + 2.5)
	player.velocity = Vector3.ZERO
	var eye: Vector3 = player.global_position + Vector3(0.0, 1.55, 0.0)
	var target: Vector3 = global_position + Vector3(x, CARD_Y, FAR_Z + 0.2)
	var look: Vector3 = target - eye
	player.rotation.y = atan2(-look.x, -look.z)
	_focus = index
	_apply_focus()


## Takes the card at `index` the same way pressing E does.
func take_card(index: int) -> bool:
	if index < 0 or index >= offers.size():
		return false
	var offer: Dictionary = offers[index]
	if taken_id == str(offer.get("id", "")):
		return false
	Contracts.take(offer)
	taken_id = str(offer.get("id", ""))
	_refresh_cards()
	_update_picked_line()
	Sfx.play("ui_select", 1.0, -8.0)
	return true


## Hard-wraps a card line so it reads as a block of short lines from a distance.
func _wrap(text: String, max_chars: int) -> String:
	var words := text.split(" ", false)
	var lines: Array[String] = []
	var line := ""
	for word in words:
		if line == "":
			line = word
		elif line.length() + 1 + word.length() <= max_chars:
			line += " " + word
		else:
			lines.append(line)
			line = word
	if line != "":
		lines.append(line)
	return "\n".join(lines)


func card_state(index: int) -> String:
	if index < 0 or index >= cards.size():
		return ""
	if taken_id == "":
		return "open"
	return "taken" if taken_id == str(cards[index]["id"]) else "passed"


func card_title(index: int) -> String:
	if index < 0 or index >= cards.size():
		return ""
	return str(cards[index]["title"])


func card_status(index: int) -> String:
	if index < 0 or index >= cards.size():
		return ""
	return str((cards[index]["status"] as Label3D).text)


func focused_index() -> int:
	return _focus


# ------------------------------------------------------------------ materials

func _build_materials() -> void:
	_materials["wall"] = _mat(WALL_COLOR, 0.92)
	_materials["floor"] = _mat(FLOOR_COLOR, 0.85)
	_materials["ceiling"] = _mat(Color(0.08, 0.08, 0.09), 0.98)
	_materials["wood"] = _mat(WOOD, 0.8)
	_materials["wood_dark"] = _mat(WOOD_DARK, 0.85)
	_materials["gold"] = _mat(GOLD, 0.34, 0.7)
	_materials["gold_dim"] = _mat(Color(0.52, 0.42, 0.2), 0.5, 0.5)
	_materials["brass"] = _mat(Color(0.72, 0.55, 0.24), 0.42, 0.6)
	_materials["paper"] = _mat(PARCHMENT, 0.95)
	_materials["paper_dim"] = _mat(PARCHMENT_DIM, 0.95)
	_materials["ink"] = _mat(INK, 0.9)
	_materials["glow"] = _emissive(GOLD, 1.4)


func _mat(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


# ------------------------------------------------------------------ geometry helpers

func _add_box(size: Vector3, pos: Vector3, mat_name: String, parent: Node3D = null,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_cyl(radius: float, height: float, pos: Vector3, mat_name: String,
		parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _add_sphere(radius: float, pos: Vector3, mat_name: String,
		parent: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _materials[mat_name]
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


func _solid(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	_body.add_child(cs)


func _add_label(text: String, pos: Vector3, rot_y: float, pixel: float,
		font_size: int, color: Color, parent: Node3D = null) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = rot_y
	label.pixel_size = pixel
	label.font_size = font_size
	label.modulate = color
	label.outline_size = 0
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = false
	label.no_depth_test = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	(parent if parent != null else self).add_child(label)
	return label


# ------------------------------------------------------------------ the room

func _build_shell() -> void:
	var depth := NEAR_Z - FAR_Z
	var mid := (NEAR_Z + FAR_Z) * 0.5
	_add_box(Vector3(HALF_W * 2.0, 0.3, depth), Vector3(0.0, -0.15, mid), "floor")
	_solid(Vector3(HALF_W * 2.0, 0.3, depth), Vector3(0.0, -0.15, mid))
	_add_box(Vector3(HALF_W * 2.0, 0.3, depth), Vector3(0.0, HEIGHT + 0.15, mid), "ceiling")

	# A runner down the middle, so the room has a line to walk along.
	_add_box(Vector3(2.2, 0.02, depth - 0.8), Vector3(0.0, 0.005, mid), "wood_dark")

	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.3, HEIGHT, depth), Vector3(side * HALF_W, HEIGHT * 0.5, mid), "wall")
		_solid(Vector3(0.3, HEIGHT, depth), Vector3(side * HALF_W, HEIGHT * 0.5, mid))

	# The far wall carries the board; the near wall holds the way out.
	_add_box(Vector3(HALF_W * 2.0, HEIGHT, 0.3), Vector3(0.0, HEIGHT * 0.5, FAR_Z), "wall")
	_solid(Vector3(HALF_W * 2.0, HEIGHT, 0.3), Vector3(0.0, HEIGHT * 0.5, FAR_Z))
	var side_w := HALF_W - DOOR_HALF
	for side in [-1.0, 1.0]:
		_add_box(Vector3(side_w, HEIGHT, 0.3),
			Vector3(side * (DOOR_HALF + side_w * 0.5), HEIGHT * 0.5, NEAR_Z), "wall")
		_solid(Vector3(side_w, HEIGHT, 0.3),
			Vector3(side * (DOOR_HALF + side_w * 0.5), HEIGHT * 0.5, NEAR_Z))
	_add_box(Vector3(DOOR_HALF * 2.0, HEIGHT - DOOR_H, 0.3),
		Vector3(0.0, (HEIGHT + DOOR_H) * 0.5, NEAR_Z), "wall")


func _build_board() -> void:
	var z := FAR_Z + 0.2
	# The board itself: dark wood, a gold rail top and bottom, a name carved on
	# the top rail.
	_add_box(Vector3(BOARD_W, BOARD_H, 0.16), Vector3(0.0, BOARD_Y, z), "wood")
	_add_box(Vector3(BOARD_W + 0.16, 0.1, 0.22), Vector3(0.0, BOARD_Y + BOARD_H * 0.5, z), "gold")
	_add_box(Vector3(BOARD_W + 0.16, 0.1, 0.22), Vector3(0.0, BOARD_Y - BOARD_H * 0.5, z), "gold")
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.1, BOARD_H + 0.1, 0.22),
			Vector3(side * BOARD_W * 0.5, BOARD_Y, z), "gold")
	_solid(Vector3(BOARD_W, BOARD_H, 0.4), Vector3(0.0, BOARD_Y, z))
	_add_label("CONTRACT BOARD", Vector3(0.0, BOARD_Y + BOARD_H * 0.5 - 0.2, z + 0.12),
		0.0, 0.0046, 52, GOLD)

	# Two side tables with a lantern each, so the wall is not the only thing lit.
	for side in [-1.0, 1.0]:
		var x: float = side * (HALF_W - 0.7)
		_add_box(Vector3(0.9, 0.08, 0.9), Vector3(x, 0.92, z + 1.4), "wood")
		_add_box(Vector3(0.18, 0.9, 0.18), Vector3(x, 0.46, z + 1.4), "wood_dark")
		_solid(Vector3(0.9, 1.0, 0.9), Vector3(x, 0.5, z + 1.4))
		_add_cyl(0.11, 0.26, Vector3(x, 1.1, z + 1.4), "brass")
		_add_sphere(0.09, Vector3(x, 1.26, z + 1.4), "glow")


func _build_cards() -> void:
	for child in _cards_root.get_children():
		_cards_root.remove_child(child)
		child.queue_free()
	cards.clear()
	taken_id = str(Contracts.taken.get("id", "")) if not Contracts.taken.is_empty() else ""
	var z := FAR_Z + 0.32
	for i in offers.size():
		cards.append(_build_card(i, CARD_X[i], CARD_Y, z, offers[i]))
	_refresh_cards()


func _build_card(index: int, x: float, y: float, z: float, offer: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "Card%d" % (index + 1)
	_cards_root.add_child(root)

	# Backing board behind the paper, then the paper, then the pin.
	var frame := _add_box(Vector3(CARD_W + 0.1, CARD_H + 0.1, 0.05),
		Vector3(x, y, z), "gold_dim", root)
	var paper := _add_box(Vector3(CARD_W, CARD_H, 0.03), Vector3(x, y, z + 0.05), "paper", root)
	_add_sphere(0.045, Vector3(x, y + CARD_H * 0.5 - 0.06, z + 0.1), "brass", root)

	var title := _add_label(str(offer.get("title", "")), Vector3(x, y + 0.5, z + 0.09),
		0.0, 0.0034, 36, INK, root)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := _add_label(_wrap(str(offer.get("line", "")), 20), Vector3(x, y + 0.04, z + 0.09),
		0.0, 0.0028, 30, Color(0.22, 0.17, 0.12), root)
	line.name = "Line"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bonus := _add_label("+$%d" % int(offer.get("bonus", 0)), Vector3(x, y - 0.5, z + 0.09),
		0.0, 0.004, 42, Color(0.42, 0.28, 0.06), root)
	bonus.name = "Bonus"
	bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# The state of the card, on the rail under it.
	var status := _add_label("TAKE", Vector3(x, BOARD_Y - BOARD_H * 0.5 + 0.42, z + 0.06),
		0.0, 0.0028, 30, GOLD, root)
	status.name = "Status"

	# Its own lamp: the card is readable because it is lit, not because the room is.
	var spot := SpotLight3D.new()
	spot.position = Vector3(x, HEIGHT - 0.25, z + 1.7)
	spot.light_color = WARM
	spot.light_energy = 3.3
	spot.spot_range = 6.5
	spot.spot_angle = 24.0
	spot.spot_attenuation = 1.1
	spot.spot_angle_attenuation = 0.7
	spot.shadow_enabled = index == 1
	root.add_child(spot)
	spot.look_at(global_position + Vector3(x, y, z), Vector3.UP)
	_add_cyl(0.05, 0.08, Vector3(x, HEIGHT - 0.18, z + 1.7), "brass", root)

	return {
		"index": index,
		"id": str(offer.get("id", "")),
		"title": str(offer.get("title", "")),
		"bonus": int(offer.get("bonus", 0)),
		"pos": global_position + Vector3(x, y, z + 0.1),
		"local_pos": Vector3(x, y, z + 0.1),
		"frame": frame,
		"paper": paper,
		"title_label": title,
		"line_label": line,
		"bonus_label": bonus,
		"status": status,
		"spot": spot,
	}


## Paints the three cards from what has actually been taken.
func _refresh_cards() -> void:
	for i in cards.size():
		var card: Dictionary = cards[i]
		var state := card_state(i)
		var frame: MeshInstance3D = card["frame"]
		var paper: MeshInstance3D = card["paper"]
		var status: Label3D = card["status"]
		var title: Label3D = card["title_label"]
		var bonus: Label3D = card["bonus_label"]
		var spot: SpotLight3D = card["spot"]
		match state:
			"taken":
				frame.material_override = _materials["glow"]
				paper.material_override = _materials["paper"]
				status.text = "TAKEN"
				status.modulate = GOLD
				title.modulate = INK
				bonus.modulate = Color(0.42, 0.28, 0.06)
				spot.light_energy = 4.2
			"passed":
				frame.material_override = _materials["gold_dim"]
				paper.material_override = _materials["paper_dim"]
				status.text = "PASSED"
				status.modulate = Color(0.55, 0.57, 0.62)
				title.modulate = Color(0.32, 0.3, 0.28)
				bonus.modulate = Color(0.4, 0.36, 0.3)
				spot.light_energy = 1.2
			_:
				frame.material_override = _materials["gold_dim"]
				paper.material_override = _materials["paper"]
				status.text = "TAKE"
				status.modulate = GOLD
				title.modulate = INK
				bonus.modulate = Color(0.42, 0.28, 0.06)
				spot.light_energy = 3.3
	_apply_focus()


func _apply_focus() -> void:
	for i in cards.size():
		var card: Dictionary = cards[i]
		var state := card_state(i)
		var status: Label3D = card["status"]
		var frame: MeshInstance3D = card["frame"]
		if state != "open":
			continue
		if i == _focus:
			status.text = "[E] TAKE"
			frame.material_override = _materials["glow"]
		else:
			status.text = "TAKE"
			frame.material_override = _materials["gold_dim"]


func _build_entrance() -> void:
	# The doorway out, standing open.
	for side in [-1.0, 1.0]:
		var panel := _add_box(Vector3(DOOR_HALF, DOOR_H - 0.1, 0.1),
			Vector3(side * (DOOR_HALF + DOOR_HALF * 0.52), DOOR_H * 0.5, NEAR_Z - 0.45), "wood_dark")
		panel.rotation.y = side * 1.1
		_add_cyl(0.03, 0.4, Vector3(side * (DOOR_HALF + 0.3), 1.05, NEAR_Z - 0.55), "gold")
	_add_box(Vector3(DOOR_HALF * 2.0, HEIGHT - DOOR_H, 0.3),
		Vector3(0.0, (HEIGHT + DOOR_H) * 0.5, NEAR_Z), "wall")
	_add_label("WAY OUT", Vector3(0.0, DOOR_H + 0.22, NEAR_Z - 0.18), PI, 0.004, 44, GOLD)
	_add_label("back to the prep hub", Vector3(0.0, DOOR_H - 0.1, NEAR_Z - 0.18), PI, 0.0026, 28,
		Color(0.72, 0.76, 0.84))

	# Walking through it takes you back out.
	var area := Area3D.new()
	area.name = "ExitDoor"
	area.position = Vector3(0.0, 1.4, NEAR_Z - 0.1)
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(DOOR_HALF * 2.0 - 0.2, 2.6, 0.6)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(_on_door_body_entered)


func _build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.028)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.19, 0.22)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = false
	var world := WorldEnvironment.new()
	world.name = "BoardEnvironment"
	world.environment = env
	add_child(world)

	# Two sconces on the side walls: enough to see the floor, not the cards.
	for side in [-1.0, 1.0]:
		for z in [1.6, -1.4]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(side * (HALF_W - 0.4), 2.5, z)
			lamp.light_color = WARM
			lamp.light_energy = 0.5
			lamp.omni_range = 5.0
			lamp.shadow_enabled = false
			add_child(lamp)
			_add_sphere(0.07, Vector3(side * (HALF_W - 0.38), 2.5, z), "glow")
			_add_box(Vector3(0.1, 0.26, 0.1), Vector3(side * (HALF_W - 0.36), 2.5, z), "brass")


# ------------------------------------------------------------------ overlay

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "Overlay"
	_overlay.layer = 5
	_overlay.visible = false
	add_child(_overlay)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(root)

	title_label = Label.new()
	title_label.text = "THE CONTRACT BOARD"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	title_label.position = Vector2(40, 26)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_label)

	night_label = Label.new()
	night_label.text = ""
	night_label.add_theme_font_size_override("font_size", 15)
	night_label.add_theme_color_override("font_color", Color(0.74, 0.79, 0.88))
	night_label.position = Vector2(40, 56)
	night_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(night_label)

	picked_label = Label.new()
	picked_label.text = ""
	picked_label.add_theme_font_size_override("font_size", 16)
	picked_label.add_theme_color_override("font_color", Color(0.96, 0.8, 0.42))
	picked_label.position = Vector2(40, 82)
	picked_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(picked_label)

	hint_label = Label.new()
	hint_label.text = "[E] take the contract you are facing   ·   [Esc] or the door leaves"
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.6, 0.65, 0.74))
	hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_label.position = Vector2(-240, -46)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)

	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_veil)


func _update_overlay(night_text: String) -> void:
	if night_label != null:
		night_label.text = night_text
	_update_picked_line()


func _update_picked_line() -> void:
	if picked_label == null:
		return
	if taken_id == "":
		picked_label.text = "Nothing taken: walk out and the night runs as it always has."
		return
	var title := ""
	var bonus := 0
	for card in cards:
		if str(card["id"]) == taken_id:
			title = str(card["title"])
			bonus = int(card["bonus"])
	picked_label.text = "TAKEN: %s   ·   pays +$%d when it is met" % [title, bonus]


func _fade_in() -> void:
	if _veil == null:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_veil.color = Color(0, 0, 0, 1)
	_fade = create_tween()
	_fade.tween_property(_veil, "color", Color(0, 0, 0, 0), 0.45)


func _fade_out() -> void:
	if _veil == null:
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_veil, "color", Color(0, 0, 0, 1), 0.28)
	await _fade.finished


func _on_visibility_changed() -> void:
	if _overlay != null and not visible:
		_overlay.visible = false


# ------------------------------------------------------------------ input

## `_input` rather than `_unhandled_input`: inside this room the board gets E
## before the player's grabber does, and marks the event handled.
func _input(event: InputEvent) -> void:
	if not visible or _exiting:
		return
	if event.is_action_pressed("grab"):
		var index := _focus if _focus >= 0 else _focused_card()
		if index >= 0 and card_state(index) == "open":
			get_viewport().set_input_as_handled()
			take_card(index)
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_request_exit()


func _on_door_body_entered(body: Node3D) -> void:
	if body == player:
		_request_exit()


func _request_exit() -> void:
	if _exiting:
		return
	_exiting = true
	Sfx.play("ui_select", 0.9, -12.0)
	await _fade_out()
	back_requested.emit()


# ------------------------------------------------------------------ tick

func _process(_delta: float) -> void:
	if not visible:
		return
	var focused := _focused_card()
	if focused != _focus:
		_focus = focused
		_apply_focus()


## The card the player is close enough to and looking at, or -1.
func _focused_card() -> int:
	if player == null or cards.is_empty():
		return -1
	var cam = player.get("camera")
	var eye: Vector3
	var forward: Vector3
	if cam != null:
		eye = cam.global_position
		forward = -cam.global_transform.basis.z
	else:
		eye = player.global_position + Vector3(0.0, 1.55, 0.0)
		forward = -player.global_transform.basis.z
	var best := -1
	var best_angle := AIM
	for i in cards.size():
		var to: Vector3 = cards[i]["pos"] - eye
		if to.length() > REACH:
			continue
		var angle := forward.angle_to(to.normalized())
		if angle < best_angle:
			best_angle = angle
			best = i
	return best
