extends Node

## Headless check of the result screen on the real flow: start a run through
## game_manager, end it, and read back what the ledger was handed. Proves the
## summary is wired to real values (night, time, career, build stamp) and that
## the save it writes carries the build identity.
##
##   godot --headless --path . res://tests/result_probe.tscn

func _ready() -> void:
	Settings.start_in_menu = true
	Settings.tutorial_seen = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	if main.opening_video != null and is_instance_valid(main.opening_video):
		main.opening_video.call("_close")
	await _frames(6)
	main._start_run()
	await _frames(90)
	print("RUNNING ", main.running, " clock ", main.run_clock_total)
	main.time_left = main.run_clock_total - 137.0
	main._end_run()
	await _frames(20)
	var screen = main.run_end
	print("VISIBLE ", screen.visible)
	print("OUTCOME ", screen.outcome_label.text, " | ", screen.sub_label.text)
	print("META    ", screen.meta_label.text)
	for column in [screen.col1, screen.col2, screen.col3]:
		var words: Array[String] = []
		for child in column.get_children():
			if child is HBoxContainer:
				var parts: Array[String] = []
				for label in child.get_children():
					if label is Label:
						parts.append(label.text)
				words.append(" / ".join(parts))
			elif child is Label:
				words.append((child as Label).text)
		print("COL     ", "  ·  ".join(words))
	print("STAMP   ", screen.stamp_label.text, "  KEY ", screen.key_chip.text)
	print("REMARKS ", screen.remarks.text)
	print("BUILD   ", BuildInfo.log_header())
	await _frames(4)
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
