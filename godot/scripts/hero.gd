extends CharacterBody2D

signal hit_landed(pos: Vector2, dmg: int, crit: bool)
signal died

const SC := 1.55
const SC2 := 1.0  # strips are pre-sized to final pixels, drawn at integer scale 1.0 with nearest filtering.  the rh2_* strips (192x128 cells, feet at x96,y124) are about 118 px tall: 0.8 gives about 95 px, 18% of a 540 px screen
var base_sc := SC
var art2 := false  # new strips face right, legacy ones face left
const GRAV := 1250.0
const MAX_FALL := 900.0
const FALL_MUL := 1.6  # heavier on the way down so the jump stops floating
# attack phases in seconds: startup (wind to full extension), active (hitbox on), recovery (committed, no cancel)
# weapons: same state machine and phases for all, each with its own frames, timing, reach, damage and hit-stop.
# durs are frame durations in tenths of a second (one unit = 0.1 s) and add up to start + active + recover.
const WEAPONS := [
	{"id": "rapier", "kb": 160.0, "name": "RAPIER", "anim": "attack", "start": 0.23, "active": 0.23, "rec": 0.16, "range": 96.0, "mul": 1.0, "stop": 0.07, "lunge": 150.0},
	{"id": "scimitar", "kb": 170.0, "name": "CRIMSON SCIMITAR", "anim": "w_scimitar", "start": 0.15, "active": 0.14, "rec": 0.16, "range": 118.0, "mul": 0.9, "stop": 0.05, "lunge": 190.0},
	{"id": "sickle", "kb": 200.0, "name": "CHAIN SICKLE", "anim": "w_sickle", "start": 0.26, "active": 0.2, "rec": 0.2, "range": 175.0, "mul": 1.1, "stop": 0.07, "lunge": 60.0},
	{"id": "halberd", "kb": 260.0, "name": "HALBERD", "anim": "w_halberd", "start": 0.3, "active": 0.2, "rec": 0.26, "range": 150.0, "mul": 1.45, "stop": 0.11, "lunge": 40.0},
	{"id": "claws", "kb": 120.0, "name": "TWIN SHADOW CLAWS", "anim": "w_claws", "start": 0.13, "active": 0.14, "rec": 0.14, "range": 100.0, "mul": 0.7, "stop": 0.04, "lunge": 210.0},
	{"id": "greatsword", "kb": 330.0, "name": "OBSIDIAN GREATSWORD", "anim": "w_greatsword", "start": 0.36, "active": 0.22, "rec": 0.3, "range": 150.0, "mul": 2.0, "stop": 0.13, "lunge": 30.0},
	{"id": "staff", "kb": 150.0, "name": "BLOOD-CRYSTAL STAFF", "anim": "w_staff", "start": 0.28, "active": 0.2, "rec": 0.22, "range": 190.0, "mul": 1.05, "stop": 0.06, "lunge": 0.0}]
var weapon := 0
var ATK_STARTUP := 0.23
var ATK_ACTIVE := 0.23
var ATK_RECOVER := 0.16
const WALK := 106.0
const RUN := 210.0
const ACC := 1500.0
const DEC := 2600.0
const AIR_ACC := 1000.0
const JUMP_V := -378.0
const JUMP_CUT := 0.42
const COYOTE_T := 0.10
const BUFFER_T := 0.12
const ROLL_V := 272.0
const ROLL_T := 0.34

enum S {IDLE, WALK, RUN, JUMP, FALL, ATTACK, HURT, ROLL, DEAD, SP}
# JS SPECIALS (nero): name, cost, dur(frames@60), hit frame, kind, mul, range, heal
const SPECIALS := [
	{"name": "GRAND OATH SLASH", "cost": 35.0, "dur": 26, "hit": 14, "kind": "slash", "mul": 2.3, "range": 120.0, "col": Color("#ffd76a")},
	{"name": "DAWN PRAYER", "cost": 40.0, "dur": 40, "hit": 24, "kind": "nova", "mul": 1.4, "range": 170.0, "heal": 12, "col": Color("#ffe9a0")},
	{"name": "SILVER DASH", "cost": 35.0, "dur": 20, "hit": 10, "kind": "dash", "mul": 1.5, "range": 120.0, "col": Color("#cfe4ff")}]
var sp_n := 0
var slide_t := 0.0
var crouching := false
var down_prev := false
var was_cr := false
var sp_t := 0.0
var sp_done := false

