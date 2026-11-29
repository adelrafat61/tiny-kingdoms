extends CharacterBody2D
class_name Hero

const SPEED := 300.0
const JUMP := -640.0
const GRAV := 1750.0
const ROLL_SPEED := 560.0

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
var on_ground := false
var vy := 0.0
var state := "idle"
var atk_t := 0.0
var atk_did_hit := false
var roll_t := 0.0
var iframes := 0.0
var drink_t := 0.0

signal changed

@onready var spr: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	spr.sprite_frames = load("res://src/sprites/nero.tres")
	spr.scale = Vector2(1.7, 1.7)
	spr.play("Idle")

func _physics_process(dt: float) -> void:
	if dead:
		return
	if iframes > 0: iframes -= dt
	stam = min(maxstam, stam + 14.0 * dt)
	var dir := Input.get_axis("move_left", "move_right")
	if state in ["attack", "hit", "drink"]: dir = 0.0
	if state == "roll": dir = float(face)

	if state == "roll":
		roll_t -= dt
		if roll_t <= 0: state = "idle"
	elif state == "attack":
		atk_t -= dt
		if not atk_did_hit and atk_t < 0.28:
			atk_did_hit = true
			get_parent().hero_strike(global_position, face, atk)
		if atk_t <= 0: state = "idle"
	elif state == "drink":
		drink_t -= dt
		if drink_t <= 0:
			state = "idle"
			hp = min(maxhp, hp + 50)
			emit_signal("changed")
	elif state == "hit":
		atk_t -= dt
		if atk_t <= 0: state = "idle"
	else:
		if dir != 0: face = int(sign(dir))
		if Input.is_action_just_pressed("attack") and stam >= 20:
			state = "attack"; atk_t = 0.42; atk_did_hit = false
			stam -= 20
			get_parent().play_sfx("swing")
		elif Input.is_action_just_pressed("roll") and stam >= 25 and on_ground:
			state = "roll"; roll_t = 0.38; stam -= 25
		elif Input.is_action_just_pressed("drink") and potions > 0 and hp < maxhp:
			potions -= 1; state = "drink"; drink_t = 0.7
			get_parent().play_sfx("drink")
			emit_signal("changed")

	var spd := SPEED
	if state == "roll": spd = ROLL_SPEED
	position.x += dir * spd * dt
	position.x = clamp(position.x, 40.0, get_parent().zone_w - 40.0)

	vy += GRAV * dt
	position.y += vy * dt
	var fy: float = get_parent().floor_y(position.x)
	if position.y >= fy:
		position.y = fy; vy = 0; on_ground = true
	else:
		on_ground = false

	if on_ground and state == "idle" and Input.is_action_just_pressed("jump"):
		vy = JUMP; on_ground = false
		get_parent().play_sfx("jump")

	# animation
	spr.flip_h = face < 0
	var anim := "Idle"
	match state:
		"attack": anim = "Attack"
		"roll": anim = "Roll"
		"hit": anim = "Hit"
		"drink": anim = "Drink"
		_:
			if not on_ground: anim = "Jump" if vy < 0 else "Fall"
			elif dir != 0: anim = "Run"
	if spr.animation != anim: spr.play(anim)
	modulate.a = 0.55 if (iframes > 0 and int(iframes * 12) % 2 == 0) else 1.0

func take_hit(dmg: float) -> void:
	if dead or iframes > 0 or state == "roll": return
	hp -= dmg
	iframes = 1.0
	get_parent().play_sfx("hurt")
	if hp <= 0:
		hp = 0; dead = true
		spr.play("Death")
		get_parent().on_hero_dead()
	else:
		state = "hit"; atk_t = 0.32
	emit_signal("changed")

func respawn(pos: Vector2) -> void:
	dead = false; hp = maxhp; stam = maxstam; potions = 3
	position = pos; vy = 0; state = "idle"
	spr.play("Idle")
	emit_signal("changed")
