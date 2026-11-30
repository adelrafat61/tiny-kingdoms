extends Node2D

const FLOOR_Y := 440.0
const ROOM_W := 2400.0

var hero
var cam: Camera2D
var shake_t := 0.0
var stop_ms := 0
var hp_label: Label
var state_label: Label
var hint: Label

func _ready() -> void:
	_build_room()
	hero = preload("res://scripts/hero.gd").new()
	hero.position = Vector2(240, FLOOR_Y)
	hero.add_to_group("hero")
	add_child(hero)
	hero.hit_landed.connect(_on_hit_landed)
	hero.died.connect(_on_hero_died)
	cam = Camera2D.new()
	cam.zoom = Vector2(1.35, 1.35)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	cam.limit_left = 0
	cam.limit_right = int(ROOM_W)
	cam.limit_top = -240
	cam.limit_bottom = 540
	add_child(cam)
	cam.make_current()
	_build_enemies()
	_build_hud()
	_build_touch()

func _process(delta: float) -> void:
	if hero != null and cam != null:
		cam.position = hero.global_position + Vector2(0, -46)
		if shake_t > 0.0:
			shake_t -= delta
			var k := clampf(shake_t * 7.0, 0.0, 1.0)
			cam.offset = Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)) * k
		else:
			cam.offset = Vector2.ZERO
		if hp_label != null:
			hp_label.text = "HP  %d / %d" % [hero.hp, hero.max_hp]
		if state_label != null:
			state_label.text = _state_name(hero.st)
	if stop_ms > 0 and Time.get_ticks_msec() >= stop_ms:
		stop_ms = 0
		Engine.time_scale = 1.0

func _state_name(s: int) -> String:
	return ["idle", "walk", "run", "jump", "fall", "attack", "hurt", "roll", "dead"][s]

func hitstop(ms: int) -> void:
	stop_ms = max(stop_ms, Time.get_ticks_msec() + ms)
	Engine.time_scale = 0.0

func _on_hit_landed(pos: Vector2, dmg: int, crit: bool) -> void:
	hitstop(95 if crit else 72)
	shake_t = 0.18 if crit else 0.13
	var l := Label.new()
	l.text = str(dmg) + ("!" if crit else "")
	l.add_theme_font_size_override("font_size", 22 if crit else 16)
	l.add_theme_color_override("font_color", Color("#ffd76a") if crit else Color("#f2ecff"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	l.position = pos - Vector2(10, 18)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 34.0, 0.55)
	tw.tween_property(l, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(l.queue_free)

func _on_hero_died() -> void:
	hitstop(160)
	shake_t = 0.4

func _platform(pos: Vector2, size: Vector2, col: Color) -> void:
	var body := StaticBody2D.new()
	body.position = pos
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var vis := ColorRect.new()
	vis.color = col
	vis.size = size
	vis.position = -size * 0.5
	vis.z_index = -2
	body.add_child(vis)
	var lip := ColorRect.new()
	lip.color = col.lightened(0.22)
	lip.size = Vector2(size.x, 3)
	lip.position = Vector2(-size.x * 0.5, -size.y * 0.5)
	lip.z_index = -1
	body.add_child(lip)
	add_child(body)

func _build_room() -> void:
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color("#453a66"))
	g.set_color(1, Color("#120e1c"))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var bg := TextureRect.new()
	bg.texture = gt
	bg.position = Vector2(-40, -300)
	bg.size = Vector2(ROOM_W + 80, 900)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.z_index = -20
	add_child(bg)
	for i in 16:
		var col := ColorRect.new()
		col.color = Color("#584a80") if i % 2 == 0 else Color("#4a3d6d")
		col.position = Vector2(i * 160.0 - 20.0, -40.0)
		col.size = Vector2(52, 470)
		col.z_index = -19
		add_child(col)
		var cap := ColorRect.new()
		cap.color = Color("#6b5c96")
		cap.position = Vector2(i * 160.0 - 26.0, -46.0)
		cap.size = Vector2(64, 10)
		cap.z_index = -18
		add_child(cap)
	_platform(Vector2(ROOM_W * 0.5, FLOOR_Y + 32), Vector2(ROOM_W, 64), Color("#1a1428"))
	_platform(Vector2(660, 336), Vector2(230, 18), Color("#4b3f70"))
	_platform(Vector2(1080, 272), Vector2(190, 18), Color("#4b3f70"))
	_platform(Vector2(1520, 340), Vector2(250, 18), Color("#4b3f70"))
	_platform(Vector2(-24, 200), Vector2(48, 720), Color("#0d0a16"))
	_platform(Vector2(ROOM_W + 24, 200), Vector2(48, 720), Color("#0d0a16"))

func _build_enemies() -> void:
	var E = preload("res://scripts/enemy.gd")
	for x in [620.0, 980.0, 1420.0]:
		var e = E.new()
		e.position = Vector2(x, FLOOR_Y)
		add_child(e)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hp_label = Label.new()
	hp_label.position = Vector2(18, 12)
	hp_label.add_theme_font_size_override("font_size", 18)
	hp_label.add_theme_color_override("font_color", Color("#ff8fa8"))
	layer.add_child(hp_label)
	state_label = Label.new()
	state_label.position = Vector2(18, 36)
	state_label.add_theme_font_size_override("font_size", 13)
	state_label.add_theme_color_override("font_color", Color("#9a90b0"))
	layer.add_child(state_label)
	hint = Label.new()
	hint.position = Vector2(18, 512)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#6f6688"))
	hint.text = "A/D move  SHIFT run  SPACE jump  J attack  L dash/roll"
	layer.add_child(hint)

func _tbtn(parent: Control, label: String, pos: Vector2, act: String, radius: float) -> void:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = Vector2(radius, radius)
	b.modulate = Color(1, 1, 1, 0.30)
	b.add_theme_font_size_override("font_size", int(radius * 0.34))
	parent.add_child(b)
	if act == "jump":
		b.button_down.connect(func(): TouchState.jump_held = true; TouchState.press("jump"))
		b.button_up.connect(func(): TouchState.jump_held = false)
	elif act == "attack":
		b.button_down.connect(func(): TouchState.press("attack"))
	elif act == "dash":
		b.button_down.connect(func(): TouchState.press("dash"))
	else:
		match act:
			"left":
				b.button_down.connect(func(): TouchState.left = true)
				b.button_up.connect(func(): TouchState.left = false)
			"right":
				b.button_down.connect(func(): TouchState.right = true)
				b.button_up.connect(func(): TouchState.right = false)
			"run":
				b.button_down.connect(func(): TouchState.run = true)
				b.button_up.connect(func(): TouchState.run = false)

func _build_touch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_tbtn(root, "<", Vector2(26, 392), "left", 78)
	_tbtn(root, ">", Vector2(120, 392), "right", 78)
	_tbtn(root, "RUN", Vector2(26, 300), "run", 62)
	_tbtn(root, "A", Vector2(836, 400), "attack", 82)
	_tbtn(root, "^", Vector2(846, 300), "jump", 72)
	_tbtn(root, "D", Vector2(742, 416), "dash", 66)
