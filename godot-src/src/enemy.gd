extends Node2D
class_name Enemy

# Behavior families (offline-authored AI; no runtime LLM - per Adel's directive
# every enemy type gets a real state machine with telegraphs).
const FLY_DIVE := ["bat", "skull"]
const GHOST := ["ghost", "gh2"]
const FLY_RANGED := ["eye"]
const MELEE := ["hound", "wolf", "bwolf", "nightmare", "sflit", "crow"]
const KNIGHT := ["sent", "warrior", "duel", "gsk", "wk2", "cs2", "countess", "vgirl", "hal", "grim"]
const SPEAR := ["spear"]
const CASTER := ["ewiz", "ewiz2", "fw", "archd"]
const ARCHER := ["archer"]
const SPIDER := ["spider"]
const WORM := ["fworm"]

var type := "bat"
var family := "MELEE"
var hp := 30.0
var maxhp := 30.0
var face := -1
var dead := false
var hit_flash := 0.0
var touch_cd := 0.0
var t := 0.0
var spr: AnimatedSprite2D
var game: Node2D

# AI state
var state := "patrol"
var state_t := 0.0
var grace := 4.0  # spawn protection: no aggro right after zone load
var home_x := 0.0
var patrol_dir := 1
var atk_cd := 0.0
var blink_cd := 0.0
var ghost_cd := 4.0
var faded := false
var dash_vel := Vector2.ZERO
var lunge_vx := 0.0
var buried := false
var phase := 1
var pat := 0
var intro_done := false
var summoned := false

func stats() -> Dictionary:
	return ZoneData.ETYPES[type]

func setup(p_type: String, pos: Vector2) -> void:
	type = p_type
	position = pos
	home_x = pos.x
	var d: Dictionary = stats()
	hp = d.hp
	maxhp = hp
	for f in [FLY_DIVE, GHOST, FLY_RANGED, MELEE, KNIGHT, SPEAR, CASTER, ARCHER, SPIDER, WORM]:
		if type in f: family = ["FLY_DIVE","GHOST","FLY_RANGED","MELEE","KNIGHT","SPEAR","CASTER","ARCHER","SPIDER","WORM"][[FLY_DIVE, GHOST, FLY_RANGED, MELEE, KNIGHT, SPEAR, CASTER, ARCHER, SPIDER, WORM].find(f)]
	if d.boss: family = "BOSS"
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = load("res://src/sprites/en_%s.tres" % type)
	var sc: float = float(d.get("sc", 1.5))
	spr.scale = Vector2(sc, sc)
	spr.position = Vector2(0, -float(d.h) * sc * 0.5)
	if spr.sprite_frames.has_animation("idle"): spr.play("idle")
	elif spr.sprite_frames.has_animation("run"): spr.play("run")
	add_child(spr)
	if family == "WORM":
		buried = true
		spr.visible = false
		state = "buried"

func set_state(s: String, dur: float = 0.0) -> void:
	state = s
	state_t = dur

func spd_mult() -> float:
	var m: float = float(stats().spd)
	if phase == 3: m *= 1.35
	return m

