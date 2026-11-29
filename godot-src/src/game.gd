extends Node2D

var zone_id = 0           # int (main zone) or String (sub id)
var z: Dictionary = {}    # current zone record
var zone_w := 9600.0
var hero: Hero
var cam: Camera2D
var fps_button: Button
var hud: CanvasLayer
var world: Node2D
var music: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_i := 0
var return_point := Vector2.ZERO
var return_zone = 0
var dead_t := 0.0
var chests := []
var doors := []
var blood_parts: Array[Polygon2D] = []
var surv := {"hunger": 100.0, "thirst": 100.0, "blood": 100.0}
var opened_chests := {}
var waystones := []
var near_waystone := false
var attuned := {}
var explored := {}  # zone index -> {cell: true}
var map_view: MapView
var breakables := []
var title_open := true
var _c_held := false
var overlay := ""  # "", "map", "gear", "shop"
var _key_latch := {}
const SHOP_ITEMS := [["blood potion - 30g", 30], ["vitality +20 max HP - 120g", 120], ["sharpen fangs +5 atk - 150g", 150]]

func _pressed(kc: int) -> bool:
	var now := Input.is_key_pressed(kc)
	var was: bool = _key_latch.get(kc, false)
	_key_latch[kc] = now
	return now and not was

func open_overlay(kind: String) -> void:
	overlay = kind
	if map_view and kind != "map": map_view.visible = false
	get_tree().paused = true
	if kind == "map":
		hud.show_overlay("map", "")
		if map_view == null:
			map_view = MapView.new()
			map_view.game = self
			map_view.position = Vector2(30, 24)
			map_view.size = Vector2(560, 500)
			hud.overlay_panel.add_child(map_view)
		map_view.visible = true
		map_view.queue_redraw()
	elif kind == "gear":
		hud.show_overlay("gear", "GEAR\n\nlevel %d   xp %d / %d\nHP %d/%d    MP %d/%d    stamina %d/%d\nfang atk %d    def %d    hearts %d\ngold %d    potions %d\nchests opened %d\n\nG / ESC - close" % [hero.level, hero.xp, Hero.xp_need(hero.level), int(hero.hp), int(hero.maxhp), int(hero.mp), int(hero.maxmp), int(hero.stam), int(hero.maxstam), int(hero.atk), int(hero.def), hero.hearts, hero.gold, hero.potions, opened_chests.size()])
	elif kind == "shop":
		var items := []
		for i2 in SHOP_ITEMS.size(): items.append("%d. %s" % [i2 + 1, SHOP_ITEMS[i2][0]])
		hud.show_overlay("shop", "WAYSTONE SHOP\n\ngold: %d\n\n%s\n\npress 1-3 to buy, ESC to leave" % [hero.gold, "\n".join(items)])

func close_overlay() -> void:
	overlay = ""
	hud.hide_overlay()
	get_tree().paused = false

func ui_button(kind: String) -> void:
	if title_open: return
	if kind == "fps":
		Engine.max_fps = 90 if Engine.max_fps == 60 else 60
		_refresh_fps_button()
		save_game()
		hud.show_msg("frame cap: %d fps (physics stays a fixed 60 Hz)" % Engine.max_fps, 2.0)
		return
	if overlay == kind:
		close_overlay()
	elif kind == "shop" and not near_waystone:
		hud.show_msg("the shopkeeper waits at a waystone")
	else:
		open_overlay(kind)

func _refresh_fps_button() -> void:
	if fps_button: fps_button.text = "%d FPS" % (Engine.max_fps if Engine.max_fps in [60, 90] else 60)

func buy(i: int) -> void:
	var price: int = SHOP_ITEMS[i][1]
	if hero.gold < price:
		hud.show_msg("not enough gold")
		return
	hero.gold -= price
	match i:
		0: hero.potions += 1
		1: hero.maxhp += 20; hero.hp = min(hero.maxhp, hero.hp + 20)
		2: hero.atk += 5
	play_sfx("coin")
	save_game()
	hud.show_msg("purchased: " + SHOP_ITEMS[i][0])
	open_overlay("shop")  # refresh gold display
