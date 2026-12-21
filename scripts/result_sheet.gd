extends Control

## The page: one sheet of aged intake paper, torn along the top edge, punched at
## the corners, ruled like a ledger, and running off the bottom of the frame.
##
## The light on it comes from the same lamp as the wall behind it, so the sheet
## is brightest just under its top edge and falls away toward the corners. That
## falloff is what makes it read as a thing lying on a table instead of a panel
## floating in a window, which is the whole point of the screen.
##
## The rulings are drawn here and not in the scene: they have to run the full
## width of the paper, under the text, the way they would on the real thing.

## Where the sheet sits, as a fraction of the frame. The scene's margins use the
## same numbers, so the words always land on the paper.
const LEFT := 0.042
const RIGHT := 0.958
const TOP := 0.050

const PAPER := Color(0.815, 0.752, 0.618)
const INK := Color(0.115, 0.100, 0.082)

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 8.0 or h < 8.0:
		return
	_rng.seed = 7712026

	var left := w * LEFT
	var right := w * RIGHT
	var top := h * TOP
	var bottom := h + 26.0
	var cx := w * 0.5
	var cy := top - h * 0.16

	# --- shadow: the page sits on the concrete, so it drops one
	for i in 8:
		var grow := float(i) * 5.0
		var a := 0.10 - float(i) * 0.012
		var r := Rect2(left - grow, top + 4.0 + grow * 0.4,
			(right - left) + grow * 2.0, (bottom - top) + grow)
		_quad(r, Color(0, 0, 0, a), Color(0, 0, 0, a), Color(0, 0, 0, a), Color(0, 0, 0, a))

	# --- the sheet body: a grid of quads lit by the lamp above it
	var grid_x := 22
	var grid_y := 16
	for gx in grid_x:
		for gy in grid_y:
			var x0 := lerpf(left, right, float(gx) / float(grid_x))
			var x1 := lerpf(left, right, float(gx + 1) / float(grid_x))
			var y0 := lerpf(top, bottom, float(gy) / float(grid_y))
			var y1 := lerpf(top, bottom, float(gy + 1) / float(grid_y))
			_quad(Rect2(x0, y0, x1 - x0, y1 - y0),
				_lit(x0, y0, cx, cy, w, h), _lit(x1, y0, cx, cy, w, h),
				_lit(x1, y1, cx, cy, w, h), _lit(x0, y1, cx, cy, w, h))

	# --- the torn top edge: ragged teeth standing up over the wall, which is
	# what makes the top read as ripped rather than cut
	var steps := 74
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var x0 := lerpf(left, right, t0)
		var x1 := lerpf(left, right, t1)
		var bite := 1.4 + absf(sin(t0 * 7.0 + 0.4)) * 2.6 + _rng.randf_range(0.0, 3.4)
		if absf(t0 - 0.34) < 0.015:
			bite += 5.0
		if absf(t0 - 0.71) < 0.012:
			bite += 3.5
		var base := _lit(x0, top, cx, cy, w, h).darkened(0.12)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, top + 1.0), Vector2(x1, top + 1.0),
			Vector2((x0 + x1) * 0.5, top - bite)]), base)
	# the shadow the tear throws down onto the page
	draw_line(Vector2(left, top + 0.6), Vector2(right, top + 0.6),
		Color(0.26, 0.20, 0.12, 0.40), 1.2)

	# --- the ledger's rulings: faint lines the whole page wide, so the paper is
	# a ruled sheet and not an empty field
	var rule_y := top + (bottom - top) * 0.26
	while rule_y < bottom:
		draw_line(Vector2(left + 2.0, rule_y), Vector2(right - 2.0, rule_y),
			Color(INK.r, INK.g, INK.b, 0.08), 1.0)
		rule_y += 30.0
	# the margin rule down the left, double like a bound ledger
	draw_line(Vector2(left + 52.0, top + 6.0), Vector2(left + 52.0, bottom),
		Color(INK.r, INK.g, INK.b, 0.10), 1.0)
	draw_line(Vector2(left + 55.0, top + 6.0), Vector2(left + 55.0, bottom),
		Color(INK.r, INK.g, INK.b, 0.06), 1.0)

	# --- paper fibre and age spots
	for i in 2600:
		var p := Vector2(_rng.randf_range(left, right), _rng.randf_range(top, bottom))
		var dark := _rng.randf() < 0.62
		var a := _rng.randf_range(0.010, 0.055)
		var c := Color(0.30, 0.24, 0.16, a) if dark else Color(1.0, 0.97, 0.90, a * 0.7)
		draw_rect(Rect2(p, Vector2(_rng.randf_range(1.0, 3.2), 1.0)), c)

	# --- a couple of old ring stains, low and to the left, where a mug lived
	for i in 2:
		var center := Vector2(left + (right - left) * (0.17 + 0.09 * float(i)),
			bottom - h * (0.32 + 0.05 * float(i)))
		var radius := 40.0 + 14.0 * float(i)
		draw_circle(center, radius, Color(0.46, 0.34, 0.18, 0.045))
		draw_arc(center, radius, 0.0, TAU, 56, Color(0.40, 0.29, 0.15, 0.13), 2.2, true)
		draw_arc(center, radius - 3.5, 0.0, TAU, 56, Color(0.40, 0.29, 0.15, 0.06), 1.0, true)

	# --- one damp patch near the right edge, and the darker tide mark round it
	var damp := Vector2(right - (right - left) * 0.12, bottom - h * 0.20)
	draw_circle(damp, 86.0, Color(0.44, 0.34, 0.20, 0.05))
	draw_arc(damp, 86.0, 0.0, TAU, 64, Color(0.40, 0.30, 0.16, 0.08), 2.0, true)

	# --- punched holes at the top corners: this page came out of a file
	for hole_x in [left + 30.0, right - 30.0]:
		var hole := Vector2(hole_x, top + 26.0)
		draw_circle(hole, 7.0, Color(0.44, 0.39, 0.31, 0.6))
		draw_circle(hole, 4.8, Color(0.10, 0.09, 0.08, 0.92))
		draw_arc(hole, 8.0, 0.0, TAU, 26, Color(1.0, 0.96, 0.86, 0.35), 1.0, true)

	# --- the stitch line down the left edge, where the page was bound
	var stitch_y := top + 84.0
	while stitch_y < h - 40.0:
		draw_line(Vector2(left + 16.0, stitch_y), Vector2(left + 16.0, stitch_y + 12.0),
			Color(INK.r, INK.g, INK.b, 0.22), 1.4)
		stitch_y += 26.0

	# --- the page lifts a little at the right edge, so it is not a flat rectangle
	_quad(Rect2(right - 26.0, top, 26.0, bottom - top),
		Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.14), Color(0, 0, 0, 0.14), Color(0, 0, 0, 0.0))
	_quad(Rect2(left, top, 18.0, bottom - top),
		Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.12))

	# --- one fold crease across the lower third
	var crease_y := h * 0.82
	var crease := PackedVector2Array()
	for i in 41:
		var t := float(i) / 40.0
		crease.append(Vector2(lerpf(left, right, t),
			crease_y + sin(t * 6.0) * 1.6 + _rng.randf_range(-0.6, 0.6)))
	draw_polyline(crease, Color(0.33, 0.28, 0.20, 0.11), 1.0, true)

## The lamp's falloff over the sheet: brightest under the top edge, dimmer at the
## corners. Returned as the paper colour at that point.
func _lit(x: float, y: float, cx: float, cy: float, w: float, h: float) -> Color:
	var dx := (x - cx) / (w * 0.54)
	var dy := (y - cy) / (h * 0.72)
	var fall := exp(-(dx * dx + dy * dy) * 1.25)
	var light := 0.46 + 0.54 * fall
	return Color(PAPER.r * light, PAPER.g * light, PAPER.b * light, 1.0)

func _quad(rect: Rect2, tl: Color, tr: Color, br: Color, bl: Color) -> void:
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	draw_polygon(pts, PackedColorArray([tl, tr, br, bl]))
