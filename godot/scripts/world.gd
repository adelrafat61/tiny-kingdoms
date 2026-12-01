extends Node2D
# Builds one zone (or sub-zone) from the JS ZONES data: terrain, platforms, backdrop, props.
const FLOOR := 470.0

var Z: Dictionary = {}
var zone_idx := 0
var width := 3000.0
var segs: Array = []
var pits: Array = []
var plats: Array = []
var cols: PackedFloat32Array = PackedFloat32Array()
var chests: Array = []
var urns: Array = []
var ores: Array = []
var links: Array = []
var doors: Array = []
var ways: Array = []
var altars: Array = []
var shrines: Array = []
var lores: Array = []
var ladders: Array = []
var terrain_draw: Node2D
var props: Node2D
var glow: Node2D
var ghosts: Node2D
var ghost_tex: Texture2D
var glow_pts: Array = []
var glow_tex: GradientTexture2D
var decor: Array = []
var grade_mat: ShaderMaterial
var _pt := 0.0
var gdecor: Node2D
var sky_layer: CanvasLayer

func _col(s: String, fallback := Color(0, 0, 0, 0)) -> Color:
	if s.begins_with("#"):
		return Color(s)
	if s.begins_with("rgba") or s.begins_with("rgb"):
		var inner := s.substr(s.find("(") + 1, s.rfind(")") - s.find("(") - 1).split(",")
		if inner.size() >= 3:
			var a := float(inner[3]) if inner.size() > 3 else 1.0
			return Color(float(inner[0]) / 255.0, float(inner[1]) / 255.0, float(inner[2]) / 255.0, a)
	return fallback

func ground_raw(x: float) -> float:
	for p in pits:
		if x >= p["x0"] and x <= p["x1"]:
			return INF
	for s in segs:
		if s.get("dflt", false):
			continue
		if x >= s["x0"] and x <= s["x1"]:
			return float(s["y"])
	return FLOOR

func ground_y(x: float) -> float:
	var r := ground_raw(x)
	if r == INF:
		return INF
	var sm := 0.0
	for k in range(-8, 9):
		var v := ground_raw(x + k * 8.0)
		if v == INF or absf(v - r) > 125.0:
			v = r
		sm += v
	return sm / 17.0

func surface_y(x: float) -> float:
	# ground or stair surface, whichever is higher (used to place NPCs/props)
	var g := ground_y(x)
	if g == INF:
		return FLOOR
	for p in plats:
		if int(p.get("sl",0)) != 0 and x >= p["x"] - p["w"] / 2.0 and x <= p["x"] + p["w"] / 2.0:
			var t = (x - (p["x"] - p["w"] / 2.0)) / p["w"]
			var yy: float = p["y"] + 38.0 * ((1.0 - t) if p["sl"] > 0 else t)
			g = minf(g, yy)
	return g

func build(zi: int, data: Dictionary, sub: bool = false) -> void:
	zone_idx = zi
	Z = data
	width = float(Z.get("w", 3000))
	var T = Z.get("terra", null)
	segs = []
	pits = []
	if T != null:
		segs = (T["segs"] as Array).duplicate(true)
		pits = (T["pits"] as Array).duplicate(true)
	else:
		segs = [{"x0": 0, "x1": width, "y": FLOOR, "dflt": true}]
	plats = Z.get("plats", [])
	chests = (Z.get("chests", []) as Array).duplicate(true)
	urns = []
	for u in Z.get("urns", []):
		urns.append({"x": float(u[0]), "loot": String(u[1]), "dead": false})
	ores = []
	for o in Z.get("ores", []):
		ores.append({"x": float(o[0]), "kind": String(o[1]), "hp": 2})
	links = Z.get("links", [])
	doors = Z.get("doors", [])
	ways = Z.get("ways", [])
	altars = Z.get("altars", [])
	shrines = Z.get("shrines", [])
	lores = Z.get("lore", [])
	ladders = Z.get("ladders", [])
	# flatten around interaction points like the JS build
	var pts: Array = []
	for d in doors: pts.append(float(d["x"]))
	for l in ladders: pts.append(float(l["x"]))
	for w in Z.get("walls", []): pts.append(float(w["x"]))
	for e in Z.get("layout", []):
		var et := Db.etype(String(e[0]))
		if et.get("boss", false): pts.append(float(e[1]))
	for px in pts:
		segs.append({"x0": px - 90.0, "x1": px + 90.0, "y": FLOOR})
	segs.sort_custom(func(a, b): return a["x0"] < b["x0"])
	cols = PackedFloat32Array()
	var n := int(width / 8.0) + 2
	cols.resize(n)
	for i in n:
		cols[i] = ground_y(i * 8.0 + 4.0)
	_build_collision()
	_build_backdrop(sub)
	_build_decor()
	terrain_draw = Node2D.new()
	terrain_draw.z_index = -6
	terrain_draw.draw.connect(_draw_terrain)
	add_child(terrain_draw)
	terrain_draw.visible = not G.perf.contains("t")
	props = Node2D.new()
	props.z_index = -3
	props.draw.connect(_draw_props)
	add_child(props)
	props.visible = not G.perf.contains("p")
	# ground decor (flowers, shrubs, vines) never animates: its own canvas item, drawn once per zone instead of ~11x/s
	gdecor = Node2D.new()
	gdecor.z_index = -3
	gdecor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gdecor.draw.connect(func():
		var saved := props
		props = gdecor
		_draw_ground_decor()
		props = saved)
	add_child(gdecor)
	gdecor.visible = not G.perf.contains("p")
	glow = Node2D.new()
	glow.z_index = -2
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gm
	glow_tex = GradientTexture2D.new()
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 128
	glow_tex.height = 128
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 0.62, 0.25, 0.55), Color(1, 0.4, 0.12, 0.0)])
	glow_tex.gradient = gg
	glow.draw.connect(func():
		for g in glow_pts:
			var r: float = g.z
			glow.draw_texture_rect(glow_tex, Rect2(g.x - r, g.y - r, r * 2, r * 2), false, Color(1, 1, 1, g.w)))
	add_child(glow)
	# ambient drifting ghosts: GothicVania Cemetery Pack by ansimuz (CC0), decoration only, no collision
	ghost_tex = load("res://art/ext/ghost.png")
	ghosts = Node2D.new()
	ghosts.z_index = 2
	ghosts.draw.connect(_draw_ghosts)
	add_child(ghosts)
	# ground dressing: gravestones and bushes from the same CC0 pack (ansimuz), placed by a stable hash, skipped near interactables and pits
	var gv := load("res://art/ext/gv_props.png") as Texture2D
	var gvr := [Rect2(88, 2, 27, 39), Rect2(117, 2, 27, 40), Rect2(38, 2, 27, 33), Rect2(67, 2, 19, 38), Rect2(2, 2, 34, 29), Rect2(146, 2, 76, 65)]
	var keep: Array = []
	for w in ways: keep.append(float(w["x"]))
	for d in doors: keep.append(float(d["x"]))
	for c in chests: keep.append(float(c["x"]))
	for l in lores: keep.append(float(l["x"]))
	keep.append(340.0)
	var gvn := Node2D.new()
	gvn.z_index = 0
	gvn.modulate = Color(0.9, 0.95, 1.0)
	var gx := 260.0
	var gi := zone_idx * 7 + 3
	var items: Array = []
	while gx < width - 200.0:
		gi += 1
		var hv := fposmod(sin(float(gi) * 12.9898 + float(zone_idx) * 78.233) * 43758.5453, 1.0)
		var px := gx + hv * 160.0
		var ok := ground_y(px) != INF
		for k in keep:
			if absf(px - float(k)) < 110.0:
				ok = false
		if ok:
			var kind := int(hv * 6.0) % 6
			items.append([px, kind])
		gx += 300.0 + hv * 220.0
	gvn.draw.connect(func():
		for it in items:
			var rr: Rect2 = gvr[it[1]]
			var sc := 1.5 if it[1] < 5 else 1.2
			var sy := surface_y(float(it[0]))
			gvn.draw_texture_rect_region(gv, Rect2(float(it[0]) - rr.size.x * sc * 0.5, sy - rr.size.y * sc + 3.0, rr.size.x * sc, rr.size.y * sc), rr))
	add_child(gvn)
	if G.perf.contains("p"):
		gvn.visible = false
	if G.perf.contains("x"):
		ghosts.visible = false
		glow.visible = false
	_build_chunks()
	terrain_draw.queue_redraw()