var title_layer: CanvasLayer
var credits_panel: Panel
var surv_t := 0.0
const SAVE_PATH := "user://crimson_save.json"

func save_game() -> void:
	var data := {
		"hp": hero.hp, "maxhp": hero.maxhp, "gold": hero.gold, "potions": hero.potions,
		"xp": hero.xp, "atk": hero.atk, "fps": Engine.max_fps, "level": hero.level, "double": hero.has_double,
		"mp": hero.mp, "maxmp": hero.maxmp, "hearts": hero.hearts, "def": hero.def, "maxstam": hero.maxstam, "zone": zone_id if zone_id is int else return_zone,
		"x": hero.position.x, "surv": surv, "chests": opened_chests, "attuned": attuned, "explored": explored,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(data))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH): return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary): return false
	opened_chests = data.get("chests", {})
	attuned = data.get("attuned", {})
	var ex = data.get("explored", {})
	explored = {}
	for k in ex.keys():
		var d: Dictionary = {}
		for c in ex[k].keys(): d[int(c)] = true
		explored[int(k)] = d
	surv = data.get("surv", surv)
	var zi: int = int(data.get("zone", 0))
	load_zone(zi, Vector2(float(data.get("x", 200)), 200))
	hero.hp = float(data.get("hp", 100))
	hero.atk = float(data.get("atk", 25.0))
	hero.maxhp = float(data.get("maxhp", 100))
	hero.gold = int(data.get("gold", 0))
	hero.potions = int(data.get("potions", 3))
	hero.xp = int(data.get("xp", 0))
	hero.level = int(data.get("level", 1))
	hero.has_double = bool(data.get("double", false))
	hero.mp = float(data.get("mp", 50))
	hero.maxmp = float(data.get("maxmp", 50))
	hero.hearts = int(data.get("hearts", 10))
	hero.def = float(data.get("def", 0))
	hero.maxstam = float(data.get("maxstam", 100))
	hero.stam = hero.maxstam
	var sv_fps := int(data.get("fps", 60))
	Engine.max_fps = sv_fps if sv_fps in [60, 90] else 60
	return true

const SFX := {
	"swing": "res://assets/audio/sfx_knifeSlice.ogg",
	"hit": "res://assets/audio/sfx_hit1.ogg",
	"hurt": "res://assets/audio/sfx_hurt1.ogg",
	"drink": "res://assets/audio/sfx_drink.ogg",
	"coin": "res://assets/audio/sfx_coin1.ogg",
	"jump": "res://assets/audio/sfx_cloth3.ogg",
	"door": "res://assets/audio/sfx_doorOpen_1.ogg",
	"dead": "res://assets/audio/sfx_defeat.ogg",
	"heart": "res://assets/audio/sfx_heart.ogg",
}
var sfx_cache := {}

func floor_y(x: float) -> float:
	return Zone.floor_y(z, x)

func _ready() -> void:
	for k in SFX: sfx_cache[k] = load(SFX[k])
	music = AudioStreamPlayer.new()
	music.volume_db = -8
	add_child(music)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4
		add_child(p)
		sfx_players.append(p)

	hero = Hero.new()
	hero.position = Vector2(200, 400)
	hero.xp = 0
	var hs := AnimatedSprite2D.new()
	hs.name = "AnimatedSprite2D"
	hero.add_child(hs)
	add_child(hero)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6
	hero.add_child(cam)
	cam.make_current()

	hud = preload("res://src/hud.gd").new()
	hud.hero = hero
	hud.game = self
	add_child(hud)

	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_build_title()

	if not load_game():
		load_zone(0, Vector2(200, 400))

