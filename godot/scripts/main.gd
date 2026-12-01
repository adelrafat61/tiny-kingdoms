extends Node2D
# Game controller: loads zones from Db, spawns enemies/props, handles loot, travel, HUD.
var hero
var cam: Camera2D
var _y := false
var world: Node2D
var shake_t := 0.0
var stop_ms := 0
var hud_l: Label
var hud_r: Label
var msg_l: Label
var msg_t := 0.0
var cur_zone := 0
var cur_sub := ""
var ret_zone := 0
var ret_x := 0.0
var enemies_root: Node2D
var near_hint := ""
var touch_root: Control
var bar_h: ProgressBar
var bar_t: ProgressBar
var surv_tick := 0.0
var warn_t := false
var warn_f := false
var bossbar: ProgressBar
var boss_ref = null
var arena_on := false
var W = preload("res://scripts/world.gd")
var E = preload("res://scripts/enemy.gd")
var ui
var npcs: Array = []


func _ready() -> void:
	add_to_group("main")
	Db.load_all()
	G.load_save()
	hero = preload("res://scripts/hero.gd").new()
	hero.add_to_group("hero")
	hero.hit_landed.connect(_on_hit_landed)
	hero.died.connect(_on_hero_died)
	add_child(hero)
	cam = Camera2D.new()
	cam.zoom = Vector2(1.0, 1.0)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 14.0
	cam.limit_top = -240
	cam.limit_bottom = 620
	add_child(cam)
	cam.make_current()
	_build_hud()
	_build_touch()
	ui = preload("res://scripts/ui.gd").new()
	ui.main = self
	add_child(ui)
	ui.closed.connect(func(): hero.set_physics_process(true))
	sync_stats()
	if G.perf.contains("s"):
		Engine.max_physics_steps_per_frame = 1
	if G.perf.contains("k"):
		Engine.physics_ticks_per_second = 30
	var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('zone')") if OS.has_feature("web") else null
	var z: int = int(q) if q != null else G.zone
	var qx = JavaScriptBridge.eval("new URLSearchParams(location.search).get('x')") if OS.has_feature("web") else null
	load_zone(clampi(z, 0, Db.zones().size() - 1), float(qx) if qx != null else -1.0)
	if not G.intro_seen:
		G.intro_seen = true
		hero.set_physics_process(false)
		ui.say("THE CRIMSON ECHO", Db.D["INTRO"], func(): hero.set_physics_process(true))

var music

func _music_tick() -> void:
	if Sfx.inst == null:
		add_child(Sfx.new())
	if music == null:
		music = preload("res://scripts/music.gd").new()
		add_child(music)
	music.play_for(cur_zone, cur_sub != "", _boss_alive() and boss_ref.aggro)

func load_zone(zi: int, x: float, sub: String = "") -> void:
	get_tree().root.set_meta("zone_t", Time.get_ticks_msec())
	if world != null:
		world.queue_free()
		world = null
	for n in get_tree().get_nodes_in_group("proj"):
		n.queue_free()
	cur_zone = zi
	cur_sub = sub
	G.seen[str(zi)] = true
	var data: Dictionary
	if sub != "":
		data = Db.D["SUBS"][sub]
	else:
		data = Db.zones()[zi]
		G.zone = zi
	world = W.new()
	add_child(world)
	move_child(world, 0)
	world.build(zi, data, sub != "")
	enemies_root = world
	cam.limit_left = 0
	cam.limit_right = int(world.width)
	hero.global_position = Vector2(x if x >= 0.0 else 220.0, world.surface_y(x if x >= 0.0 else 220.0) - 4.0)
	hero.velocity = Vector2.ZERO
	boss_ref = null
	arena_on = false
	_spawn_layout(data)
	_spawn_npcs()
	say(String(data.get("name", "")), 2.5)

func _spawn_layout(data: Dictionary) -> void:
	for e in data.get("layout", []):
		_spawn(String(e[0]), float(e[1]))
	if cur_sub == "" and cur_zone == 0:
		for x in [2500.0, 4300.0, 6200.0]:
			_spawn("zomb", x, true)
		for x in [3600.0, 5400.0]:
			_spawn("garg", x)

func sync_stats() -> void:
	hero.max_hp = G.max_hp()
	hero.hp = mini(hero.hp, hero.max_hp) if hero.hp > 0 else hero.max_hp

