extends Node2D

var t := 1.0
var dir := 1

func fire(d: int) -> void:
	dir = d
	t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if t < 1.0:
		t = minf(1.0, t + delta / 0.16)
		queue_redraw()

func _draw() -> void:
	if t >= 1.0:
		return
	var sweep := t
	var a0 := -2.2
	var a1 := a0 + 2.5 * minf(1.0, sweep * 1.6)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := 14
	for i in n + 1:
		var f := float(i) / n
		var a := lerpf(a0, a1, f)
		pts.append(Vector2(cos(a) * dir, sin(a)) * 62.0 + Vector2(0, -44))
		cols.append(Color(0.9, 0.82, 1.0, (1.0 - t) * f))
	draw_polyline_colors(pts, cols, 5.0 * (1.0 - t * 0.6), true)
