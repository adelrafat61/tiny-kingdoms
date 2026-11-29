extends CharacterBody2D
class_name Hero

# ------------------------------------------------------------------
# Player controller (rewritten). Design targets:
#  - fixed 60 Hz physics step; all units per-second, dt-driven
#  - ground accel/friction, lower air control
#  - coyote time + jump buffer + variable jump height
#  - facing follows input only; attack/roll use facing
#  - attack has a live window, one hit application per swing
#  - roll has i-frames + cooldown; block trades stamina for damage
# ------------------------------------------------------------------

const RUN_SPEED := 300.0
const ACCEL_GROUND := 2600.0
const ACCEL_AIR := 2200.0
const FRICTION_GROUND := 2400.0
const GRAV_RISE := 1750.0
const GRAV_FALL := 2500.0
const JUMP_VEL := -660.0
const JUMP_CUT_SPEED := -240.0
const MAX_FALL := 920.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12

const ROLL_SPEED := 560.0
const ROLL_TIME := 0.36
const ROLL_CD := 0.55
const ROLL_COST := 22.0

const ATK_TIME := 0.40
const ATK_HIT_AT := 0.16
const ATK_COST := 18.0

const BACKDASH_SPEED := 460.0
const BACKDASH_TIME := 0.18
const BACKDASH_COST := 12.0
const BACKDASH_CD := 0.35

const BLOCK_DRAIN := 26.0
const BLOCK_MULT := 0.25

# specials: fang bolt spends MP (regenerates), power slash spends hearts (scavenged ammo)
const MP_REGEN := 5.0
const BOLT_COST := 25.0
const AXE_COST := 2
const BOLT_TIME := 0.34
const BOLT_FIRE_AT := 0.14
const HEAVY_COST := 3
const HEAVY_TIME := 0.52
const HEAVY_HIT_AT := 0.22
const HEAVY_MULT := 2.0

var maxhp := 100.0
var hp := 100.0
var maxstam := 100.0
var stam := 100.0
var gold := 0
var potions := 3
var atk := 25.0
var face := 1
var dead := false
var xp := 0
var level := 1
var maxmp := 50.0
var mp := 50.0
var hearts := 10
var maxhearts := 99
var def := 0.0

var on_ground := false
var vy := 0.0
var vx := 0.0
var state := "idle"
var atk_t := 0.0
var atk_did_hit := false
var roll_t := 0.0
var roll_cd := 0.0
var iframes := 0.0
var drink_t := 0.0
var coyote := 0.0
var jump_buf := 0.0
var block_broken := 0.0
var has_double := false
var combo := 0
var combo_t := 0.0
var air_jumps := 0
var bd_t := 0.0
var bd_cd := 0.0

signal changed

@onready var spr: AnimatedSprite2D = $AnimatedSprite2D
var cam: Camera2D

func _ready() -> void:
	spr.sprite_frames = load("res://src/sprites/nero.tres")
	spr.scale = Vector2(1.7, 1.7)
	spr.play("Idle")

