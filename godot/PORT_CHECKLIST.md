# Port checklist (JS v21-ui -> Godot). Status: V = verified live (screenshot/measurement), C = coded, headless-tested only, N = not ported.
Updated 20:34.
| System | Status | Note |
|---|---|---|
| Data tables (ZONES 15, ETYPES 45, ITEMS, SUBS 10, NPCS, INTRO, ALLWAYS, RECIPES, ZBG) | C | exported JSON in data/, loaded by Db |
| Sprite sheets (322 non-hero) | C | art/js, data/sheets.json |
| Zone loader, 15 zones + 10 sub-zones load headless | C | all load without errors |
| Zone 3 render: parallax backdrop, terrain slope, urn, enemy, hero | V | screenshot 20:34 |
| Terrain segs/pits/slope smoothing, stairs, one-way shelves | C/V partial | slope seen live; pits/stairs not eyeballed |
| Ladders | N (drawn only, no climbing) | |
| Enemies from ETYPES (patrol/chase/telegraphed melee/ranged/fly/buried) | C | generic AI, not frame-matched to JS |
| Per-type special AI | N | |
| Bosses: HP bar, phases, 3 simple moves | C | JS BM_TAB (wave, embers, rain, volley, charge, leap, spikes) only partly |
| Boss arenas / gates / bdoors | N | |
| XP / level / gold / vessel / heal-on-kill | C | formulas from JS |
| Chests, urns, ores, loot | C | |
| Doors to sub-zones and back, links between zones (need check) | C | |
| Waystones (heal + attune) | C | fast-travel menu N |
| Shrines, altars, relics, lore stones, walls | N | |
| Items/equipment effects on hero stats (atk, hp) | N (G has formulas, hero not wired) | |
| Inventory/equip UI, shop, forge, crafting RECIPES | N | |
| NPCs, quests, dialogue, intro, Ghurab | N | |
| Hero crit/back-attack/perks/stamina/block | N | |
| Survival bars (hunger, thirst, blood) | N | |
| Special moves SP1-3 | N | |
| Map / minimap | N | |
| Save/load | C | user://save.json; written on loot/kill |
| VIP/shop structure | N | |
| Audio | N | |
| Android export | N, awaiting go-ahead | |