func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	var sg := PackedVector2Array()
	var i := 0
	var n := cols.size()
	while i < n:
		if cols[i] == INF:
			i += 1
			continue
		var j := i
		while j + 1 < n and cols[j + 1] != INF:
			j += 1
		# surface polyline i..j
		for k in range(i, j):
			sg.append(Vector2(k * 8.0 + 4.0, cols[k]))
			sg.append(Vector2((k + 1) * 8.0 + 4.0, cols[k + 1]))
		# vertical edge walls
		var xl := i * 8.0 + 4.0
		var xr := j * 8.0 + 4.0
		if i > 0:
			sg.append(Vector2(xl, cols[i])); sg.append(Vector2(xl, FLOOR + 420.0))
		if j < n - 1:
			sg.append(Vector2(xr, cols[j])); sg.append(Vector2(xr, FLOOR + 420.0))
		i = j + 1
	# pit floors
	for p in pits:
		sg.append(Vector2(p["x0"], FLOOR + 420.0)); sg.append(Vector2(p["x1"], FLOOR + 420.0))
	# world edges
	sg.append(Vector2(0, -400)); sg.append(Vector2(0, FLOOR + 420.0))
	sg.append(Vector2(width, -400)); sg.append(Vector2(width, FLOOR + 420.0))
	# stairs and solid steps
	for p in plats:
		var x0: float = p["x"] - p["w"] / 2.0
		var x1: float = p["x"] + p["w"] / 2.0
		if int(p.get("sl", 0)) != 0:
			var yl: float = p["y"] + (38.0 if p["sl"] > 0 else 0.0)
			var yr: float = p["y"] + (0.0 if p["sl"] > 0 else 38.0)
			sg.append(Vector2(x0, yl)); sg.append(Vector2(x1, yr))
		elif int(p.get("st", 0)) != 0:
			sg.append(Vector2(x0, p["y"])); sg.append(Vector2(x1, p["y"]))
			sg.append(Vector2(x0, p["y"])); sg.append(Vector2(x0, FLOOR))
			sg.append(Vector2(x1, p["y"])); sg.append(Vector2(x1, FLOOR))
	var cs := CollisionShape2D.new()
	var sh := ConcavePolygonShape2D.new()
	sh.segments = sg
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	# one-way shelves
	for p in plats:
		if int(p.get("sl", 0)) != 0 or int(p.get("st", 0)) != 0:
			continue
		var b := StaticBody2D.new()
		b.collision_layer = 8
		b.collision_mask = 0
		b.position = Vector2(p["x"], p["y"] + 4.0)
		var c2 := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(maxf(p["w"] + 16.0, 80.0), 8.0)
		c2.shape = r
		c2.one_way_collision = true
		b.add_child(c2)
		add_child(b)

