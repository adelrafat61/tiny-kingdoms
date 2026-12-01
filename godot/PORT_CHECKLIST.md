# Port checklist (JS v21-ui -> Godot). Status: V = verified live (screenshot/measurement), C = coded, headless-tested only, N = not ported.
Updated 21:48.
| System | Status | Note |
|---|---|---|
| Data tables (ZONES 15, ETYPES 45, ITEMS, SUBS 10, NPCS, INTRO, ALLWAYS, RECIPES, ZBG) | C | exported JSON in data/, loaded by Db |
| Sprite sheets (322 non-hero) | C | art/js, data/sheets.json |
| Zone loader, 15 zones + 10 sub-zones load headless | C | all load without errors |
| Zone 3 render: parallax backdrop, terrain slope, urn, enemy, hero | V | screenshot 20:34 |
| Terrain segs/pits/slope smoothing, stairs, one-way shelves | C/V partial | slope seen live; pits/stairs not eyeballed |
| Ladders | C (drawn + W/S climb, untested live) | |
| Enemies from ETYPES (patrol/chase/telegraphed melee/ranged/fly/buried) | C | generic AI, not frame-matched to JS |
| Per-type special AI | N | |
| Bosses: HP bar, phase lines, all 7 BM_TAB moves (wave, embers, rain, volley, charge, leap, spikes) per boss table | C (headless-run no errors, not seen live) | boss5 spawn y looked off headless, check |
| Boss arenas / gates / bdoors | C | | (coded 21:50: hero clamped +-520 of boss home once aggro; not seen live)
| XP / level / gold / vessel / heal-on-kill | C | formulas from JS |
| Chests, urns, ores, loot | C | |
| Doors to sub-zones and back, links between zones (need check) | C | |
| Waystones (heal + attune) | C | fast-travel menu N |
| Shrines, altars (spawn wave, reward), relics, relic-gated links + bdoors, lore stones, breakable walls | C | none seen live |
| Zone 1 render, enemies, NPC label (Teodor sprite not visible in shot, check) | V partial | screenshot 20:55 |
| Boss (zone 4 boss4) renders grounded with HP bar, aggro walk; its attack moves NOT yet seen live (boss did not attack in ~10s) | V render / unverified moves | screenshot 21:08 |
| Zone 0 render, Ghurab NPC (sprite + name), waystone prop, enemies | V | screenshot 20:46 |
| Gear panel (I key): equipped, ATK 16 = JS formula 10+2*lvl+weapon | V | screenshot 20:46 |
| Items/equipment effects on hero stats (atk, hp, perks ls/crit) | C/V partial | ATK shown live; perks untested; reach/haste/kb/burn perks N |
| Inventory/equip UI, shop (item list + prices from JS data), forge list | V screenshots 21:36 | buy/equip/craft clicks not tested live |
| Ghurab first-meet dialogue then shop | V (flow completed live 21:36) | |
| NPCs Marna, Teodor, Ilse + kill quests | C | not seen live |
| Intro text (6 lines, first run) | V | screenshot 20:55, zone 1 |
| Hero crit/back-attack/perks/stamina/block | N | |
| Survival: hunger/thirst drain, HP loss, warnings, HUD bars, potion restores | C (not seen live) | blood meter N |
| Sub-weapons: bolt (U, 25 MP), axe (O, 2 hearts), cross slash (P here, JS uses I; Godot I = gear) + MP regen; touch buttons U/O/P/K/Q/I/M | C (not seen live) | |
| Hero back-dash (dash with no direction) | V in clip earlier (roll/dash) | |
| Block (K, 25% damage when facing attacker; no stamina cost, no block anim) | C | |
| Dash = crouch-slide pose + purple afterimage trail; block pose | C/V partial (slide pose seen in a frame) | needs clip |
| Hero SP1-3 sheet specials, stamina bar | N | |
| World map panel (M): waystone list (30) + relic status V screenshot 21:36; travel button not clicked | V list / C travel | graphical minimap N |
| Save/load | C | user://save.json; written on loot/kill |
| VIP/shop structure | N | |
| Music: 17 CC0 BGM files from JS assets streamed at runtime per zone map ZMUS, boss track on aggro, N toggles mute | V: file fetched live (200, 2.4MB amb5 for zone 2); audible playback NOT verifiable here | SFX (48 files): C 22:26 - swing/hit/hurt/dash/jump/coin/level/die wired, rest not wired, audio unverifiable |
| Android export | N, awaiting go-ahead | |

