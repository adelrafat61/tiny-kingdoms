extends Node2D

var zone_id = 0           # int (main zone) or String (sub id)
var z: Dictionary = {}    # current zone record
var zone_w := 9600.0
var hero: Hero
var cam: Camera2D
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
var attuned := {}
var surv_t := 0.0
const SAVE_PATH := "user://crimson_save.json"

func save_game() -> void:
	var data := {
		"hp": hero.hp, "maxhp": hero.maxhp, "gold": hero.gold, "potions": hero.potions,
		"xp": hero.xp, "zone": zone_id if zone_id is int else return_zone,
		"x": hero.position.x, "surv": surv, "chests": opened_chests, "attuned": attuned,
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
	surv = data.get("surv", surv)
	var zi: int = int(data.get("zone", 0))
	load_zone(zi, Vector2(float(data.get("x", 200)), 200))
	hero.hp = float(data.get("hp", 100))
	hero.maxhp = float(data.get("maxhp", 100))
	hero.gold = int(data.get("gold", 0))
	hero.potions = int(data.get("potions", 3))
	hero.xp = int(data.get("xp", 0))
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

func _process(dt: float) -> void:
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
	var near_way := false
	for w in waystones:
		if absf(hero.position.x - w.x) < 80: near_way = true
	if near_way and Input.is_action_just_pressed("interact"):
		var key := str(zone_id) + ":" + str(waystones[0].x)
		for w in waystones:
			if absf(hero.position.x - w.x) < 80:
				key = str(zone_id) + ":" + str(w.x)
				attuned[key] = true
				w.node.get_node("Gem").color = Color(0.5, 0.7, 1.0, 0.9)
		hud.show_msg("waystone attuned - DOWN to rest")
		play_sfx("heart")
		save_game()
	if near_way and Input.is_action_just_pressed("ui_down"):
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
	hud.set_prompt("E / UP: ENTER" if near else ("E: ATTUNE  DOWN: REST" if near_way else ""))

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
	for n in world.get_children():
		if n is Enemy and not n.dead:
			var dx: float = n.global_position.x - pos.x
			if sign(dx) == face and absf(dx) < 110 and absf(n.global_position.y - pos.y) < 90:
				n.take_hit(dmg)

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

func _on_hero_changed() -> void:
	pass
