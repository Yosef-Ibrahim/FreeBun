extends Control

## The room the ledger is lying in: cold concrete, one work lamp hanging above
## the page, dust in the light, and a vignette that keeps the eye on the paper.
##
## Everything is drawn, not textured. The project ships no bitmaps for its UI,
## and a drawn wall keeps the result screen's mood identical to the game's own
## procedural sets.

const TOP := Color(0.078, 0.082, 0.090)
const BOTTOM := Color(0.030, 0.032, 0.037)
const LAMP := Color(1.0, 0.80, 0.50)

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 4.0:
		return
	_rng.seed = 20261221

	# --- concrete: six horizontal bands, lighter at the top where the lamp is
	var bands := 6
	for i in bands:
		var y0 := h * float(i) / float(bands)
		var y1 := h * float(i + 1) / float(bands)
		var t0 := float(i) / float(bands)
		var t1 := float(i + 1) / float(bands)
		var c0 := TOP.lerp(BOTTOM, t0)
		var c1 := TOP.lerp(BOTTOM, t1)
		_quad(Rect2(0.0, y0, w, y1 - y0), c0, c0, c1, c1)

	# --- shuttering board seams, the horizontal lines of poured concrete
	var seam_y := 46.0
	while seam_y < h:
		var alpha := 0.045 if _rng.randf() < 0.6 else 0.022
		draw_line(Vector2(0.0, seam_y), Vector2(w, seam_y),
			Color(0.0, 0.0, 0.0, alpha), 1.0)
		draw_line(Vector2(0.0, seam_y + 1.0), Vector2(w, seam_y + 1.0),
			Color(1.0, 1.0, 1.0, 0.012), 1.0)
		seam_y += _rng.randf_range(52.0, 78.0)

	# --- two vertical pours, so the wall is not a flat field
	for seam_x in [w * 0.22, w * 0.79]:
		draw_line(Vector2(seam_x, 0.0), Vector2(seam_x, h),
			Color(0.0, 0.0, 0.0, 0.05), 2.0)

	# --- the lamp: a soft pool from above the top edge, falling to nothing
	var cx := w * 0.5
	var cy := -h * 0.18
	var steps := 26
	for i in steps:
		var t := float(i) / float(steps)
		var radius := lerpf(w * 0.62, w * 0.05, t)
		draw_circle(Vector2(cx, cy), radius, Color(LAMP.r, LAMP.g, LAMP.b, 0.010))

	# --- grain: aggregate in the concrete, plus a little dirt
	for i in 1500:
		var p := Vector2(_rng.randf() * w, _rng.randf() * h)
		var s := _rng.randf_range(1.0, 2.6)
		var light := _rng.randf() < 0.45
		var a := _rng.randf_range(0.015, 0.05)
		var c := Color(1.0, 0.97, 0.92, a) if light else Color(0.0, 0.0, 0.0, a)
		draw_rect(Rect2(p, Vector2(s, s)), c)

	# --- dust caught in the lamp light
	for i in 70:
		var p := Vector2(cx + _rng.randfn(0.0, w * 0.24), _rng.randf_range(0.0, h * 0.6))
		var a := _rng.randf_range(0.03, 0.12)
		draw_circle(p, _rng.randf_range(0.6, 1.6), Color(1.0, 0.94, 0.80, a))

	# --- vignette: four gradient quads, black into nothing
	var v := Color(0, 0, 0, 0.62)
	var clear := Color(0, 0, 0, 0.0)
	var edge := minf(w, h) * 0.30
	_quad(Rect2(0.0, 0.0, w, edge), v, v, clear, clear)
	_quad(Rect2(0.0, h - edge, w, edge), clear, clear, v, v)
	_quad(Rect2(0.0, 0.0, edge * 0.8, h), v, clear, clear, v)
	_quad(Rect2(w - edge * 0.8, 0.0, edge * 0.8, h), clear, v, v, clear)

## One rectangle with a colour per corner, which is all a gradient is.
func _quad(rect: Rect2, tl: Color, tr: Color, br: Color, bl: Color) -> void:
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	draw_polygon(pts, PackedColorArray([tl, tr, br, bl]))