func load_zone(id, hero_pos: Vector2) -> void:
	if world: world.queue_free()
	world = Node2D.new()
	add_child(world)
	move_child(world, 0)
	zone_id = id
	z = Zone.get_zone(id)
	zone_w = z.w
	chests.clear()
	doors.clear()

	# sky
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -128
	var sky := ColorRect.new()
	sky.size = Vector2(2560, 1440)
	sky.position = Vector2(-640, -360)
	sky.color = Color(z.sky) if z.get("sky", "") != "" else Color("#0c0814")
	sky_layer.add_child(sky)
	world.add_child(sky_layer)

	# bg parallax layers from the zone's zbg set (z<bg>_<n>.png), far to near
	var zbg: int = z.get("zbg", -1)
	var layers: Array = z.get("sublayers", []).duplicate()
	if layers.is_empty() and zbg >= 0:
		for n in [4, 3, 2]:
			layers.append("z%d_%d" % [zbg, n])
	if layers.is_empty() and zone_id is int:
		# JS main zones carry no bg refs; assign gothic sets per zone for mood
		var SETS := [
			["z0_3", "z0_2"], ["z1_4", "z1_3"], ["z2_3", "z2_2"], ["z1_4", "z1_2"],
			["z4_2", "z4_1"], ["z2_2", "z1_3"], ["z0_2", "z1_4"], ["z2_3", "z4_1"],
			["z1_3", "z4_2"], ["z2_2", "z0_3"], ["z0_3", "z1_2"], ["z1_4", "z2_3"],
			["z4_1", "z0_2"], ["z2_2", "z4_2"], ["z1_2", "z0_3"],
		]
		layers = SETS[zone_id % SETS.size()]
	var parallax_i := 0
	for lname in layers:
		var p := "res://assets/%s.png" % lname
		if not ResourceLoader.exists(p): continue
		var par := ParallaxBackground.new()
		par.layer = -100 + parallax_i
		var pl := ParallaxLayer.new()
		var m := 0.12 + parallax_i * 0.18
		pl.motion_scale = Vector2(m, m)
		pl.motion_mirroring = Vector2(576 * 2.3, 0)
		var tex: Texture2D = load(p)
		for i in 16:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.scale = Vector2(2.3, 2.3)
			tr.position = Vector2(i * 576 * 2.3, -90)
			tr.modulate = Color(0.75, 0.7, 0.8, 1)
			pl.add_child(tr)
		par.add_child(pl)
		world.add_child(par)
		parallax_i += 1

	# floor: base slab + raised segments, pit gaps cut visually via segments
	var base := Polygon2D.new()
	var pts := PackedVector2Array()
	var step := 40.0
	var x := 0.0
	while x <= zone_w:
		if Zone.is_pit(z, x):
			pts.append(Vector2(x, 1400))
		else:
			pts.append(Vector2(x, floor_y(x)))
		x += step
	pts.append(Vector2(zone_w, 1400))
	pts.append(Vector2(0, 1400))
	base.polygon = pts
	base.color = Color(z.floor)
	world.add_child(base)

	# platforms (from plats) as floating slabs
	for p in z.get("plats", []):
		var slab := Polygon2D.new()
		slab.polygon = PackedVector2Array([Vector2(p[0], p[1]), Vector2(p[0] + p[2], p[1]), Vector2(p[0] + p[2], p[1] + 14), Vector2(p[0], p[1] + 14)])
		slab.color = Color(z.edge)
		world.add_child(slab)

	# decor: seeded scatter from the decor packs
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(zone_id))
	var dkeys := ["dc_fl1","dc_fl2","dc_fl3","dc_fl4","dc_fl5","dc_fl6","dc_shr1","dc_shr2"]
	var dx := 300.0
	while dx < zone_w - 200:
		if rng.randf() < 0.72 and not Zone.is_pit(z, dx):
			var blocked := false
			for d in z.get("doors", []):
				if absf(dx - d[0]) < 170: blocked = true
			for c in z.get("chests", []):
				if absf(dx - c[0]) < 170: blocked = true
			if not blocked:
				var sp := Sprite2D.new()
				var key: String = dkeys[rng.randi_range(0, dkeys.size() - 1)]
				var dp := "res://assets/%s.png" % key
				if ResourceLoader.exists(dp):
					sp.texture = load(dp)
					sp.scale = Vector2(2.2, 2.2)
					sp.position = Vector2(dx, floor_y(dx) - 6)
					world.add_child(sp)
		dx += 92.0

	# enemies
	for e in z.get("layout", []):
		if not ZoneData.ETYPES.has(e[0]): continue
		var en := Enemy.new()
		en.game = self
		var fy := floor_y(e[1])
		if fy > 9000: continue
		var d: Dictionary = ZoneData.ETYPES[e[0]]
		en.setup(e[0], Vector2(e[1], fy - (50 if d.fly else 0)))
		world.add_child(en)

	# chests
	for c in z.get("chests", []):
		var ch := Node2D.new()
		ch.position = Vector2(c[0], floor_y(c[0]))
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([Vector2(-18, 0), Vector2(18, 0), Vector2(18, -26), Vector2(-18, -26)])
		body.color = Color(0.35, 0.22, 0.1)
		ch.add_child(body)
		var lid := Polygon2D.new()
		lid.polygon = PackedVector2Array([Vector2(-20, -26), Vector2(20, -26), Vector2(14, -36), Vector2(-14, -36)])
		lid.color = Color(0.5, 0.33, 0.14)
		ch.add_child(lid)
		var lock := Polygon2D.new()
		lock.polygon = PackedVector2Array([Vector2(-4, -26), Vector2(4, -26), Vector2(4, -16), Vector2(-4, -16)])
		lock.color = Color(0.85, 0.62, 0.25)
		ch.add_child(lock)
		world.add_child(ch)
		var cid := str(zone_id) + ":" + str(c[0])
		var was_open: bool = opened_chests.get(cid, false)
		if was_open: ch.modulate = Color(0.5, 0.5, 0.5)
		chests.append({"node": ch, "x": c[0], "loot": c[1], "open": was_open, "id": cid})

	# doors with facades
	for d in z.get("doors", []):
		var dn := Node2D.new()
		var fy: float = floor_y(d[0])
		if fy > 9000: continue
		dn.position = Vector2(d[0], fy)
		var fbody := Polygon2D.new()
		fbody.polygon = PackedVector2Array([Vector2(-70, 0), Vector2(70, 0), Vector2(70, -170), Vector2(-70, -170)])
		fbody.color = Color(0.13, 0.1, 0.2)
		dn.add_child(fbody)
		var roof := Polygon2D.new()
		roof.polygon = PackedVector2Array([Vector2(-84, -170), Vector2(84, -170), Vector2(0, -225)])
		roof.color = Color(0.07, 0.05, 0.12)
		dn.add_child(roof)
		for wx in [-38, 38]:
			var win := Polygon2D.new()
			win.polygon = PackedVector2Array([Vector2(wx - 9, -120), Vector2(wx + 9, -120), Vector2(wx + 9, -88), Vector2(wx - 9, -88)])
			win.color = Color(0.85, 0.62, 0.25, 0.55)
			dn.add_child(win)
		var arch := Polygon2D.new()
		arch.polygon = PackedVector2Array([Vector2(-22, 0), Vector2(22, 0), Vector2(22, -52), Vector2(0, -66), Vector2(-22, -52)])
		arch.color = Color(0.5, 0.38, 0.15)
		dn.add_child(arch)
		var dark := Polygon2D.new()
		dark.polygon = PackedVector2Array([Vector2(-17, 0), Vector2(17, 0), Vector2(17, -48), Vector2(0, -58), Vector2(-17, -48)])
		dark.color = Color(0.02, 0.01, 0.04)
		dn.add_child(dark)
		world.add_child(dn)
		doors.append({"node": dn, "x": d[0], "to": d[1]})

	# waystones: one near start, one mid-zone
	waystones.clear()
	for wx in [280.0, zone_w * 0.5]:
		if Zone.is_pit(z, wx): continue
		var wn := Node2D.new()
		wn.position = Vector2(wx, floor_y(wx))
		var stone := Polygon2D.new()
		stone.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(7, -46), Vector2(-7, -46)])
		stone.color = Color(0.3, 0.32, 0.42)
		wn.add_child(stone)
		var gem := Polygon2D.new()
		gem.polygon = PackedVector2Array([Vector2(-4, -50), Vector2(4, -50), Vector2(0, -60)])
		gem.color = Color(0.5, 0.7, 1.0, 0.9) if attuned.get(str(zone_id) + ":" + str(wx), false) else Color(0.25, 0.3, 0.4)
		gem.name = "Gem"
		wn.add_child(gem)
		world.add_child(wn)
		waystones.append({"node": wn, "x": wx})

	# breakables: urns, ore veins and crates left by the old household; the mist restores them each visit
	breakables.clear()
	var bkinds := ["res://assets/pr_urn.png", "res://assets/pr_ore.png", "res://assets/pr_crate.png"]
	var bseed: int = abs(hash(str(zone_id)))
	for i in 4:
		var bx: float = 900.0 + (zone_w - 1800.0) * (i + 0.5) / 4.0 + float(bseed % 240) - 120.0
		if Zone.is_pit(z, bx): continue
		var btex: Texture2D = load(bkinds[(i + bseed) % bkinds.size()])
		var bsp := Sprite2D.new()
		bsp.texture = btex
		var bsc: float = 34.0 / btex.get_height()
		bsp.scale = Vector2(bsc, bsc)
		bsp.position = Vector2(bx, floor_y(bx) - 15.0)
		world.add_child(bsp)
		breakables.append({"node": bsp, "x": bx, "broken": false})

	hero.position = hero_pos
	hero.vy = 0
	cam.limit_left = 0
	cam.limit_right = int(zone_w)
	cam.limit_top = -400
	cam.limit_bottom = 720
	hud.set_zone(z.name)
	hud.set_prompt("")

	# music per zone
	var track: String
	if zone_id is int:
		track = Zone.MUSIC[zone_id % Zone.MUSIC.size()]
	else:
		track = "res://assets/audio/bgm_shrine.ogg"
	if ResourceLoader.exists(track):
		var stream := load(track)
		if music.stream != stream:
			music.stream = stream
			music.play()

