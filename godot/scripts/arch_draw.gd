extends Node2D
# Procedural castle backdrop painter.
# Everything here is drawn from shapes and colours in code, so it carries no external art and no licence question.
# One instance per depth band, baked once into a SubViewport by world.gd (so it costs nothing per frame).
# depth 0 = far plane (low contrast, hazy), 1 = mid, 2 = near (darkest silhouette, most contrast).
# fog_only = true draws only the haze layer, which sits in front of that band's art (fog between the planes).

var depth := 0
var fog_only := false
var tint := Color(0.42, 0.36, 0.58)
var fogc := Color(0.56, 0.62, 0.80)
var seed_i := 0
var wall_a := 0.62
const W := 1152.0
const H := 648.0


func _h(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263 + seed_i * 2246822519) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


func _draw() -> void:
	if fog_only:
		_fog()
		return
	var n: int = [4, 3, 2][depth]
	var sp := W / float(n)
	var darken: float = [0.30, 0.46, 0.62][depth]
	var pw: float = [30.0, 52.0, 96.0][depth]
	var base_y: float = H * [0.80, 0.88, 0.94][depth]
	var arch_top: float = H * [0.30, 0.22, 0.12][depth]
	var spring: float = H * [0.62, 0.54, 0.44][depth]
	# the wall itself, one flat wash so the plane reads as a single value block
	var wall := tint.lerp(Color(0.06, 0.05, 0.10), darken)
	draw_rect(Rect2(0, 0, W, H), Color(wall.r, wall.g, wall.b, wall_a))
	draw_rect(Rect2(0, 0, W, H), Color(wall.r, wall.g, wall.b, 1.0))
	# faint ashlar coursing so the wall is never a flat untextured surface
	var cy := 0.0
	var ci := 0
	while cy < base_y:
		var ch := 26.0 + 10.0 * _h(ci, 3)
		var line := wall.lightened(0.05) if ci % 2 == 0 else wall.darkened(0.10)
		draw_line(Vector2(0, cy), Vector2(W, cy), Color(line.r, line.g, line.b, 0.55), 1.0)
		var bx := 0.0
		var bi2 := 0
		while bx < W:
			var bw := 40.0 + 34.0 * _h(ci * 31 + bi2, 7)
			draw_line(Vector2(bx, cy), Vector2(bx, cy + ch), Color(line.r, line.g, line.b, 0.35), 1.0)
			bx += bw
			bi2 += 1
		cy += ch
		ci += 1
	# window glow behind the arcade: warm light that makes the depth read
	for i in n:
		var cx := (i + 0.5) * sp
		var wy: float = arch_top + 34.0
		var wh: float = spring - wy - 10.0
		var ww: float = pw * 0.62
		if wh < 30.0:
			continue
		var lit: float = _h(i, 11)
		if lit < 0.32:
			continue
		var warm := Color(1.0, 0.74, 0.40).lerp(Color(0.85, 0.55, 0.95), _h(i, 12) * 0.45)
		for g in 6:
			var k := 1.0 - float(g) / 6.0
			var gw := ww * (1.0 + float(g) * 0.55)
			var gh := wh * (1.0 + float(g) * 0.22)
			draw_rect(Rect2(cx - gw * 0.5, wy + wh - gh, gw, gh), Color(warm.r, warm.g, warm.b, 0.05 + 0.03 * (1.0 - k)))
		draw_rect(Rect2(cx - ww * 0.5, wy, ww, wh), Color(warm.r, warm.g, warm.b, 0.20))
		draw_rect(Rect2(cx - ww * 0.18, wy + 4, ww * 0.36, wh - 8), Color(warm.r, warm.g, warm.b, 0.16))
	# arches spanning bay to bay
	for i in n:
		var a := i * sp + pw * 0.5
		var b := (i + 1) * sp - pw * 0.5
		_arch(a, b, arch_top, spring, darken, i)
	# piers, capitals and plinths in front of the arcade
	for i in n + 1:
		var cx := i * sp
		var w := pw * (0.86 + 0.28 * _h(i, 5))
		_pier(cx, w, base_y, arch_top, darken, i)
	# string course across the wall at the springing line
	var sc := wall.lightened(0.10)
	draw_rect(Rect2(0, spring - 6.0, W, 5.0), Color(sc.r, sc.g, sc.b, 0.75))
	draw_rect(Rect2(0, spring - 1.0, W, 2.0), Color(0, 0, 0, 0.45))
	# value falloff: the plane sinks into shadow at the bottom and at the very top
	var band := 12
	for s in band:
		var t := float(s) / float(band)
		var a2 := 0.30 * (1.0 - t)
		draw_rect(Rect2(0, H - (s + 1) * (H * 0.20 / band), W, H * 0.20 / band + 1.0), Color(0.02, 0.01, 0.05, a2 * 0.6))
		draw_rect(Rect2(0, s * (H * 0.14 / band), W, H * 0.14 / band + 1.0), Color(0.02, 0.01, 0.05, a2 * 0.7))


