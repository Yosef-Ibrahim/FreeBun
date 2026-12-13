extends SceneTree

## Re-shoots the six map previews for the map picker.
##
## Run in a normal windowed run, not headless, so the renderer produces a real
## image:
##
##   godot --path . --resolution 1280x720 --script res://scripts/preview_shots.gd
##
## Each level scene is loaded on its own, so no run starts, no buddy or monster
## logic ticks and neither `save.cfg` nor `save.cfg.bak` is touched. The camera
## comes from the `hero` entry of `Levels.DEFS`, so the same six angles come back
## after a map change. Captures at 1280x720, writes 640x360 into
## `assets/previews/` for the picker cards.

const LEVELS_SCRIPT_PATH := "res://scripts/game_manager.gd"
const CAPTURE_SIZE := Vector2i(1280, 720)
const CARD_SIZE := Vector2i(640, 360)
const OUT_DIR := "res://assets/previews/"

func _initialize() -> void:
	_run()

## `--script` skips the autoloads, but level scenes use Sfx, NoiseBus and
## Settings. Build the same singletons from `project.godot` before any level
## loads, so the capture sees the real level and not a half-built one.
func _install_autoloads() -> void:
	var list := {
		"Settings": "res://scripts/settings.gd",
		"Sfx": "res://scripts/sfx.gd",
		"NoiseBus": "res://scripts/noise_bus.gd",
		"Music": "res://scripts/music.gd",
		"UITheme": "res://scripts/ui_theme.gd",
		"Voice": "res://scripts/voice.gd",
	}
	for name in list:
		var node: Node = load(list[name]).new()
		node.name = name
		root.add_child(node)
		Engine.register_singleton(name, node)

func _run() -> void:
	_install_autoloads()
	var levels_script: GDScript = load(LEVELS_SCRIPT_PATH)
	DisplayServer.window_set_size(CAPTURE_SIZE)
	await process_frame
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 220.0
	world.add_child(camera)
	camera.make_current()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	for i in levels_script.LEVEL_SCENES.size():
		var scene: PackedScene = levels_script.LEVEL_SCENES[i]
		if scene == null:
			push_error("preview_shots: cannot load level %d" % (i + 1))
			continue
		var level: Node = scene.instantiate()
		world.add_child(level)
		_hide_actors(level)
		var hero: Dictionary = Levels.def_at(i).get("hero", {})
		if hero.is_empty():
			push_warning("preview_shots: map %d has no hero pose" % (i + 1))
			level.free()
			continue
		camera.global_position = hero["pos"]
		camera.look_at(hero["look"], Vector3.UP)
		for frame in 3:
			await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			push_error("preview_shots: no viewport image on map %d" % (i + 1))
			level.free()
			continue
		image.resize(CARD_SIZE.x, CARD_SIZE.y, Image.INTERPOLATE_LANCZOS)
		var path := "%smap_%d.png" % [OUT_DIR, i + 1]
		var err := image.save_png(path)
		print("preview %d -> %s (%s)" % [i + 1, path, error_string(err)])
		level.free()
		await process_frame
	quit()

## Monsters, buddies and the HUD are never part of a preview card.
func _hide_actors(level: Node) -> void:
	for group in ["monster", "buddy", "cart", "hide_spots"]:
		for node in get_nodes_in_group(group):
			if level.is_ancestor_of(node):
				if node is Node3D:
					(node as Node3D).visible = false
				(node as Node).process_mode = Node.PROCESS_MODE_DISABLED
