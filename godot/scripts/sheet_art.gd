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