var st: int = S.IDLE
var facing := 1
var hp := 120
var max_hp := 120
var stam := 100.0
var max_stam := 100.0
var sprite: AnimatedSprite2D
var slash: Node2D
var coyote := 0.0
var buf := 0.0
var invuln := 0.0
var atk_active := false
var atk_t := 0.0
var atk_fired := false
var atk_air := false
var land_t := 0.0
var over_t := 0.0
var skid_t := 0.0
var turn_t := 0.0
var flying := false
var form := 0  # 0 human, 1 bat, 2 wolf, 3 mist
const FORM_NAMES := ["HUMAN", "BAT", "WOLF", "MIST"]
const FLY_V := 190.0
var ct_t := 0.0
var air_jump_used := false
var rs_t := 0.0
func on_floor_cached() -> bool:
	return is_on_floor()
var hits := {}
var roll_t := 0.0
var roll_dir := 1
var hurt_t := 0.0
var dead := false
var trail_t := 0.0
var was_on_floor := true
var _prev_attack := false
var _prev_dash := false
var _prev_jump := false

func _ready() -> void:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	SheetArt.add_anim(sf, "idle", "res://art/rh_Idle.png", 128, 64, 10.0, true)
	SheetArt.add_anim(sf, "walk", "res://art/rh_Walk.png", 128, 64, 15.0, true)
	SheetArt.add_anim(sf, "run", "res://art/rh_Run.png", 128, 64, 16.0, true)
	SheetArt.add_anim(sf, "attack", "res://art/rh_Attack.png", 128, 64, 13.0, false)
	SheetArt.add_anim(sf, "attack2", "res://art/rh_Attack2.png", 128, 64, 16.0, false)
	SheetArt.add_anim(sf, "hit", "res://art/rh_Hit.png", 128, 64, 12.0, false)
	SheetArt.add_anim(sf, "roll", "res://art/rh_Roll.png", 128, 64, 18.0, false)
	SheetArt.add_anim(sf, "dash", "res://art/rh_Crouch.png", 128, 64, 12.0, true)
	SheetArt.add_anim(sf, "block", "res://art/rh_Block.png", 128, 64, 8.0, true)
	SheetArt.add_anim(sf, "jump", "res://art/rh_Jump.png", 128, 64, 12.0, false)
	SheetArt.add_anim(sf, "fall", "res://art/rh_Fall.png", 128, 64, 12.0, true)
	SheetArt.add_anim(sf, "death", "res://art/rh_Death.png", 128, 64, 10.0, false)
	SheetArt.add_anim(sf, "sp1", "res://art/rh_SP1.png", 128, 64, 10.0 / (26.0 / 60.0), false)
	SheetArt.add_anim(sf, "sp2", "res://art/rh_SP2.png", 128, 64, 10.0 / (40.0 / 60.0), false)
	SheetArt.add_anim(sf, "sp3", "res://art/rh_SP3.png", 128, 64, 10.0 / (20.0 / 60.0), false)
	# Adel's own sheet (cleared for use): run 6, rapier 4 (contact on frame 2, the arc), backdash 3, jump 2, idle 3, hurt, death
	_add2(sf, "idle", "idle", 3, 6.0, true, [1.0, 1.0, 1.0])
	_add2(sf, "walk", "run", 5, 19.0, true, [])
	_add2(sf, "run", "run", 5, 19.0, true, [])  # cycle 0.26 s at full run: rate is scaled by ground speed below
	_add2(sf, "attack", "attack", 5, 10.0, false, [1.0, 1.3, 2.3, 1.0, 0.6])  # 2 startup frames (0.23 s), FULL EXTENSION frame held for the active window, 2 recovery frames
	_add2(sf, "jump", "jump", 2, 8.0, false, [])
	_add2(sf, "fall", "jump", 2, 4.0, true, [])
	_add2(sf, "dash", "dash", 4, 14.0, true, [])
	_add2(sf, "w_scimitar", "w_scimitar", 3, 10.0, false, [1.5, 1.4, 1.6], 384)
	_add2(sf, "w_sickle", "w_sickle", 4, 10.0, false, [1.3, 1.3, 2.0, 2.0], 384)
	_add2(sf, "w_halberd", "w_halberd", 4, 10.0, false, [1.5, 1.5, 2.0, 2.6], 384)
	_add2(sf, "w_claws", "w_claws", 4, 10.0, false, [1.3, 1.5, 1.5, 1.0], 384)
	_add2(sf, "w_greatsword", "w_greatsword", 4, 10.0, false, [1.6, 1.6, 2.0, 2.8], 384)
	_add2(sf, "w_staff", "w_staff", 4, 10.0, false, [1.4, 1.4, 1.6, 2.6], 384)
	_add2(sf, "djump", "djump", 3, 14.0, false, [])
	_add2(sf, "crouch", "crouchidle", 1, 6.0, true, [])
	_add2(sf, "aair", "aircombo", 4, 10.0, false, [2.3, 2.3, 1.0, 0.8])  # aerial slash: startup, arc (active), flicker, recovery
	_add2(sf, "land", "land", 3, 16.0, false, [])
	_add2(sf, "skid", "skid", 3, 12.0, false, [])
	_add2(sf, "turn", "turn", 5, 20.0, false, [])
	_add2(sf, "batfly", "bat", 6, 14.0, true, [])
	_add2(sf, "wolf_run", "wolf", 4, 14.0, true, [])
	_add2(sf, "wolf_jump", "wolfjump", 1, 6.0, false, [])
	_add2(sf, "wolf_idle", "wolfidle", 1, 6.0, true, [])
	_add2(sf, "mistorb", "mist", 4, 8.0, true, [])
	_add2(sf, "bat", "bat", 4, 6.0, true, [], 384)
	_add2(sf, "crouch_turn", "crouchturn", 4, 16.0, false, [])
	_add2(sf, "runstart", "runstart", 3, 20.0, false, [])
	_add2(sf, "athrust", "athrust", 3, 10.0, false, [])
	_add2(sf, "throw", "throw", 3, 14.0, false, [])
	_add2(sf, "cast", "cast", 1, 8.0, false, [])
	_add2(sf, "item", "item", 1, 8.0, false, [])
	_add2(sf, "hit", "hit", 1, 6.0, false, [])
	_add2(sf, "death", "death", 1, 6.0, false, [])
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = sf
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -27)
	sprite.scale = Vector2(SC, SC)
	SheetArt.add_contact_shadow(self, 74.0)
	add_child(sprite)
	slash = preload("res://scripts/slash_fx.gd").new()
	slash.z_index = 5
	add_child(slash)
	sprite.animation_changed.connect(_fit_scale)
	sprite.animation_finished.connect(_on_anim_done)
	sprite.frame_changed.connect(_on_frame)
	sprite.play("idle")
	_fit_scale()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(28, 92)  # sprite is 91-96 px tall running, 116 idle; the old 76 px box left the head outside it
	cs.shape = sh
	cs.position = Vector2(0, -46)
	cs.name = "Body"
	add_child(cs)
	collision_layer = 1
	collision_mask = 8

