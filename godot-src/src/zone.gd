class_name Zone
extends RefCounted

# Static helpers over ZoneData (generated from the JS build by tools/build_world.py).
static var MUSIC := [
	"res://assets/audio/bgm_light1.ogg", "res://assets/audio/bgm_amb2.ogg",
	"res://assets/audio/bgm_grotto.ogg", "res://assets/audio/bgm_cathedral.ogg",
	"res://assets/audio/bgm_darkplace.ogg", "res://assets/audio/bgm_castle.ogg",
	"res://assets/audio/bgm_night1.ogg", "res://assets/audio/bgm_darkplace.ogg",
	"res://assets/audio/bgm_night3.ogg", "res://assets/audio/bgm_boss.ogg",
	"res://assets/audio/bgm_grotto.ogg", "res://assets/audio/bgm_night2.ogg",
	"res://assets/audio/bgm_shrine.ogg", "res://assets/audio/bgm_cathedral.ogg",
	"res://assets/audio/bgm_waltz.ogg",
]

static func get_zone(id):
	# id: int index into ZONES, or String key into SUBS
	if id is String:
		var s: Dictionary = ZoneData.SUBS[id].duplicate()
		s["_id"] = id
		return s
	var z: Dictionary = ZoneData.ZONES[int(id)].duplicate()
	z["_id"] = id
	return z

static func floor_y(z: Dictionary, x: float) -> float:
	for p in z.get("pits", []):
		if x >= p[0] and x <= p[1]: return 99999.0
	var y: float = ZoneData.FLOOR
	for s in z.get("segs", []):
		if x >= s[0] and x <= s[1]: y = min(y, s[2])
	for p in z.get("plats", []):
		if x >= p[0] and x <= p[0] + p[2]: y = min(y, p[1])
	return y

static func is_pit(z: Dictionary, x: float) -> bool:
	for p in z.get("pits", []):
		if x >= p[0] and x <= p[1]: return true
	return false
