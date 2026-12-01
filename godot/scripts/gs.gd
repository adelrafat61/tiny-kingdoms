class_name G
extends RefCounted
# Persistent game state (port of the JS `S` object). Saved to user://save.json.
static var gold := 0
static var level := 1
static var xp := 0
static var potions := 1
static var hearts := 10
static var vessels := 0
static var kills := 0
static var inv: Array = []
static var equip := {"weapon": "w_worn", "armor": "a_cloth", "relic": null}
static var zone := 0
static var ways := {}
static var seen := {}
static var opened := {}
static var flags := {}
static var relics := {}
static var quests := {}
static var intro_seen := false
static var mp := 50.0
static var blood := 20.0
static var perf: String = (str(JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('perf')||''")) if OS.has_feature("web") else "")
static var dbg := ""
static var dbg_lines: Array = []
static func dlog(t: String) -> void:
	dbg = t
	dbg_lines.append("%d.%02d %s" % [Time.get_ticks_msec() / 1000, (Time.get_ticks_msec() % 1000) / 10, t])
	if dbg_lines.size() > 8:
		dbg_lines.pop_front()
static var hunger := 100.0
static var thirst := 100.0

static func atk() -> int:
	var w := Db.item(equip["weapon"])
	return 10 + level * 2 + int(w.get("atk", 0))

static func perk() -> Dictionary:
	return Db.item(equip["weapon"]).get("perk", {})

static func level_hp() -> int:
	return (level - 1) * 8 + vessels * 15

static func item_hp() -> int:
	var a = equip.get("armor")
	return int(Db.item(a).get("hp", 0)) if a else 0

static func max_hp() -> int:
	return 100 + level_hp() + item_hp()

static func speed_bonus() -> float:
	var a = equip.get("armor")
	return float(Db.item(a).get("spd", 0.0)) if a else 0.0

static func save() -> void:
	var d := {"gold": gold, "level": level, "xp": xp, "potions": potions, "hearts": hearts, "vessels": vessels,
		"kills": kills, "inv": inv, "equip": equip, "zone": zone, "ways": ways, "seen": seen, "opened": opened, "flags": flags,
		"relics": relics, "quests": quests, "intro_seen": intro_seen, "hunger": hunger, "blood": blood, "thirst": thirst}
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

static func load_save() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	if typeof(d) != TYPE_DICTIONARY:
		return
	gold = int(d.get("gold", 0)); level = int(d.get("level", 1)); xp = int(d.get("xp", 0))
	potions = int(d.get("potions", 1)); hearts = int(d.get("hearts", 10)); vessels = int(d.get("vessels", 0))
	kills = int(d.get("kills", 0)); inv = d.get("inv", []); equip = d.get("equip", equip)
	zone = int(d.get("zone", 0)); ways = d.get("ways", {}); seen = d.get("seen", {}); opened = d.get("opened", {}); flags = d.get("flags", {})
	relics = d.get("relics", {}); quests = d.get("quests", {}); intro_seen = bool(d.get("intro_seen", false)); hunger = float(d.get("hunger", 100.0)); blood = float(d.get("blood", 20.0)); thirst = float(d.get("thirst", 100.0))

static func reset() -> void:
	gold = 0; level = 1; xp = 0; potions = 1; hearts = 10; vessels = 0; kills = 0; inv = []
	equip = {"weapon": "w_worn", "armor": "a_cloth", "relic": null}
	zone = 0; ways = {}; seen = {}; opened = {}; flags = {}; relics = {}; quests = {}; intro_seen = false

static func max_mp() -> int:
	return 50 + (level - 1) * 6 + vessels * 10