func _add2(sf: SpriteFrames, anim: String, file: String, n: int, fps: float, loop: bool, durs: Array, cw: int = 224) -> void:
	var tex: Texture2D = load("res://art/rh2_%s.png" % file)
	if tex == null:
		return
	if sf.has_animation(anim):
		sf.remove_animation(anim)
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	var fr := n
	if anim == "fall":
		fr = 1
	for i in n:
		if anim == "fall" and i != n - 1:
			continue
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * cw, 0, cw, 160)
		sf.add_frame(anim, at, float(durs[i]) if i < durs.size() else 1.0)

func _fit_scale() -> void:
	# new strips are 192 wide, the legacy ones (block, specials) 128: keep each at its own scale and foot offset
	var t: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	var is2: bool = t != null and (t as AtlasTexture).region.size.x > 200.0
	art2 = is2
	base_sc = SC2 if is2 else SC
	sprite.scale = Vector2(base_sc, base_sc)
	sprite.offset = Vector2(0, -76) if is2 else Vector2(0, -27)

func _fly_tick(delta: float) -> void:
	# cloak flight: no gravity, free 4-way movement, collision with the world stays on (no falling through floors)
	var v := Vector2(_in_dir(), float(int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))))
	var fv := 140.0 if form == 3 else FLY_V + (50.0 if form == 1 else 0.0)
	velocity = velocity.move_toward(v.normalized() * fv if v != Vector2.ZERO else Vector2.ZERO, 900.0 * delta)
	if v.x != 0.0:
		facing = 1 if v.x > 0.0 else -1
	sprite.flip_h = facing < 0
	sprite.speed_scale = 1.0
	var fa := "mistorb" if form == 3 else ("batfly" if form == 1 else "bat")
	if sprite.animation != fa:
		sprite.play(fa)
	sprite.modulate.a = 0.55 if form == 3 else 1.0
	sprite.rotation = lerpf(sprite.rotation, 0.0, 0.2)
	move_and_slide()