func _mk_npc(key: String, x: float, sc: float, id: String, nm: String, y := -1.0) -> void:
	var s := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	Db.add_anim(sf, "i", key, true)
	s.sprite_frames = sf
	s.scale = Vector2(sc, sc)
	var ch := float(Db.sheet_cell(key).y)
	s.offset = Vector2(0, Db.foot_offset(key))
	var gy: float = world.surface_y(x) if y < 0.0 else y
	s.position = Vector2(x, gy)
	s.z_index = -1
	world.add_child(s)
	s.play("i")
	var l := Label.new()
	l.text = nm
	l.position = Vector2(-70, -ch * sc - 8)
	l.size = Vector2(140, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("#ffd54f"))
	l.add_theme_color_override("font_outline_color", Color("#120a1c"))
	l.add_theme_constant_override("outline_size", 3)
	l.scale = Vector2(1.0 / sc, 1.0 / sc)
	l.position = Vector2(-70.0 / sc, (-ch * sc - 10.0) / sc)
	l.size = Vector2(140, 16)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.add_child(l)
	var q := Label.new()
	q.text = "?"
	q.position = Vector2(-10, -ch * sc - 34)
	q.size = Vector2(20, 20)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 18)
	q.add_theme_color_override("font_color", Color("#ffd54f"))
	q.add_theme_color_override("font_outline_color", Color("#1a1020"))
	q.add_theme_constant_override("outline_size", 4)
	s.add_child(q)
	var tw := q.create_tween().set_loops()
	tw.tween_property(q, "position:y", q.position.y - 5.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(q, "position:y", q.position.y, 0.6).set_trans(Tween.TRANS_SINE)
	npcs.append({"id": id, "x": x, "sprite": s})

func _spawn_npcs() -> void:
	npcs = []
	if cur_sub != "":
		return
	if cur_zone == 0:
		_mk_npc("ghost", 340.0, 1.6, "ghurab", "GHURAB")
	for n in Db.D["NPCS"]:
		if int(n["zone"]) == cur_zone:
			_mk_npc(String(n["anim"]), float(n["x"]), float(n.get("sc", 1.0)), String(n["id"]), String(n["name"]), float(n["y"]) if n.has("y") else -1.0)

func _talk(id: String) -> void:
	hero.set_physics_process(false)
	var done := func(): hero.set_physics_process(true)
	if id == "ghurab":
		if not G.flags.has("ghMet"):
			ui.say("GHURAB", Db.D["GH"], func():
				G.flags["ghMet"] = true
				done.call())
		else:
			hero.set_physics_process(false)
			ui.open_panel("shop")
		return
	for n in Db.D["NPCS"]:
		if n["id"] != id:
			continue
		var qk := "q_" + id
		var need := int(n.get("need", 0))
		if not G.flags.has(qk):
			ui.say(String(n["name"]), n["hi"], func():
				G.flags[qk] = G.kills
				done.call())
		elif G.flags.get(qk + "_done", false):
			ui.say(String(n["name"]), [String(n["after"])], done)
		elif need > 0 and G.kills - int(G.flags[qk]) < need:
			ui.say(String(n["name"]), [String(n["rem"])], done)
		else:
			ui.say(String(n["name"]), n["ok"], func():
				G.flags[qk + "_done"] = true
				G.gold += int(n.get("rew", 0))
				G.hearts += int(n.get("hearts", 0))
				say("+%d GOLD" % int(n.get("rew", 0)))
				G.save()
				done.call())
		return

func _spawn(kind: String, x: float, buried := false) -> void:
	if not Db.D["ETYPES"].has(kind):
		return
	var e = E.new()
	e.buried = buried
	e.setup(kind, x, 0.0)
	var d: Dictionary = Db.etype(kind)
	var gy: float = world.surface_y(x)
	e.position.y = (gy - 120.0) if d.get("fly", false) else gy - 2.0
	e.home_y = e.position.y
	e.died.connect(_on_enemy_died)
	world.add_child(e)
	if d.get("boss", false):
		boss_ref = e

func say(t: String, secs := 3.0) -> void:
	if msg_l != null:
		msg_l.text = t
		msg_t = secs

func spawn_proj(kind: String, pos: Vector2, vel: Vector2, dmg: int) -> void:
	_proj("arrow", pos, vel, dmg)

const BM_TAB := {4: ["wave", "embers", "charge"], 5: ["leap", "spikes", "wave"], 6: ["charge", "rain", "volley"], 7: ["spikes", "leap", "embers"], 8: ["volley", "charge", "rain"], 9: ["volley", "rain", "leap"], 10: ["embers", "volley", "spikes"], 11: ["charge", "wave", "leap"], 12: ["rain", "spikes", "charge"], 13: ["leap", "volley", "wave"], 14: ["spikes", "rain", "volley"]}

func _proj(kind: String, pos: Vector2, vel: Vector2, dmg: int, life := 4.0) -> void:
	var p := Node2D.new()
	p.set_script(preload("res://scripts/proj.gd"))
	p.kind = kind
	p.position = pos
	p.vel = vel
	p.dmg = dmg
	p.life = life
	p.add_to_group("proj")
	world.add_child(p)

func shockwave(b) -> void:
	shake_t = 0.3
	for dd in [-1, 1]:
		_proj("wave", Vector2(b.global_position.x + dd * 50.0, 458.0), Vector2(dd * 336.0, 0), int(b.d.get("atk", 12) * 0.7), 2.0)

func boss_move(b) -> void:
	var kn := String(b.kind).replace("boss", "")
	var n := int(kn) if kn.is_valid_int() else 4
	var tab: Array = BM_TAB.get(n, ["wave", "embers", "charge"])
	var mv := String(tab[b.spn % 3])
	b.spn += 1
	var h = hero
	var dir := 1 if h.global_position.x > b.global_position.x else -1
	b.dir = dir
	var dmg := int(b.d.get("atk", 12))
	match mv:
		"wave":
			_proj("wave", Vector2(b.global_position.x + dir * 60.0, 458.0), Vector2(dir * 312.0, 0), dmg, 3.0)
			say("SHOCKWAVE - JUMP", 1.2)
		"embers":
			for k in range(-2, 3):
				_proj("ember", Vector2(h.global_position.x + k * 95.0 + randf_range(-15, 15), -20.0 - absf(k) * 40.0), Vector2(0, 204.0), int(dmg * 0.8), 3.4)
			say("EMBERS FALL", 1.2)
		"rain":
			for k in range(-4, 5):
				_proj("ember", Vector2(h.global_position.x + k * 85.0, -20.0 - float(((k + 4) * 37) % 150)), Vector2(0, 186.0), int(dmg * 0.7), 4.0)
			say("THE CEILING WEEPS FIRE", 1.2)
		"volley":
			var px: float = b.global_position.x + dir * 40.0
			var py: float = b.global_position.y - b.bh * 0.6
			var t := maxf(20.0, absf(h.global_position.x - px) / 4.4)
			for k in range(-1, 2):
				_proj("eye", Vector2(px, py), Vector2(dir * 264.0, ((h.global_position.y - 50.0 - py) / t + k * 0.9) * 60.0), int(dmg * 0.6), 3.4)
			say("BOLT VOLLEY - DUCK OR BLOCK", 1.2)
		"charge":
			b.state = "charge_w"
			b.st_t = 0.37
			say("IT CHARGES - ROLL THROUGH", 1.2)
		"leap":
			b.state = "leap_w"
			b.st_t = 0.33
			b.leap_tx = clampf(h.global_position.x, 80.0, world.width - 100.0)
			say("IT LEAPS - STEP BACK", 1.2)
		"spikes":
			for k in range(-1, 2):
				var sx: float = h.global_position.x + k * 110.0
				_proj("spike", Vector2(sx, world.surface_y(sx)), Vector2.ZERO, int(dmg * 1.1), 1.8)
			say("SPIKES RISE - MOVE", 1.2)

func _on_enemy_died(e) -> void:
	var d: Dictionary = e.d
	G.kills += 1
	G.gold += int(d.get("gold", 3))
	Sfx.play("coin")
	G.xp += int(d.get("xp", 5))
	while G.xp >= G.level * 60:
		G.xp -= G.level * 60
		G.level += 1
		Sfx.play("level")
		say("LEVEL UP  ->  %d" % G.level)
		hero.max_hp = G.max_hp()
		hero.hp = hero.max_hp
	if e.boss:
		G.vessels += 1
		hero.max_hp = G.max_hp()
		hero.hp = mini(hero.max_hp, hero.hp + int(hero.max_hp * 0.3))
		say("BOSS SLAIN  -  VESSEL GAINED")
		G.flags["boss%d" % cur_zone] = true
	elif randf() < 0.35:
		hero.hp = mini(hero.max_hp, hero.hp + 6)
	G.save()

var cam_y := 270.0
var rot_label: Label
var fs_tried := false

func _portrait_fix() -> void:
	var sz := DisplayServer.window_get_size()
	var portrait := sz.y > sz.x
	var w := get_window()
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if portrait else Window.CONTENT_SCALE_ASPECT_EXPAND
	if rot_label == null:
		var cl := CanvasLayer.new()
		cl.layer = 50
		add_child(cl)
		rot_label = Label.new()
		rot_label.text = "TURN YOUR PHONE SIDEWAYS (landscape) for the full game view"
		rot_label.position = Vector2(60, 505)
		rot_label.add_theme_color_override("font_color", Color("#ffd54f"))
		cl.add_child(rot_label)
	rot_label.visible = portrait
	cam.zoom = Vector2(1.6, 1.6) if portrait else Vector2(1.0, 1.0)

func _input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
		var p: Vector2 = ev.position
		if ui.map_scr.visible:
			ui.map_scr.handle_click(p)
			get_viewport().set_input_as_handled()
			return
		if p.y >= 4.0 and p.y <= 28.0 and p.x >= 784.0 and hero != null and hero.hp > 0 and not ui.is_open():
			if p.x < 836.0:
				TouchState.press("map")
			elif p.x < 892.0:
				TouchState.press("gear")
			elif p.x < 952.0:
				hero.set_physics_process(false)
				ui.open_panel("shop")
	if ev is InputEventScreenTouch and touch_root != null:
		touch_root.visible = true
	elif ev is InputEventKey and touch_root != null and touch_root.visible and not DisplayServer.is_touchscreen_available():
		touch_root.visible = false
	if not fs_tried and ev is InputEventScreenTouch and ev.pressed and OS.has_feature("web"):
		fs_tried = true
		JavaScriptBridge.eval("try{var e=document.documentElement;(e.requestFullscreen?e.requestFullscreen():Promise.resolve()).then(function(){return screen.orientation.lock('landscape')}).catch(function(){})}catch(x){}")

func _process(delta: float) -> void:
	if G.perf.contains("e"):
		for e in get_tree().get_nodes_in_group("enemy"):
			e.visible = false
			e.process_mode = Node.PROCESS_MODE_DISABLED
	if hero == null or cam == null or world == null:
		return
	_portrait_fix()
	var cyt: float = 270.0 + minf(0.0, hero.global_position.y - 420.0) * 0.6
	cam_y = lerpf(cam_y, cyt, 0.08)
	cam.position = Vector2(hero.global_position.x + (hero.facing * 24.0 if hero.get('facing') != null else 0.0), cam_y)
	if shake_t > 0.0:
		shake_t -= delta
		var k := clampf(shake_t * 7.0, 0.0, 1.0)
		cam.offset = Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)) * k
	else:
		cam.offset = Vector2.ZERO
	hud_l.text = "HP %d / %d   LV %d  XP %d/%d   GOLD %d" % [hero.hp, hero.max_hp, G.level, G.xp, G.level * 60, G.gold]
	hud_r.text = near_hint
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			msg_l.text = ""
	if stop_ms > 0 and Time.get_ticks_msec() >= stop_ms:
		stop_ms = 0
		Engine.time_scale = 1.0
	if boss_ref != null and is_instance_valid(boss_ref) and not boss_ref.dead:
		bossbar.visible = false
		bossbar.max_value = boss_ref.max_hp
		bossbar.value = boss_ref.hp
		if boss_ref.state != "patrol" and not arena_on:
			arena_on = true
			say("THE ARENA SEALS!", 2.0)
		if arena_on:
			hero.global_position.x = clampf(hero.global_position.x, boss_ref.home - 520.0, boss_ref.home + 520.0)
	else:
		if arena_on:
			arena_on = false
			say("THE SEAL BREAKS", 2.0)
		bossbar.visible = false
	if TouchState.take("potion"):
		_potion()
	if TouchState.take("gear"):
		_toggle_panel("gear")
	if TouchState.take("map"):
		_toggle_panel("map")
	_music_tick()
	_survival(delta)
	_subweapons(delta)
	_interact()
	# fell into a pit
	if hero.global_position.y > 1000.0:
		hero.take_hit(25, 1)
		hero.global_position = Vector2(maxf(120.0, hero.global_position.x - 260.0), 200.0)
		hero.velocity = Vector2.ZERO

