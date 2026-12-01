extends CharacterBody2D
# Generic enemy driven by ETYPES data from the JS build.
signal died(e)

const GRAV := 1250.0
var kind := "zomb"
var d: Dictionary = {}
var hp := 30
var max_hp := 30
var dead := false
var boss := false
var fly := false
var shoots := false
var bw := 44.0
var bh := 60.0
var sprite: AnimatedSprite2D
var state := "patrol"
var st_t := 0.0
var home := 0.0
var home_y := 0.0
var dir := -1
var hurt_t := 0.0
var knock := 0.0
var cd := 1.0
var struck := false
var spn := 0
var phase := 1
var bob := 0.0
var aggro := false
var buried := false
var leap_x0 := 0.0
var leap_y0 := 0.0
var leap_tx := 0.0

func setup(k: String, x: float, y: float) -> void:
	kind = k
	d = Db.etype(k)
	hp = int(d.get("hp", 30))
	max_hp = hp
	boss = bool(d.get("boss", false))
	fly = bool(d.get("fly", false))
	shoots = bool(d.get("shoots", false))
	var sc := float(d.get("sc", 1.0))
	bw = float(d.get("w", 44)) * sc
	bh = float(d.get("h", 60)) * sc
	position = Vector2(x, y)
	home = x
	home_y = y

func _ready() -> void:
	add_to_group("enemy")
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var idle_key := String(d.get("idle", ""))
	Db.add_anim(sf, "idle", idle_key, true)
	if not Db.add_anim(sf, "run", String(d.get("run", "")), true):
		Db.add_anim(sf, "run", idle_key, true)
	if not Db.add_anim(sf, "attack", String(d.get("attack", "")), false):
		Db.add_anim(sf, "attack", idle_key, false)
	Db.add_anim(sf, "death", String(d.get("death", "")), false)
	if not Db.add_anim(sf, "hurt", String(d.get("hurt", "")), false):
		Db.add_anim(sf, "hurt", idle_key, false)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = sf
	var ch := 128.0
	if Db.has_sheet(idle_key):
		ch = float(Db.sheet_cell(idle_key).y)
	var sc := float(d.get("sc", 1.0))
	sprite.scale = Vector2(sc, sc)
	sprite.offset = Vector2(0, Db.foot_offset(idle_key) if Db.has_sheet(idle_key) else -ch * 0.45)
	SheetArt.add_contact_shadow(self, clampf(bw * 1.3, 50.0, 200.0))
	add_child(sprite)
	sprite.play("idle")
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(minf(bw, 70.0), bh)
	cs.shape = sh
	cs.position = Vector2(0, -bh * 0.5)
	add_child(cs)
	collision_layer = 2
	collision_mask = 8
	if buried:
		sprite.visible = false

func _play(a: String) -> void:
	if sprite.animation != a and sprite.sprite_frames.has_animation(a):
		sprite.play(a)

