extends Node2D
# Hero sub-weapon projectile: bolt (flat), axe (arc).
var kind := "bolt"
var vel := Vector2.ZERO
var dmg := 10
var life := 1.2
var hit := {}
var rot := 0.0
var t0 := 0.0
var kt: Texture2D = null
func _process(delta: float) -> void:
	t0 += delta
	if kind == "kunai" and kt == null:
		kt = load("res://art/rh2_kunai.png")
	if kind == "axe":
		vel.y += 1100.0 * delta
		rot += delta * 14.0
	position += vel * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.dead or hit.has(e) or e.buried:
			continue
		var inside: bool = absf(e.global_position.x - position.x) < e.bw * 0.5 + 14.0
		if kind == "bell":
			var rr := 20.0 + t0 * 270.0
			inside = absf(e.global_position.x - position.x) < rr and absf(e.global_position.y - 40.0 - position.y) < rr * 0.7
		if inside and position.y > e.global_position.y - e.bh - 20.0 and position.y < e.global_position.y + 10.0:
			hit[e] = true
			e.take_hit(dmg, 1 if vel.x >= 0.0 else -1)
			var m = get_tree().get_first_node_in_group("main")
			m._on_hit_landed(e.global_position + Vector2(0, -46), dmg, false)
			if kind == "bolt":
				queue_free()
				return
	queue_redraw()
func _draw() -> void:
	if kind == "kunai":
		var fr := int(t0 * 18.0) % 4
		if kt != null:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0 if vel.x >= 0.0 else -1.0, 1.0))
			draw_texture_rect_region(kt, Rect2(-64, -40, 128, 48), Rect2(fr * 128, 0, 128, 48))
	elif kind == "bell":
		var rr := 20.0 + t0 * 270.0
		var a := clampf(life / 0.7, 0.0, 1.0)
		for k in 3:
			draw_arc(Vector2.ZERO, rr - k * 12.0, 0.0, TAU, 48, Color(0.45, 0.8, 1.0, a * (0.9 - k * 0.25)), 5.0 - k)
	elif kind == "bolt":
		draw_circle(Vector2.ZERO, 8.0, Color("#ff6a80"))
		draw_circle(Vector2.ZERO, 4.0, Color(1, 1, 1))
		draw_line(Vector2.ZERO, Vector2(-sign(vel.x) * 28.0, 0), Color(1, 0.4, 0.5, 0.7), 4.0)
	else:
		draw_set_transform(Vector2.ZERO, rot)
		draw_rect(Rect2(-3, -16, 6, 26), Color("#cfe4ff"))
		draw_colored_polygon(PackedVector2Array([Vector2(3, -16), Vector2(18, -8), Vector2(3, 0)]), Color("#cfe4ff"))
