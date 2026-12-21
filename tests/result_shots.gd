extends Node

## Frames for the result-screen round. Run under a display, on the real tree:
##
##   xvfb-run -s "-screen 0 1280x720x24" \
##     godot --path . res://tests/result_shots.tscn
##
## FB_SHOTS  output folder (default user://result_shots)
## FB_ONLY   "wide" or "small" to render one size only
##
## Frames:
##   result_win_1280x720 / result_loss_1280x720 / result_endless_1280x720
##   result_win_960x540  / result_loss_960x540
##   about_1280x720      the About sheet with the version and the key
##   pause_build_1280x720 the quiet build line on the pause screen
##   menu_build_1280x720 the version line in the title menu's footer

var shots_dir := "user://result_shots"
var main
var _count := 0

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "user://result_shots"
	shots_dir = ProjectSettings.globalize_path(shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save()
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	Settings.fullscreen = false
	Settings.apply_all()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)
	if main.opening_video != null and is_instance_valid(main.opening_video):
		main.opening_video.call("_close")
	await _frames(8)
	var only := OS.get_environment("FB_ONLY")
	if only != "small":
		await _wide_frames()
	if only != "wide":
		await _small_frames()
	print("SHOTS DONE %d in %s" % [_count, shots_dir])
	await _frames(2)
	get_tree().quit()

# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _resize(width: int, height: int) -> void:
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(width, height))
	await _frames(10)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [shots_dir, name]
	img.save_png(path)
	_count += 1
	print("SHOT  %s  (%dx%d)" % [path, img.get_width(), img.get_height()])

func _write_test_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("progress", "money", 1240)
	cfg.set_value("progress", "quota", 160)
	cfg.set_value("progress", "level_index", 3)
	cfg.set_value("progress", "cleared", 4)
	cfg.set_value("stats", "runs", 7)
	cfg.set_value("stats", "wins", 4)
	cfg.set_value("stats", "fails", 3)
	cfg.set_value("settings", "start_in_menu", true)
	cfg.set_value("settings", "tutorial_seen", true)
	cfg.set_value("museum", "Box", [4, 80])
	cfg.set_value("museum", "Vase", [2, 100])
	cfg.set_value("museum", "Statue", [1, 120])
	cfg.save("user://save.cfg")

func _win() -> Dictionary:
	return {
		"earned": 214,
		"quota": 160,
		"wallet": 1454,
		"items": 9,
		"success": true,
		"time": 272.0,
		"career": {"runs": 8, "wins": 5, "lifetime": 12480},
		"difficulty": "Standard",
		"museum_new": 2,
		"next_note": "Help mode is on: the next run gets more time and a lower quota.",
		"paid": {"base": 214, "total": 294, "rule": 40, "chain": 20, "streak": 0,
			"contract": 0, "board": 20, "ladder": 0, "idol": 0},
		"ladder_cleared": false,
		"unlock": {"kind": "shop", "exhibit": "Vault Seal", "name": "Silent Step",
			"text": "Your boots stop ringing on tile: the pad's own noise no longer calls anything."},
		"unlock_count": 4,
		"unlock_total": 8,
		"night_played": {"index": 3, "number": 4, "of": 8,
			"title": "The Boiler Room", "rule": "Steam Vents"},
		"night_name": "Steam Vents",
		"next_night": "Wind-Up Toys",
		"next_title": "The Toy Attic",
		"next_quota": 208,
		"contract": {"taken": true, "met": true, "title": "HEAVY HAUL", "bonus": 120,
			"paid": 120, "progress": "a heavy piece on the pad"},
		"crew": {"levels": [{"name": "Bolt", "to": 4, "line": "faster feet, a stronger grip"}],
			"rows": [{"name": "Bolt", "level": 4, "xp": 240}, {"name": "Rusty", "level": 3, "xp": 180}]},
	}

func _loss() -> Dictionary:
	var result := _win()
	result["success"] = false
	result["earned"] = 61
	result["quota"] = 160
	result["items"] = 3
	result["museum_new"] = 1
	result["paid"] = {"base": 61, "total": 61, "rule": 0, "chain": 0, "streak": 0,
		"contract": 0, "board": 0, "ladder": 0, "idol": 0}
	result["unlock"] = {}
	result["crew"] = {"levels": [], "rows": [{"name": "Bolt", "level": 4, "xp": 240}]}
	result["contract"] = {"taken": true, "met": false, "title": "HEAVY HAUL", "bonus": 120,
		"paid": 0, "progress": "no heavy piece on the pad"}
	result["next_title"] = "The Boiler Room"
	result["next_quota"] = 160
	return result

func _endless() -> Dictionary:
	var result := _win()
	result["earned"] = 1860
	result["wallet"] = 3120
	result["items"] = 4
	result["museum_new"] = 0
	result["unlock"] = {}
	result["time"] = 421.0
	result["endless"] = {"reached": 7, "cleared": 6, "earned": 1860, "new_best": true,
		"best_cycle": 7, "best_earned": 1860, "last_cycle": 7, "last_earned": 1860, "runs": 12}
	return result

# ------------------------------------------------------------------- frames

func _wide_frames() -> void:
	await _resize(1280, 720)
	main.main_menu.open(3, 160, 1240, {"runs": 7, "wins": 4, "types": 5, "finds": 22,
		"tonight": "Steam Vents", "tonight_id": "steam", "tonight_line": "The vents open early."})
	await _frames(12)
	await _shot("menu_build_1280x720")
	main.main_menu.close()

	main.run_end.show_result(_win())
	await _frames(14)
	await _shot("result_win_1280x720")

	main.run_end.show_result(_loss())
	await _frames(14)
	await _shot("result_loss_1280x720")

	main.run_end.show_result(_endless())
	await _frames(14)
	await _shot("result_endless_1280x720")
	main.run_end.visible = false

	main.about.open()
	await _frames(12)
	await _shot("about_1280x720")
	main.about.close()

	main.pause_menu.open()
	await _frames(12)
	await _shot("pause_build_1280x720")
	main.pause_menu.close()
	await _frames(4)

func _small_frames() -> void:
	await _resize(960, 540)
	main.run_end.show_result(_win())
	await _frames(14)
	await _shot("result_win_960x540")
	main.run_end.show_result(_loss())
	await _frames(14)
	await _shot("result_loss_960x540")
	main.run_end.visible = false