func _physics_process(dt: float) -> void:
	if dead:
		return
	# timers
	if iframes > 0: iframes -= dt
	if roll_cd > 0: roll_cd -= dt
	if coyote > 0: coyote -= dt
	if jump_buf > 0: jump_buf -= dt
	if block_broken > 0: block_broken -= dt
	if bd_cd > 0: bd_cd -= dt
	if combo_t > 0: combo_t -= dt

	var blocking := state == "block"
	if not blocking:
		stam = min(maxstam, stam + 14.0 * dt)
	mp = minf(maxmp, mp + MP_REGEN * dt)

	var dir := Input.get_axis("move_left", "move_right")
	if state in ["attack", "hit", "drink", "block", "bolt", "heavy", "crouch", "backdash"]: dir = 0.0
	if state == "roll": dir = 0.0

	# facing follows input only, and never mid-swing/roll
	if dir != 0 and state in ["idle", "run", "jump", "fall"]:
		face = int(sign(dir))

	# ---- state machines ----
	match state:
		"roll":
			roll_t -= dt
			vx = face * ROLL_SPEED
			if roll_t <= 0:
				state = "idle"
				roll_cd = ROLL_CD
		"attack":
			atk_t -= dt
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if not atk_did_hit and atk_t <= ATK_TIME - ATK_HIT_AT:
				atk_did_hit = true
				get_parent().hero_strike(global_position, face, atk * [1.0, 1.15, 1.4][combo])
			if atk_t <= 0:
				state = "idle"; combo_t = 0.4
		"backdash":
			bd_t -= dt
			vx = -face * BACKDASH_SPEED
			if bd_t <= 0:
				state = "idle"; bd_cd = BACKDASH_CD; vx = 0.0
		"crouch":
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if not Input.is_action_pressed("crouch") or not on_ground:
				state = "idle"
		"bolt":
			atk_t -= dt
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if not atk_did_hit and atk_t <= BOLT_TIME - BOLT_FIRE_AT:
				atk_did_hit = true
				get_parent().spawn_hero_bolt(global_position + Vector2(0, -52), face, atk * 1.2)
			if atk_t <= 0: state = "idle"
		"heavy":
			atk_t -= dt
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if not atk_did_hit and atk_t <= HEAVY_TIME - HEAVY_HIT_AT:
				atk_did_hit = true
				get_parent().hero_strike(global_position, face, atk * HEAVY_MULT)
			if atk_t <= 0: state = "idle"
		"drink":
			drink_t -= dt
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if drink_t <= 0:
				state = "idle"
				hp = min(maxhp, hp + 50)
				emit_signal("changed")
		"hit":
			atk_t -= dt
			vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			if atk_t <= 0: state = "idle"
		"block":
			vx = 0.0
			stam -= BLOCK_DRAIN * dt
			if not Input.is_action_pressed("block") or stam <= 0:
				stam = maxf(stam, 0.0)
				state = "idle"
				if stam <= 0: block_broken = 1.0
		_:
			# grounded/air locomotion
			var accel := ACCEL_GROUND if on_ground else ACCEL_AIR
			if dir != 0:
				vx = move_toward(vx, dir * RUN_SPEED, accel * dt)
			elif on_ground:
				vx = move_toward(vx, 0.0, FRICTION_GROUND * dt)
			else:
				vx = move_toward(vx, 0.0, ACCEL_AIR * 0.15 * dt)
			# actions
			if Input.is_action_just_pressed("attack") and stam >= ATK_COST:
				state = "attack"; atk_t = ATK_TIME; atk_did_hit = false
				combo = (combo + 1) % 3 if combo_t > 0.0 else 0
				stam -= ATK_COST
				get_parent().play_sfx("swing")
			elif Input.is_action_just_pressed("roll") and stam >= ROLL_COST and on_ground and roll_cd <= 0:
				state = "roll"; roll_t = ROLL_TIME; stam -= ROLL_COST
				get_parent().play_sfx("dash")
			elif Input.is_action_just_pressed("backdash") and on_ground and stam >= BACKDASH_COST and bd_cd <= 0:
				state = "backdash"; bd_t = BACKDASH_TIME; stam -= BACKDASH_COST; iframes = maxf(iframes, 0.15)
				get_parent().play_sfx("dash")
			elif Input.is_action_pressed("crouch") and on_ground:
				state = "crouch"
			elif Input.is_action_just_pressed("special") and mp >= BOLT_COST:
				state = "bolt"; atk_t = BOLT_TIME; atk_did_hit = false
				mp -= BOLT_COST
				get_parent().play_sfx("swing")
				emit_signal("changed")
			elif Input.is_action_just_pressed("sub") and hearts >= AXE_COST:
				state = "bolt"; atk_t = BOLT_TIME; atk_did_hit = true
				hearts -= AXE_COST
				get_parent().spawn_hero_axe(global_position + Vector2(0, -60), face, atk * 1.5)
				get_parent().play_sfx("swing")
				emit_signal("changed")
			elif Input.is_action_just_pressed("heavy") and hearts >= HEAVY_COST:
				state = "heavy"; atk_t = HEAVY_TIME; atk_did_hit = false
				hearts -= HEAVY_COST
				get_parent().play_sfx("swing")
				emit_signal("changed")
			elif Input.is_action_just_pressed("drink") and potions > 0 and hp < maxhp:
				potions -= 1; state = "drink"; drink_t = 0.7
				get_parent().play_sfx("drink")
				emit_signal("changed")
			elif Input.is_action_pressed("block") and on_ground and stam > 5 and block_broken <= 0:
				state = "block"

	# jump: buffered + coyote
	if Input.is_action_just_pressed("jump"): jump_buf = JUMP_BUFFER
	if jump_buf > 0 and (on_ground or coyote > 0) and state in ["idle", "run", "jump", "fall"]:
		vy = JUMP_VEL
		on_ground = false
		coyote = 0.0
		jump_buf = 0.0
		air_jumps = 1 if has_double else 0
		get_parent().play_sfx("jump")
	elif jump_buf > 0 and not on_ground and air_jumps > 0 and state in ["jump", "fall"]:
		vy = JUMP_VEL * 0.9
		air_jumps -= 1
		jump_buf = 0.0
		get_parent().play_sfx("jump")
	# variable jump height (SotN-style cut: clamp to a fixed residual rise speed)
	if not Input.is_action_pressed("jump") and vy < JUMP_CUT_SPEED and state not in ["roll"]:
		vy = JUMP_CUT_SPEED

	# integrate
	position.x += vx * dt
	position.x = clamp(position.x, 40.0, get_parent().zone_w - 40.0)
	var grav := GRAV_RISE if vy < 0 else GRAV_FALL
	vy = min(vy + grav * dt, MAX_FALL)
	position.y += vy * dt
	var fy: float = get_parent().floor_y(position.x)
	var was_air := not on_ground
	if position.y >= fy:
		position.y = fy
		vy = 0
		on_ground = true
	else:
		on_ground = false
	if on_ground:
		coyote = COYOTE_TIME
		if was_air and state in ["jump", "fall"]: state = "idle"
	elif state == "idle" or state == "run":
		state = "fall" if vy > 0 else "jump"

	# camera lookahead toward facing
	if cam == null: cam = get_node_or_null("Camera2D")
	if cam:
		cam.position.x = lerpf(cam.position.x, face * 72.0, min(4.0 * dt, 1.0))
		cam.position.y = lerpf(cam.position.y, -30.0 if not on_ground else 0.0, min(3.0 * dt, 1.0))

	# animation
	spr.flip_h = face < 0
	var anim := "Idle"
	match state:
		"attack": anim = "Attack2" if combo == 1 and spr.sprite_frames.has_animation("Attack2") else "Attack"
		"bolt": anim = "Attack"
		"crouch": anim = "Crouch"
		"backdash": anim = "Roll"
		"heavy": anim = "Attack2" if spr.sprite_frames.has_animation("Attack2") else "Attack"
		"roll": anim = "Roll"
		"hit": anim = "Hit"
		"drink": anim = "Drink"
		"block": anim = "Crouch" if spr.sprite_frames.has_animation("Crouch") else "Idle"
		_:
			if not on_ground: anim = "Jump" if vy < 0 else "Fall"
			elif absf(vx) > 20: anim = "Run"
	if spr.animation != anim and spr.sprite_frames.has_animation(anim): spr.play(anim)
	modulate.a = 0.55 if (iframes > 0 and int(iframes * 12) % 2 == 0) else 1.0