var shake_t := 0.0
var shake_amp := 0.0
var _hitstop := false

func hit_feel(at: Vector2, dmg: float, heavy: bool = false) -> void:
	# damage number
	var l := Label.new()
	l.text = str(int(dmg))
	l.position = at + Vector2(-8, -70)
	l.add_theme_font_size_override("font_size", 22 if not heavy else 30)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.4) if not heavy else Color(1, 0.4, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	l.z_index = 100
	world.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 40, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	# screenshake
	shake_t = 0.12 if not heavy else 0.2
	shake_amp = 3.0 if not heavy else 7.0
	# hit-stop: brief time dilation
	if not _hitstop:
		_hitstop = true
		Engine.time_scale = 0.08
		await get_tree().create_timer(0.045 if not heavy else 0.08, true, false, true).timeout
		Engine.time_scale = 1.0
		_hitstop = false

func _process(dt: float) -> void:
	if shake_t > 0 and cam:
		shake_t -= dt
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amp
	elif cam:
		cam.offset = Vector2.ZERO
	if title_open:
		if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			title_open = false
			get_tree().paused = false
			title_layer.queue_free()
			hud.show_msg(z.get("name", ""), 2.5)
		elif Input.is_key_pressed(KEY_C):
			if not _c_held:
				_c_held = true
				credits_panel.visible = not credits_panel.visible
		else:
			_c_held = false
		return
	if overlay != "":
		if _pressed(KEY_ESCAPE) or (overlay == "map" and _pressed(KEY_M)) or (overlay == "gear" and _pressed(KEY_G)):
			close_overlay()
		elif overlay == "shop":
			if _pressed(KEY_1): buy(0)
			elif _pressed(KEY_2): buy(1)
			elif _pressed(KEY_3): buy(2)
		return
	if zone_id is int and hero:
		var ez: Dictionary = explored.get(zone_id, {})
		ez[int(hero.position.x / 200.0)] = true
		explored[zone_id] = ez
	if _pressed(KEY_M): open_overlay("map")
	elif _pressed(KEY_G): open_overlay("gear")
	elif near_waystone and _pressed(KEY_S): open_overlay("shop")
	if dead_t > 0:
		dead_t -= dt
		if dead_t <= 0:
			load_zone(return_zone if zone_id is String else zone_id, Vector2(max(200, hero.position.x - 400), 200))
			hero.respawn(hero.position)
	if hero == null or hero.dead: return

	# fell into a pit
	if hero.position.y > 1200:
		hero.take_hit(9999)
		return

	if Input.is_action_just_pressed("interact"):
		for d in doors:
			if absf(hero.position.x - d.x) < 90:
				_on_door(d)
				return
		for c in chests:
			if not c.open and absf(hero.position.x - c.x) < 90:
				c.open = true
				opened_chests[c.id] = true
				c.node.modulate = Color(0.5, 0.5, 0.5)
				add_gold(25, c.node.global_position)
				hud.show_msg("the chest yields its gold")
				play_sfx("coin")
				save_game()
	# zone exit: walk past the right edge of a main zone
	if zone_id is int and hero.position.x > zone_w - 120 and zone_id < ZoneData.ZONES.size() - 1:
		load_zone(zone_id + 1, Vector2(120, 200))
		hud.show_msg(z.name, 2.5)

	var near := false
	for d in doors:
		if absf(hero.position.x - d.x) < 90: near = true
	near_waystone = false
	for w in waystones:
		if absf(hero.position.x - w.x) < 80: near_waystone = true
	if near_waystone and Input.is_action_just_pressed("interact"):
		var key := str(zone_id) + ":" + str(waystones[0].x)
		for w in waystones:
			if absf(hero.position.x - w.x) < 80:
				key = str(zone_id) + ":" + str(w.x)
				attuned[key] = true
				w.node.get_node("Gem").color = Color(0.5, 0.7, 1.0, 0.9)
		hud.show_msg("waystone attuned - DOWN to rest")
		play_sfx("heart")
		save_game()
	if near_waystone and Input.is_action_just_pressed("ui_down"):
		hero.hp = hero.maxhp
		hero.stam = hero.maxstam
		hero.potions = 3
		surv.hunger = maxf(surv.hunger, 60.0)
		surv.thirst = maxf(surv.thirst, 60.0)
		hud.show_msg("you rest at the waystone - the mist stirs")
		play_sfx("heart")
		load_zone(zone_id, hero.position)  # world resets, enemies respawn
		save_game()
		return
	hud.set_prompt("E / UP: ENTER" if near else ("E: ATTUNE  DOWN: REST  S: SHOP" if near_waystone else ""))

	# survival drain (hunger/thirst/blood)
	surv_t += dt
	if surv_t >= 1.0:
		surv_t = 0.0
		surv.hunger = maxf(0.0, surv.hunger - 0.35)
		surv.thirst = maxf(0.0, surv.thirst - 0.5)
		surv.blood = minf(100.0, surv.blood + 0.4)
		if surv.hunger <= 0 or surv.thirst <= 0:
			hero.hp = maxf(1.0, hero.hp - 0.6)

func _on_door(d: Dictionary) -> void:
	play_sfx("door")
	if d.to == "" or not ZoneData.SUBS.has(d.to):
		# exit back to main zone
		load_zone(return_zone, return_point)
	else:
		return_zone = zone_id if zone_id is int else return_zone
		return_point = Vector2(d.x + 220, hero.position.y)
		load_zone(d.to, Vector2(240, 200))

func hero_close(pos: Vector2, dist: float) -> bool:
	if hero == null or hero.dead: return false
	return pos.distance_to(hero.global_position) < dist

func spawn_projectile(from: Vector2, dir: float, speed: float, dmg: float, tex: String, homing: bool) -> void:
	var p := Projectile.new()
	p.setup(self, from, dir, speed, dmg, tex, homing)
	world.add_child(p)
	play_sfx("swing")

func spawn_minions(x: float) -> void:
	for i in 2:
		var en := Enemy.new()
		en.game = self
		var et := "bat" if i == 0 else "skull"
		en.setup(et, Vector2(clamp(x + (160.0 if i == 0 else -160.0), 80.0, zone_w - 80.0), 300))
		en.set_state("chase")
		world.add_child(en)

func hero_strike(pos: Vector2, face: int, dmg: float) -> void:
	# blade arc: reaches ATK_REACH ahead, from ATK_UP above the feet to ATK_DOWN below
	const REACH := 120.0
	const UP := 150.0
	const DOWN := 42.0
	for n in world.get_children():
		if n is Enemy and not n.dead:
			var dx: float = n.global_position.x - pos.x
			var dy: float = pos.y - n.global_position.y  # >0 when enemy is above the hero's feet
			if sign(dx) == face and absf(dx) < REACH and dy < UP and dy > -DOWN:
				var hit_dmg := dmg
				if randf() < 0.08: hit_dmg *= 1.75
				if n.face == face and not n.stats().boss: hit_dmg *= 1.25  # back attack
				n.take_hit(hit_dmg)
	for b in breakables:
		if b.broken: continue
		var bdx: float = b.x - pos.x
		if sign(bdx) == face and absf(bdx) < 110:
			b.broken = true
			b.node.modulate = Color(0.45, 0.4, 0.42)
			b.node.rotation = 0.45 * face
			spawn_blood(b.node.global_position)
			play_sfx("hit")
			var loot_roll := randf()
			if loot_roll < 0.45:
				add_gold(5 + randi() % 12, b.node.global_position)
			elif loot_roll < 0.75:
				add_hearts(2, b.node.global_position)
			else:
				hero.hp = min(hero.maxhp, hero.hp + 12)
				hud.show_msg("a relic of the old household - +12 hp", 1.6)
				play_sfx("heart")

func add_hearts(n: int, at: Vector2) -> void:
	hero.hearts = mini(hero.maxhearts, hero.hearts + n)
	play_sfx("heart")
	hud.show_msg("+%d heart%s" % [n, "s" if n > 1 else ""], 1.2)

func on_level_up(lv: int) -> void:
	play_sfx("heart")
	hud.show_msg("LEVEL %d - the echo deepens" % lv, 2.2)
	save_game()

func spawn_hero_bolt(pos: Vector2, dir: int, dmg: float) -> void:
	var p := Projectile.new()
	world.add_child(p)
	p.setup(self, pos, dir, 620.0, dmg, "arrow", false)
	p.friendly = true
	p.modulate = Color(1.0, 0.45, 0.5)

func spawn_hero_axe(pos: Vector2, dir: int, dmg: float) -> void:
	var p := Projectile.new()
	world.add_child(p)
	p.setup(self, pos, dir, 330.0, dmg, "arrow", false)
	p.vel.y = -520.0
	p.grav = 1100.0
	p.life = 2.2
	p.friendly = true
	p.pierce = true
	p.modulate = Color(0.8, 0.9, 1.0)
	p.scale = Vector2(1.6, 1.6)

func hero_axe_check(p: Projectile) -> void:
	for n in world.get_children():
		if n is Enemy and not n.dead and not p.hitset.has(n.get_instance_id()):
			var dx: float = n.global_position.x - p.global_position.x
			var dy: float = p.global_position.y - n.global_position.y
			if absf(dx) < 50 and dy < 160 and dy > -50:
				p.hitset[n.get_instance_id()] = true
				n.take_hit(p.dmg)
				spawn_blood(p.global_position)

func hero_bolt_check(pos: Vector2, dmg: float) -> bool:
	for n in world.get_children():
		if n is Enemy and not n.dead:
			var dx: float = n.global_position.x - pos.x
			var dy: float = pos.y - n.global_position.y
			if absf(dx) < 46 and dy < 150 and dy > -42:
				n.take_hit(dmg)
				spawn_blood(pos)
				return true
	return false

func add_gold(n: int, at: Vector2) -> void:
	hero.gold += n
	play_sfx("coin")
	hud.show_msg("+%d gold" % n, 1.2)

func spawn_blood(at: Vector2) -> void:
	for i in 5:
		var bp := Polygon2D.new()
		bp.polygon = PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])
		bp.color = Color(0.55, 0.05, 0.1)
		bp.position = at + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		world.add_child(bp)
		var tw := bp.create_tween()
		tw.set_parallel(true)
		tw.tween_property(bp, "position", at + Vector2(randf_range(-50, 50), randf_range(10, 46)), 0.5)
		tw.tween_property(bp, "modulate:a", 0.0, 0.55)
		tw.chain().tween_callback(bp.queue_free)