func _set_form(f: int) -> void:
	if f == form or dead or st == S.ATTACK or st == S.SP or st == S.ROLL:
		return
	form = f
	velocity = Vector2.ZERO  # no carried-over speed between forms
	sprite.rotation = 0.0
	sprite.speed_scale = 1.0
	sprite.modulate.a = 1.0
	skid_t = 0.0; turn_t = 0.0; ct_t = 0.0; rs_t = 0.0; slide_t = 0.0
	flying = (f == 1 or f == 3)
	if flying:
		velocity.y = -60.0
	sprite.play({0: "idle", 1: "batfly", 2: "wolf_idle", 3: "mistorb"}[f])
	var low := f != 0
	_set_box(low)
	var m := get_tree().get_first_node_in_group("main")
	if m != null and m.has_method("say"):
		m.say("FORM: " + String(FORM_NAMES[f]), 1.0)

func _toggle_fly() -> void:
	if form != 0:
		return
	if st == S.ATTACK or st == S.SP or st == S.ROLL or dead or not art2:
		return
	flying = not flying
	velocity = Vector2.ZERO
	if flying:
		velocity.y = -60.0
		sprite.play("bat")
	else:
		sprite.play("fall")
	_set_box(flying)
	var m := get_tree().get_first_node_in_group("main")
	if m != null and m.has_method("say"):
		m.say("CLOAK FLIGHT ON" if flying else "CLOAK FLIGHT OFF", 1.0)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F:
		_set_form((form + 1) % 4)
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_B:
		_toggle_fly()
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_TAB and st != S.ATTACK:
		weapon = (weapon + 1) % WEAPONS.size()
		var m := get_tree().get_first_node_in_group("main")
		if m != null and m.has_method("say"):
			m.say(String(WEAPONS[weapon]["name"]), 1.2)
		G.dlog("WEAPON " + String(WEAPONS[weapon]["id"]))

func _in_dir() -> float:
	var d := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or TouchState.left:
		d -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or TouchState.right:
		d += 1.0
	return d

func _jump_held() -> bool:
	return Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or TouchState.jump_held

func _jump_pressed() -> bool:
	var j := _jump_held()
	var edge := j and not _prev_jump
	_prev_jump = j
	return edge or TouchState.take("jump")

func _attack_pressed() -> bool:
	if form != 0:
		return false
	var a := Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_Z)
	var edge := a and not _prev_attack
	_prev_attack = a
	return edge or TouchState.take("attack")

func _dash_pressed() -> bool:
	var a := Input.is_key_pressed(KEY_L) or Input.is_key_pressed(KEY_CTRL)
	var edge := a and not _prev_dash
	_prev_dash = a
	return edge or TouchState.take("dash")

