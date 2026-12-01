extends Control
# JS gold-frame HUD (gPanel/gBar port). Coordinates are the JS 960x540 logical view.
const GOLDL := Color("#ffd76a")
const BONE := Color("#e8e0c8")
const DIM := Color("#9a90b0")
var frame: Texture2D
var main: Node
var banner_name := ""
var banner_t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	frame = load("res://art/js/ui_frame.png")

func _process(d: float) -> void:
	if G.perf.contains("h"):
		visible = false
		return
	if main == null:
		main = get_tree().get_first_node_in_group("main")
	if main != null and main.get("world") != null and main.world.Z != null:
		var nm := String(main.world.Z.get("name", ""))
		if nm != banner_name:
			banner_name = nm
			banner_t = 5.5
	banner_t = maxf(0.0, banner_t - d)
	queue_redraw()

var dbg_on := OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("debug")

func _panel(x: float, y: float, w: float, h: float) -> void:
	draw_rect(Rect2(x, y, w, h), Color(0.031, 0.02, 0.055, 0.94))
	if frame == null:
		draw_rect(Rect2(x + 3.5, y + 3.5, w - 7, h - 7), Color("#c9a227"), false, 1.5)
		return
	var c := 7.0
	var fw := float(frame.get_width())
	var fh := float(frame.get_height())
	draw_texture_rect_region(frame, Rect2(x, y, c, c), Rect2(0, 0, c, c))
	draw_texture_rect_region(frame, Rect2(x + w - c, y, c, c), Rect2(fw - c, 0, c, c))
	draw_texture_rect_region(frame, Rect2(x, y + h - c, c, c), Rect2(0, fh - c, c, c))
	draw_texture_rect_region(frame, Rect2(x + w - c, y + h - c, c, c), Rect2(fw - c, fh - c, c, c))
	var tx := c
	while tx < w - c:
		var cw := minf(fw - 2 * c, w - c - tx)
		draw_texture_rect_region(frame, Rect2(x + tx, y, cw, c), Rect2(c, 0, cw, c))
		draw_texture_rect_region(frame, Rect2(x + tx, y + h - c, cw, c), Rect2(c, fh - c, cw, c))
		tx += fw - 2 * c
	var ty := c
	while ty < h - c:
		var ch := minf(fh - 2 * c, h - c - ty)
		draw_texture_rect_region(frame, Rect2(x, y + ty, c, ch), Rect2(0, c, c, ch))
		draw_texture_rect_region(frame, Rect2(x + w - c, y + ty, c, ch), Rect2(fw - c, c, c, ch))
		ty += fh - 2 * c

func _bar(x: float, y: float, w: float, h: float, f: float, c1: Color, c2: Color) -> void:
	f = clampf(f, 0.0, 1.0)
	var i := maxf(1.5, minf(3.0, (h - 2.0) / 2.0))
	draw_rect(Rect2(x, y, w, h), Color("#080510"))
	if f > 0.0:
		var fwid := (w - 2 * i) * f
		var hh := h - 2 * i
		draw_rect(Rect2(x + i, y + i, fwid, hh * 0.5), c1)
		draw_rect(Rect2(x + i, y + i + hh * 0.5, fwid, hh * 0.5), c1.lerp(c2, 0.8))
	draw_rect(Rect2(x - 0.5, y - 0.5, w + 1, h + 1), Color("#c9a227"), false, 1.0)