func play_sfx(k: String) -> void:
	if not sfx_cache.has(k): return
	var p := sfx_players[sfx_i]
	sfx_i = (sfx_i + 1) % sfx_players.size()
	p.stream = sfx_cache[k]
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()

func on_hero_dead() -> void:
	play_sfx("dead")
	hud.show_msg("YOU DIED - the mist takes you back", 3.0)
	dead_t = 2.6

const CREDITS_TEXT := """CRIMSON ECHO - credits

ART
CraftPix free asset packs (craftpix.net, free licences)
sventhole - hero knight (OGA) / aamatniekss - fantasy knight (OGA)
OpenGameArt: gothicvania church + town (CC0), spooky castle + castle platformer 32x tiles (CC0), The Sathan (CC0), wraith 48x48 (CC0), magic pack 9 (CC0), bloodsplatter (CC0), RPG icons - OwlishMedia (CC0), merchants + portraits (CC0)
golem animations (CC-BY 3.0) / ars notoria (CC-BY 3.0) / bosses pixel art (OGA-BY 3.0)

AUDIO (OpenGameArt)
victory fanfare, game over dark, rain loop, fireplace, dungeon ambience (CC0)
Colossal boss battle theme + Patriarch boss theme (CC-BY 3.0)

ICONS + UI
shikashi fantasy icons (CC-BY 4.0) / nockzoo status effects
DENZI UI (CC-BY-SA 4.0)

Everything retouched, recoloured and reanimated for the Eternal Castle.
Built with Godot 4. C - close"""

