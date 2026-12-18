extends SceneTree

## Regenerates res://default_bus_layout.tres so the editor and the exported build
## start with the same buses the game sets up at runtime (AudioDirector).
## Run: godot --headless --path . --script res://tools/build_bus_layout.gd

const SETUP := [
	{"name": "Music", "send": "Master", "db": 0.0},
	{"name": "Ambient", "send": "Music", "db": -5.0},
	{"name": "SFX", "send": "Master", "db": 0.0},
	{"name": "UI", "send": "SFX", "db": -2.0},
	{"name": "Monster", "send": "SFX", "db": 1.5},
]

func _initialize() -> void:
	for spec in SETUP:
		var idx := AudioServer.get_bus_index(str(spec["name"]))
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, str(spec["name"]))
		AudioServer.set_bus_send(idx, str(spec["send"]))
		AudioServer.set_bus_volume_db(idx, float(spec["db"]))
	var layout := AudioServer.generate_bus_layout()
	var err := ResourceSaver.save(layout, "res://default_bus_layout.tres")
	print("bus layout saved: ", err, " buses=", AudioServer.bus_count)
	quit(0)
