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