func _t(s: String, x: float, y: float, sz: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f := get_theme_default_font()
	draw_string_outline(f, Vector2(x, y), s, align, w, sz, 3, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(x, y), s, align, w, sz, col)

func _motes() -> void:
	var t := Time.get_ticks_msec() / 16.0
	for i in 46:
		var r1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var r2 := fposmod(sin(i * 78.233) * 12345.6, 1.0)
		var px := fposmod(r1 * 960.0 + sin(t * 0.01 + i) * 14.0, 960.0)
		var py := 480.0 - fposmod(r2 * 540.0 + t * (0.35 + r1 * 0.5), 440.0)
		var sz := 1.5 + r1 * 2.5
		draw_rect(Rect2(px, py, sz, sz), Color(0.47, 0.78, 1.0, 0.22))

func _draw() -> void:
	_motes()
	if main == null or main.get("hero") == null:
		return
	var h = main.hero
	var lv: int = G.level
	_panel(8, 6, 238, 62)
	_bar(72, 12, 166, 14, float(h.hp) / float(maxi(1, h.max_hp)), Color("#ff7a66"), Color("#8e1414"))
	_t("%d / %d" % [maxi(0, h.hp), h.max_hp], 72, 23, 11, BONE, HORIZONTAL_ALIGNMENT_CENTER, 166)
	_bar(72, 31, 80, 7, h.stam / h.max_stam, Color("#e8c85a") if h.stam < 20.0 else Color("#b8d468"), Color("#8a6a1a") if h.stam < 20.0 else Color("#5e7a1e"))
	_bar(158, 31, 80, 7, G.mp / maxf(1.0, float(G.max_mp())), Color("#7aa0ff"), Color("#1e3a8a"))
	_bar(72, 42, 166, 5, minf(1.0, float(G.xp) / float(lv * 60)), Color("#f0c860"), Color("#8a6a10"))
	_t("Lv %d" % lv, 16, 23, 13, GOLDL)
	_t("XP %d/%d" % [G.xp, lv * 60], 16, 41, 10, DIM)
	_t("GOLD %d" % G.gold, 16, 60, 11, GOLDL)
	_t("POTIONS %d" % G.potions, 88, 60, 11, Color("#8fd48a"))
	_t("HEARTS %d" % G.hearts, 100, 60, 11, Color("#ff8fa8"), HORIZONTAL_ALIGNMENT_RIGHT, 138)
	_panel(8, 72, 238, 22)
	_bar(34, 79, 52, 7, G.hunger / 100.0, Color("#e8a85a"), Color("#8a5a1a"))
	_bar(106, 79, 52, 7, G.thirst / 100.0, Color("#5ac8e8"), Color("#1a6a8a"))
	_bar(178, 79, 52, 7, G.blood / 100.0, Color("#e85a7a"), Color("#8a1a30"))
	_t("FD", 16, 85, 10, Color("#a89c86"))
	_t("WT", 88, 85, 10, Color("#a89c86"))
	_t("BL", 160, 85, 10, Color("#a89c86"))
	if banner_t > 0.0:
		var a := 1.0 if banner_t > 1.0 else banner_t
		modulate.a = 1.0
		var col := Color(1, 1, 1, a)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_panel(350, 4, 260, 42)
		_t(banner_name.to_upper(), 350, 28, 22, Color(GOLDL, a), HORIZONTAL_ALIGNMENT_CENTER, 260)

	for tb in [["MAP", 784.0, 52.0], ["GEAR", 840.0, 52.0], ["SHOP", 896.0, 56.0]]:
		_panel(tb[1], 4, tb[2], 24)
		_t(tb[0], tb[1], 20, 12, GOLDL, HORIZONTAL_ALIGNMENT_CENTER, tb[2])
	if dbg_on:
		_t("FPS %d  hero x %d  cam x %d" % [Engine.get_frames_per_second(), int(main.hero.global_position.x), int(main.cam.get_screen_center_position().x)], 12, 428, 11, Color("#9fe8ff"))
		for i in G.dbg_lines.size():
			_t(G.dbg_lines[i], 12, 440 + i * 12, 11, Color("#9fe8ff"))
	if main.boss_ref != null and is_instance_valid(main.boss_ref) and not main.boss_ref.dead:
		var bo = main.boss_ref
		_panel(310, 78, 340, 32)
		_bar(326, 94, 308, 9, float(bo.hp) / float(maxi(1, bo.max_hp)), Color("#ff6a5e"), Color("#7e1010"))
		_t(String(bo.d.get("name", "BOSS")), 310, 92, 14, Color("#ffb3ab"), HORIZONTAL_ALIGNMENT_CENTER, 340)
	_mini()
	_goal(h)

func _goal(h) -> void:
	if h.hp <= 0 or main.cam == null:
		return
	var boss: bool = main.arena_on or main.boss_ref != null
	var ex: float = main.world.width - 62.0
	var txt := "DEFEAT THE BOSS TO BREAK THE SEAL" if boss else "GOAL: reach the EXIT >> %d m" % maxi(0, roundi(absf(ex - h.global_position.x) / 10.0))
	var f := get_theme_default_font()
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0
	draw_rect(Rect2(480.0 - tw / 2.0, 50, tw, 22), Color(0.031, 0.016, 0.063, 0.62))
	draw_string(f, Vector2(480.0 - tw / 2.0, 65), txt, HORIZONTAL_ALIGNMENT_CENTER, tw, 13, Color("#ffe29a"))
	if boss:
		return
	var cl: float = main.cam.get_screen_center_position().x - 480.0
	var sx := ex - cl
	var pul := sin(Time.get_ticks_msec() * 0.12 / 16.0) * 6.0
	if sx > 900.0 or sx < 60.0:
		var right := sx > 480.0
		var ax := (960.0 - 44.0 + pul) if right else (44.0 - pul)
		var ay := 240.0
		var dr := 1.0 if right else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax + dr * 22, ay), Vector2(ax - dr * 8, ay - 20), Vector2(ax - dr * 8, ay + 20)]), Color(1, 0.82, 0.43, 0.9))
		draw_string(f, Vector2(ax - 20, ay + 38), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color("#ffe29a"))
	else:
		var fy: float = 470.0 - main.cam.get_screen_center_position().y + 270.0
		draw_colored_polygon(PackedVector2Array([Vector2(sx, fy - 150 + pul), Vector2(sx - 14, fy - 176 + pul), Vector2(sx + 14, fy - 176 + pul)]), Color(1, 0.82, 0.43, 0.9))