func _physics_process(delta: float) -> void:
	if dead:
		velocity.y = min(velocity.y + GRAV * (FALL_MUL if velocity.y > 0.0 else 1.0) * delta, MAX_FALL)
		velocity.x = move_toward(velocity.x, 0.0, DEC * delta)
		move_and_slide()
		return
	invuln = max(0.0, invuln - delta)
	if flying:
		_fly_tick(delta)
		return
	sprite.modulate.a = 0.4 if (invuln > 0.0 and int(invuln * 22.0) % 2 == 0) else 1.0
	var dir := _in_dir()
	var on_floor := is_on_floor()
	coyote = COYOTE_T if on_floor else max(0.0, coyote - delta)
	buf = max(0.0, buf - delta)
	var blocking_now: bool = (Input.is_key_pressed(KEY_K) or TouchState.blocking) and st == S.IDLE
	if blocking_now:
		stam = maxf(0.0, stam - 0.32 * 60.0 * delta)
	elif st != S.ATTACK and st != S.ROLL:
		stam = minf(max_stam, stam + 0.85 * 60.0 * delta * (0.5 if G.hunger < 25.0 else 1.0))

	if st == S.HURT:
		hurt_t -= delta
		velocity.y = min(velocity.y + GRAV * (FALL_MUL if velocity.y > 0.0 else 1.0) * delta, MAX_FALL)
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		if hurt_t <= 0.0 and is_on_floor():
			_set_state(S.IDLE)
		return
	if st == S.ROLL:
		roll_t -= delta
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.035
			_ghost()
		velocity.y = min(velocity.y + GRAV * (FALL_MUL if velocity.y > 0.0 else 1.0) * delta, MAX_FALL)
		velocity.x = roll_dir * ROLL_V * clampf(roll_t / ROLL_T, 0.3, 1.0)
		move_and_slide()
		if roll_t <= 0.0:
			# the dash kept its last speed and he drifted while idle showed
			velocity.x = roll_dir * WALK * 0.55 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D) else 0.0
			_set_state(S.IDLE)
		return
	if st == S.SP:
		_sp_tick(delta)
		return
	if st == S.ATTACK:
		_attack_tick(delta)
		return

	land_t = maxf(0.0, land_t - delta)
	if over_t > 0.0:
		over_t -= delta
		if over_t <= 0.0:
			sprite.play("idle")
	skid_t = maxf(0.0, skid_t - delta)
	turn_t = maxf(0.0, turn_t - delta)
	ct_t = maxf(0.0, ct_t - delta)
	rs_t = maxf(0.0, rs_t - delta)
	if rs_t <= 0.0 and sprite.animation == "runstart":
		sprite.play("run" if st == S.RUN else "idle")
	if turn_t <= 0.0 and sprite.animation == "turn":
		sprite.play("run" if absf(velocity.x) > WALK + 14.0 else ("walk" if absf(velocity.x) > 10.0 else "idle"))
	if land_t <= 0.0 and sprite.animation == "land" and st == S.IDLE:
		sprite.play("idle")
	if skid_t <= 0.0 and sprite.animation == "skid":
		sprite.play("run" if absf(velocity.x) > WALK + 14.0 else "idle")
	if on_floor and skid_t <= 0.0 and dir != 0.0 and velocity.x * dir < 0.0 and absf(velocity.x) > WALK + 30.0 and art2:
		skid_t = 0.22
		sprite.play("skid")
	var running := Input.is_key_pressed(KEY_SHIFT) or TouchState.run
	var speed := RUN if running else WALK
	if form == 2:
		speed = RUN * 1.55
	var acc := ACC if on_floor else AIR_ACC
	# JS crouch + SotN slide: fresh DOWN while running on the ground slides; DOWN while still crouches
	var down := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	if down and not down_prev and on_floor and absf(velocity.x) > WALK + 14.0 and slide_t <= 0.0:
		slide_t = 0.3
		velocity.x = facing * maxf(absf(velocity.x), RUN * 1.3)
		G.dlog("SLIDE vx %d" % int(velocity.x))
	down_prev = down
	crouching = false
	if slide_t > 0.0:
		slide_t -= delta
		velocity.x *= pow(0.965, delta * 60.0)
		if absf(velocity.x) < 60.0 or not on_floor:
			slide_t = 0.0
		dir = 0.0
		acc = 0.0
	elif down and on_floor and absf(velocity.x) < WALK + 14.0 and not Input.is_key_pressed(KEY_J) and not Input.is_key_pressed(KEY_Z):
		crouching = true
		var cd := (1 if dir > 0.0 else -1) if dir != 0.0 else 0
		if cd != 0 and cd != facing and art2:
			facing = cd
			ct_t = 0.26
			sprite.play("crouch_turn")
		dir = 0.0
	if slide_t > 0.0:
		pass
	elif dir != 0.0:
		var nf := 1 if dir > 0.0 else -1
		if nf != facing and on_floor and art2 and skid_t <= 0.0 and absf(velocity.x) <= WALK + 30.0 and st != S.ATTACK and st != S.SP and st != S.ROLL:
			turn_t = 0.26
			sprite.speed_scale = 1.0
			sprite.play("turn")
		facing = nf
		velocity.x = move_toward(velocity.x, dir * speed, acc * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, (DEC if on_floor else ACC * 0.45) * delta)
	velocity.y = min(velocity.y + GRAV * (FALL_MUL if velocity.y > 0.0 else 1.0) * delta, MAX_FALL)

	var _prev_jump_edge := _jump_pressed()
	if _prev_jump_edge:
		buf = BUFFER_T
	if buf > 0.0 and coyote > 0.0:
		velocity.y = JUMP_V
		buf = 0.0
		coyote = 0.0
		_set_state(S.JUMP)
	if on_floor:
		air_jump_used = false
	elif _prev_jump_edge and coyote <= 0.0 and not air_jump_used and art2 and st != S.ATTACK and st != S.ROLL:
		air_jump_used = true  # one air jump per airtime, walking off a ledge does not grant a second
		velocity.y = JUMP_V * 0.92
		buf = 0.0
		_set_state(S.JUMP)
		sprite.play("djump")
		Sfx.play("jump")
	if not _jump_held() and velocity.y < JUMP_V * JUMP_CUT:
		velocity.y = JUMP_V * JUMP_CUT

	if not on_floor and stam >= 15.0 and _attack_pressed():
		stam -= 15.0
		var up := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
		var dn := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		_start_attack(true)
		if up or dn:
			sprite.play("athrust")
			sprite.frame = 0 if up else 2
			sprite.pause()
			if dn:
				velocity.y = 520.0  # plunge
		return
	if _attack_pressed() and stam >= 15.0 and on_floor:
		var spn := 0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			spn = 1
		elif Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			spn = 2
		elif Input.is_key_pressed(KEY_K):
			spn = 3
		if spn > 0:
			_cast_sp(spn)
			return
		G.dlog("ATTACK stam %d->%d" % [int(stam), int(stam - 18.0)])
		stam -= 18.0
		_start_attack(false)
		return
	if form == 0 and _dash_pressed() and stam >= 20.0:
		roll_dir = -facing if dir == 0.0 else facing
		G.dlog("DASH stam %d->%d" % [int(stam), int(stam - (16.0 if roll_dir != facing else 22.0))])
		stam -= 16.0 if roll_dir != facing else 22.0
		roll_t = ROLL_T
		invuln = max(invuln, ROLL_T * 0.85)
		_set_state(S.ROLL)
		return

	move_and_slide()
	if not was_on_floor and is_on_floor():
		_land()
	was_on_floor = is_on_floor()

	if not is_on_floor() and velocity.y >= 0.0:
		_set_state(S.FALL)
	elif not is_on_floor() and velocity.y < 0.0:
		_set_state(S.JUMP)
	elif absf(velocity.x) > WALK + 14.0:
		_set_state(S.RUN)
	elif absf(velocity.x) > 6.0:
		_set_state(S.WALK)
	else:
		_set_state(S.IDLE)

