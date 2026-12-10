extends Area3D

signal player_arrived

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_arrived.emit()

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
