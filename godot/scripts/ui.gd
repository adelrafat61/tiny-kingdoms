extends CanvasLayer
# Dialogue box + gear/shop/forge panel (port of JS dlg and panel).
signal closed
var main
var box: PanelContainer
var title_l: Label
var body_l: Label
var lines: Array = []
var li := 0
var on_done: Callable = Callable()
var panel: PanelContainer
var plist: VBoxContainer
var mode := ""
var active := false
var map_scr: Control

func _ready() -> void:
	layer = 9
	box = PanelContainer.new()
	box.position = Vector2(120, 175)
	box.size = Vector2(720, 120)
	var v := VBoxContainer.new()
	title_l = Label.new()
	title_l.add_theme_color_override("font_color", Color("#ffd54f"))
	body_l = Label.new()
	body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_l.custom_minimum_size = Vector2(690, 60)
	v.add_child(title_l)
	v.add_child(body_l)
	box.add_child(v)
	box.visible = false
	add_child(box)
	panel = PanelContainer.new()
	panel.position = Vector2(200, 70)
	panel.size = Vector2(560, 380)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 360)
	plist = VBoxContainer.new()
	sc.add_child(plist)
	panel.add_child(sc)
	panel.visible = false
	add_child(panel)
	map_scr = Control.new()
	map_scr.set_script(preload("res://scripts/map_screen.gd"))
	map_scr.main = main
	map_scr.closed.connect(func(): main.hero.set_physics_process(true))
	add_child(map_scr)

func is_open() -> bool:
	return box.visible or panel.visible or map_scr.visible

func open_map(trav: bool) -> void:
	if box.visible:
		box.visible = false
	panel.visible = false
	main.hero.set_physics_process(false)
	map_scr.open(trav)

func close_map() -> void:
	if map_scr.visible:
		map_scr.close()

func say(who: String, ls: Array, cb: Callable = Callable()) -> void:
	title_l.text = who
	lines = ls
	li = 0
	on_done = cb
	body_l.text = String(lines[0])
	box.visible = true

func advance() -> void:
	if not box.visible:
		return
	li += 1
	if li >= lines.size():
		box.visible = false
		if on_done.is_valid():
			on_done.call()
		return
	body_l.text = String(lines[li])

func _btn(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	plist.add_child(b)

func _hdr(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color("#ffd54f"))
	plist.add_child(l)

func open_panel(m: String) -> void:
	mode = m
	refresh()
	panel.visible = true

func close_panel() -> void:
	panel.visible = false
	closed.emit()

func refresh() -> void:
	for c in plist.get_children():
		c.queue_free()
	if mode == "map":
		_hdr("MAP  -  waystones %d / %d   (M / Esc to close)" % [G.ways.size(), Db.D["ALLWAYS"].size()])
		_btn("[close]", close_panel)
		var rl := "RELICS:  WING %s   DASH %s   GLIDE %s" % ["[X]" if G.relics.has("dj") else "[ ]", "[X]" if G.relics.has("ad") else "[ ]", "[X]" if G.relics.has("gl") else "[ ]"]
		_hdr(rl)
		for w in Db.D["ALLWAYS"]:
			var zn := String(Db.zones()[int(w["zi"])]["name"])
			if G.ways.has(w["id"]):
				_btn("%s  (x %d)   - travel" % [zn, int(w["x"])], func(): _travel(w))
			else:
				_hdr("%s  (x %d)   - not attuned" % [zn, int(w["x"])])
		return
	var head := "GHURAB'S SHOP  -  gold %d" % G.gold if mode == "shop" else "GEAR  -  gold %d" % G.gold
	_hdr(head + "    (I / Esc to close)")
	_btn("[close]", close_panel)
	_hdr("-- Equipped --")
	for slot in ["weapon", "armor"]:
		var k = G.equip.get(slot)
		_hdr("%s: %s" % [slot, Db.item(k).get("name", "none") if k else "none"])
	_hdr("ATK %d   Max HP %d   Potions %d   Level %d" % [G.atk(), G.max_hp(), G.potions, G.level])
	_hdr("-- Owned (click to equip) --")
	var seen := {}
	for k in ["w_worn", "a_cloth"] + G.inv:
		if seen.has(k) or not Db.D["ITEMS"].has(k):
			continue
		seen[k] = true
		var it := Db.item(k)
		if it["type"] == "potion":
			continue
		var eq: bool = G.equip.get(it["type"]) == k
		_btn("%s%s   %s" % ["* " if eq else "", it["name"], it.get("desc", "")], func(): _equip(k))
	if mode == "shop":
		_hdr("-- Buy --")
		for k in Db.D["ITEMS"]:
			var it := Db.item(k)
			if it.has("price") and it["price"] > 0 and not seen.has(k) or k == "p_heal":
				_btn("%s  %dg  %s" % [it["name"], int(it["price"]), it.get("desc", "")], func(): _buy(k))
		_hdr("-- Forge (stone / ore) --")
		var st := G.inv.count("stone")
		var orr := G.inv.count("ore")
		_hdr("stone %d  ore %d" % [st, orr])
		for r in Db.D["RECIPES"]:
			var it := Db.item(r["out"])
			_btn("%s  stone %d ore %d gold %d" % [it["name"], r["stone"], r["ore"], r["gold"]], func(): _craft(r))

func _equip(k: String) -> void:
	var it := Db.item(k)
	G.equip[it["type"]] = k
	main.sync_stats()
	refresh()

func _buy(k: String) -> void:
	var it := Db.item(k)
	var p := int(it["price"])
	if G.gold < p:
		main.say("Not enough gold")
		return
	G.gold -= p
	if k == "p_heal":
		G.potions += 1
	else:
		G.inv.append(k)
	G.save()
	refresh()

func _craft(r: Dictionary) -> void:
	if G.inv.count("stone") < int(r["stone"]) or G.inv.count("ore") < int(r["ore"]) or G.gold < int(r["gold"]):
		main.say("Missing materials")
		return
	for i in int(r["stone"]):
		G.inv.erase("stone")
	for i in int(r["ore"]):
		G.inv.erase("ore")
	G.gold -= int(r["gold"])
	if r["out"] == "p_heal":
		G.potions += 1
	else:
		G.inv.append(r["out"])
	G.save()
	refresh()

func _travel(w: Dictionary) -> void:
	panel.visible = false
	closed.emit()
	main.load_zone(int(w["zi"]), float(w["x"]) + 40.0)