func _physics_process(dt: float) -> void:
	if grace > 0: grace -= dt
	if dead: return
	t += dt
	if hit_flash > 0:
		hit_flash -= dt
		spr.modulate = Color(3, 3, 3) if hit_flash > 0 else Color(1, 1, 1)
	if touch_cd > 0: touch_cd -= dt
	if atk_cd > 0: atk_cd -= dt * (1.4 if phase == 3 else 1.0)
	if blink_cd > 0: blink_cd -= dt
	if state_t > 0: state_t -= dt
	var d: Dictionary = stats()
	var hero: Hero = game.hero
	if hero == null: return
	var hx: float = hero.global_position.x
	var hy: float = hero.global_position.y
	var dx: float = hx - global_position.x
	var adx := absf(dx)
	var ady: float = absf(hy - global_position.y)

	# boss phase transitions
	if d.boss:
		if phase == 1 and hp < maxhp * 0.66:
			phase = 2
			game.hud.show_msg(stats().name + " stirs...", 2.0)
		elif phase == 2 and hp < maxhp * 0.33:
			phase = 3
			hit_flash = 0.4
			game.hud.show_msg(stats().name + " is ENRAGED", 2.2)
			if not summoned:
				summoned = true
				game.spawn_minions(global_position.x)

	if hero.dead:
		if state != "patrol": set_state("patrol")
	elif state == "patrol" and grace <= 0 and adx < (620.0 if not d.boss else 900.0) and ady < 200:
		set_state("chase")
		if d.boss and not intro_done:
			intro_done = true
			game.hud.show_msg("- " + str(d.name) + " -", 3.0)

	match family:
		"FLY_DIVE": ai_fly_dive(dt, dx, adx, hy, d)
		"GHOST": ai_ghost(dt, dx, adx, ady, hy, d)
		"FLY_RANGED": ai_fly_ranged(dt, dx, adx, hy, d)
		"MELEE": ai_melee(dt, dx, adx, d)
		"KNIGHT": ai_knight(dt, dx, adx, d)
		"SPEAR": ai_spear(dt, dx, adx, d)
		"CASTER": ai_caster(dt, dx, adx, d, true)
		"ARCHER": ai_caster(dt, dx, adx, d, false)
		"SPIDER": ai_spider(dt, dx, adx, d)
		"WORM": ai_worm(dt, dx, adx, d)
		"BOSS": ai_boss(dt, dx, adx, d)

	# gravity/floor for ground families (except during lunge/dash which set their own y motion)
	if not d.fly and family != "WORM" and state not in ["dash", "lunge"]:
		var fy: float = game.floor_y(position.x)
		if fy < 9000: position.y = fy
	spr.flip_h = face < 0

func approach_anim() -> void:
	if spr.sprite_frames.has_animation("run") and spr.animation != "run": spr.play("run")

func idle_anim() -> void:
	if spr.sprite_frames.has_animation("idle") and spr.animation != "idle": spr.play("idle")

func attack_anim() -> void:
	if spr.sprite_frames.has_animation("attack"): spr.play("attack")

func ai_fly_dive(dt: float, dx: float, adx: float, hy: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 40.0 * dt
			if absf(position.x - home_x) > 160: patrol_dir *= -1
			position.y += sin(t * 2.0) * 18.0 * dt
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			var sp: float = 110.0 * spd_mult()
			position.x += sign(dx) * sp * dt
			var target_y: float = hy - 70 + sin(t * 3.0) * 24
			position.y += clamp(target_y - position.y, -sp * dt, sp * dt)
			if adx < 170 and atk_cd <= 0: set_state("telegraph", 0.32)
		"telegraph":
			position.x += sin(t * 60.0) * 1.6  # shiver tell
			if state_t <= 0:
				var hero: Hero = game.hero
				dash_vel = (hero.global_position - global_position).normalized() * 420.0 * spd_mult()
				set_state("dash", 0.42)
				attack_anim()
		"dash":
			position += dash_vel * dt
			if touch_cd <= 0 and game.hero_close(global_position, 46):
				game.hero.take_hit(d.atk)
				touch_cd = 0.9
			if state_t <= 0:
				atk_cd = 1.6
				set_state("recover", 0.7)
		"recover":
			position.y -= 60.0 * dt
			if state_t <= 0: set_state("chase")

func ai_ghost(dt: float, dx: float, adx: float, ady: float, hy: float, d: Dictionary) -> void:
	ghost_cd -= dt
	if ghost_cd <= 0 and state == "chase":
		faded = not faded
		ghost_cd = 4.0 if not faded else 1.4
		var tw := spr.create_tween()
		tw.tween_property(spr, "modulate:a", 0.15 if faded else 1.0, 0.4)
	match state:
		"patrol":
			position.x += patrol_dir * 30.0 * dt
			if absf(position.x - home_x) > 140: patrol_dir *= -1
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			var sp: float = 80.0 * spd_mult() * (0.6 if faded else 1.0)
			position.x += sign(dx) * sp * dt
			var target_y: float = hy - 40 + sin(t * 2.2) * 30
			position.y += clamp(target_y - position.y, -sp * dt, sp * dt)
			if adx < 130 and ady < 90 and atk_cd <= 0:
				set_state("telegraph", 0.4)
		"telegraph":
			spr.modulate = Color(2.2, 2.2, 3.2, spr.modulate.a)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1, spr.modulate.a)
				attack_anim()
				if game.hero_close(global_position, 150):
					game.hero.take_hit(d.atk)
				game.play_sfx("hurt")
				atk_cd = 2.4
				set_state("chase")