func _build_backdrop(sub: bool) -> void:
	var zb: Dictionary
	if sub:
		var zbg: Dictionary = Db.D["ZBG"][int(Z.get("zbg", 1))]
		zb = {"layers": Z.get("sublayers", zbg["layers"]), "par": Z.get("subpar", zbg["par"]), "sky": Z.get("sky", "#0a0a14"), "tint": Z.get("tint", "rgba(10,10,30,.5)")}
	else:
		zb = Db.D["ZBG"][zone_idx]
	sky_layer = CanvasLayer.new()
	sky_layer.layer = -10
	var r := ColorRect.new()
	r.color = _col(String(zb.get("sky", "#0a0a14")), Color("#0a0a14"))
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_layer.add_child(r)
	add_child(sky_layer)
	var layers: Array = zb["layers"]
	var par: Array = zb["par"]
	var tc := _col(String(zb.get("tint", "rgba(70,40,90,.2)")))
	var mx := maxf(tc.r, maxf(tc.g, tc.b))
	var mn := minf(tc.r, minf(tc.g, tc.b))
	var hh := 0.0
	if mx - mn > 0.0:
		if mx == tc.r:
			hh = fposmod((tc.g - tc.b) / (mx - mn), 6.0)
		elif mx == tc.g:
			hh = (tc.b - tc.r) / (mx - mn) + 2.0
		else:
			hh = (tc.r - tc.g) / (mx - mn) + 4.0
	var tgt := _hsl(hh / 6.0, 0.44, 0.46)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform vec3 target;\nuniform vec4 tint;\nvoid fragment(){vec4 c=texture(TEXTURE,UV);float g=dot(c.rgb,vec3(.299,.587,.114));vec3 d=mix(c.rgb,vec3(g),.85);float tl=dot(target,vec3(.299,.587,.114));vec3 col=clamp(target+(g-tl),0.0,1.0);d=mix(d,col,.85);d*=mix(vec3(1.0),vec3(.408,.329,.518),.95);d=mix(d,tint.rgb,tint.a);COLOR=vec4(clamp(d,0.0,1.0),c.a);}"
	var sk := r.color
	var skg := 0.299 * sk.r + 0.587 * sk.g + 0.114 * sk.b
	var skd := Color(sk.r, sk.g, sk.b).lerp(Color(skg, skg, skg), 0.85)
	var tll := 0.299 * tgt.r + 0.587 * tgt.g + 0.114 * tgt.b
	var skc := Color(clampf(tgt.r + skg - tll, 0, 1), clampf(tgt.g + skg - tll, 0, 1), clampf(tgt.b + skg - tll, 0, 1))
	skd = skd.lerp(skc, 0.85)
	r.color = Color(skd.r * 0.408, skd.g * 0.329, skd.b * 0.518).lerp(Color(tc.r, tc.g, tc.b), tc.a)
	grade_mat = ShaderMaterial.new()
	grade_mat.shader = sh
	grade_mat.set_shader_parameter("tint", Vector4(tc.r, tc.g, tc.b, tc.a))
	grade_mat.set_shader_parameter("target", Vector3(tgt.r, tgt.g, tgt.b))
	var tfar: Texture2D = Db.tex("cv_far")
	if tfar != null:
		var pf := Parallax2D.new()
		pf.scroll_scale = Vector2(0.03, 0.25)
		pf.repeat_size = Vector2(1296, 0)
		pf.repeat_times = 3
		pf.z_index = -21
		var sf := Sprite2D.new()
		sf.texture = tfar
		if not G.perf.contains("g"):
			sf.material = grade_mat
		sf.centered = false
		sf.position = Vector2(0, -100)
		sf.scale = Vector2(1296.0 / tfar.get_width(), 648.0 / tfar.get_height())
		pf.add_child(sf)
		add_child(pf)
		pf.visible = not G.perf.contains("b")
	# background stack: layers are baked into at most 3 depth bands (one SubViewport render each, done once) so the GPU
	# draws 3 full-screen layers instead of up to 7 shader-graded ones. perf letter "u" keeps the old per-layer path.
	var nl := layers.size()
	var bands: Array = []
	if G.perf.contains("u") or nl <= 3:
		for i in nl:
			bands.append([i])
	else:
		var per := int(ceil(float(nl) / 3.0))
		var cur: Array = []
		for i in nl:
			cur.append(i)
			if cur.size() >= per:
				bands.append(cur)
				cur = []
		if cur.size() > 0:
			bands.append(cur)
	var arch_tint: Color = Color(0.20, 0.18, 0.30).lerp(tc, 0.55)
	var arch_fog: Color = Color(0.55, 0.60, 0.78).lerp(tc, 0.25)
	var arch_scr: Script = load("res://scripts/arch_draw.gd")
	var bi := 0
	for band: Array in bands:
		var pl := Parallax2D.new()
		var pmean := 0.0
		for i in band:
			pmean += float(par[i])
		pmean /= float(band.size())
		if bands.size() == 3 and not G.perf.contains("u"):
			pmean = [0.25, 0.45, 0.7][bi]  # gentle reference-style ratios for the three baked bands
		pl.scroll_scale = Vector2(pmean, 0.25)
		pl.repeat_size = Vector2(1152, 0)
		pl.repeat_times = 3
		pl.z_index = -20 + int(band[0])
		# the zone's own layer art over the backdrop, baked into one texture per band when there is more than one
		var baked: bool = band.size() > 1
		var holder: Node = pl
		var sv: SubViewport = null
		if baked:
			sv = SubViewport.new()
			sv.size = Vector2i(1152, 648)
			sv.transparent_bg = true
			sv.disable_3d = true
			sv.render_target_update_mode = SubViewport.UPDATE_ONCE
			add_child(sv)
			holder = sv
		var any := false
		for i in band:
			var t: Texture2D = Db.tex(String(layers[i]))
			if t == null:
				continue
			any = true
			var sp := Sprite2D.new()
			sp.texture = t
			if not G.perf.contains("g"):
				sp.material = grade_mat
			sp.centered = false
			sp.position = Vector2(0, -100) if not baked else Vector2(0, 0)
			sp.scale = Vector2(1152.0 / t.get_width(), 648.0 / t.get_height())
			holder.add_child(sp)
		if baked and any:
			var out := Sprite2D.new()
			out.texture = sv.get_texture()
			out.centered = false
			out.position = Vector2(0, -100)
			pl.add_child(out)
		if sv != null and not any:
			sv.queue_free()
		# painted backdrop (over the zone's own layer art, which is near-opaque; alpha lets the art show through).
		# Architecture and the haze in front of it are drawn into ONE SubViewport per band, once, then shown as one sprite.
		if not G.perf.contains("n"):
			var asv: SubViewport = sv if (baked and any) else SubViewport.new()
			if not (baked and any):
				asv.size = Vector2i(1152, 648)
				asv.transparent_bg = true
				asv.disable_3d = true
				add_child(asv)
			var ad: Node2D = arch_scr.new()
			ad.set("depth", mini(bi, 2))
			ad.set("tint", arch_tint)
			ad.set("fogc", arch_fog)
			ad.set("seed_i", zone_idx * 3 + bi)
			asv.add_child(ad)
			var fg: Node2D = arch_scr.new()
			fg.set("depth", mini(bi, 2))
			fg.set("fog_only", true)
			fg.set("fogc", arch_fog)
			asv.add_child(fg)
			if not (baked and any):
				asv.render_target_update_mode = SubViewport.UPDATE_ONCE
				var aout := Sprite2D.new()
				aout.texture = asv.get_texture()
				aout.centered = false
				aout.position = Vector2(0, -100)
				pl.add_child(aout)
		add_child(pl)
		pl.visible = not G.perf.contains("b")
		bi += 1
	# zone tint + scrim so the playfield keeps contrast
	# the old full-screen tint rect (drawn over the sky only) is folded into the sky colour: one fewer full-screen pass
	var tint_c := _col(String(zb.get("tint", "rgba(0,0,0,0)")))
	r.color = r.color.lerp(Color(tint_c.r, tint_c.g, tint_c.b), tint_c.a)
	var vl := CanvasLayer.new()
	vl.layer = 5
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gr.colors = PackedColorArray([Color(0.016, 0.008, 0.047, 0.0), Color(0.016, 0.008, 0.047, 0.0), Color(0.016, 0.008, 0.047, 0.45)])
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 480
	gt.height = 270
	var vr := TextureRect.new()
	vr.texture = gt
	vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr.stretch_mode = TextureRect.STRETCH_SCALE
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vl.add_child(vr)
	if not G.perf.contains("m"):
		# low ground mist: pale gradient rising from the bottom edge, tinted by the zone, so the floor sinks into depth
		var mg := Gradient.new()
		mg.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		var mt := _col(String(zb.get("tint", "rgba(0,0,0,0)")))
		var mc := Color(0.45 + mt.r * 0.3, 0.52 + mt.g * 0.3, 0.7 + mt.b * 0.2, 1.0)
		mg.colors = PackedColorArray([Color(mc.r, mc.g, mc.b, 0.0), Color(mc.r, mc.g, mc.b, 0.0), Color(mc.r, mc.g, mc.b, 0.10)])
		var mgt := GradientTexture2D.new()
		mgt.gradient = mg
		mgt.fill_from = Vector2(0.5, 0.0)
		mgt.fill_to = Vector2(0.5, 1.0)
		mgt.width = 4
		mgt.height = 128
		var mr := TextureRect.new()
		mr.texture = mgt
		mr.set_anchors_preset(Control.PRESET_FULL_RECT)
		mr.stretch_mode = TextureRect.STRETCH_SCALE
		mr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vl.add_child(mr)
	add_child(vl)
	vl.visible = not G.perf.contains("v")


