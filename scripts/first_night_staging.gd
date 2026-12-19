class_name FirstNightStaging

## What the first night looks like before the player has done anything.
##
## The rule the user asked for: teach by staging, not by talking. So on a brand
## new profile the first night is arranged so the loop is unavoidable - three
## boxes sit where the player is already walking, and the monster that is awake
## for the first 45 seconds is a listener, so the first lesson is "be quiet", not
## "you died".
##
## Nothing here touches a level scene: the boxes are spawned into the loaded
## level the same way `game_manager` already spawns the cart and the mimic, and
## the monster order is rearranged with the game's own activate/deactivate
## helpers. It only ever runs for a profile that has never written a save, so no
## existing save and no test harness sees any of it.

const BOX := preload("res://scenes/loot/loot_box.tscn")

## One box in the spawn room straight ahead, one through the middle doorway, one
## in the pad room a few steps from the pad - the player walks the whole first
## loop without being told to.
const BOX_SPOTS: Array[Vector3] = [
	Vector3(1.9, 0.35, 10.4),
	Vector3(-0.7, 0.35, 3.2),
	Vector3(-7.6, 0.35, -7.4),
]

static func stage(host) -> void:
	if host == null:
		return
	var level = host.call("_level_node") if host.has_method("_level_node") else null
	if level != null and is_instance_valid(level):
		for spot in BOX_SPOTS:
			var box := BOX.instantiate()
			level.add_child(box)
			box.global_position = spot
	_listener_first(host)

## The awake monster for the first stretch of the night is the one that listens.
static func _listener_first(host) -> void:
	var monsters: Array = host.get("monsters")
	if monsters == null or monsters.size() < 2:
		return
	var queued: Array = host.get("_monster_queue")
	if queued == null:
		return
	var awake: Array = []
	for m in monsters:
		if is_instance_valid(m) and not queued.has(m):
			awake.append(m)
	if awake.size() != 1:
		return
	var watcher = awake[0]
	if int(watcher.get("role")) == NightCast.LISTENER:
		return
	var listener = null
	for m in queued:
		if is_instance_valid(m) and int(m.get("role")) == NightCast.LISTENER:
			listener = m
			break
	if listener == null:
		return
	# Keep the watcher's post: the listener stands where tonight's room expected a
	# body, and the watcher joins the queue behind it.
	var post: Vector3 = watcher.global_position
	var sight_mult: float = float(host.get("_monster_sight_mult"))
	if sight_mult > 0.0 and sight_mult != 1.0:
		watcher.sight_range = watcher.sight_range / sight_mult
	host.call("_deactivate_monster", watcher)
	host.call("_activate_monster", listener, post)
	queued.erase(listener)
	queued.append(watcher)
