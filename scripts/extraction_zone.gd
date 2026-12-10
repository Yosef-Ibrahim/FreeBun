extends Area3D

signal player_arrived
signal player_left
signal loot_entered(body: Node3D)

var player_inside := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_inside = true
		player_arrived.emit()
	elif body.has_method("get_value"):
		if not body.get("delivered"):
			Sfx.play("extract_tick", randf_range(0.95, 1.12), -14.0)
		loot_entered.emit(body)

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_inside = false
		player_left.emit()

func get_total_value() -> int:
	var total := 0
	for body in get_overlapping_bodies():
		if body.has_method("get_value"):
			total += body.get_value()
	return total

func get_loot_count() -> int:
	var count := 0
	for body in get_overlapping_bodies():
		if body.has_method("get_value"):
			count += 1
	return count
