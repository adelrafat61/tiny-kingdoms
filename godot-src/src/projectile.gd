extends Node2D
class_name Projectile

var vel := Vector2.ZERO
var dmg := 10.0
var life := 3.0
var homing := false
var friendly := false
var grav := 0.0
var pierce := false
var hitset := {}
var game: Node2D

func setup(p_game: Node2D, from: Vector2, dir: float, speed: float, p_dmg: float, tex: String, p_homing: bool) -> void:
	game = p_game
	position = from
	dmg = p_dmg
	homing = p_homing
	vel = Vector2(dir * speed, 0)
	var sp := Sprite2D.new()
	var path := "res://assets/%s.png" % tex
	if ResourceLoader.exists(path):
		sp.texture = load(path)
		sp.scale = Vector2(2.0, 2.0)
		sp.flip_h = dir < 0
	add_child(sp)

func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0:
		queue_free()
		return
	if homing and game.hero and not game.hero.dead:
		var to: Vector2 = (game.hero.global_position + Vector2(0, -40) - global_position).normalized()
		vel = vel.lerp(to * 260.0, 2.2 * dt)
	vel.y += grav * dt
	position += vel * dt
	if grav > 0: rotation += 14.0 * dt * signf(vel.x)
	if friendly and pierce:
		game.hero_axe_check(self)
		if game.floor_y(position.x) < position.y: queue_free()
		return
	if friendly:
		if game.hero_bolt_check(global_position, dmg):
			queue_free()
			return
	elif game.hero and not game.hero.dead and global_position.distance_to(game.hero.global_position + Vector2(0, -40)) < 34:
		game.hero.take_hit(dmg)
		game.spawn_blood(global_position)
		queue_free()
		return
	if game.floor_y(position.x) < position.y:
		queue_free()
