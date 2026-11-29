extends Control
class_name MapView

# Castle map: one strip per zone, 200px cells lit when visited,
# waystone marks, current position marker.
var game: Node2D

func _draw() -> void:
	if game == null: return
	var font := ThemeDB.fallback_font
	var zs := ZoneData.ZONES
	var row_h := minf(40.0, 520.0 / maxf(zs.size(), 1))
	draw_string(font, Vector2(0, 14), "CASTLE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.85, 0.62, 0.25))
	var total_cells := 0
	var seen_cells := 0
	for i in zs.size():
		var y := 40.0 + i * row_h
		var w: float = zs[i].w
		var cells := int(ceil(w / 200.0))
		var cw := 360.0 / cells
		var vis: Dictionary = game.explored.get(i, {})
		draw_string(font, Vector2(0, y + minf(16.0, row_h - 8)), zs[i].name, HORIZONTAL_ALIGNMENT_LEFT, 170, 12, Color(0.88, 0.82, 0.68))
		for c in cells:
			total_cells += 1
			var lit: bool = vis.has(c)
			if lit: seen_cells += 1
			var r := Rect2(180 + c * cw, y, maxf(cw - 1.0, 1.0), minf(20.0, row_h - 6))
			draw_rect(r, Color(0.55, 0.2, 0.25) if lit else Color(0.12, 0.1, 0.14))
		for key in game.attuned.keys():
			var parts: PackedStringArray = str(key).split(":")
			if parts.size() == 2 and int(parts[0]) == i:
				var wx: float = float(parts[1])
				draw_circle(Vector2(180 + wx / w * 360.0, y + minf(10.0, row_h / 2 - 3)), 5, Color(0.5, 0.7, 1.0))
		if game.zone_id is int and game.zone_id == i:
			var px: float = 180.0 + clampf(game.hero.position.x / w, 0, 1) * 360.0
			draw_rect(Rect2(px - 3, y - 3, 6, row_h - 4), Color(1, 0.9, 0.4))
	var pct := int(100.0 * seen_cells / maxf(total_cells, 1))
	draw_string(font, Vector2(0, 40 + zs.size() * row_h + 20), "explored %d%%     blue dot = waystone attuned     gold bar = you" % pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.55))
	draw_string(font, Vector2(0, 40 + zs.size() * row_h + 44), "M / ESC - close", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.55))
