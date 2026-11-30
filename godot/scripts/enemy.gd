extends CharacterBody2D

const GRAV := 1250.0

var hp := 44
var max_hp := 44
var dead := false
var sprite: AnimatedSprite2D
var dir := -1
var speed := 34.0
var home := 0.0
var hurt_t := 0.0
var knock := 0.0
var aggro := false
var atk_cd := 0.0

func _ready() -> void:
	add_to_group("enemy")
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	SheetArt.add_anim(sf, "idle", "res://art/war_Idle.png", 128, 128, 8.0, true)
	SheetArt.add_anim(sf, "run", "res://art/war_Run.png", 128, 128, 10.0, true)
	SheetArt.add_anim(sf, "hurt", "res://art/war_Hurt.png", 128, 128, 8.0, false)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = sf
	sprite.centered = true
	sprite.offset = Vector2(0, -58)
	add_child(sprite)
	sprite.play("idle")
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(26, 60)
	cs.shape = sh
	cs.position = Vector2(0, -30)
	add_child(cs)
	collision_layer = 2
	collision_mask = 1
	home = global_position.x

func _physics_process(delta: float) -> void:
	velocity.y = min(velocity.y + GRAV * delta, 640.0)
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		return
	if hurt_t > 0.0:
		hurt_t -= delta
		velocity.x = knock
		knock = move_toward(knock, 0.0, 900.0 * delta)
		move_and_slide()
		return
	var hero := get_tree().get_first_node_in_group("hero")
	if hero != null and absf(hero.global_position.x - global_position.x) < 190.0:
		aggro = true
	if aggro and hero != null:
		dir = 1 if hero.global_position.x > global_position.x else -1
		velocity.x = dir * speed * 2.0
		if sprite.animation != "run":
			sprite.play("run")
	else:
		if global_position.x > home + 90.0:
			dir = -1
		elif global_position.x < home - 90.0:
			dir = 1
		velocity.x = dir * speed
		if sprite.animation != "run":
			sprite.play("run")
	move_and_slide()
	sprite.flip_h = dir > 0
	atk_cd = max(0.0, atk_cd - delta)
	if hero != null and atk_cd <= 0.0 and not hero.dead:
		var d: Vector2 = hero.global_position - global_position
		if absf(d.x) < 46.0 and absf(d.y) < 60.0:
			atk_cd = 1.1
			hero.take_hit(9, 1 if d.x > 0.0 else -1)

func take_hit(dmg: int, from_dir: int) -> void:
	if dead:
		return
	hp -= dmg
	hurt_t = 0.20
	knock = from_dir * 190.0
	sprite.play("hurt")
	sprite.modulate = Color(2.2, 2.2, 2.4)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 1, 1), 0.12)
	if hp <= 0:
		dead = true
		collision_layer = 0
		var tw2 := create_tween()
		tw2.tween_property(sprite, "modulate:a", 0.0, 0.45)
		tw2.tween_callback(queue_free)