func flash_anim(anim: String, t: float) -> void:
	# short visual override for sub-weapon throw, spell cast and item use (no movement lock)
	if not sprite.sprite_frames.has_animation(anim) or st == S.ATTACK or st == S.HURT or st == S.DEAD:
		return
	over_t = t
	sprite.play(anim)

func _land() -> void:
	if art2:
		land_t = 0.2
	sprite.scale = Vector2(base_sc * 1.08, base_sc * 0.9)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(base_sc, base_sc), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _start_attack(air: bool = false) -> void:
	atk_air = air
	var w: Dictionary = WEAPONS[weapon]
	ATK_STARTUP = float(w["start"])
	ATK_ACTIVE = float(w["active"])
	ATK_RECOVER = float(w["rec"])
	hits.clear()
	atk_active = false
	atk_t = 0.0
	atk_fired = false
	_set_state(S.ATTACK)
	sprite.play("aair" if (air and sprite.sprite_frames.has_animation("aair")) else String(w["anim"]))
	Sfx.play("swing")

func _attack_tick(delta: float) -> void:
	# explicit phases by time, not by animation length: startup -> active -> recovery -> idle
	atk_t += delta
	velocity.y = min(velocity.y + GRAV * (FALL_MUL if velocity.y > 0.0 else 1.0) * delta, MAX_FALL)
	if not atk_air:
		velocity.x = move_toward(velocity.x, 0.0, 1500.0 * delta)
	var was_active := atk_active
	atk_active = atk_t >= ATK_STARTUP and atk_t < ATK_STARTUP + ATK_ACTIVE
	if atk_active and not atk_fired:
		atk_fired = true
		if not atk_air:
			velocity.x = facing * float(WEAPONS[weapon]["lunge"])  # lunge lands on the full-extension frame
		slash.fire(facing)
	if was_active and not atk_active:
		hits.clear()
	move_and_slide()
	_check_hits()
	if atk_t >= ATK_STARTUP + ATK_ACTIVE + ATK_RECOVER:
		atk_active = false
		_set_state(S.IDLE)

func _on_frame() -> void:
	pass

func _on_anim_done() -> void:
	pass

func _set_state(s: int) -> void:
	if st == s:
		return
	var prev_st := st
	st = s
	var anim := "idle"
	match s:
		S.IDLE: anim = "idle"
		S.WALK: anim = "walk"
		S.RUN: anim = "run"
		S.JUMP:
			anim = "jump"
			Sfx.play("jump")
		S.FALL: anim = "fall"
		S.ATTACK: anim = "attack"
		S.HURT: anim = "hit"
		S.ROLL:
			anim = "dash"
			Sfx.play("dash")
		S.DEAD: anim = "death"
	if s == S.RUN and (prev_st == S.IDLE or prev_st == S.WALK) and art2 and on_floor_cached():
		anim = "runstart"
		rs_t = 0.17
		sprite.speed_scale = 1.0
	if s == S.IDLE and land_t > 0.0 and sprite.sprite_frames.has_animation("land"):
		anim = "land"
	if s == S.ATTACK or (turn_t > 0.0 and sprite.animation == "turn" and (s == S.WALK or s == S.RUN or s == S.IDLE)) or (skid_t > 0.0 and sprite.animation == "skid" and (s == S.WALK or s == S.RUN or s == S.IDLE)):
		return
	sprite.play(anim)