func take_hit(dmg: float) -> void:
	if dead or iframes > 0 or state == "roll": return
	dmg = maxf(1.0, dmg - def)
	if state == "block":
		hp -= dmg * BLOCK_MULT
		stam -= 12
		get_parent().play_sfx("block")
		if stam <= 0:
			stam = 0; state = "hit"; atk_t = 0.4; block_broken = 1.2
	else:
		hp -= dmg
		get_parent().play_sfx("hurt")
		iframes = 1.0
		state = "hit"; atk_t = 0.32
	if hp <= 0:
		hp = 0; dead = true
		spr.play("Death")
		get_parent().on_hero_dead()
	emit_signal("changed")

func respawn(pos: Vector2) -> void:
	dead = false; hp = maxhp; stam = maxstam; mp = maxmp; potions = 3; hearts = maxi(hearts, 10)
	position = pos; vy = 0; vx = 0; state = "idle"
	spr.play("Idle")
	emit_signal("changed")

static func xp_need(lv: int) -> int:
	return 40 + 60 * lv

func add_xp(n: int) -> void:
	if dead: return
	xp += n
	while xp >= xp_need(level):
		xp -= xp_need(level)
		level += 1
		maxhp += 8
		maxmp += 6
		maxstam += 4
		atk += 2
		def += 1
		hp = minf(maxhp, hp + 20)
		mp = maxmp
		if level >= 3 and not has_double:
			has_double = true
			get_parent().hud.show_msg("RELIC: Echo Leap - jump again in the air", 3.0)
		get_parent().on_level_up(level)
	emit_signal("changed")