const MAPPOS := [[70,205],[160,205],[250,125],[345,125],[440,205],[535,125],[630,285],[725,285],[815,205],[895,125]]
const MAPSUB := {10:[245,205],11:[440,285],12:[620,365],13:[345,205],14:[860,285]}

func _map_nodes() -> Array:
	var n: Array = []
	var zs: Array = Db.zones()
	for i in zs.size():
		if i < 10:
			n.append(Vector2(MAPPOS[i][0], MAPPOS[i][1]))
		elif MAPSUB.has(i):
			n.append(Vector2(MAPSUB[i][0], MAPSUB[i][1]))
		else:
			var pi := int(zs[i].get("parent", 0))
			n.append(n[pi] + Vector2(0, 100))
	return n

func _mini() -> void:
	# JS drawMini: zone graph, current zone pulsing red. Unvisited zones drawn dim (seen-zone tracking not ported).
	if main.ui.is_open():
		return
	var mx := 808.0
	var my := 34.0
	var mw := 144.0
	var mh := 88.0
	_panel(mx, my, mw, mh)
	var N := _map_nodes()
	var x0 := 1e9
	var x1 := -1e9
	var y0 := 1e9
	var y1 := -1e9
	for v in N:
		x0 = minf(x0, v.x)
		x1 = maxf(x1, v.x)
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	var sc := minf((mw - 22.0) / (x1 - x0), (mh - 22.0) / (y1 - y0))
	var P := func(v: Vector2) -> Vector2: return Vector2(mx + 11.0 + (v.x - x0) * sc, my + 11.0 + (v.y - y0) * sc)
	var cz: int = main.cur_zone
	var zs: Array = Db.zones()
	for i in range(1, N.size()):
		var u := i - 1 if i < 10 else int(zs[i].get("parent", 0))
		var both := i <= cz and u <= cz
		var a := 0.85 if both else (0.34 if (i <= cz or u <= cz) else 0.16)
		draw_line(P.call(N[u]), P.call(N[i]), Color(0.67, 0.59, 0.86, a), 1.5)
	for i in N.size():
		var p: Vector2 = P.call(N[i])
		var seen := i <= cz
		if not seen and i != cz:
			draw_rect(Rect2(p.x - 1.5, p.y - 1.5, 3, 3), Color(0.49, 0.43, 0.65, 0.55))
			continue
		draw_rect(Rect2(p.x - 4, p.y - 3.5, 8, 7), Color("#ffd54f") if i == cz else Color("#a894c8"))
	if cz < N.size():
		var cp: Vector2 = P.call(N[cz])
		var pu := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		draw_rect(Rect2(cp.x - 5, cp.y - 4.5, 10, 9), Color(1.0, 0.33, 0.33, 0.5 + 0.5 * pu), false, 1.5)