func _check_hits() -> void:
	if not atk_active:
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.dead or hits.has(e):
			continue
		var d: Vector2 = e.global_position - global_position
		if absf(d.y) < 80.0 and d.x * facing > -20.0 and d.x * facing < (float(WEAPONS[weapon]["range"]) if not atk_air else 96.0):
			hits[e] = true
			var pk: Dictionary = G.perk()
			var crit := randf() < 0.08 + float(pk.get("crit", 0.0))
			var dmg := int(G.atk() * randf_range(0.92, 1.1) * (float(WEAPONS[weapon]["mul"]) if not atk_air else 1.0))
			if crit:
				dmg = int(dmg * (2.0 if pk.has("crit") else 1.75))
			if (e.global_position.x - global_position.x) * e.dir > 0.0 and not e.boss:
				dmg = int(dmg * 1.25)
			if pk.has("ls"):
				hp = mini(max_hp, hp + maxi(1, int(dmg * float(pk["ls"]))))
			e.take_hit(dmg, facing, float(WEAPONS[weapon].get("kb", 190.0)))
			SheetArt.hit_stop(get_tree(), float(WEAPONS[weapon]["stop"]))
			G.blood = minf(100.0, G.blood + 2.0)
			Sfx.play("hit")
			hit_landed.emit(e.global_position + Vector2(0, -46), dmg, crit)

func take_hit(dmg: int, from_dir: int) -> void:
	if dead or invuln > 0.0 or form == 3:
		return
	if (Input.is_key_pressed(KEY_K) or TouchState.blocking) and is_on_floor() and from_dir == -facing and stam >= 14.0:
		G.dlog("BLOCK hit %d -> %d dmg, stam %d" % [dmg, maxi(1, int(ceil(dmg * 0.25))), int(stam - 14.0)])
		stam -= 14.0
		hp -= maxi(1, int(ceil(dmg * 0.25)))
		invuln = 0.3
		velocity.x = from_dir * 120.0
		if hp <= 0:
			hp = 0
			die()
		return
	Sfx.play("hurt")
	hp -= dmg
	invuln = 1.17
	atk_active = false
	atk_fired = false
	velocity.x = from_dir * 210.0
	velocity.y = -160.0
	hurt_t = 0.38
	_set_state(S.HURT)
	if hp <= 0:
		hp = 0
		die()

func die() -> void:
	dead = true
	Sfx.play("die")
	atk_active = false
	st = S.DEAD
	sprite.play("death")
	died.emit()

func _ghost() -> void:
	var g := Sprite2D.new()
	var fr: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	g.texture = fr
	g.centered = true
	g.offset = sprite.offset
	g.scale = sprite.scale
	g.flip_h = sprite.flip_h
	g.global_position = global_position
	g.modulate = Color(0.65, 0.4, 1.0, 0.5)
	g.z_index = 0
	get_parent().add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)

func _set_box_wh(w: float, h: float) -> void:
	var cs: CollisionShape2D = get_node_or_null("Body")
	if cs == null:
		return
	(cs.shape as RectangleShape2D).size = Vector2(w, h)
	cs.position.y = -h * 0.5

func _process(_d: float) -> void:
	if form == 2:
		sprite.flip_h = facing < 0
		_set_box_wh(46.0, 46.0)
		var fa := "wolf_jump" if not is_on_floor() else ("wolf_run" if absf(velocity.x) > 12.0 else "wolf_idle")
		if sprite.animation != fa:
			sprite.play(fa)
		sprite.speed_scale = clampf(absf(velocity.x) / (RUN * 1.55), 0.5, 1.3)
		sprite.rotation = 0.0
		return
	if form == 1 or form == 3:
		sprite.flip_h = facing < 0
		_set_box_wh(30.0, 36.0)
		return
	var blk: bool = (Input.is_key_pressed(KEY_K) or TouchState.blocking) and st == S.IDLE
	if blk and sprite.animation != "block":
		sprite.play("block")
	elif not blk and sprite.animation == "block" and st == S.IDLE:
		sprite.play("idle")
	sprite.flip_h = (facing < 0) if art2 else (facing > 0)
	_set_box(slide_t > 0.0 or crouching)
	if slide_t > 0.0 or crouching:
		if sprite.sprite_frames.has_animation("crouch") and art2:
			if sprite.animation != "crouch" and ct_t <= 0.0:
				sprite.play("crouch")
		else:
			if sprite.animation != "dash":
				sprite.play("dash")
			sprite.pause()
			sprite.frame = 2
		was_cr = true
		sprite.rotation = lerpf(sprite.rotation, (0.42 if slide_t > 0.0 else 0.0) * facing, 0.35)
		return
	elif was_cr:
		was_cr = false
		sprite.play("idle")
	# cycle rate follows ground speed so the feet do not skate: one 5-frame cycle every ~0.26 s at full run speed
	if sprite.animation == "run" or sprite.animation == "walk":
		sprite.speed_scale = clampf(absf(velocity.x) / RUN, 0.45, 1.35)
	var lean := 0.0
	if st == S.RUN:
		lean = 0.10
	elif st == S.WALK:
		lean = 0.03
	sprite.rotation = lerpf(sprite.rotation, lean * facing, 0.2)

