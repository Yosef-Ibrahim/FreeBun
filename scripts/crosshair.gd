extends Control

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 2.0, Color(1, 1, 1, 0.9))
	var arm := Color(1, 1, 1, 0.55)
	draw_line(center + Vector2(-12, 0), center + Vector2(-5, 0), arm, 1.5)
	draw_line(center + Vector2(5, 0), center + Vector2(12, 0), arm, 1.5)
	draw_line(center + Vector2(0, -12), center + Vector2(0, -5), arm, 1.5)
	draw_line(center + Vector2(0, 5), center + Vector2(0, 12), arm, 1.5)
