extends Node

## Menu-round frames. Run under a display (xvfb-run), on the real tree:
##
##   xvfb-run -s "-screen 0 1280x720x24" \
##     godot --path . res://tests/menu_shots.tscn
##
## FB_SHOTS  output folder (default user://menu_shots)
##
## Frames:
##   settings_audio / settings_video / settings_controls / settings_gameplay
##   slot_screen        the three cases, one in use, one empty
##   levels_screen      eight nights, four open, the rest locked, Endless last
##   run_win            the result screen after a clear
##   run_loss           the same screen after a miss
##   run_win_960        the win screen at 960x540, to prove the text still fits
##   toast_strip        a notification in the new top strip, over the live level

var width := 1280
var height := 720

var shots_dir := "user://menu_shots"
var main
var _count := 0

func _ready() -> void:
	shots_dir = OS.get_environment("FB_SHOTS") if OS.get_environment("FB_SHOTS") != "" else "user://menu_shots"
	shots_dir = ProjectSettings.globalize_path(shots_dir)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_write_test_save()
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	Settings.fullscreen = false
	Settings.apply_all()
	var size_env := OS.get_environment("FB_WIN")
	if size_env.contains("x"):
		width = int(size_env.split("x")[0])
		height = int(size_env.split("x")[1])
	if DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(width, height))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(40)
	if main.opening_video != null and is_instance_valid(main.opening_video):
		main.opening_video.call("_close")
	await _frames(6)
	if OS.get_environment("FB_ONLY") != "result":
		await _settings_shots()
		await _flow_shots()
		await _toast_shot()
	await _result_shots()
	print("SHOTS DONE %d in %s" % [_count, shots_dir])
	await _frames(2)
	get_tree().quit()

# ------------------------------------------------------------------ helpers

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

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

# -------------------------------------------------------------------- frames

func _settings_shots() -> void:
	main.main_menu.close()
	main.settings_menu.open()
	for page in ["Audio", "Video", "Controls", "Gameplay"]:
		main.settings_menu._show_page(page)
		await _frames(8)
		await _shot("settings_%s" % page.to_lower())
	main.settings_menu.close()

func _flow_shots() -> void:
	main.main_menu.close()
	main.slot_select.open()
	await _frames(10)
	await _shot("slot_screen")
	main.slot_select.close()
	main.levels_screen.open(1, 4)
	await _frames(12)
	await _shot("levels_screen")
	main.levels_screen.visible = false

func _result_shots() -> void:
	main.main_menu.close()
	var result := {
		"earned": 214,
		"quota": 160,
		"wallet": 1454,
		"items": 9,
		"success": true,
		"difficulty": "Standard",
		"museum_new": 2,
		"time": 272.0,
		"career": {"runs": 8, "wins": 5, "lifetime": 12480},
		"night_played": {"index": 3, "number": 4, "of": 8,
			"title": "The Boiler Room", "rule": "Steam Vents"},
		"next_note": "Help mode is on: the next run gets more time and a lower quota.",
		"paid": {"base": 214, "total": 294, "rule": 40, "chain": 20, "streak": 0,
			"contract": 0, "board": 20, "ladder": 0, "idol": 0},
		"ladder_cleared": false,
		"unlock": {"kind": "shop", "exhibit": "Vault Seal", "name": "Silent Step",
			"text": "Your boots stop ringing on tile: the pad's own noise no longer calls anything."},
		"unlock_count": 4,
		"unlock_total": 8,
		"night_name": "Steam Vents",
		"next_night": "Wind-Up Toys",
		"next_title": "The Toy Attic",
		"next_quota": 208,
		"contract": {"taken": true, "met": true, "title": "HEAVY HAUL", "bonus": 120,
			"paid": 120, "progress": "a heavy piece on the pad"},
		"crew": {"levels": [{"name": "Bolt", "to": 4, "line": "faster feet, a stronger grip"}],
			"rows": [{"name": "Bolt", "level": 4, "xp": 240}, {"name": "Rusty", "level": 3, "xp": 180}]},
	}
	main.run_end.show_result(result)
	await _frames(14)
	await _shot("run_win_%dx%d" % [width, height])

	var loss := result.duplicate(true)
	loss["success"] = false
	loss["earned"] = 61
	loss["quota"] = 160
	loss["items"] = 3
	loss["museum_new"] = 1
	loss["paid"] = {"base": 61, "total": 61, "rule": 0, "chain": 0, "streak": 0,
		"contract": 0, "board": 0, "ladder": 0, "idol": 0}
	loss["unlock"] = {}
	loss["crew"] = {"levels": [], "rows": [{"name": "Bolt", "level": 4, "xp": 240}]}
	loss["contract"] = {"taken": true, "met": false, "title": "HEAVY HAUL", "bonus": 120,
		"paid": 0, "progress": "no heavy piece on the pad"}
	main.run_end.show_result(loss)
	await _frames(14)
	await _shot("run_loss_%dx%d" % [width, height])
	main.run_end.visible = false

func _toast_shot() -> void:
	# Over the live level, not a menu: the strip is part of the HUD.
	main.run_end.visible = false
	get_tree().paused = false
	Settings.start_in_menu = false
	main.hud.visible = true
	main.menu_camera.current = false
	main.player.camera.current = true
	await _frames(20)
	main.hud.set_money(1454)
	main.hud.set_run_progress(96, 160)
	main.hud.set_hp(78.0, 100.0)
	main.hud.set_time(212.0)
	main.hud.on_pad_value_changed(96, "Bolt delivered a statue")
	main.hud.show_item("CONTRACT: a heavy piece on the pad  (+$120 when met)")
	await _frames(10)
	await _shot("toast_strip")
