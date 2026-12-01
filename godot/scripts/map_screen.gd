extends Control
# Full-screen zone-graph map (port of JS drawMap, index.html ~1268-1306).
# 960x540 canvas space. View mode (M) and travel mode (opened at a waystone).
signal closed
var main
var travel_mode := false
var t := 0.0

const MAIN := 10
const MAPPOS := [[70,205],[160,205],[250,125],[345,125],[440,205],[535,125],[630,285],[725,285],[815,205],[895,125]]
const MAPSUB := {10:[245,205],11:[440,285],12:[620,365],13:[345,205],14:[860,285]}
const RELIC_NAME := {"dj": "WING", "ad": "DASH", "gl": "GLIDE"}
const GOLD := Color("#c9a227")
const GOLDL := Color("#ffd54f")
const BONE := Color("#d8cfc0")

var regions: Array = []
func _region(zi: int) -> Dictionary:
	if regions.is_empty():
		var f := FileAccess.open("res://data/regions.json", FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Array:
				regions = j
	if zi >= 0 and zi < mini(MAIN, regions.size()):
		return regions[zi]
	return {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	size = Vector2(960, 540)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false

func open(trav: bool) -> void:
	travel_mode = trav
	visible = true
	t = 0.0
	queue_redraw()

func close() -> void:
	visible = false
	closed.emit()

func _process(delta: float) -> void:
	if visible:
		t += delta
		queue_redraw()

# ---------- helpers ----------
func _nodes() -> Array:
	var n: Array = []
	var zs: Array = Db.zones()
	for i in zs.size():
		if i < MAIN:
			n.append(Vector2(MAPPOS[i][0], MAPPOS[i][1]))
		elif MAPSUB.has(i):
			n.append(Vector2(MAPSUB[i][0], MAPSUB[i][1]))
		else:
			var pi := int(zs[i].get("parent", 0))
			n.append(n[pi] + Vector2(0, 100))
	return n

func _seen(i: int) -> bool:
	return i == main.cur_zone or bool(G.seen.get(str(i), false)) or i < main.cur_zone

func _panel(x: float, y: float, w: float, h: float) -> void:
	draw_rect(Rect2(x, y, w, h), Color(0.031, 0.016, 0.063, 0.92))
	draw_rect(Rect2(x, y, w, h), GOLD, false, 1.0)

func _t(txt: String, x: float, y: float, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0) -> void:
	var f := get_theme_default_font()
	if width < 0.0:
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var px: float = x - tw * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else x
		draw_string_outline(f, Vector2(px, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(px, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	else:
		draw_string_outline(f, Vector2(x, y), txt, align, width, size, 3, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(x, y), txt, align, width, size, col)

func _fit(txt: String, cx: float, y: float, maxw: float, size: int, col: Color) -> void:
	var f := get_theme_default_font()
	var s := size
	while s > 6 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > maxw:
		s -= 1
	_t(txt, cx, y, s, col)

func _dash(a: Vector2, b: Vector2, col: Color, w: float, dash := 6.0, gap := 5.0) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var dir := d / L
	var p := 0.0
	while p < L:
		var q := minf(L, p + dash)
		draw_line(a + dir * p, a + dir * q, col, w)
		p = q + gap

func _poly(pts: Array, col: Color, w: float) -> void:
	for i in pts.size() - 1:
		draw_line(pts[i], pts[i + 1], col, w)

# ---------- draw ----------
func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.024, 0.016, 0.055, 0.97))
	_panel(220, 18, 520, 52)
	_t("Waystone Travel" if travel_mode else "Map of the Eternal Castle", 480, 52, 26, GOLDL)

	var N := _nodes()
	var zs: Array = Db.zones()
	var cw := 76.0
	var chh := 62.0

	# main line: elbow connectors
	for i in range(1, MAIN):
		var a: Vector2 = N[i - 1]
		var b: Vector2 = N[i]
		var mx := (a.x + b.x) * 0.5
		var pts := [a, Vector2(mx, a.y), Vector2(mx, b.y), b]
		_poly(pts, Color("#120c22"), 9.0)
		_poly(pts, Color("#5a4a78"), 3.0)

	# branch lines: dashed, relic coloured, labelled
	for i in range(MAIN, N.size()):
		var n: Vector2 = N[i]
		var pi := int(zs[i].get("parent", 0))
		var pn: Vector2 = N[pi]
		var need := String(zs[i].get("need", ""))
		var col: Color = Color("#ffd08a") if need == "dj" else (Color("#ffaa50") if need == "ad" else Color("#be8cff"))
		_dash(pn, n, col, 2.0)
		# label offset off the line and outside both cards, on a dark pill so it stays legible
		var lbl := String(RELIC_NAME.get(need, ""))
		var dir := (n - pn).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		if nrm.y > 0.0:
			nrm = -nrm
		var mid := (pn + n) * 0.5
		var lw := get_theme_default_font().get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var lp := mid + nrm * 14.0
		if absf(dir.y) > 0.7:
			lp = mid + Vector2(24.0 + lw * 0.5, 0.0)
		lp.x = clampf(lp.x, 24.0 + lw * 0.5, 936.0 - lw * 0.5)
		lp.y = clampf(lp.y, 88.0, 380.0)
		draw_rect(Rect2(lp.x - lw * 0.5 - 3.0, lp.y - 10.0, lw + 6.0, 13.0), Color(0.06, 0.04, 0.12, 0.92))
		_t(lbl, lp.x, lp.y, 10, col)

	# nodes
	for i in N.size():
		var n: Vector2 = N[i]
		var cur: bool = i == main.cur_zone
		var seen := _seen(i)
		var fill: Color = Color("#2a1438") if cur else (Color("#191325") if seen else Color("#14101f"))
		var edge: Color = GOLD if cur else (Color("#5d4d7e") if seen else Color("#3a3050"))
		draw_rect(Rect2(n.x - cw * 0.5, n.y - chh * 0.5, cw, chh), fill)
		draw_rect(Rect2(n.x - cw * 0.5, n.y - chh * 0.5, cw, chh), edge, false, 3.0 if cur else 2.0)
		var tcol: Color = GOLDL if cur else (Color("#b3a3cc") if seen else Color("#6a6080"))
		var label := (("%d. " % (i + 1)) if i < MAIN else "") + String(zs[i].get("name", ""))
		_fit(label if (seen or cur) else "? ? ?", n.x, n.y - 14.0, cw - 8.0, 10, tcol)
		if cur:
			_t("YOU ARE HERE", n.x, n.y + 4.0, 9, Color("#ff5252"))
		# waystones
		var ways: Array = zs[i].get("ways", [])
		for k in ways.size():
			var w: Dictionary = ways[k]
			var px := n.x + (15.0 if k > 0 else -15.0)
			var py := n.y + 26.0
			var on: bool = G.ways.has(String(w.get("id", "")))
			if on:
				var pu := 0.5 + 0.5 * sin(t * 4.0 + k)
				draw_circle(Vector2(px, py), 9.0 if travel_mode else 6.0, Color(1.0, 0.81, 0.51, 0.55 + 0.4 * pu))
				draw_circle(Vector2(px, py), 3.0, Color("#fff0c8"))
			else:
				draw_circle(Vector2(px, py), 5.0, Color("#3a3a50"))

	# footer
	var rl: String = "RELICS:  WING %s   DASH %s   GLIDE %s      WAYSTONES: %d / %d" % [
		"[X]" if G.relics.has("dj") else "[ ]",
		"[X]" if G.relics.has("ad") else "[ ]",
		"[X]" if G.relics.has("gl") else "[ ]",
		G.ways.size(), Db.D["ALLWAYS"].size()]
	_t(rl, 480, 422, 14, BONE)
	_t("dashed line = branch gate (needs the named relic)", 480, 398, 11, Color("#9a90b0"))
	_t("tap a glowing waystone to travel there" if travel_mode else "branches open with relics found in the castle. Walk left from a branch to return.", 480, 444, 13, BONE)
	_t("tap anywhere else to close", 480, 500, 11, Color("#8a80a0"))
	# story region for the current zone (data/regions.json, from the story document)
	var rg := _region(main.cur_zone)
	if not rg.is_empty():
		_t("REGION %d: %s   BOSS: %s" % [int(rg["n"]), String(rg["en"]).to_upper(), String(rg["boss_en"])], 480, 470, 12, GOLDL)

# ---------- input ----------
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		handle_click(e.position)
		accept_event()
	elif e is InputEventKey and e.pressed and (e.keycode == KEY_ESCAPE or e.keycode == KEY_M):
		close()
		accept_event()

func handle_click(p: Vector2) -> void:
	if not visible:
		return
	if true:
		if travel_mode:
			var N := _nodes()
			var zs: Array = Db.zones()
			for i in N.size():
				var ways: Array = zs[i].get("ways", [])
				for k in ways.size():
					var w: Dictionary = ways[k]
					if not G.ways.has(String(w.get("id", ""))):
						continue
					var wp := Vector2(N[i].x + (15.0 if k > 0 else -15.0), N[i].y + 26.0)
					if p.distance_to(wp) < 18.0:
						_do_travel(i, w)
						return
		close()

func _do_travel(zi: int, w: Dictionary) -> void:
	var x := float(w.get("x", 0.0)) + 70.0
	close()
	G.ways[String(w.get("id", ""))] = true
	main.load_zone(zi, x)
	main.say("WAYSTONE TRAVEL - " + String(Db.zones()[zi].get("name", "")))
	G.save()