static var _stone_cache := {}

func _hn(a: int, b: int, c: int) -> float:
	var h := (a * 374761393 + b * 668265263 + c * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0

func _stone_tex(base: Color, moss: bool) -> ImageTexture:
	# seamless 256x256 masonry tile: per-brick tone, speckle, mortar, cracks, moss; coloured from the zone floor colour
	var key := base.to_html() + str(moss)
	if _stone_cache.has(key):
		return _stone_cache[key]
	var W := 256
	var rock: Image = (load("res://art/ext/tx_rock.png") as Texture2D).get_image()
	var mossi: Image = (load("res://art/ext/tx_moss.png") as Texture2D).get_image()
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	# irregular masonry: rows of different heights, bricks of different widths, so courses do not read as a grid
	var row_y: Array = []
	var yy := 0
	var ri := 0
	while yy < W:
		var h := 12 + int(_hn(ri, 77, 5) * 12.0)
		if W - (yy + h) < 12:
			h = W - yy
		row_y.append([yy, h])
		yy += h
		ri += 1
	var big_row := -1
	var rowinfo: Array = []
	for r in row_y.size():
		var xs: Array = []
		var xx := 0
		var ci := 0
		var jitter := int(_hn(r, 5, 5) * 30.0)
		xs.append(0)
		while xx < W:
			var w := 22 + int(_hn(r, ci, 3) * 40.0)
			if _hn(r, ci, 55) > 0.9:
				w += 40
			xx += w
			if W - xx < 22:
				xx = W
			xs.append(xx)
			ci += 1
		rowinfo.append(xs)
	for y in W:
		var row := 0
		for r in row_y.size():
			if y >= row_y[r][0] and y < row_y[r][0] + row_y[r][1]:
				row = r
		var bh: int = row_y[row][1]
		var ly: int = y - row_y[row][0]
		var xs: Array = rowinfo[row]
		var col := 0
		for x in W:
			while col + 1 < xs.size() - 1 and x >= xs[col + 1]:
				col += 1
			var lx: int = x - xs[col]
			var bw: int = xs[col + 1] - xs[col]
			var tone := 0.72 + 0.55 * _hn(row, col, 1) + 0.18 * (_hn(x / 32, y / 32, 91) - 0.5)
			var warm := _hn(row, col, 2) - 0.5
			var c := Color(base.r * (tone + warm * 0.10), base.g * tone, base.b * (tone - warm * 0.10), 1.0)
			c = c.lightened(0.10 + 0.10 * _hn(row, col, 7))
			# real CC0 rock grain (ambientCG Rock030) modulates every brick
			var rg := rock.get_pixel(x, y).r
			c = Color(c.r * (0.62 + 0.76 * rg), c.g * (0.62 + 0.76 * rg), c.b * (0.62 + 0.76 * rg), 1.0)
			# speckle and grain
			var sp := _hn(x, y, 5)
			c = c.darkened(0.10) if sp < 0.12 else (c.lightened(0.10) if sp > 0.92 else c)
			# bevel: lit top-left, shaded bottom
			if ly == 1:
				c = c.lightened(0.30)
			elif ly >= bh - 2:
				c = c.darkened(0.24)
			if lx == 1:
				c = c.lightened(0.14)
			# mortar
			if ly == 0 or lx == 0 or lx == 1 and false:
				c = base.darkened(0.55)
			# chipped corner
			if lx > bw - 5 and ly < 4 and _hn(row, col, 11) > 0.6:
				c = base.darkened(0.45)
			if moss and ly < 5 and _hn(row, col, 13) > 0.55 and _hn(x, y, 17) > 0.35:
				var mc := mossi.get_pixel(x, y)
				c = Color(mc.r * 0.55, mc.g * 0.62, mc.b * 0.45, 1.0)
			img.set_pixel(x, y, c)
	# hairline cracks (random walks)
	for k in 7:
		var cx := int(_hn(k, 1, 31) * W)
		var cy := int(_hn(k, 2, 31) * W)
		for st in 14 + int(_hn(k, 3, 31) * 14.0):
			img.set_pixel(posmod(cx, W), posmod(cy, W), base.darkened(0.62))
			cx += int(_hn(k, st, 37) * 3.0) - 1
			cy += 1 if _hn(k, st, 41) > 0.35 else 0
	var t := ImageTexture.create_from_image(img)
	_stone_cache[key] = t
	return t

func _build_chunks() -> void:
	# ground drawn in 960px chunks so off-screen chunks are culled (one huge canvas item was drawn in full every frame)
	var cw := 960.0
	var nchunks := int(ceil(float(cols.size()) * 8.0 / cw))
	for c in nchunks:
		var nd := Node2D.new()
		var x0 := c * cw
		nd.draw.connect(func(): _draw_ground(nd, x0, x0 + cw))
		terrain_draw.add_child(nd)

func _draw_ground(node: Node2D, cx0: float, cx1: float) -> void:
	var fl := _col(String(Z.get("floor", "#1c1626")))
	var fe := _col(String(Z.get("floorEdge", "#2a2238")))
	var n := cols.size()
	var tex := _stone_tex(fl, zone_idx % 3 == 0)
	node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lo := maxi(0, int(cx0 / 8.0))
	var hi := mini(n - 1, int(cx1 / 8.0))
	var i := lo
	while i <= hi:
		if cols[i] == INF:
			i += 1
			continue
		var j := i
		while j + 1 <= hi and cols[j + 1] != INF:
			j += 1
		var poly := PackedVector2Array()
		for k in range(i, j + 1):
			poly.append(Vector2(k * 8.0, cols[k]))
		var top := poly.duplicate()
		poly.append(Vector2(j * 8.0 + 8.0, FLOOR + 400.0))
		poly.append(Vector2(i * 8.0, FLOOR + 400.0))
		var uv := PackedVector2Array()
		for pv in poly:
			uv.append(pv / 256.0)
		node.draw_colored_polygon(poly, Color(1, 1, 1, 1), uv, tex)
		var gcols := PackedColorArray()
		for gi in poly.size():
			gcols.append(Color(0.02, 0.012, 0.05, 0.0) if gi < top.size() else Color(0.02, 0.012, 0.05, 0.62))
		node.draw_polygon(poly, gcols)
		if top.size() > 1:
			node.draw_polyline(top, fe, 4.0)
			var hl := PackedVector2Array()
			for v in top:
				hl.append(v + Vector2(0, 3))
			node.draw_polyline(hl, fl.lightened(0.14), 1.0)
		# silhouette: embedded stones, roots and grass tufts break the straight top line; big soft stains break tile repetition
		for k in range(i, j + 1, 2):
			var gxk := k * 8.0
			if gxk < cx0 or gxk > cx1:
				continue
			var hv := _hn(k, zone_idx, 201)
			var gyk: float = cols[k]
			if hv < 0.20:
				var sw := 9.0 + _hn(k, 1, 202) * 20.0
				var sh := 4.0 + _hn(k, 2, 202) * 8.0
				var tone := 0.8 + 0.5 * _hn(k, 3, 202)
				var rc := Color(fl.r * tone * 1.5, fl.g * tone * 1.5, fl.b * tone * 1.6, 1.0)
				var rp := PackedVector2Array([Vector2(gxk - sw * 0.5, gyk + 2), Vector2(gxk - sw * 0.38, gyk - sh * 0.7), Vector2(gxk - sw * 0.1, gyk - sh), Vector2(gxk + sw * 0.25, gyk - sh * 0.85), Vector2(gxk + sw * 0.5, gyk + 2)])
				node.draw_colored_polygon(rp, rc)
				node.draw_polyline(PackedVector2Array([rp[0], rp[1], rp[2], rp[3], rp[4]]), rc.lightened(0.25), 1.0)
			elif hv < 0.34:
				var gc2 := Color(0.20 + 0.1 * _hn(k, 4, 202), 0.30 + 0.15 * _hn(k, 5, 202), 0.16, 1.0) if zone_idx % 3 == 0 else fe.lightened(0.18)
				for bl in 4:
					var bx := gxk + (bl - 1.5) * 3.0
					var bhh := 5.0 + _hn(k, bl, 203) * 9.0
					node.draw_line(Vector2(bx, gyk + 1), Vector2(bx + (_hn(k, bl, 204) - 0.5) * 6.0, gyk - bhh), gc2, 1.0)
			elif hv < 0.40:
				# hanging root / crack streak down the face
				var ln := 30.0 + _hn(k, 6, 202) * 70.0
				node.draw_line(Vector2(gxk, gyk + 4), Vector2(gxk + (_hn(k, 7, 202) - 0.5) * 14.0, gyk + 4 + ln), Color(0.02, 0.012, 0.04, 0.55), 2.0)
		var sx := cx0
		while sx < cx1:
			var sv := _hn(int(sx / 60.0), zone_idx, 301)
			var sk := int(sx / 8.0)
			if sv > 0.45 and sk >= i and sk <= j and cols[sk] != INF:
				var sy2: float = cols[sk] + 30.0 + _hn(sk, 1, 302) * 200.0
				var sr := 30.0 + _hn(sk, 2, 302) * 60.0
				var dark := sv > 0.75
				var ccol := Color(0.01, 0.005, 0.03, 0.22) if dark else Color(0.15, 0.30, 0.14, 0.12)
				var ell := PackedVector2Array()
				for q in 14:
					var an := q * TAU / 14.0
					ell.append(Vector2(sx + cos(an) * sr * 1.6, sy2 + sin(an) * sr * 0.5))
				node.draw_colored_polygon(ell, ccol)
			sx += 60.0
		i = j + 1

func _draw_terrain() -> void:
	var n := cols.size()
	var wtex := _stone_tex(_col(String(Z.get("floor", "#1c1626"))), zone_idx % 3 == 0)
	terrain_draw.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	terrain_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# pits
	for p in pits:
		terrain_draw.draw_rect(Rect2(p["x0"], FLOOR - 4, p["x1"] - p["x0"], 420), Color("#0a0614"))
		var sty := int(p.get("sty", 0))
		var gc := Color(1.0, 0.45, 0.1, 0.6) if sty == 1 else Color(0.5, 0.3, 0.8, 0.4)
		terrain_draw.draw_rect(Rect2(p["x0"], FLOOR + 330, p["x1"] - p["x0"], 90), gc)
	# rooms (translucent interiors under roof platforms, as in JS)
	for rm in Z.get("rooms", []):
		var rx: float = rm["x0"]
		var rw: float = float(rm["x1"]) - rx
		var ry: float = rm["y"]
		terrain_draw.draw_rect(Rect2(rx, ry, rw, FLOOR - ry), Color(0.047, 0.031, 0.086, 0.78))
		terrain_draw.draw_texture_rect(wtex, Rect2(rx, ry, rw, FLOOR - ry), true, Color(1, 1, 1, 0.22))
		var by := ry + 14.0
		while by < FLOOR:
			terrain_draw.draw_rect(Rect2(rx, by, rw, 2), Color("#1e1630"))
			by += 28.0
		var wx := rx + 70.0
		while wx < rx + rw - 50.0:
			var arch := PackedVector2Array([Vector2(wx - 16, ry + 130), Vector2(wx - 16, ry + 84), Vector2(wx - 11, ry + 68), Vector2(wx, ry + 60), Vector2(wx + 11, ry + 68), Vector2(wx + 16, ry + 84), Vector2(wx + 16, ry + 130)])
			terrain_draw.draw_colored_polygon(arch, Color("#07040e"))
			terrain_draw.draw_rect(Rect2(wx - 12, ry + 64, 24, 64), Color(0.47, 0.35, 0.86, 0.14))
			wx += 130.0
		terrain_draw.draw_rect(Rect2(rx + rw - 14, ry, 14, FLOOR - ry), Color("#3a2f52"))
		terrain_draw.draw_rect(Rect2(rx + rw - 14, ry, 4, FLOOR - ry), Color("#4a3f66"))
	# stairs / shelves
	for p in plats:
		var x0: float = p["x"] - p["w"] / 2.0
		if int(p.get("sl", 0)) != 0:
			var yl: float = p["y"] + (38.0 if p["sl"] > 0 else 0.0)
			var yr: float = p["y"] + (0.0 if p["sl"] > 0 else 38.0)
			var sp := PackedVector2Array([Vector2(x0, yl), Vector2(x0 + p["w"], yr), Vector2(x0 + p["w"], FLOOR), Vector2(x0, FLOOR)])
			var suv := PackedVector2Array()
			for sv in sp:
				suv.append(sv / 256.0)
			terrain_draw.draw_colored_polygon(sp, Color("#231b36"))
			terrain_draw.draw_colored_polygon(sp, Color(1, 1, 1, 0.9), suv, wtex)
			terrain_draw.draw_line(Vector2(x0, yl), Vector2(x0 + p["w"], yr), Color("#4c4166"), 3.0)
			terrain_draw.draw_line(Vector2(x0, yl + 3.0), Vector2(x0 + p["w"], yr + 3.0), Color(0.6, 0.55, 0.75, 0.35), 1.0)
		elif int(p.get("st", 0)) != 0:
			terrain_draw.draw_rect(Rect2(x0, p["y"], p["w"], FLOOR - p["y"]), Color("#241d36"))
			terrain_draw.draw_texture_rect(wtex, Rect2(x0, p["y"] + 3.0, p["w"], FLOOR - p["y"] - 3.0), true, Color(1, 1, 1, 0.8))
			terrain_draw.draw_rect(Rect2(x0, p["y"], p["w"], 3), Color("#4c4166"))
		else:
			var pw := maxf(p["w"] + 16.0, 80.0)
			var xs: float = p["x"] - pw / 2.0
			var y0: float = p["y"]
			terrain_draw.draw_rect(Rect2(xs, y0, pw, 18), Color("#332a3e"))
			terrain_draw.draw_texture_rect(wtex, Rect2(xs, y0, pw, 18), true, Color(1, 1, 1, 0.85))
			terrain_draw.draw_rect(Rect2(xs, y0, pw, 5), Color("#4e4258"))
			terrain_draw.draw_rect(Rect2(xs + 1, y0, pw - 2, 2), Color("#77688f"))
			terrain_draw.draw_rect(Rect2(xs, y0 + 17, pw, 2), Color(0.02, 0.016, 0.047, 0.45))
	for l in ladders:
		terrain_draw.draw_rect(Rect2(l["x"] - 14, l["y1"] - 12, 6, l["y0"] - l["y1"] + 12), Color("#5a4426"))
		terrain_draw.draw_rect(Rect2(l["x"] + 8, l["y1"] - 12, 6, l["y0"] - l["y1"] + 12), Color("#5a4426"))
		var ry: float = l["y1"] + 8
		while ry < l["y0"] - 4:
			terrain_draw.draw_rect(Rect2(l["x"] - 14, ry, 28, 4), Color("#7a5c34"))
			ry += 18.0

func _hsl(h: float, sat: float, l: float) -> Color:
	var c := (1.0 - absf(2.0 * l - 1.0)) * sat
	var hp := h * 6.0
	var x := c * (1.0 - absf(fposmod(hp, 2.0) - 1.0))
	var r := 0.0
	var g := 0.0
	var b := 0.0
	if hp < 1.0: r = c; g = x
	elif hp < 2.0: r = x; g = c
	elif hp < 3.0: g = c; b = x
	elif hp < 4.0: g = x; b = c
	elif hp < 5.0: r = x; b = c
	else: r = c; b = x
	var m := l - c / 2.0
	return Color(r + m, g + m, b + m)

func _i32(v: int) -> int:
	v &= 0xFFFFFFFF
	if v >= 0x80000000:
		v -= 0x100000000
	return v

func _h1(x: int) -> float:
	return _h1f(float(x))

func _h1f(x: float) -> float:
	var h := int(fposmod(floorf(x * 2654435761.0), 4294967296.0))
	h = _i32(h ^ (h >> 13))
	h = int(fposmod(float(h) * 2246822519.0, 4294967296.0))
	h = _i32(h ^ (h >> 16))
	return float(h) / 4294967296.0

func _spr(key: String, cx: float, gy: float, ox: float, up: float, w: float, h: float, fr := 0, alpha := 1.0) -> void:
	var t: Texture2D = Db.tex(key)
	if t == null:
		return
	var c := Db.sheet_cell(key)
	props.draw_texture_rect_region(t, Rect2(cx + ox, gy - up, w, h), Rect2(fr * c.x, 0, c.x, c.y), Color(1, 1, 1, alpha))

func _spr_soft(key: String, cx: float, gy: float, ox: float, up: float, w: float, h: float, alpha := 1.0) -> void:
	# sprite drawn as a 3x3 mesh whose outer ring fades to 0 alpha, so a prop tile never shows a hard rectangle edge
	var t: Texture2D = Db.tex(key)
	if t == null:
		return
	var cuts := [0.0, 0.28, 0.72, 1.0]
	var fall := [0.0, 1.0, 1.0, 0.0]
	var x0 := cx + ox
	var y0 := gy - up
	for j in 3:
		for i in 3:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			var uvs := PackedVector2Array()
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = cuts[q[0]]
				var v: float = cuts[q[1]]
				pts.append(Vector2(x0 + u * w, y0 + v * h))
				uvs.append(Vector2(u, v))
				cols.append(Color(1, 1, 1, alpha * fall[q[0]] * fall[q[1]]))
			props.draw_polygon(pts, cols, uvs, t)

func _build_decor() -> void:
	# JS decor props (statues, wells, graves, crates...) placed with the same grid rule; rocks on the floor.
	decor = []
	var pts: Array = []
	for d in doors: pts.append(float(d["x"]))
	for l in links: pts.append(float(l["x"]))
	for w in ways: pts.append(float(w["x"]))
	for a in altars: pts.append(float(a["x"]))
	for sh in shrines: pts.append(float(sh["x"]))
	for lr in lores: pts.append(float(lr["x"]))
	for l in ladders: pts.append(float(l["x"]))
	for wl in Z.get("walls", []): pts.append(float(wl["x"]))
	for c in chests: pts.append(float(c["x"]))
	for bd in Z.get("bdoors", []): pts.append(float(bd["x"]))
	for g in int(width / 230.0):
		var rx := float(g * 230 + floori(_h1(g * 7 + zone_idx * 131) * 160.0))
		if rx < 200.0 or rx > width - 300.0:
			continue
		if ground_y(rx) == INF or ground_y(rx - 30.0) == INF or ground_y(rx + 30.0) == INF:
			continue
		var near := false
		for pl in Z.get("plats", []):
			if int(pl.get("st", 0)) != 0 and absf(float(pl["x"]) - rx) < float(pl["w"]) / 2.0 + 60.0:
				near = true
		for rm in Z.get("rooms", []):
			var rx0: float = float(rm.get("x0", rm.get("x", 0)))
			var rx1: float = float(rm.get("x1", rx0 + float(rm.get("w", 0))))
			if rx > rx0 - 30.0 and rx < rx1 + 30.0:
				near = true
		for pp in pts:
			if absf(float(pp) - rx) < 75.0:
				near = true
		if near:
			continue
		decor.append({"x": rx, "k": int((_h1(g * 31 + zone_idx) + 0.5) * 15.0), "g": g})
	for i in int(width / 16.0):
		var hs := _h1(i * 3 + zone_idx * 17)
		if hs + 0.5 > 0.795 and hs + 0.5 <= 0.86:
			var x := i * 16.0
			var ga := ground_y(x)
			if ga != INF and absf(ga - ground_y(x + 16.0)) < 1.0:
				decor.append({"x": x, "k": -1, "g": i})

func _draw_decor() -> void:
	var tk := Time.get_ticks_msec() / 16
	glow_pts.clear()
	for d in decor:
		var x: float = d["x"]
		var gy := surface_y(x)
		var k: int = d["k"]
		var zi := zone_idx
		match k:
			-1:
				if (_h1(int(d["g"]) * 7 + 3) + 0.5) < 0.5:
					_spr("rock_0", x, gy, -14, 34, 52, 50)
				else:
					_spr("rock_3", x, gy, -6, 42, 34, 50)
			1: _spr("pr_statue", x, gy, -30, 80, 60, 80)
			2: _spr("pr_bones", x, gy, -22, 22, 44, 22)
			5: _spr("pr_coffin", x, gy, -22, 66, 44, 66)
			6:
				_spr("pr_candel", x, gy, -18, 38, 36, 38)
				_spr("vp_flame", x, gy, -9, 52, 18, 24, (tk / 2) % 34)
				glow_pts.append(Vector4(x, gy - 40, 70.0, 0.55 + 0.15 * sin(tk * 0.3 + x)))
			3:
				if zi % 2 == 1:
					_spr("dd_torch", x, gy, -17, 44, 34, 44, (tk / 5) % 4)
				else:
					_spr("pr_torch", x, gy, -20, 44, 40, 40, (tk / 6) % 6)
				_spr("vp_flame", x, gy, -9, 58, 18, 24, (tk / 2) % 34)
				glow_pts.append(Vector4(x, gy - 46, 110.0, 0.7 + 0.18 * sin(tk * 0.27 + x)))
			7: _spr("vp_statue", x, gy, -24, 77, 47, 77)
			8: _spr("vp_graves", x, gy, -34, 35, 68, 35)
			9: _spr("vp_scare", x, gy, -40, 60, 80, 60)
			10: _spr("vp_well", x, gy, -35, 73, 70, 73)
			11: _spr("vp_pump", x, gy, -24, 25, 48, 25)
			12: _spr("vp_logs", x, gy, -38, 52, 76, 52)
			13:
				_spr("fd_0", x, gy, -34, 66, 68, 66)
				_spr("vp_flame", x + 10.0, gy, -9, 60, 18, 24, (tk / 2) % 34)
			14: _spr("fd_1", x, gy, -34, 64, 68, 64)
			_:
				pass # wooden crates removed everywhere per Adel 12:06

func _draw_ghosts() -> void:
	if ghost_tex == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var n := int(width / 900.0) + 1
	for i in n:
		var bx := 450.0 + i * 900.0 + sin(t * 0.13 + i * 2.1) * 260.0
		var by := 330.0 + sin(t * 0.7 + i * 1.7) * 26.0
		var fr := int(t * 5.0 + i) % 4
		var dirx := 1.0 if cos(t * 0.13 + i * 2.1) > 0.0 else -1.0
		ghosts.draw_texture_rect_region(ghost_tex, Rect2(bx - 28.0 * dirx, by - 49.0, 56.0 * dirx, 98.0), Rect2(fr * 37, 0, 37, 65), Color(0.75, 0.85, 1.0, 0.38))

func _process(_d: float) -> void:
	if ghosts != null:
		ghosts.queue_redraw()
	if props != null:
		_pt += _d
		if _pt > 0.09:
			_pt = 0.0
			props.queue_redraw()
			glow.queue_redraw()

func _draw_ground_decor() -> void:
	var dk := "v" if zone_idx % 2 == 1 else ""
	var pts: Array = []
	for d in doors: pts.append(float(d["x"]))
	for c in chests: pts.append(float(c["x"]))
	for w in ways: pts.append(float(w["x"]))
	for o in Z.get("ores", []): pts.append(float(o[0]))
	var gx := 350
	while gx < int(width) - 250:
		var r := _h1f(gx * 0.013 + zone_idx * 7) + 0.5
		gx += 92
		var x := float(gx - 92)
		var skip := false
		for p in pts:
			if absf(x - p) < 150.0:
				skip = true
		if skip:
			continue
		var gy := ground_y(x)
		if gy == INF:
			continue
		var gi := int((gx - 92) / 92)
		if r < 0.30:
			var k := "dc_fl%d%s" % [gi % 6 + 1, "v" if (dk == "v" and gi % 2 == 1) else ""]
			if not Db.has_sheet(k):
				k = "dc_fl%d" % (gi % 6 + 1)
			_spr(k, x, gy, -14, 26, 28, 26)
		elif r < 0.44:
			var sc := 0.8 + fposmod(r * 4.0, 1.0) * 0.8
			_spr("dc_shr1v" if dk == "v" else "dc_shr1", x, gy, -18.0 * sc, 55.0 * sc, 36.0 * sc, 55.0 * sc)
		elif r < 0.53:
			_spr("dc_shr2", x, gy, -13, 36, 26, 36)
		elif r < 0.66:
			var sc2 := 0.9 + fposmod(r * 7.0, 1.0) * 0.5
			_spr_soft("dc_vine1v" if dk == "v" else "dc_vine1", x, gy, -30.0 * sc2, 150.0 * sc2, 100.0 * sc2, 146.0 * sc2, 0.30)
		elif r < 0.74:
			_spr_soft("dc_vine2", x, gy, -32, 128, 100, 118, 0.30)

func _draw_props() -> void:
	_draw_decor()
	var f := ThemeDB.fallback_font
	var tk6 := (Time.get_ticks_msec() / 100) % 9
	for d in doors:
		var gy := surface_y(d["x"])
		props.draw_rect(Rect2(d["x"] - 66, gy - 172, 132, 172), Color("#161022"))
		props.draw_rect(Rect2(d["x"] - 22, gy - 96, 44, 96), Color("#07040e"))
		props.draw_rect(Rect2(d["x"] - 22, gy - 96, 44, 4), Color("#4a3f66"))
	for w in ways:
		var gy := surface_y(w["x"])
		var on: bool = G.ways.has(String(w["id"]))
		_spr("portal_blue" if on else "portal_grey", w["x"], gy, -46, 142, 92, 92, tk6, 0.95 if on else 0.45)
		var wx: float = w["x"]
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		var stone := Color("#3a3354")
		props.draw_colored_polygon(PackedVector2Array([Vector2(wx - 17, gy), Vector2(wx - 11, gy - 60), Vector2(wx, gy - 72), Vector2(wx + 11, gy - 60), Vector2(wx + 17, gy)]), stone)
		props.draw_polyline(PackedVector2Array([Vector2(wx - 17, gy), Vector2(wx - 11, gy - 60), Vector2(wx, gy - 72), Vector2(wx + 11, gy - 60), Vector2(wx + 17, gy)]), Color("#6a5e92"), 1.5)
		var rc := Color(0.45, 1.0, 0.9, 0.55 + 0.4 * pulse) if on else Color(0.45, 0.45, 0.6, 0.55)
		props.draw_line(Vector2(wx, gy - 20), Vector2(wx, gy - 56), rc, 2.0)
		props.draw_line(Vector2(wx - 6, gy - 34), Vector2(wx + 6, gy - 34), rc, 2.0)
		props.draw_line(Vector2(wx - 4, gy - 46), Vector2(wx + 4, gy - 46), rc, 2.0)
		if on:
			for k in 3:
				props.draw_circle(Vector2(wx, gy - 40), 34.0 - k * 9.0, Color(0.3, 1.0, 0.85, 0.05 + 0.03 * pulse))
	for a in altars:
		var gy := surface_y(a["x"])
		props.draw_rect(Rect2(a["x"] - 24, gy - 26, 48, 26), Color("#3a1a24"))
		props.draw_circle(Vector2(a["x"], gy - 40), 6.0, Color(1.0, 0.25, 0.3, 0.8))
	for s in shrines:
		var gy := surface_y(s["x"])
		props.draw_rect(Rect2(s["x"] - 16, gy - 18, 32, 18), Color("#3a1a24"))
		props.draw_rect(Rect2(s["x"] - 10, gy - 30, 20, 12), Color("#5a2434"))
		props.draw_circle(Vector2(s["x"], gy - 40), 7.0 if not s.get("used", false) else 4.0, Color(1.0, 0.25, 0.3, 0.85) if not s.get("used", false) else Color(0.35, 0.25, 0.3, 0.5))
	for l in links:
		var gy := surface_y(l["x"])
		_spr("gate", l["x"], gy, -110, 92, 220, 92)
		props.draw_rect(Rect2(l["x"] - 20, gy - 70, 40, 70), Color("#0b0716"))
		props.draw_rect(Rect2(l["x"] - 20, gy - 70, 40, 4), Color("#6a5a98"))
		if f:
			props.draw_string(f, Vector2(l["x"] - 60, gy - 80), String(l.get("label", "")), HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color("#c9bde8"))
	for u in urns:
		if u["dead"]:
			continue
		var gy := surface_y(u["x"])
		var t: Texture2D = Db.tex("pr_urn")
		if t:
			props.draw_texture_rect(t, Rect2(u["x"] - 16, gy - 48, 32, 48), false)
	for o in ores:
		if o["hp"] <= 0:
			continue
		var gy := surface_y(o["x"])
		var t: Texture2D = Db.tex("pr_ore" if o["kind"] == "ore" else "pr_stone")
		if t:
			props.draw_texture_rect(t, Rect2(o["x"] - 20, gy - 36, 40, 36), false)
	for c in chests:
		var gy: float = float(c["y"]) if c.has("y") else surface_y(c["x"])
		var key := "pr_ch%d" % (zone_idx % 10)
		var t: Texture2D = Db.tex(key)
		if t:
			var fr := 9 if c["open"] else 0
			props.draw_texture_rect_region(t, Rect2(c["x"] - 36, gy - 48, 72, 48), Rect2(fr * 48, 0, 48, 32))
	for wl in Z.get("walls", []):
		if wl.get("dead", false):
			continue
		var gy := surface_y(wl["x"])
		props.draw_rect(Rect2(wl["x"] - 18, gy - 90, 36, 90), Color("#3b3445"))
		for i in 5:
			props.draw_rect(Rect2(wl["x"] - 18, gy - 90 + i * 18, 36, 2), Color("#252030"))
	for rl in Z.get("relics", []):
		if G.relics.has(rl["k"]):
			continue
		var gy := surface_y(rl["x"])
		var cc := Color("#78ffc8") if rl["k"] == "dj" else (Color("#ffaa50") if rl["k"] == "ad" else Color("#be8cff"))
		props.draw_colored_polygon(PackedVector2Array([Vector2(rl["x"], gy - 66), Vector2(rl["x"] + 10, gy - 52), Vector2(rl["x"], gy - 38), Vector2(rl["x"] - 10, gy - 52)]), cc)
	for bd in Z.get("bdoors", []):
		var gy := surface_y(bd["x"])
		var cc2 := Color("#78ffc8") if bd["need"] == "dj" else (Color("#ffaa50") if bd["need"] == "ad" else Color("#be8cff"))
		cc2.a = 0.9 if G.relics.has(bd["need"]) else 0.35
		props.draw_rect(Rect2(bd["x"] - 24, gy - 120, 48, 120), cc2)
		if G.relics.has(bd["need"]):
			_spr("portal_crimson", bd["x"], gy, -26, 100, 52, 88, tk6, 0.85)
	for lr in lores:
		var gy := surface_y(lr["x"])
		props.draw_rect(Rect2(lr["x"] - 8, gy - 40, 16, 40), Color("#2a2238"))
		props.draw_circle(Vector2(lr["x"], gy - 46), 4.0, Color(0.8, 0.7, 1.0, 0.7))