const RELIC_NAME := {"dj": "WING RELIC", "ad": "DASH RELIC", "gl": "GLIDE RELIC"}
var altar_mobs := {}
var lore_open := false

func _has_need(need: String) -> bool:
	if need == "":
		return true
	for k in need.split("+"):
		if not G.relics.has(k):
			return false
	return true

func _need_names(need: String) -> String:
	var out: Array = []
	for k in need.split("+"):
		out.append(RELIC_NAME.get(k, k))
	return " + ".join(out)

func _boss_alive() -> bool:
	return boss_ref != null and is_instance_valid(boss_ref) and not boss_ref.dead

func _potion() -> void:
	if G.potions > 0 and hero.hp < hero.max_hp:
		G.potions -= 1
		hero.hp = mini(hero.max_hp, hero.hp + 45)
		G.thirst = minf(100.0, G.thirst + 15.0)
		G.hunger = minf(100.0, G.hunger + 5.0)
		say("POTION +45 HP", 1.5)

func _toggle_panel(mode: String) -> void:
	if mode == "map":
		if ui.map_scr.visible:
			ui.close_map()
		else:
			ui.open_map(false)
		return
	if ui.panel.visible:
		ui.close_panel()
	else:
		hero.set_physics_process(false)
		ui.open_panel(mode)

