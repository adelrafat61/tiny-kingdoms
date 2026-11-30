extends Node2D
var vel := Vector2.ZERO
var dmg := 8
var life := 4.0
var kind := "arrow"
var age := 0.0
var hit_done := false
func _process(delta: float) -> void:
	age += delta
	position += vel * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var h := get_tree().get_first_node_in_group("hero")
	if h != null and not h.dead and not hit_done:
		var hp: Vector2 = h.global_position
		var ok := false
		match kind:
			"wave":
				ok = absf(hp.x - position.x) < 26.0 and hp.y > position.y - 16.0
			"spike":
				ok = age > 0.35 and age < 1.3 and absf(hp.x - position.x) < 24.0 and hp.y > position.y - 70.0
			_:
				ok = absf(hp.x - position.x) < 22.0 and absf(hp.y - 30.0 - position.y) < 40.0
		if ok:
			hit_done = true
			h.take_hit(dmg, 1 if (vel.x >= 0.0 and kind != "spike") or hp.x > position.x else -1)
			if kind == "arrow" or kind == "eye" or kind == "ember":
				queue_free()
				return
	if kind == "ember" and position.y > 470.0:
		queue_free()
	queue_redraw()
func _draw() -> void:
	match kind:
		"wave":
			draw_colored_polygon(PackedVector2Array([Vector2(-16, 0), Vector2(0, -34), Vector2(16, 0)]), Color(1.0, 0.55, 0.25, 0.85))
		"spike":
			var hgt := 70.0 * clampf(age / 0.35, 0.0, 1.0) if age < 1.3 else 70.0 * clampf((1.8 - age) / 0.5, 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(0, -hgt), Vector2(14, 0)]), Color("#b9a8d8") if age > 0.35 else Color(0.7, 0.3, 0.3, 0.6))
		"ember":
			draw_circle(Vector2.ZERO, 8.0, Color(1.0, 0.45, 0.15))
			draw_circle(Vector2.ZERO, 4.0, Color(1.0, 0.9, 0.5))
		"eye":
			draw_circle(Vector2.ZERO, 7.0, Color(0.8, 0.3, 1.0))
		_:
			draw_line(Vector2.ZERO, -vel.normalized() * 16.0, Color(1.0, 0.8, 0.5), 2.0)
			draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.6, 0.3))
