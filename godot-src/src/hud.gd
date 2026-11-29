extends CanvasLayer

var hero: Hero
var zone_label: Label
var msg_label: Label
var msg_t := 0.0
var hp_bar: ColorRect
var st_bar: ColorRect
var info: Label
var gold_lbl: Label
var prompt: Label

func _ready() -> void:
	layer = 10
	var font := ThemeDB.fallback_font
	var panel := Panel.new()
	panel.position = Vector2(10, 8)
	panel.size = Vector2(300, 74)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.05, 0.82)
	sb.border_color = Color(0.85, 0.62, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	_add_bar(panel, Vector2(12, 12), Color(0.62, 0.1, 0.12), "hp")
	_add_bar(panel, Vector2(12, 32), Color(0.15, 0.5, 0.2), "st")

	info = Label.new()
	info.position = Vector2(12, 48)
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	panel.add_child(info)

	zone_label = Label.new()
	zone_label.position = Vector2(470, 10)
	zone_label.add_theme_font_size_override("font_size", 26)
	zone_label.add_theme_color_override("font_color", Color(0.85, 0.62, 0.25))
	add_child(zone_label)

	msg_label = Label.new()
	msg_label.position = Vector2(440, 340)
	msg_label.add_theme_font_size_override("font_size", 22)
	msg_label.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	add_child(msg_label)

	gold_lbl = info  # gold shown in info line

	prompt = Label.new()
	prompt.position = Vector2(520, 420)
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	add_child(prompt)

func _add_bar(parent: Control, pos: Vector2, col: Color, kind: String) -> void:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(200, 14)
	bg.color = Color(0.05, 0.04, 0.07)
	parent.add_child(bg)
	var bar := ColorRect.new()
	bar.position = pos + Vector2(2, 2)
	bar.size = Vector2(196, 10)
	bar.color = col
	parent.add_child(bar)
	if kind == "hp": hp_bar = bar
	else: st_bar = bar

func _process(dt: float) -> void:
	if hero == null: return
	hp_bar.size.x = 196 * clamp(hero.hp / hero.maxhp, 0, 1)
	st_bar.size.x = 196 * clamp(hero.stam / hero.maxstam, 0, 1)
	info.text = "HP %d/%d   POTIONS %d   GOLD %d" % [int(hero.hp), int(hero.maxhp), hero.potions, hero.gold]
	if msg_t > 0:
		msg_t -= dt
		msg_label.visible = true
	else:
		msg_label.visible = false

func set_zone(n: String) -> void:
	zone_label.text = n

func show_msg(t: String, dur := 2.2) -> void:
	msg_label.text = t
	msg_t = dur

func set_prompt(t: String) -> void:
	prompt.text = t
	prompt.visible = t != ""