func _hproj(kind: String, pos: Vector2, vel: Vector2, dmg: int, life: float) -> void:
	var p := Node2D.new()
	p.set_script(preload("res://scripts/hproj.gd"))
	p.kind = kind
	p.position = pos
	p.vel = vel
	p.dmg = dmg
	p.life = life
	world.add_child(p)

func _subweapons(delta: float) -> void:
	G.mp = minf(float(G.max_mp()), G.mp + 5.0 * delta)
	if hero.dead or ui.is_open() or hero.st == 5 or hero.st == 7:
		return
	var f: int = hero.facing
	var hp: Vector2 = hero.global_position
	if (TouchState.take("bolt") or (Input.is_key_pressed(KEY_U) and not _u)) and G.mp >= 25.0:
		G.dlog("BOLT mp->%d" % int(G.mp - 25.0))
		G.mp -= 25.0
		hero.flash_anim("cast", 0.3)
		_hproj("bolt", hp + Vector2(f * 40.0, -64.0), Vector2(f * 660.0, 0), int(G.atk() * 1.2), 1.2)
	if Input.is_key_pressed(KEY_H) and not _i and G.hearts >= 1:
		G.hearts -= 1
		hero.flash_anim("throw", 0.3)
		_hproj("kunai", hp + Vector2(f * 36.0, -66.0), Vector2(f * 760.0, 0), int(G.atk() * 0.9), 1.0)
	if Input.is_key_pressed(KEY_Y) and not _y and G.hearts >= 3:
		G.hearts -= 3
		hero.flash_anim("cast", 0.3)
		_hproj("bell", hp + Vector2(0, -50), Vector2.ZERO, int(G.atk() * 1.1), 0.7)
	_y = Input.is_key_pressed(KEY_Y)
	_i = Input.is_key_pressed(KEY_H)
	if (TouchState.take("axe") or (Input.is_key_pressed(KEY_O) and not _o)) and G.hearts >= 2:
		G.dlog("AXE hearts->%d" % (G.hearts - 2))
		G.hearts -= 2
		hero.flash_anim("throw", 0.3)
		_hproj("axe", hp + Vector2(f * 30.0, -90.0), Vector2(f * 330.0, -540.0), int(G.atk() * 1.5), 1.25)
	_u = Input.is_key_pressed(KEY_U)
	_o = Input.is_key_pressed(KEY_O)
	_i2 = Input.is_key_pressed(KEY_P)
	if (TouchState.take("cross") or (Input.is_key_pressed(KEY_P) and not _i2_prev)) and G.hearts >= 3:
		G.dlog("CROSS hearts->%d" % (G.hearts - 3))
		G.hearts -= 3
		for e in get_tree().get_nodes_in_group("enemy"):
			if not e.dead and absf(e.global_position.x - (hp.x + f * 60.0)) < 120.0 and e.global_position.y > hp.y - 150.0 and e.global_position.y - e.bh < hp.y:
				e.take_hit(int(G.atk() * 2), f)
				_on_hit_landed(e.global_position + Vector2(0, -46), int(G.atk() * 2), true)
		shake_t = 0.2
	_i2_prev = Input.is_key_pressed(KEY_P)

