extends Node2D
# Hero sub-weapon projectile: bolt (flat), axe (arc).
var kind := "bolt"
var vel := Vector2.ZERO
var dmg := 10
var life := 1.2
var hit := {}
var rot := 0.0
func _process(delta: float) -> void:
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
		if absf(e.global_position.x - position.x) < e.bw * 0.5 + 14.0 and position.y > e.global_position.y - e.bh - 20.0 and position.y < e.global_position.y + 10.0:
			hit[e] = true
			e.take_hit(dmg, 1 if vel.x >= 0.0 else -1)
			var m = get_tree().get_first_node_in_group("main")
			m._on_hit_landed(e.global_position + Vector2(0, -46), dmg, false)
			if kind == "bolt":
				queue_free()
				return
	queue_redraw()
func _draw() -> void:
	if kind == "bolt":
		draw_circle(Vector2.ZERO, 8.0, Color("#ff6a80"))
		draw_circle(Vector2.ZERO, 4.0, Color(1, 1, 1))
		draw_line(Vector2.ZERO, Vector2(-sign(vel.x) * 28.0, 0), Color(1, 0.4, 0.5, 0.7), 4.0)
	else:
		draw_set_transform(Vector2.ZERO, rot)
		draw_rect(Rect2(-3, -16, 6, 26), Color("#cfe4ff"))
		draw_colored_polygon(PackedVector2Array([Vector2(3, -16), Vector2(18, -8), Vector2(3, 0)]), Color("#cfe4ff"))
