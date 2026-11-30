extends Node
# Streams the JS build's CC0 music from web/music/ at runtime (keeps the pck under the 25MB Pages limit).
const ZMUS := {0: "light1", 1: "amb2", 2: "amb5", 3: "darkplace", 4: "cathedral", 5: "amb3", 6: "night2", 7: "amb8", 8: "waltz", 9: "night3", 10: "grotto", 11: "amb6", 12: "night1", 13: "cathedral", 14: "grotto"}
var player: AudioStreamPlayer
var http: HTTPRequest
var cache := {}
var want := ""
var cur := ""
var base := ""
var busy := false
var muted := false
var status := "init"

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.volume_db = -8.0
	add_child(player)
	http = HTTPRequest.new()
	http.request_completed.connect(_done)
	add_child(http)
	if OS.has_feature("web"):
		status = "web"
		base = str(JavaScriptBridge.eval("location.href.split('?')[0].replace(/[^\\/]*$/, '')"))

func play_for(zone: int, sub: bool, boss: bool) -> void:
	var key: String = "boss" if boss else ("castle" if sub else String(ZMUS.get(zone, "castle")))
	if key == want:
		return
	want = key
	if cache.has(key):
		_start(key)
	elif not busy and base != "":
		busy = true
		var er := http.request(base + "music/bgm_" + key + ".ogg")
		status = "req %s err %d" % [key, er]

func _done(res: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	status = "done res %d code %d bytes %d" % [res, code, body.size()]
	var key := want
	if code == 200 and body.size() > 1000:
		var s := AudioStreamOggVorbis.load_from_buffer(body)
		if s != null:
			s.loop = true
			cache[key] = s
			_start(key)

func _start(key: String) -> void:
	if muted or cur == key:
		return
	cur = key
	player.stream = cache[key]
	player.play()

func toggle() -> void:
	muted = not muted
	if muted:
		player.stop()
		cur = ""
	else:
		play_for_refresh()

func play_for_refresh() -> void:
	var k := want
	want = ""
	if cache.has(k):
		want = k
		_start(k)
