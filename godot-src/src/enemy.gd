extends Node2D
class_name Enemy

var type := "bat"
var hp := 30.0
var face := -1
var dead := false
var hit_flash := 0.0
var touch_cd := 0.0
var atk_cd := 0.0
var t := 0.0
var spr: AnimatedSprite2D
var game: Node2D

func stats() -> Dictionary:
	return ZoneData.ETYPES[type]

func setup(p_type: String, pos: Vector2) -> void:
	type = p_type
	position = pos
	var d: Dictionary = stats()
	hp = d.hp
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = load("res://src/sprites/en_%s.tres" % type)
	var sc: float = float(d.get("sc", 1.5))
	spr.scale = Vector2(sc, sc)
	spr.position = Vector2(0, -float(d.h) * sc * 0.5)
	if spr.sprite_frames.has_animation("idle"): spr.play("idle")
	elif spr.sprite_frames.has_animation("run"): spr.play("run")
	add_child(spr)

func _physics_process(dt: float) -> void:
	if dead: return
	t += dt
	if hit_flash > 0:
		hit_flash -= dt
		spr.modulate = Color(3, 3, 3) if hit_flash > 0 else Color(1, 1, 1)
	if touch_cd > 0: touch_cd -= dt
	if atk_cd > 0: atk_cd -= dt
	var d: Dictionary = stats()
	var hero: Hero = game.hero
	if hero == null or hero.dead: return
	var dx: float = hero.global_position.x - global_position.x
	var adx := absf(dx)
	var aggro := 620.0 if not d.boss else 900.0
	if adx < aggro:
		face = int(sign(dx)) if dx != 0 else face
		spr.flip_h = face < 0
		var reach: float = 46.0 + d.w * d.sc * 0.35
		if adx > reach:
			var sp: float = 90.0 * float(d.spd) * (1.6 if d.boss else 1.0)
			position.x += sign(dx) * sp * dt
			if spr.sprite_frames.has_animation("run") and spr.animation != "run": spr.play("run")
		else:
			if spr.sprite_frames.has_animation("idle") and spr.animation not in ["idle", "attack"]: spr.play("idle")
			if touch_cd <= 0 and absf(hero.global_position.y - global_position.y) < 80:
				if spr.sprite_frames.has_animation("attack"): spr.play("attack")
				hero.take_hit(d.atk)
				touch_cd = 1.1
		if d.fly:
			var target_y: float = hero.global_position.y - 60 + sin(t * 3.0) * 26
			position.y += clamp(target_y - position.y, -140.0 * dt, 140.0 * dt)
		else:
			var fy: float = game.floor_y(position.x)
			if fy < 9000: position.y = fy
			else: position.x -= sign(dx) * 60.0 * dt  # don't walk into pits

func take_hit(dmg: float) -> void:
	if dead: return
	hp -= dmg
	game.play_sfx("hit")
	game.spawn_blood(global_position + Vector2(0, -30))
	if hp <= 0: die()
	else: hit_flash = 0.15

func die() -> void:
	dead = true
	var d: Dictionary = stats()
	game.add_gold(d.gold, global_position)
	game.hero.xp += d.get("xp", 0)
	if spr.sprite_frames.has_animation("death"):
		spr.play("death")
		await spr.animation_finished
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		await tw.finished
	queue_free()
