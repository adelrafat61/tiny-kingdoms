extends CanvasLayer

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

var hero: Hero
var game: Node2D
var fd_bar: ColorRect
var wt_bar: ColorRect
var bl_bar: ColorRect
var zone_label: Label
var msg_label: Label
var msg_t := 0.0
var hp_bar: ColorRect
var mp_bar: ColorRect
var st_bar: ColorRect
var info: Label
var info2: Label
var gold_lbl: Label
var prompt: Label

func _ready() -> void:
	layer = 10
	var font := ThemeDB.fallback_font
	var panel := Panel.new()
	panel.position = Vector2(10, 8)
	panel.size = Vector2(320, 98)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.05, 0.82)
	sb.border_color = Color(0.85, 0.62, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	_add_bar(panel, Vector2(12, 10), Color(0.62, 0.1, 0.12), "hp")
	_add_bar(panel, Vector2(12, 28), Color(0.2, 0.35, 0.85), "mp")
	_add_bar(panel, Vector2(12, 46), Color(0.15, 0.5, 0.2), "st")

	var panel2 := Panel.new()
	panel2.position = Vector2(10, 112)
	panel2.size = Vector2(300, 30)
	panel2.add_theme_stylebox_override("panel", sb)
	add_child(panel2)
	fd_bar = _mini_bar(panel2, 12, Color(0.7, 0.45, 0.15))
	wt_bar = _mini_bar(panel2, 104, Color(0.2, 0.45, 0.75))
	bl_bar = _mini_bar(panel2, 196, Color(0.55, 0.08, 0.35))

	info = Label.new()
	info.position = Vector2(12, 62)
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	panel.add_child(info)

	info2 = Label.new()
	info2.position = Vector2(12, 78)
	info2.add_theme_font_size_override("font_size", 13)
	info2.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6))
	panel.add_child(info2)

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
	if DisplayServer.is_touchscreen_available():
		_make_touch()

	var sp := [["BOLT (U)", "special"], ["SLASH (I)", "heavy"], ["DASH (Z)", "backdash"], ["AXE (O)", "sub"]]
	for i in sp.size():
		var sb2 := Button.new()
		sb2.text = sp[i][0]
		sb2.position = Vector2(1050 + (i % 2) * 114, 40 + (i / 2) * 30)
		sb2.size = Vector2(108, 26)
		sb2.modulate = Color(1, 1, 1, 0.75)
		sb2.add_theme_font_size_override("font_size", 13)
		var act: String = sp[i][1]
		sb2.pressed.connect(func(): _tap_action(act))
		add_child(sb2)

	if OS.has_feature("web") and JavaScriptBridge.eval("new URLSearchParams(location.search).has('debug')", true):
		var dbg := Button.new()
		dbg.text = "DEBUG +XP"
		dbg.position = Vector2(1050, 130)
		dbg.size = Vector2(108, 26)
		dbg.pressed.connect(func(): hero.add_xp(60))
		add_child(dbg)

	var names := [["MAP", "map"], ["GEAR", "gear"], ["SHOP", "shop"], ["60 FPS", "fps"]]
	for i in names.size():
		var b := Button.new()
		b.text = names[i][0]
		b.position = Vector2(1050 + i * 76, 8)
		b.size = Vector2(70, 26)
		b.modulate = Color(1, 1, 1, 0.75)
		b.add_theme_font_size_override("font_size", 13)
		var kind: String = names[i][1]
		b.pressed.connect(func(): game.ui_button(kind))
		add_child(b)
		if kind == "fps": game.fps_button = b

func _tap_action(action: String) -> void:
	Input.action_press(action)
	await get_tree().create_timer(0.08).timeout
	Input.action_release(action)

