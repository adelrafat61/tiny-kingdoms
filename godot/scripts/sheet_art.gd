class_name SheetArt
extends RefCounted

static func add_anim(sf: SpriteFrames, anim: String, path: String, cw: int, ch: int, fps: float, loop: bool) -> void:
	var tex: Texture2D = load(path)
	if tex == null:
		push_warning("missing sheet " + path)
		return
	if not sf.has_animation(anim):
		sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	var n := int(tex.get_width() / cw)
	for i in n:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * cw, 0, cw, ch)
		sf.add_frame(anim, at)

static var _shadow_tex: GradientTexture2D = null

# soft dark ellipse under a character so it sits on the ground instead of floating on the texture
static func add_contact_shadow(parent: Node2D, width: float) -> void:
	if G.perf.contains("l"):
		return
	if _shadow_tex == null:
		var gr := Gradient.new()
		gr.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0)])
		gr.offsets = PackedFloat32Array([0.0, 1.0])
		_shadow_tex = GradientTexture2D.new()
		_shadow_tex.gradient = gr
		_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_shadow_tex.fill_to = Vector2(1.0, 0.5)
		_shadow_tex.width = 64
		_shadow_tex.height = 64
	var s := Sprite2D.new()
	s.texture = _shadow_tex
	s.position = Vector2(0, -1)
	s.scale = Vector2(width / 64.0, width * 0.2 / 64.0)
	s.modulate = Color(0, 0, 0, 0.55)
	s.z_index = -1
	parent.add_child(s)

static var _flash_shader: Shader = null

# flat full-sprite tint flash (not a blink): solid red for ~60 ms, then purple fading out over ~150 ms
static func flash_hit(spr: CanvasItem) -> void:
	if G.perf.contains("f") or spr == null:
		return
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = "shader_type canvas_item;\nuniform vec4 flash : source_color = vec4(0.0);\nvoid fragment() {\n\tvec4 c = COLOR;\n\tCOLOR = vec4(mix(c.rgb, flash.rgb, flash.a), c.a);\n}\n"
	var m: ShaderMaterial = spr.material as ShaderMaterial
	if m == null or m.shader != _flash_shader:
		m = ShaderMaterial.new()
		m.shader = _flash_shader
		spr.material = m
	m.set_shader_parameter("flash", Color(1.0, 0.12, 0.1, 1.0))
	var tw := spr.create_tween()
	tw.tween_interval(0.06)
	tw.tween_method(func(a: float): m.set_shader_parameter("flash", Color(0.55, 0.2, 0.85, a)), 0.85, 0.0, 0.15)

# brief hit-stop: both animations freeze, then time resumes (timer ignores time scale)
static func hit_stop(tree: SceneTree, secs: float) -> void:
	if G.perf.contains("f") or tree == null or Engine.time_scale < 0.5:
		return
	Engine.time_scale = 0.04
	tree.create_timer(secs, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
