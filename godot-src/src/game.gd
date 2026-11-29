extends Node2D

var zone_id := "mist_gate"
var zone_w := 9600.0
var hero: Hero
var cam: Camera2D
var hud: CanvasLayer
var world: Node2D
var music: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_i := 0
var return_point := Vector2.ZERO
var dead_t := 0.0
var chests := []
var doors := []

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
	var hs := AnimatedSprite2D.new()
	hs.name = "AnimatedSprite2D"
	hero.add_child(hs)
	hero.changed.connect(_on_hero_changed)
	add_child(hero)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6
	hero.add_child(cam)
	cam.make_current()

	hud = preload("res://src/hud.gd").new()
	hud.hero = hero
	add_child(hud)

	load_zone("mist_gate", Vector2(200, 400))

func load_zone(zid: String, hero_pos: Vector2) -> void:
	if world: world.queue_free()
	world = Node2D.new()
	add_child(world)
	move_child(world, 0)
	zone_id = zid
	var z: Dictionary = Zone.DATA[zid]
	zone_w = z.w
	chests.clear()
	doors.clear()

	# sky
	var sky := ColorRect.new()
	sky.size = Vector2(2560, 1440)
	sky.position = Vector2(-640, -360)
	sky.color = Color(z.sky_bot)
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -20
	sky_layer.add_child(sky)
	world.add_child(sky_layer)

	# bg texture layers (parallax)
	for layer_def in z.get("bg", []):
		if not ResourceLoader.exists(layer_def[0]): continue
		var par := ParallaxBackground.new()
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(layer_def[1], layer_def[1])
		pl.motion_mirroring = Vector2(1024, 0)
		var tex: Texture2D = load(layer_def[0])
		for i in 14:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.position = Vector2(i * 1024, -140)
			tr.modulate = Color(0.6, 0.55, 0.65, 1)
			pl.add_child(tr)
		par.add_child(pl)
		world.add_child(par)

	# floor polygon
	var pts := PackedVector2Array()
	var step := 40.0
	var x := 0.0
	while x <= zone_w:
		pts.append(Vector2(x, Zone.floor_y(zid, x)))
		x += step
	pts.append(Vector2(zone_w, Zone.floor_y(zid, zone_w)))
	pts.append(Vector2(zone_w, 1400))
	pts.append(Vector2(0, 1400))
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = Color(z.floor)
	world.add_child(poly)
	var edge := Line2D.new()
	var epts := pts.slice(0, pts.size() - 2)
	edge.points = epts
	edge.width = 6
	edge.default_color = Color(z.floor_edge)
	world.add_child(edge)

	# decor: seeded scatter of flowers/mushrooms/vines from the decor packs
	if z.get("decor", false):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(zid)
		var dkeys := ["dc_fl1","dc_fl2","dc_fl3","dc_fl4","dc_fl5","dc_fl6","dc_shr1","dc_shr2"]
		var dx := 300.0
		while dx < zone_w - 200:
			if rng.randf() < 0.72:
				var blocked := false
				for d in z.get("doors", []):
					if absf(dx - d.x) < 170: blocked = true
				for c in z.get("chests", []):
					if absf(dx - c) < 170: blocked = true
				if not blocked:
					var sp := Sprite2D.new()
					var key: String = dkeys[rng.randi_range(0, dkeys.size()-1)]
					var p := "res://assets/%s.png" % key
					if ResourceLoader.exists(p):
						sp.texture = load(p)
						sp.scale = Vector2(2.2, 2.2)
						sp.position = Vector2(dx, Zone.floor_y(zid, dx) - 6)
						world.add_child(sp)
			dx += 92.0

	# enemies
	for e in z.get("enemies", []):
		var en := Enemy.new()
		en.game = self
		en.setup(e[0], Vector2(e[1], Zone.floor_y(zid, e[1]) - (50 if Enemy.TYPES[e[0]].fly else 0)))
		world.add_child(en)

	# chests
	for cx in z.get("chests", []):
		var ch := Node2D.new()
		ch.position = Vector2(cx, Zone.floor_y(zid, cx))
		var body := Polygon2D.new()
		body.polygon = PackedVector2Array([Vector2(-18,0),Vector2(18,0),Vector2(18,-26),Vector2(-18,-26)])
		body.color = Color(0.35, 0.22, 0.1)
		ch.add_child(body)
		var lid := Polygon2D.new()
		lid.polygon = PackedVector2Array([Vector2(-20,-26),Vector2(20,-26),Vector2(14,-36),Vector2(-14,-36)])
		lid.color = Color(0.5, 0.33, 0.14)
		ch.add_child(lid)
		var lock := Polygon2D.new()
		lock.polygon = PackedVector2Array([Vector2(-4,-26),Vector2(4,-26),Vector2(4,-16),Vector2(-4,-16)])
		lock.color = Color(0.85, 0.62, 0.25)
		ch.add_child(lock)
		world.add_child(ch)
		chests.append({"node": ch, "x": cx, "open": false})

	# doors (building facade + interact zone)
	for d in z.get("doors", []):
		var dn := Node2D.new()
		var fy := Zone.floor_y(zid, d.x)
		dn.position = Vector2(d.x, fy)
		# facade
		var fbody := Polygon2D.new()
		fbody.polygon = PackedVector2Array([Vector2(-70,0),Vector2(70,0),Vector2(70,-170),Vector2(-70,-170)])
		fbody.color = Color(0.13, 0.1, 0.2)
		dn.add_child(fbody)
		var roof := Polygon2D.new()
		roof.polygon = PackedVector2Array([Vector2(-84,-170),Vector2(84,-170),Vector2(0,-225)])
		roof.color = Color(0.07, 0.05, 0.12)
		dn.add_child(roof)
		for wx in [-38, 38]:
			var win := Polygon2D.new()
			win.polygon = PackedVector2Array([Vector2(wx-9,-120),Vector2(wx+9,-120),Vector2(wx+9,-88),Vector2(wx-9,-88)])
			win.color = Color(0.85, 0.62, 0.25, 0.55)
			dn.add_child(win)
		var arch := Polygon2D.new()
		arch.polygon = PackedVector2Array([Vector2(-22,0),Vector2(22,0),Vector2(22,-52),Vector2(0,-66),Vector2(-22,-52)])
		arch.color = Color(0.5, 0.38, 0.15)
		dn.add_child(arch)
		var dark := Polygon2D.new()
		dark.polygon = PackedVector2Array([Vector2(-17,0),Vector2(17,0),Vector2(17,-48),Vector2(0,-58),Vector2(-17,-48)])
		dark.color = Color(0.02, 0.01, 0.04)
		dn.add_child(dark)
		world.add_child(dn)
		doors.append({"node": dn, "x": d.x, "to": d.to})

	hero.position = hero_pos
	hero.vy = 0
	cam.limit_left = 0
	cam.limit_right = int(zone_w)
	cam.limit_top = -400
	cam.limit_bottom = 720
	hud.set_zone(z.name)
	hud.set_prompt("")
	var mus: String = z.get("music", "")
	if mus != "" and ResourceLoader.exists(mus):
		var stream := load(mus)
		if music.stream != stream:
			music.stream = stream
			music.play()