var _u := false
var _o := false
var _i := false
var _i2 := false
var _i2_prev := false

func _survival(delta: float) -> void:
	if hero.dead or ui.is_open():
		return
	G.hunger = maxf(0.0, G.hunger - 0.276 * delta)
	G.thirst = maxf(0.0, G.thirst - 0.36 * delta)
	surv_tick += delta
	if surv_tick >= 1.0:
		surv_tick = 0.0
		var t := int(Time.get_ticks_msec() / 1000)
		if G.thirst < 25.0 and t % 4 == 0:
			hero.hp = maxi(1, hero.hp - 1)
		if G.hunger <= 0.0 and t % 3 == 0:
			hero.hp = maxi(1, hero.hp - 1)
	if not warn_t and G.thirst < 25.0:
		warn_t = true
		say("THIRSTY - drink or you lose HP")
	if G.thirst > 45.0:
		warn_t = false
	if not warn_f and G.hunger < 25.0:
		warn_f = true
		say("HUNGRY - eat or your stamina sags")
	if G.hunger > 45.0:
		warn_f = false
	bar_h.value = G.hunger
	bar_t.value = G.thirst

func _near(x: float, r := 70.0) -> bool:
	return absf(hero.global_position.x - x) < r

var e_tap := false

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_E and not ui.is_open():
			e_tap = true
		if ev.keycode == KEY_I or ev.keycode == KEY_ESCAPE:
			if ui.panel.visible:
				ui.close_panel()
			else:
				hero.set_physics_process(false)
				ui.open_panel("gear")
		elif ev.keycode == KEY_N and music != null:
			music.toggle()
			Sfx.inst.muted = music.muted
		elif ev.keycode == KEY_M:
			if ui.map_scr.visible:
				ui.close_map()
			elif ui.panel.visible:
				ui.close_panel()
			else:
				ui.open_map(false)
		elif ev.keycode == KEY_Q and G.potions > 0 and hero.hp < hero.max_hp:
			G.potions -= 1
			hero.hp = mini(hero.max_hp, hero.hp + 45)
			hero.flash_anim("item", 0.5)
			G.thirst = minf(100.0, G.thirst + 15.0)
			G.hunger = minf(100.0, G.hunger + 5.0)
			say("POTION +45 HP", 1.5)
		elif ui.box.visible and (ev.keycode == KEY_E or ev.keycode == KEY_J or ev.keycode == KEY_ENTER or ev.keycode == KEY_SPACE):
			ui.advance()
			get_viewport().set_input_as_handled()