func _set_box(low: bool) -> void:
	var cs: CollisionShape2D = get_node_or_null("Body")
	if cs == null:
		return
	var h := 56.0 if low else 92.0
	(cs.shape as RectangleShape2D).size = Vector2(28.0, h)
	cs.position.y = -h * 0.5

func _cast_sp(n: int) -> void:
	var sp: Dictionary = SPECIALS[n - 1]
	if stam < float(sp["cost"]):
		var m := get_tree().get_first_node_in_group("main")
		if m != null and m.has_method("say"):
			m.say("NOT ENOUGH STAMINA")
		return
	G.dlog("SP%d cast %s stam %d->%d" % [n, str(sp.get("name", "")), int(stam), int(stam - float(sp["cost"]))])
	stam -= float(sp["cost"])
	sp_n = n
	sp_t = float(sp["dur"]) / 60.0
	sp_done = false
	st = S.SP
	sprite.play("sp%d" % n)
	Sfx.play("swing")
	var m2 := get_tree().get_first_node_in_group("main")
	if m2 != null and m2.has_method("say"):
		m2.say(String(sp["name"]))

func _sp_tick(delta: float) -> void:
	var sp: Dictionary = SPECIALS[sp_n - 1]
	var dur := float(sp["dur"]) / 60.0
	sp_t -= delta
	velocity.y = minf(velocity.y + GRAV * delta, MAX_FALL)
	if String(sp["kind"]) == "dash" and sp_t > 4.0 / 60.0:
		velocity.x = facing * 540.0
	else:
		velocity.x = 0.0
	move_and_slide()
	if not sp_done and (dur - sp_t) >= float(sp["hit"]) / 60.0:
		sp_done = true
		_sp_hit(sp)
	if sp_t <= 0.0:
		st = S.IDLE
		sprite.play("idle")

func _sp_hit(sp: Dictionary) -> void:
	var kind := String(sp["kind"])
	var rng := float(sp["range"])
	if kind == "slash":
		slash.fire(facing)
	elif kind == "dash":
		slash.fire(facing)
	elif kind == "nova":
		_ring(rng, sp["col"])
		var heal := int(sp.get("heal", 0))
		if heal > 0:
			hp = mini(max_hp, hp + heal)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.dead:
			continue
		var d: Vector2 = e.global_position - global_position
		var ok := false
		if kind == "slash":
			ok = absf(d.x - facing * 60.0) < rng and d.y < 10.0 and d.y > -140.0
		elif kind == "nova":
			ok = absf(d.x) < rng and d.y < 10.0 and d.y > -170.0
		else:
			ok = absf(d.x) < rng and d.y < 10.0 and d.y > -132.0
		if ok:
			var dmg := int(G.atk() * float(sp["mul"]))
			e.take_hit(dmg, facing if kind != "nova" else (-1 if d.x < 0.0 else 1))
			G.dlog("hit %d" % dmg)
			G.blood = minf(100.0, G.blood + 2.0)
			Sfx.play("hit")
			hit_landed.emit(e.global_position + Vector2(0, -46), dmg, true)

func _ring(r: float, col: Color) -> void:
	var pg := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * float(i) / 40.0
		pts.append(Vector2(cos(a), sin(a) * 0.6) * r)
	pg.polygon = pts
	pg.color = Color(col, 0.35)
	pg.position = global_position + Vector2(0, -50)
	pg.scale = Vector2(0.1, 0.1)
	pg.z_index = 6
	get_parent().add_child(pg)
	var tw := pg.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pg, "scale", Vector2.ONE, 0.3)
	tw.tween_property(pg, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(pg.queue_free)