func _process(dt: float) -> void:
	if dead_t > 0:
		dead_t -= dt
		if dead_t <= 0:
			load_zone("mist_gate", Vector2(200, 400))
			hero.respawn(hero.position)
	# interactions
	if hero and not hero.dead:
		if Input.is_action_just_pressed("interact"):
			for d in doors:
				if absf(hero.position.x - d.x) < 90:
					_on_door(d)
					return
			for c in chests:
				if not c.open and absf(hero.position.x - c.x) < 90:
					c.open = true
					c.node.modulate = Color(0.5, 0.5, 0.5)
					add_gold(25, c.node.global_position)
					hud.show_msg("the chest yields its gold")
					play_sfx("coin")
		# door prompt
		var near := false
		for d in doors:
			if absf(hero.position.x - d.x) < 90: near = true
		hud.set_prompt("E / UP: ENTER" if near else "")

func _on_door(d: Dictionary) -> void:
	play_sfx("door")
	if d.to == "":
		# exit back
		load_zone("mist_gate", return_point)
	elif d.to == "exit_far":
		load_zone("mist_gate", Vector2(5450, Zone.floor_y("mist_gate", 5450)))
	else:
		return_point = hero.position
		load_zone(d.to, Vector2(240, Zone.floor_y(d.to, 240)))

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