func _build_title() -> void:
	title_layer = CanvasLayer.new()
	title_layer.layer = 50
	add_child(title_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.03)
	bg.size = Vector2(1280, 720)
	title_layer.add_child(bg)
	var t := Label.new()
	t.text = "CRIMSON ECHO"
	t.position = Vector2(360, 170)
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", Color(0.85, 0.62, 0.25))
	title_layer.add_child(t)
	var sub := Label.new()
	sub.text = "the vampire's return to the Eternal Castle"
	sub.position = Vector2(430, 268)
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.7, 0.6, 0.5))
	title_layer.add_child(sub)
	var hint := Label.new()
	hint.text = "ENTER - begin the hunt        C - credits"
	hint.position = Vector2(420, 560)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.8, 0.7, 0.45))
	title_layer.add_child(hint)
	credits_panel = Panel.new()
	credits_panel.position = Vector2(240, 110)
	credits_panel.size = Vector2(800, 500)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.05, 0.96)
	sb.border_color = Color(0.85, 0.62, 0.25)
	sb.set_border_width_all(2)
	credits_panel.add_theme_stylebox_override("panel", sb)
	var cl := Label.new()
	cl.text = CREDITS_TEXT
	cl.position = Vector2(24, 16)
	cl.size = Vector2(752, 470)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD
	cl.add_theme_font_size_override("font_size", 15)
	cl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	credits_panel.add_child(cl)
	credits_panel.visible = false
	title_layer.add_child(credits_panel)

func _on_hero_changed() -> void:
	pass