func ai_fly_ranged(dt: float, dx: float, adx: float, hy: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 36.0 * dt
			if absf(position.x - home_x) > 150: patrol_dir *= -1
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			var sp: float = 100.0 * spd_mult()
			# kite: keep ~260px distance
			if adx < 210: position.x -= sign(dx) * sp * dt
			elif adx > 330: position.x += sign(dx) * sp * dt
			var target_y: float = hy - 90 + sin(t * 2.6) * 22
			position.y += clamp(target_y - position.y, -sp * dt, sp * dt)
			if adx < 520 and atk_cd <= 0: set_state("telegraph", 0.45)
		"telegraph":
			spr.modulate = Color(1.6, 1.2, 2.4)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				game.spawn_projectile(global_position, face, 240.0, d.atk, "eye_proj", true)
				atk_cd = 2.6
				set_state("chase")

func ai_melee(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 46.0 * spd_mult() * dt
			if absf(position.x - home_x) > 200: patrol_dir *= -1
			idle_anim()
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			# pack flank: offset target side based on instance parity
			var reach: float = 46.0 + float(d.w) * float(d.sc) * 0.35
			var side := 1.0 if int(position.x) % 2 == 0 else -1.0
			var target: float = game.hero.global_position.x + side * reach * 0.8
			var mv: float = clamp((target - global_position.x) * 4.0, -170.0 * spd_mult(), 170.0 * spd_mult())
			position.x += mv * dt
			approach_anim()
			if adx < reach * 1.5 and atk_cd <= 0: set_state("telegraph", 0.26)
		"telegraph":
			spr.scale.y = float(d.sc) * 0.88  # crouch tell
			if state_t <= 0:
				spr.scale.y = float(d.sc)
				lunge_vx = face * 480.0 * spd_mult()
				set_state("lunge", 0.28)
				attack_anim()
		"lunge":
			position.x += lunge_vx * dt
			if touch_cd <= 0 and game.hero_close(global_position, 50):
				game.hero.take_hit(d.atk)
				touch_cd = 0.9
			if state_t <= 0:
				atk_cd = 1.3
				set_state("retreat" if randf() < 0.35 else "chase", 0.55)
		"retreat":
			position.x -= face * 130.0 * dt
			if state_t <= 0: set_state("chase")

func ai_knight(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 34.0 * dt
			if absf(position.x - home_x) > 180: patrol_dir *= -1
			idle_anim()
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			var reach: float = 52.0 + float(d.w) * float(d.sc) * 0.35
			if adx > reach:
				position.x += sign(dx) * 120.0 * spd_mult() * dt
				approach_anim()
			else:
				idle_anim()
				if atk_cd <= 0: set_state("telegraph", 0.34)
		"telegraph":
			spr.modulate = Color(1.5, 1.5, 1.9)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				set_state("attack", 0.5)
				attack_anim()
		"attack":
			# two-hit combo window
			if state_t > 0.2 and state_t < 0.42 and touch_cd <= 0 and game.hero_close(global_position, 74):
				game.hero.take_hit(d.atk)
				touch_cd = 0.6
			if state_t <= 0:
				atk_cd = 1.5
				set_state("retreat", 0.5)
		"retreat":
			position.x -= face * 90.0 * dt
			if state_t <= 0: set_state("chase")

func ai_spear(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 30.0 * dt
			if absf(position.x - home_x) > 160: patrol_dir *= -1
			idle_anim()
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			# spacing: hold ~160px
			if adx < 115: position.x -= sign(dx) * 110.0 * dt
			elif adx > 185: position.x += sign(dx) * 120.0 * spd_mult() * dt
			if adx >= 115 and adx <= 195 and atk_cd <= 0: set_state("telegraph", 0.3)
		"telegraph":
			spr.modulate = Color(1.5, 1.5, 1.9)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				attack_anim()
				# long thrust
				if game.hero_close(global_position, 185) and sign(game.hero.global_position.x - position.x) == face:
					game.hero.take_hit(d.atk)
				atk_cd = 1.7
				set_state("chase")

func ai_caster(dt: float, dx: float, adx: float, d: Dictionary, can_blink: bool) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 26.0 * dt
			if absf(position.x - home_x) > 120: patrol_dir *= -1
			idle_anim()
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			approach_anim()
			# kite band 260..520
			if adx < 250: position.x -= sign(dx) * 95.0 * spd_mult() * dt
			elif adx > 540: position.x += sign(dx) * 95.0 * spd_mult() * dt
			if adx < 100 and can_blink and blink_cd <= 0:
				# teleport away
				var tw := create_tween()
				tw.tween_property(spr, "modulate:a", 0.0, 0.15)
				tw.tween_callback(func(): position.x = clamp(position.x - sign(dx) * 320.0, 60.0, game.zone_w - 60.0))
				tw.tween_property(spr, "modulate:a", 1.0, 0.25)
				blink_cd = 4.5
				game.play_sfx("door")
			elif adx >= 200 and adx <= 580 and atk_cd <= 0:
				set_state("telegraph", 0.5)
		"telegraph":
			spr.modulate = Color(1.7, 1.3, 2.2)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				attack_anim()
				var tex := "fw_ball" if type == "fw" else "eye_proj"
				game.spawn_projectile(global_position + Vector2(0, -40), face, 300.0 if family == "ARCHER" else 220.0, d.atk, "arrow" if family == "ARCHER" else tex, false)
				atk_cd = 2.4 if family == "ARCHER" else 2.9
				set_state("chase")

func ai_spider(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 52.0 * dt
			if absf(position.x - home_x) > 180: patrol_dir *= -1
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			position.x += sign(dx) * 190.0 * spd_mult() * dt
			if adx < 150 and atk_cd <= 0: set_state("telegraph", 0.22)
		"telegraph":
			spr.scale.y = float(d.sc) * 0.85
			if state_t <= 0:
				spr.scale.y = float(d.sc)
				lunge_vx = face * 520.0
				set_state("lunge", 0.3)
				attack_anim()
		"lunge":
			position.x += lunge_vx * dt
			position.y -= 220.0 * dt * (state_t / 0.3)  # leap arc
			if touch_cd <= 0 and game.hero_close(global_position, 48):
				game.hero.take_hit(d.atk)
				touch_cd = 0.9
			if state_t <= 0:
				atk_cd = 1.4
				set_state("chase")

func ai_worm(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"buried":
			if adx < 230:
				# emerge next to the hero
				position.x = game.hero.global_position.x + (60 if dx >= 0 else -60)
				position.y = game.floor_y(position.x)
				spr.visible = true
				spr.modulate.a = 0.0
				var tw := spr.create_tween()
				tw.tween_property(spr, "modulate:a", 1.0, 0.3)
				set_state("telegraph", 0.42)
				buried = false
		"telegraph":
			if state_t <= 0:
				attack_anim()
				if game.hero_close(global_position, 90):
					game.hero.take_hit(d.atk)
				set_state("attack", 1.1)
		"attack":
			if state_t <= 0:
				var tw := spr.create_tween()
				tw.tween_property(spr, "modulate:a", 0.0, 0.35)
				tw.tween_callback(func(): spr.visible = false; buried = true; set_state("buried"))

func ai_boss(dt: float, dx: float, adx: float, d: Dictionary) -> void:
	match state:
		"patrol":
			position.x += patrol_dir * 30.0 * dt
			if absf(position.x - home_x) > 150: patrol_dir *= -1
			idle_anim()
		"chase":
			face = int(sign(dx)) if dx != 0 else face
			var reach: float = 70.0 + float(d.w) * float(d.sc) * 0.35
			if adx > reach:
				position.x += sign(dx) * 105.0 * spd_mult() * dt
				approach_anim()
			elif atk_cd <= 0:
				pat = (pat + 1) % 3
				if pat == 1 and phase >= 2:
					set_state("telegraph_slam", 0.55 if phase < 3 else 0.4)
				else:
					set_state("telegraph", 0.38 if phase < 3 else 0.26)
			# ranged volley when the hero keeps distance (all phases)
			if adx > reach and adx < 650 and atk_cd <= 0 and phase >= 1 and randf() < 0.012:
				pat = 2
				set_state("telegraph_volley", 0.5)
			# phase 2+: occasional dash from range
			if phase >= 2 and adx > 300 and adx < 700 and atk_cd <= 0 and randf() < 0.008:
				set_state("telegraph_dash", 0.45)
		"telegraph":
			spr.modulate = Color(1.8, 1.4, 1.4)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				attack_anim()
				if game.hero_close(global_position, 110):
					game.hero.take_hit(d.atk)
				atk_cd = 1.6 if phase < 3 else 1.1
				set_state("chase")
		"telegraph_slam":
			# ground shockwave both ways: jump it. Phase 3 adds a second wave.
			spr.modulate = Color(1.6, 1.6, 2.2)
			position.y += sin(t * 60.0) * 0.6
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				attack_anim()
				for sd in [-1.0, 1.0]:
					game.spawn_projectile(global_position + Vector2(0, -8), sd, 320.0, d.atk * 0.9, "eye_proj", false)
					if phase >= 3:
						game.spawn_projectile(global_position + Vector2(0, -8), sd, 200.0, d.atk * 0.9, "eye_proj", false)
				atk_cd = 1.8
				set_state("chase")
		"telegraph_volley":
			spr.modulate = Color(2.0, 1.4, 2.0)
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				attack_anim()
				var n := 3 if phase < 3 else 5
				for k in n:
					game.spawn_projectile(global_position + Vector2(0, -30 - k * 22), face, 260.0 + k * 25.0, d.atk * 0.7, "eye_proj", phase >= 2 and k == n - 1)
				atk_cd = 2.0
				set_state("chase")
		"telegraph_dash":
			spr.modulate = Color(2.2, 1.2, 1.2)
			position.x += sin(t * 50.0) * 1.5
			if state_t <= 0:
				spr.modulate = Color(1, 1, 1)
				lunge_vx = face * 620.0
				set_state("lunge", 0.4)
				attack_anim()
		"lunge":
			position.x += lunge_vx * dt
			if touch_cd <= 0 and game.hero_close(global_position, 80):
				game.hero.take_hit(d.atk * 1.3)
				touch_cd = 1.0
			if state_t <= 0:
				atk_cd = 2.2
				set_state("chase")

func take_hit(dmg: float) -> void:
	if dead: return
	if family == "GHOST" and faded: return  # incorporeal
	if family == "WORM" and buried: return
	# knights guard frontal hits while composed
	if family == "KNIGHT" and state in ["patrol", "chase"] and game.hero:
		var from_dir: float = sign(global_position.x - game.hero.global_position.x)
		if from_dir == -face or from_dir == 0:
			dmg *= 0.35
	hp -= dmg
	game.hit_feel(global_position, dmg, dmg >= 45.0)
	game.play_sfx("hit")
	game.spawn_blood(global_position + Vector2(0, -30))
	if state == "patrol": set_state("chase")
	if hp <= 0: die()
	else: hit_flash = 0.15

func die() -> void:
	dead = true
	var d: Dictionary = stats()
	game.add_gold(d.gold, global_position)
	game.hero.add_xp(int(d.get("xp", 0)))
	if d.boss:
		game.hero.maxhp += 15.0
		game.hero.maxmp += 10.0
		game.hero.hp = game.hero.maxhp
		game.hero.mp = game.hero.maxmp
		game.hud.show_msg("HEART VESSEL - max HP +15, MP +10", 3.0)
		game.save_game()
	if randf() < 0.35:
		game.add_hearts(1 + randi() % 2, global_position)
	if spr.sprite_frames.has_animation("death"):
		spr.play("death")
		await spr.animation_finished
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		await tw.finished
	queue_free()
