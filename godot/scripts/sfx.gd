class_name Sfx
extends Node
# One-shot SFX from the JS build's Kenney CC0 set (same kind->clip table as the JS KSFX).
static var inst: Sfx = null
const T := {
	"hit": [["knifeSlice", .45], ["knifeSlice2", .45], ["hit1", .5], ["hit2", .5], ["hit3", .45]],
	"swing": [["swing1", .5], ["swing2", .45], ["whoosh1", .4], ["whoosh2", .4]],
	"whack": [["whack1", .5], ["whack2", .45]],
	"coin": [["handleCoins", .5], ["coin1", .5], ["coin2", .5]],
	"buy": [["handleCoins2", .5], ["coin2", .5]],
	"chest": [["metalLatch", .6], ["creak1", .35], ["gem", .5]],
	"door": [["doorOpen_1", .5], ["gate", .55]],
	"dash": [["cloth3", .5], ["whoosh2", .35]],
	"smash": [["metalPot2", .5], ["hit3", .5]],
	"relic": [["bookOpen", .5], ["chime", .5]],
	"hurt": [["cHurt1", .6], ["cHurt2", .6], ["cHurt3", .6]],
	"jump": [["whoosh1", .3]],
	"level": [["level", .5]],
	"die": [["defeat", .55]],
	"drink": [["drink", .5]],
	"equip": [["equip", .5]],
	"heart": [["heart", .5]],
	"roar": [["mRoar", .5]],
}
var cache := {}
var pool: Array = []
var muted := false

func _ready() -> void:
	inst = self
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

static func play(kind: String) -> void:
	if inst == null or inst.muted or not T.has(kind):
		return
	var c: Array = T[kind][randi() % T[kind].size()]
	var path := "res://sfx/sfx_%s.ogg" % c[0]
	if not inst.cache.has(path):
		inst.cache[path] = load(path)
	for p in inst.pool:
		if not p.playing:
			p.stream = inst.cache[path]
			p.volume_db = linear_to_db(float(c[1]))
			p.play()
			return