func _pier(cx: float, w: float, base_y: float, arch_top: float, darken: float, i: int) -> void:
	var body := tint.lerp(Color(0.09, 0.08, 0.14), darken * 0.72)
	var lit := body.lightened(0.30)
	var shad := body.darkened(0.35)
	var x0 := cx - w * 0.5
	# shaft
	draw_rect(Rect2(x0, arch_top - 10.0, w, base_y - arch_top + 10.0), Color(body.r, body.g, body.b, 1.0))
	# light from the upper left: lit left edge, dark right edge
	draw_rect(Rect2(x0, arch_top - 10.0, maxf(2.0, w * 0.14), base_y - arch_top + 10.0), Color(lit.r, lit.g, lit.b, 0.85))
	draw_rect(Rect2(x0 + w - maxf(2.0, w * 0.18), arch_top - 10.0, maxf(2.0, w * 0.18), base_y - arch_top + 10.0), Color(shad.r, shad.g, shad.b, 0.9))
	# capital and plinth
	var cw := w * 1.42
	draw_rect(Rect2(cx - cw * 0.5, arch_top - 22.0, cw, 16.0), Color(body.r * 1.1, body.g * 1.1, body.b * 1.1, 1.0))
	draw_rect(Rect2(cx - cw * 0.5, arch_top - 22.0, cw, 3.0), Color(lit.r, lit.g, lit.b, 0.95))
	draw_rect(Rect2(cx - cw * 0.5, arch_top - 8.0, cw, 3.0), Color(0, 0, 0, 0.5))
	var bw := w * 1.5
	draw_rect(Rect2(cx - bw * 0.5, base_y - 18.0, bw, 18.0), Color(body.r * 0.9, body.g * 0.9, body.b * 0.9, 1.0))
	draw_rect(Rect2(cx - bw * 0.5, base_y - 18.0, bw, 3.0), Color(lit.r, lit.g, lit.b, 0.8))
	# a couple of stone joints so the shaft is not a clean rectangle
	for k in 3:
		var jy: float = arch_top + 26.0 + (_h(i * 7 + k, 13) * (base_y - arch_top - 60.0))
		draw_line(Vector2(x0, jy), Vector2(x0 + w, jy), Color(0, 0, 0, 0.35), 1.0)


func _arch(a: float, b: float, arch_top: float, spring: float, darken: float, i: int) -> void:
	# a band of voussoirs following a semicircular arch from pier a to pier b
	var cx := (a + b) * 0.5
	var rx := (b - a) * 0.5
	var ry: float = (spring - arch_top) * 0.9
	var body := tint.lerp(Color(0.10, 0.09, 0.15), darken * 0.62)
	var lit := body.lightened(0.28)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var steps := 18
	for s in steps + 1:
		var t := float(s) / float(steps)
		var an := PI * (1.0 - t)
		outer.append(Vector2(cx + cos(an) * (rx + 7.0), spring - sin(an) * (ry + 7.0)))
		inner.append(Vector2(cx + cos(an) * rx, spring - sin(an) * ry))
	var band := PackedVector2Array()
	for p in outer:
		band.append(p)
	for s in range(inner.size() - 1, -1, -1):
		band.append(inner[s])
	draw_colored_polygon(band, Color(body.r, body.g, body.b, 1.0))
	# lit inner edge (upper-left of the curve catches the light)
	var lite := PackedVector2Array()
	for s in steps + 1:
		var t := float(s) / float(steps)
		var an := PI * (1.0 - t)
		lite.append(Vector2(cx + cos(an) * rx, spring - sin(an) * ry))
	if lite.size() > 1:
		draw_polyline(lite, Color(lit.r, lit.g, lit.b, 0.75), 2.0)
	# keystone
	var kx := cx
	draw_rect(Rect2(kx - 6.0, spring - ry - 12.0, 12.0, 14.0), Color(body.r * 1.15, body.g * 1.15, body.b * 1.15, 1.0))


func _fog() -> void:
	# haze in front of this plane: strongest at the base, so each plane separates from the one behind it
	var a0: float = [0.42, 0.30, 0.16][depth]
	var top: float = [0.30, 0.40, 0.52][depth]
	var band := 26
	for s in band:
		var t := float(s) / float(band - 1)
		var y := H * top + (H - H * top) * t
		var a := a0 * (t * t)
		draw_rect(Rect2(0, y, W, H * (1.0 - top) / band + 1.0), Color(fogc.r, fogc.g, fogc.b, a / float(band) * 2.2))
	# a soft horizontal drift of mist over the whole plane
	for s in 5:
		var y2 := H * (0.42 + 0.10 * s)
		draw_rect(Rect2(0, y2, W, 40.0), Color(fogc.r, fogc.g, fogc.b, 0.018))