func _mini_bar(parent: Control, x: float, col: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.position = Vector2(x, 8)
	bg.size = Vector2(88, 12)
	bg.color = Color(0.05, 0.04, 0.07)
	parent.add_child(bg)
	var bar := ColorRect.new()
	bar.position = Vector2(x + 2, 10)
	bar.size = Vector2(84, 8)
	bar.color = col
	parent.add_child(bar)
	return bar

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
	elif kind == "mp": mp_bar = bar
	else: st_bar = bar

func _process(dt: float) -> void:
	if hero == null: return
	hp_bar.size.x = 196 * clamp(hero.hp / hero.maxhp, 0, 1)
	if hero.hp < hero.maxhp * 0.3 and not hero.dead:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		hp_bar.color = Color(0.85 + 0.15 * pulse, 0.12, 0.12 + 0.1 * pulse)
	else:
		hp_bar.color = Color(0.62, 0.1, 0.12)
	mp_bar.size.x = 196 * clamp(hero.mp / hero.maxmp, 0, 1)
	st_bar.size.x = 196 * clamp(hero.stam / hero.maxstam, 0, 1)
	info.text = "LV %d   HP %d/%d   MP %d/%d" % [hero.level, int(hero.hp), int(hero.maxhp), int(hero.mp), int(hero.maxmp)]
	info2.text = "HEARTS %d   POTIONS %d   GOLD %d" % [hero.hearts, hero.potions, hero.gold]
	if game and game.get("surv"):
		fd_bar.size.x = 84 * clamp(game.surv.hunger / 100.0, 0, 1)
		wt_bar.size.x = 84 * clamp(game.surv.thirst / 100.0, 0, 1)
		bl_bar.size.x = 84 * clamp(game.surv.blood / 100.0, 0, 1)
	if msg_t > 0:
		msg_t -= dt
		msg_label.visible = true
	else:
		msg_label.visible = false
	if zone_t > 0:
		zone_t -= dt
		if zone_t < 1.0:
			zone_label.modulate.a = max(zone_t, 0.0)

var zone_t := 0.0

func set_zone(n: String) -> void:
	zone_label.text = n
	zone_t = 5.5
	zone_label.modulate.a = 1.0

func show_msg(t: String, dur := 2.2) -> void:
	msg_label.text = t
	msg_t = dur

var overlay_panel: Panel
var overlay_text: Label

func show_overlay(kind: String, text: String) -> void:
	if overlay_panel == null:
		overlay_panel = Panel.new()
		overlay_panel.position = Vector2(340, 90)
		overlay_panel.size = Vector2(600, 540)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.02, 0.05, 0.95)
		sb.border_color = Color(0.85, 0.62, 0.25)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		overlay_panel.add_theme_stylebox_override("panel", sb)
		overlay_text = Label.new()
		overlay_text.position = Vector2(28, 22)
		overlay_text.size = Vector2(544, 496)
		overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD
		overlay_text.add_theme_font_size_override("font_size", 17)
		overlay_text.add_theme_color_override("font_color", Color(0.88, 0.82, 0.68))
		overlay_panel.add_child(overlay_text)
		add_child(overlay_panel)
	overlay_text.text = text
	overlay_panel.visible = true

func hide_overlay() -> void:
	if overlay_panel: overlay_panel.visible = false

func set_prompt(t: String) -> void:
	prompt.text = t
	prompt.visible = t != ""


func _touch_btn(txt: String, pos: Vector2, action: String) -> void:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = Vector2(96, 96)
	b.modulate = Color(1, 1, 1, 0.45)
	b.add_theme_font_size_override("font_size", 30)
	b.button_down.connect(func(): Input.action_press(action))
	b.button_up.connect(func(): Input.action_release(action))
	add_child(b)

func _make_touch() -> void:
	_touch_btn("<", Vector2(40, 580), "move_left")
	_touch_btn(">", Vector2(160, 580), "move_right")
	_touch_btn("^", Vector2(100, 470), "jump")
	_touch_btn("X", Vector2(1140, 580), "attack")
	_touch_btn("O", Vector2(1030, 580), "roll")
	_touch_btn("E", Vector2(1140, 470), "interact")
	_touch_btn("Q", Vector2(1030, 470), "drink")
	_touch_btn("S", Vector2(920, 580), "special")
	_touch_btn("H", Vector2(920, 470), "heavy")
