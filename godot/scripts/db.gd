class_name Db
extends RefCounted
# Data tables exported from the JS build (data/js_data.json, data/sheets.json). Keep in sync by re-exporting.
static var D := {}
static var SH := {}
static var _cache := {}

static func load_all() -> void:
	if D.size() > 0:
		return
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/js_data.json"))
	SH = JSON.parse_string(FileAccess.get_file_as_string("res://data/sheets.json"))

static func zones() -> Array:
	return D["ZONES"]

static func etype(k: String) -> Dictionary:
	return D["ETYPES"].get(k, {})

static func item(k: String) -> Dictionary:
	return D["ITEMS"].get(k, {})

static func has_sheet(key: String) -> bool:
	return SH.has(key)

static func tex(key: String) -> Texture2D:
	if not SH.has(key):
		return null
	var path := "res://art/js/" + String(SH[key]["file"])
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = load(path)
	_cache[path] = t
	return t

static func sheet_cell(key: String) -> Vector2i:
	var s: Dictionary = SH[key]
	var t := tex(key)
	var ch := int(s["ch"]) if s["ch"] != null else (t.get_height() if t else 64)
	var cw := int(s["cw"]) if s["cw"] != null else (t.get_width() if t else 64)
	return Vector2i(cw, ch)

# Adds one animation to sf from sheet key. Returns false if the sheet is missing.
static func add_anim(sf: SpriteFrames, anim: String, key: String, loop: bool = true) -> bool:
	if key == "" or not SH.has(key):
		return false
	var t := tex(key)
	if t == null:
		return false
	var s: Dictionary = SH[key]
	var c := sheet_cell(key)
	var n := int(t.get_width() / c.x)
	if s["n"] != null:
		n = mini(n, int(s["n"]))
	sf.add_animation(anim)
	sf.set_animation_loop(anim, loop)
	sf.set_animation_speed(anim, float(s["fps"]) if s["fps"] != null else 10.0)
	for i in n:
		var at := AtlasTexture.new()
		at.atlas = t
		at.region = Rect2(i * c.x, 0, c.x, c.y)
		sf.add_frame(anim, at)
	return true

static var _foot := {}
# Lowest opaque pixel row in frame 0, so sprites can stand on the ground exactly.
static func foot_offset(key: String) -> float:
	if _foot.has(key):
		return _foot[key]
	var c := sheet_cell(key)
	var t := tex(key)
	var off := -float(c.y) * 0.5
	if t != null:
		var img := t.get_image()
		if img != null:
			var fb := c.y - 1
			while fb > 0:
				var any := false
				for x in range(0, c.x, 2):
					if img.get_pixel(x, fb).a > 0.1:
						any = true
						break
				if any:
					break
				fb -= 1
			off = float(c.y) * 0.5 - float(fb + 1)
	_foot[key] = off
	return off