func _interact() -> void:
	near_hint = ""
	if ui.is_open():
		return
	var press := Input.is_key_pressed(KEY_E) or e_tap or TouchState.take("interact")
	e_tap = false
	for n in npcs:
		if _near(n["x"], 80.0):
			near_hint = "[E] TALK"
			if press:
				_talk(String(n["id"]))
				return
	for d in world.doors:
		if _near(d["x"]):
			near_hint = "[E] ENTER"
			if press:
				ret_zone = cur_zone
				ret_x = d["x"]
				load_zone(cur_zone, 120.0, String(d["to"]))
				return
	for l in world.links:
		if _near(l["x"]):
			near_hint = "[E] " + String(l.get("label", "PASSAGE"))
			if press:
				var need := String(l.get("need", ""))
				if not _has_need(need):
					say("SEALED - NEEDS THE " + _need_names(need))
				elif l.get("boss", false) and _boss_alive():
					say("GUARDIAN ALIVE")
				else:
					load_zone(int(l["to"]), float(l["tx"]))
				return
	for r in world.Z.get("relics", []):
		if not G.relics.has(r["k"]) and _near(r["x"], 55.0):
			near_hint = "[E] TAKE RELIC"
			if press and not _boss_alive():
				G.relics[r["k"]] = true
				say(String(RELIC_NAME[r["k"]]) + " FOUND")
				G.save()
	for b in world.Z.get("bdoors", []):
		if _near(b["x"], 55.0):
			near_hint = "[E] PASSAGE"
			if press:
				if not G.relics.has(b["need"]):
					say("SEALED - THE %s OPENS THIS PASSAGE" % RELIC_NAME[b["need"]])
				else:
					load_zone(int(b["to"]), 140.0)
					return
	for lr in world.lores:
		if _near(lr["x"], 50.0):
			near_hint = "[E] READ"
			if press and not ui.is_open():
				hero.set_physics_process(false)
				ui.say("INSCRIPTION", [String(lr["t"])], func(): hero.set_physics_process(true))
				return
	for s in world.shrines:
		if not s.get("used", false) and _near(s["x"], 44.0):
			s["used"] = true
			hero.hp = hero.max_hp
			say("ECHO SHRINE - YOUR WOUNDS CLOSE, THE ECHO FADES")
			world.props.queue_redraw()
	for a in world.altars:
		var st := int(a.get("state", 0))
		if st == 0 and _near(a["x"], 60.0):
			near_hint = "[E] ALTAR"
			if press:
				a["state"] = 1
				var kinds: Array = []
				for e in world.Z.get("layout", []):
					var k := String(e[0])
					if Db.D["ETYPES"].has(k) and not Db.etype(k).get("boss", false) and not kinds.has(k):
						kinds.append(k)
				var mobs: Array = []
				for i in 4:
					_spawn(String(kinds[i % kinds.size()]), a["x"] + (i - 1.5) * 90.0)
					mobs.append(world.get_child(world.get_child_count() - 1))
				altar_mobs[a["x"]] = mobs
				say("THE ALTAR AWAKENS")
		elif st == 1:
			var all_dead := true
			for mb in altar_mobs.get(a["x"], []):
				if is_instance_valid(mb) and not mb.dead:
					all_dead = false
			if all_dead:
				a["state"] = 2
				world.chests.append({"x": a["x"], "open": 0, "loot": "gold_big"})
				world.chests.append({"x": a["x"] + 70.0, "open": 0, "loot": "p_heal"})
				G.gold += 150
				say("THE ALTAR IS SATED - +150g AND TWO CACHES")
				world.props.queue_redraw()
	for w in world.Z.get("walls", []):
		if not w.get("dead", false) and hero.atk_active and absf(hero.global_position.x + hero.facing * 40.0 - w["x"]) < 50.0 and not w.get("hit", false):
			w["hit"] = true
			w["hp"] = int(w.get("hp", 3)) - 1
			if w["hp"] <= 0:
				w["dead"] = true
				_give(String(w["loot"]))
		if not hero.atk_active:
			w["hit"] = false
	for ld in world.ladders:
		if absf(hero.global_position.x - ld["x"]) < 20.0 and hero.global_position.y > ld["y1"] - 10.0 and hero.global_position.y < ld["y0"] + 10.0:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				hero.velocity.y = -170.0
			elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				hero.velocity.y = 120.0
	for w in world.ways:
		if _near(w["x"]):
			near_hint = "[E] WAYSTONE"
			if press and not G.ways.has(w["id"]):
				G.ways[w["id"]] = true
				hero.hp = hero.max_hp
				say("WAYSTONE ATTUNED - HEALED")
				G.save()
				world.props.queue_redraw()
			elif press and G.ways.has(w["id"]):
				ui.open_map(true)
	for c in world.chests:
		var open: bool = c["open"] == 1 or G.opened.has("%d_%d" % [cur_zone, int(c["x"])])
		c["open"] = 1 if open else 0
		if not open and _near(c["x"], 56.0):
			near_hint = "[E] OPEN CHEST"
			if press:
				c["open"] = 1
				G.opened["%d_%d" % [cur_zone, int(c["x"])]] = true
				_give(String(c["loot"]))
				world.props.queue_redraw()
	for u in world.urns:
		if not u["dead"] and hero.atk_active and absf(hero.global_position.x + hero.facing * 40.0 - u["x"]) < 44.0:
			u["dead"] = true
			_give(String(u["loot"]))
			world.props.queue_redraw()
	for o in world.ores:
		if o["hp"] > 0 and hero.atk_active and absf(hero.global_position.x + hero.facing * 40.0 - o["x"]) < 44.0 and not o.get("hit", false):
			o["hit"] = true
			o["hp"] -= 1
			if o["hp"] <= 0:
				G.inv.append("ore" if o["kind"] == "ore" else "stone")
				say("+ " + String(o["kind"]).to_upper())
				world.props.queue_redraw()
		if not hero.atk_active:
			o["hit"] = false
	if cur_sub != "" and hero.global_position.x < 60.0:
		load_zone(ret_zone, ret_x)