func _physics_process(delta: float) -> void:
	if dead:
		if not fly:
			velocity.y = minf(velocity.y + GRAV * delta, 640.0)
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		return
	var hero := get_tree().get_first_node_in_group("hero")
	if hero == null or hero.dead:
		hero = null
	if buried:
		if hero != null and absf(hero.global_position.x - global_position.x) < 140.0:
			buried = false
			sprite.visible = true
			_play("idle")
		return
	if not fly:
		velocity.y = minf(velocity.y + GRAV * delta, 640.0)
	cd = maxf(0.0, cd - delta)
	var spd := float(d.get("spd", 1.0)) * (62.0 + (14.0 if phase > 1 else 0.0))
	if hurt_t > 0.0:
		hurt_t -= delta
		velocity.x = knock
		knock = move_toward(knock, 0.0, 900.0 * delta)
		move_and_slide()
		return
	var dx := 0.0
	var dist := 9999.0
	if hero != null:
		dx = hero.global_position.x - global_position.x
		dist = absf(dx)
	var aggro_r := 560.0 if boss else 400.0
	var deagg_r := 760.0 if boss else 540.0
	if aggro and dist > deagg_r:
		aggro = false
	if Time.get_ticks_msec() - int(get_tree().root.get_meta("zone_t", 0)) < 4000:
		pass
	elif hero != null and dist < aggro_r and absf(hero.global_position.y - global_position.y) < 360.0:
		aggro = true
	var reach := bw * 0.5 + (70.0 if boss else 46.0)
	if state == "charge_w":
		st_t -= delta
		velocity.x = 0.0
		if st_t <= 0.0:
			state = "charging"
			st_t = 0.57
			struck = false
		move_and_slide()
		return
	if state == "charging":
		st_t -= delta
		velocity.x = dir * 510.0
		_play("attack")
		move_and_slide()
		if hero != null and not struck and absf(hero.global_position.x - global_position.x) < (bw + 40.0) * 0.5 and absf(hero.global_position.y - global_position.y) < 90.0:
			struck = true
			hero.take_hit(int(d.get("atk", 8) * 1.1), dir)
		if st_t <= 0.0 or is_on_wall():
			state = "recover"
			st_t = 0.6
		sprite.flip_h = dir > 0
		return
	if state == "leap_w":
		st_t -= delta
		velocity.x = 0.0
		if st_t <= 0.0:
			state = "leaping"
			st_t = 0.57
			leap_x0 = global_position.x
			leap_y0 = global_position.y
		move_and_slide()
		return
	if state == "leaping":
		st_t -= delta
		var pp := 1.0 - maxf(st_t, 0.0) / 0.57
		global_position.x = leap_x0 + (leap_tx - leap_x0) * pp
		global_position.y = leap_y0 - 110.0 * sin(PI * pp)
		velocity = Vector2.ZERO
		_play("run")
		if st_t <= 0.0:
			global_position.y = leap_y0
			get_tree().get_first_node_in_group("main").shockwave(self)
			state = "recover"
			st_t = 0.6
		return
	match state:
		"patrol":
			if aggro and hero != null:
				state = "chase"
			else:
				if global_position.x > home + 110.0:
					dir = -1
				elif global_position.x < home - 110.0:
					dir = 1
				velocity.x = dir * spd * 0.45
				_play("run" if absf(velocity.x) > 2.0 else "idle")
		"chase":
			if hero == null:
				state = "patrol"
				aggro = false
			else:
				dir = 1 if dx > 0.0 else -1
				if shoots and dist < 460.0 and dist > 150.0:
					velocity.x = 0.0
					_play("idle")
					if cd <= 0.0:
						cd = 2.2
						state = "windup"
						st_t = 0.45
						struck = false
						_play("attack")
				elif dist > reach:
					velocity.x = dir * spd
					_play("run")
				else:
					velocity.x = 0.0
					if cd <= 0.0:
						state = "windup"
						st_t = 0.42
						struck = false
						_play("attack")
					else:
						_play("idle")
				if boss and cd <= 0.0 and state == "chase" and dist > 120.0 and hero != null:
					cd = 3.2
					get_tree().get_first_node_in_group("main").boss_move(self)
		"windup":
			velocity.x = 0.0
			st_t -= delta
			if st_t <= 0.0:
				state = "strike"
				st_t = 0.2
		"strike":
			st_t -= delta
			if not struck:
				struck = true
				if shoots:
					get_tree().get_first_node_in_group("main").spawn_proj("arrow", global_position + Vector2(dir * 30.0, -bh * 0.6), Vector2(dir * 330.0, 0.0), int(d.get("atk", 8)))
				elif hero != null and dist < reach + 26.0 and absf(hero.global_position.y - global_position.y) < bh + 30.0:
					hero.take_hit(int(d.get("atk", 8)) + (4 if phase > 1 else 0), 1 if dx > 0.0 else -1)
			if st_t <= 0.0:
				state = "recover"
				st_t = 0.5
		"recover":
			velocity.x = 0.0
			st_t -= delta
			if st_t <= 0.0:
				cd = 0.9 + (0.0 if not boss else 0.8)
				state = "chase" if aggro else "patrol"
	if fly:
		bob += delta * 3.0
		var ty: float = (hero.global_position.y - 70.0 if (hero != null and aggro) else home_y)
		velocity.y = (ty + sin(bob) * 14.0 - global_position.y) * 2.0
	move_and_slide()
	sprite.flip_h = dir > 0

func take_hit(dmg: int, from_dir: int) -> void:
	if dead or buried:
		return
	hp -= dmg
	aggro = true
	if state == "patrol":
		state = "chase"
	if not boss:
		hurt_t = 0.2
		knock = from_dir * 190.0
		if state == "windup" or state == "strike":
			state = "recover"
			st_t = 0.3
		_play("hurt")
	else:
		global_position.x += from_dir * 2.0
		var np := 1 + (1 if hp < max_hp * 0.66 else 0) + (1 if hp < max_hp * 0.33 else 0)
		if np > phase:
			phase = np
			var ph: Array = d.get("ph", [])
			if ph.size() >= phase - 1 and phase >= 2:
				get_tree().get_first_node_in_group("main").say(String(ph[mini(phase - 2, ph.size() - 1)]))
	sprite.modulate = Color(2.2, 2.2, 2.4)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 1, 1), 0.12)
	if hp <= 0:
		dead = true
		collision_layer = 0
		emit_signal("died", self)
		if sprite.sprite_frames.has_animation("death"):
			sprite.play("death")
		var tw2 := create_tween()
		tw2.tween_interval(0.5)
		tw2.tween_property(sprite, "modulate:a", 0.0, 0.5)
		tw2.tween_callback(queue_free)