## Update 01:30 (Dec 1)
- V (seen live): JS gold-frame HUD, zone banner, GOAL bar + EXIT arrow, ambient motes, JS vine/flower decor, coffin/statue/crates decor placement, graded sky, stamina bar drains on attack (seen partially).
- C (coded, NOT seen working): Nero specials SP1-3 (W/S/K + J; stamina cost, hit frame, nova heal). First live test was inconclusive: hawks hurt the idle hero during the test, so no clean SP frame was captured.
- Stamina: attack needs 15 and costs 18, dash needs 20 and costs 16/22, block drains, guard needs 14. Regen 51/s. Taken from the JS numbers.
- Still not ported: blood meter (BL bar shows n/a), minimap, crouch/slide, per-type enemy AI, fx art, torch/lamp glows, floor light pillars, Marna "?" marker, touch buttons off the HUD.
- Hawks and bats harass the idle hero in zone 0 (JS has none at this spot): to fix.
- C (coded, not yet seen): additive torch/candle glow (world.gd glow node); no torch in x=900 view.
- V (seen live 02:45): torch glow (warm additive halo around torch), ? markers over NPCs (Marna, Ghurab). Waystone shows [E] prompt.
- V (seen live 03:17): touch buttons hidden on desktop; shown only on touch devices (phone path not re-tested live).
- C: blood meter wired (starts 20, +2 per hero hit on enemy, saved). Bar fill 20% seen only after next live screenshot.
- C: NPC label size/outline fix; ambient CC0 ghosts (ansimuz) added, drifting, not yet seen live.
- V (seen live 03:48): CC0 ghost drifting (translucent, near torch), blood bar shows ~20% fill, NPC labels have outline and read cleaner.
- C: waystone redrawn as tapered rune obelisk with pulsing glow (not seen live yet).
- V (seen live 04:20): waystone obelisk renders (inactive grey rune state); active teal glow state not yet seen.
- C: MAP/GEAR/SHOP tab panels drawn (display only, NOT clickable yet; use M / I keys). Zone-graph minimap NOT ported.
- V (seen live 04:51): HUD MAP/GEAR/SHOP tabs; HP stays 100/100 on idle hero for ~15s after load (aggro fix works at x=120). SP1 still NOT confirmed: screenshot latency (~30s) is longer than the special, so a still frame cannot catch it; needs an in-engine debug log or a clip.
- V (seen live 05:39, ?debug overlay line + screenshot, attached to report): SP1 Grand Oath Slash via ArrowUp+J: 'SP1 cast GRAND OATH SLASH stam 100->65 | hit 36' (cost 35, enemy hit for 36), XP 24->36 and gold 10->15 afterwards. SP2/SP3 still untested. Key synthesis that works: dispatch keydown/keyup on the canvas with key+code only (no keyCode), 200ms before J, 120ms hold.
- V (seen live 05:54-05:56, ?debug lines): SP3 Silver Dash (K+J): 'stam 97->62 | hit 24', hero moved forward. SP2 Dawn Prayer (S+J): 'stam 100->60', HP 64->76 (+12 heal). SP2 via the ArrowDown key did NOT cast in one synthetic test (S key works); real Down-arrow on a keyboard unverified.
- V (seen live 06:12): clicking the MAP tab opens the map panel (functional). GEAR/SHOP click coded, not tested. The map panel is still a plain text list of waystones (30 listed), NOT the JS graph map; the zone-graph map and minimap are still not ported.
- V (seen live 06:44, zone 3): boss bar now drawn in the HUD (gold frame, boss name WARDEN OF THE THRESHOLD, red fill); the earlier grey bar was the unstyled boss ProgressBar (hidden now). Boss damage/phase behaviour still unverified.
- V (seen live 07:12-07:13, ?debug event log, screenshots): ATTACK stam 100->82 (cost 18), DASH backward 100->84 (16), forward 100->78 (22), Ctrl dash 87->71, BOLT (U) mp->28 from full, AXE (O) hearts 10->8, CROSS (P) hearts 8->5 (HUD shows HEARTS 5). A level-up (Lv 2, XP reset) happened from enemy kills during the test. BLOCK (K) not yet exercised; damage dealt by axe/bolt/cross not measured.
- PERF (measured 07:30-07:45 in the cloud browser, software GL, requestAnimationFrame counts over 4s): JS build 54.8 fps; Godot build 3.5 fps at 07:30, 5 fps after chunking the ground draw, 6.5 fps after viewport stretch (960x540 render). With backdrop, terrain, props, enemies, glow, grade and HUD all disabled Godot only reaches 14.75 fps, so this environment's engine floor is ~15 fps. Real-device (GPU phone/desktop) fps is UNMEASURED. ?debug=1 now shows an FPS line so a screenshot from a real device settles it. ?perf=<letters> (g grade, x glow+ghost, h hud, t terrain, p props, b backdrop, e enemies) disables parts for profiling.
- V (seen live 07:55): JS-style graph map screen (M key or MAP tab click): 15 zone cards, elbow connectors, dashed relic-gated branches (WING/DASH/GLIDE labels), YOU ARE HERE, waystone dots, relic and waystone counts (1/30). Unseen zones show "? ? ?" (seen-zone tracking now saved in G.seen). C only: waystone-travel mode (E on an attuned waystone opens it, click a glowing dot to travel), close by click or Esc/M. Not yet exercised live: travel click. Old text-list map panel is no longer used for M.
- V (seen live 08:03, build 5dbe60c): waystone travel mode. E on an attuned waystone opens "Waystone Travel" (map with glowing attuned dots, WAYSTONES 2/30). Clicking the dot in the current zone closed the map and put the hero beside that waystone (zone reloaded at waystone x+70). Cross-zone travel NOT exercised (only zone-0 waystones attuned in this test). Branch labels now sit on dark pills off the connectors (visible in the 08:00 frame, WING/DASH/GLIDE readable); card overlap on the lower GLIDE label still to check. Seen-zone persistence across reload: still coded only.
- V (seen live 08:16, build 6fb52c2): map branch labels WING/DASH/GLIDE sit beside their dashed connectors, outside the cards, legible. Screenshot was inline only; re-save for the 10:00 report.
- PERF isolation (09:19-09:24, cloud browser, software GL, rAF counts over 4s, zone 0 x=300, single toggle each; note perf=z is the no-op baseline): baseline 6.0-6.25; terrain off (t) 8.25; backdrop off (b) 9.0; props off (p) 6.75; enemies off (e) 6.5; grade shader off (g) 6.25; glow/ghosts off (x) 6.5; HUD off (h) 6.75. Differences under ~0.75 fps are within run-to-run noise. Backdrop and terrain are the only layers with a visible effect (+2 to +3 fps each); none close the gap to JS (54.8 in the same browser). Tried parallax repeat_times 3->2: no gain (6.25), reverted. Real-device fps unknown.
- Zone-0 same-x comparison corrected 09:19: debug overlay now prints hero x and camera x. Earlier 09:15 frame had the hero knocked left by hawks/bats.
- perf s (1 physics step/frame) 7.0, k (30Hz physics) 6.5, sk 6.5 vs baseline 6.5: two short toggle tests showed no material improvement (09:55); cause still not isolated.
- crouch (DOWN held, still) and slide (fresh DOWN while running) coded in hero.gd 10:23; verify live pending
- 10:25 VERIFIED live (debug log 'SLIDE vx 273' + screenshot of crouch pose with S held, /downloads/cloud-browser-20261201-082508.png): slide trigger and crouch pose. Slide rotation/feel not judged from a clip.

- Terrain irregular-masonry change (5e70fd9): NOT live-verified. At 12:37 Pages still served the older 3,300,964-byte pck. Local render only (tex_zone0_v4).
