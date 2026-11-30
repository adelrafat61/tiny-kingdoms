extends Node2D
var vel := Vector2.ZERO
var dmg := 8
var life := 4.0
func _process(delta: float) -> void:
	position += vel * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var h := get_tree().get_first_node_in_group("hero")
	if h != null and not h.dead and absf(h.global_position.x - position.x) < 22.0 and absf(h.global_position.y - 30.0 - position.y) < 40.0:
		h.take_hit(dmg, 1 if vel.x >= 0.0 else -1)
		queue_free()
	queue_redraw()
func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.5, 0.3))
	draw_line(Vector2.ZERO, -vel.normalized() * 14.0, Color(1.0, 0.8, 0.5), 2.0)
