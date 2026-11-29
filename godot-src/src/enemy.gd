extends Node2D
class_name Enemy

# Data-driven enemy: flyer (bat/skull/ghost) or walker (hound/wolf/sent/ewiz).
const TYPES := {
	"bat":   {"hp": 30, "spd": 150, "dmg": 8,  "fly": true,  "sc": 1.6, "gold": 4,  "range": 46},
	"skull": {"hp": 45, "spd": 90,  "dmg": 12, "fly": true,  "sc": 1.7, "gold": 6,  "range": 50},
	"ghost": {"hp": 60, "spd": 110, "dmg": 14, "fly": true,  "sc": 1.7, "gold": 9,  "range": 54},
	"hound": {"hp": 55, "spd": 210, "dmg": 10, "fly": false, "sc": 1.5, "gold": 6,  "range": 52},
	"wolf":  {"hp": 80, "spd": 240, "dmg": 14, "fly": false, "sc": 1.6, "gold": 10, "range": 58},
	"sent":  {"hp": 110,"spd": 170, "dmg": 16, "fly": false, "sc": 1.7, "gold": 14, "range": 64},
	"ewiz":  {"hp": 70, "spd": 120, "dmg": 15, "fly": false, "sc": 1.6, "gold": 12, "range": 60},
}

var type := "bat"
var hp := 30.0
var face := -1
var dead := false
var hit_flash := 0.0
var touch_cd := 0.0
var t := 0.0
var base_y := 0.0
var spr: AnimatedSprite2D
var game: Node2D

func setup(p_type: String, pos: Vector2) -> void:
	type = p_type
	position = pos
	var d: Dictionary = TYPES[type]
	hp = d.hp
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = load("res://src/sprites/en_%s.tres" % type)
	spr.scale = Vector2(d.sc, d.sc)
	var anim := "fly" if d.fly else "idle"
	if spr.sprite_frames.has_animation(anim): spr.play(anim)
	add_child(spr)
	base_y = pos.y

func _physics_process(dt: float) -> void:
	if dead: return
	t += dt
	if hit_flash > 0:
		hit_flash -= dt
		spr.modulate = Color(3, 3, 3) if hit_flash > 0 else Color(1,1,1)
	if touch_cd > 0: touch_cd -= dt
	var d: Dictionary = TYPES[type]
	var hero: Hero = game.hero
	if hero == null or hero.dead: return
	var dx: float = hero.global_position.x - global_position.x
	var adx := absf(dx)
	if adx < 620:
		face = int(sign(dx)) if dx != 0 else face
		spr.flip_h = face < 0
		if adx > d.range:
			position.x += sign(dx) * d.spd * dt
			if not d.fly and spr.sprite_frames.has_animation("run"):
				if spr.animation != "run": spr.play("run")
		else:
			if not d.fly and spr.sprite_frames.has_animation("idle") and spr.animation != "idle": spr.play("idle")
			if touch_cd <= 0 and absf(hero.global_position.y - global_position.y) < 70:
				hero.take_hit(d.dmg)
				touch_cd = 1.0
		if d.fly:
			var target_y: float = hero.global_position.y - 60 + sin(t * 3.0) * 26
			position.y += clamp(target_y - position.y, -d.spd * dt, d.spd * dt)
		else:
			position.y = Zone.floor_y(game.zone_id, position.x)

func take_hit(dmg: float) -> void:
	if dead: return
	hp -= dmg
	game.play_sfx("hit")
	if hp <= 0:
		die()
	else:
		hit_flash = 0.15

func die() -> void:
	dead = true
	var d: Dictionary = TYPES[type]
	game.add_gold(d.gold, global_position)
	if spr.sprite_frames.has_animation("dead"):
		spr.play("dead")
		await spr.animation_finished
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		await tw.finished
	queue_free()