func _give(loot: String) -> void:
	match loot:
		"gold":
			G.gold += 12
			say("+12 GOLD")
		"gold_big":
			G.gold += 60
			say("+60 GOLD")
		"potion", "p_heal":
			G.potions += 1
			say("+1 POTION")
		_:
			if Db.D["ITEMS"].has(loot):
				G.inv.append(loot)
				say("FOUND: " + String(Db.item(loot).get("name", loot)))
			else:
				G.gold += 8
				say("+8 GOLD")
	G.save()

func _bar(layer: CanvasLayer, pos: Vector2, col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.custom_minimum_size = Vector2(80, 8)
	b.size = Vector2(80, 8)
	b.show_percentage = false
	b.max_value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	b.add_theme_stylebox_override("fill", fill)
	layer.add_child(b)
	return b

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var hd := Control.new()
	hd.set_script(load("res://scripts/hud_draw.gd"))
	layer.add_child(hd)
	hud_l = Label.new()
	hud_l.visible = false
	hud_l.position = Vector2(18, 10)
	hud_l.add_theme_font_size_override("font_size", 16)
	hud_l.add_theme_color_override("font_color", Color("#ff8fa8"))
	layer.add_child(hud_l)
	hud_r = Label.new()
	hud_r.position = Vector2(270, 56)
	hud_r.add_theme_font_size_override("font_size", 13)
	hud_r.add_theme_color_override("font_color", Color("#9a90b0"))
	layer.add_child(hud_r)
	bar_h = _bar(layer, Vector2(18, 58), Color("#e8a85a"))
	bar_t = _bar(layer, Vector2(110, 58), Color("#5ac8e8"))
	bar_h.visible = false
	bar_t.visible = false
	msg_l = Label.new()
	msg_l.position = Vector2(0, 90)
	msg_l.size = Vector2(960, 30)
	msg_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_l.add_theme_font_size_override("font_size", 18)
	msg_l.add_theme_color_override("font_color", Color("#f2ecff"))
	msg_l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	msg_l.add_theme_constant_override("outline_size", 5)
	layer.add_child(msg_l)
	bossbar = ProgressBar.new()
	bossbar.position = Vector2(326, 74)
	bossbar.size = Vector2(308, 9)
	var bf := StyleBoxFlat.new()
	bf.bg_color = Color("#ff6a5e")
	var bb := StyleBoxFlat.new()
	bb.bg_color = Color("#2a0a10")
	bb.border_color = Color("#c9a227")
	bb.set_border_width_all(1)
	bossbar.add_theme_stylebox_override("fill", bf)
	bossbar.add_theme_stylebox_override("background", bb)
	bossbar.show_percentage = false
	bossbar.visible = false
	layer.add_child(bossbar)

func hitstop(ms: int) -> void:
	stop_ms = max(stop_ms, Time.get_ticks_msec() + ms)
	Engine.time_scale = 0.0

func _on_hit_landed(pos: Vector2, dmg: int, crit: bool) -> void:
	hitstop(95 if crit else 72)
	shake_t = 0.18 if crit else 0.13
	var l := Label.new()
	l.text = str(dmg) + ("!" if crit else "")
	l.add_theme_font_size_override("font_size", 22 if crit else 16)
	l.add_theme_color_override("font_color", Color("#ffd76a") if crit else Color("#f2ecff"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	l.position = pos - Vector2(10, 18)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 34.0, 0.55)
	tw.tween_property(l, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(l.queue_free)

func _tbtn(parent: Control, label: String, pos: Vector2, act: String, radius: float) -> void:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = Vector2(radius, radius)
	b.modulate = Color(1, 1, 1, 0.30)
	b.add_theme_font_size_override("font_size", int(radius * 0.34))
	parent.add_child(b)
	if act == "jump":
		b.button_down.connect(func(): TouchState.jump_held = true; TouchState.press("jump"))
		b.button_up.connect(func(): TouchState.jump_held = false)
	elif act == "attack":
		b.button_down.connect(func(): TouchState.press("attack"))
	elif act == "dash":
		b.button_down.connect(func(): TouchState.press("dash"))
	elif act == "interact":
		b.button_down.connect(func(): TouchState.press("interact"))
	elif act in ["bolt", "axe", "cross", "potion", "gear", "map", "block"]:
		b.button_down.connect(func(): TouchState.press(act))
		if act == "block":
			b.button_up.connect(func(): TouchState.blocking = false)
			b.button_down.connect(func(): TouchState.blocking = true)
	else:
		match act:
			"left":
				b.button_down.connect(func(): TouchState.left = true)
				b.button_up.connect(func(): TouchState.left = false)
			"right":
				b.button_down.connect(func(): TouchState.right = true)
				b.button_up.connect(func(): TouchState.right = false)
			"run":
				b.button_down.connect(func(): TouchState.run = true)
				b.button_up.connect(func(): TouchState.run = false)

func _build_touch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	touch_root = root
	root.visible = DisplayServer.is_touchscreen_available() and OS.has_feature("web") and bool(JavaScriptBridge.eval("(navigator.maxTouchPoints||0)>0 && matchMedia('(pointer:coarse)').matches"))
	_tbtn(root, "<", Vector2(26, 392), "left", 78)
	_tbtn(root, ">", Vector2(120, 392), "right", 78)
	_tbtn(root, "RUN", Vector2(26, 300), "run", 62)
	_tbtn(root, "A", Vector2(836, 400), "attack", 82)
	_tbtn(root, "^", Vector2(846, 300), "jump", 72)
	_tbtn(root, "D", Vector2(742, 416), "dash", 66)
	_tbtn(root, "E", Vector2(742, 330), "interact", 58)
	_tbtn(root, "U", Vector2(668, 420), "bolt", 52)
	_tbtn(root, "O", Vector2(668, 362), "axe", 52)
	_tbtn(root, "P", Vector2(668, 304), "cross", 52)
	_tbtn(root, "K", Vector2(610, 420), "block", 52)
	_tbtn(root, "Q", Vector2(880, 120), "potion", 44)
	_tbtn(root, "I", Vector2(830, 120), "gear", 44)
	_tbtn(root, "M", Vector2(780, 120), "map", 44)

func _on_hero_died() -> void:
	hitstop(160)
	shake_t = 0.4
	say("YOU DIED - reloading", 2.0)
	await get_tree().create_timer(2.2, true, false, true).timeout
	Engine.time_scale = 1.0
	hero.dead = false
	hero.hp = G.max_hp()
	hero.max_hp = G.max_hp()
	hero.set_process(true)
	hero._set_state(0)
	load_zone(G.zone, 220.0)
