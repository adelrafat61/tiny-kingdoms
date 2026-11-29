# Crimson Echo - SotN clean-room design checklist
Rule: study Symphony of the Night systems via the public decomp (read-only), then
re-implement from scratch with our own code, names, art and credits. No copied
code, no Konami assets or names, no third-party IP. Notes: /tmp/packs/SOTN_NOTES.md

| System | Studied | Applied (build) |
|---|---|---|
| Fixed-rate simulation decoupled from render | yes | Godot (60 Hz physics + 60/90 fps cap setting); JS (fixed-step accumulator, this round) |
| Locomotion: instant-feel walk accel, quick friction stop, full air control | yes | Godot hero.gd rewrite; JS port pending |
| Variable jump (fixed clamp "cut") + ceiling kill | yes | Godot hero.gd; JS pending |
| Coyote time + jump buffer (modern addition, not in SotN) | n/a | Godot hero.gd; JS pending |
| Facing: stored flag flipped by input only, attacks read stored flag | yes | Godot hero.gd; JS per-character native-facing fix this round |
| Melee: live window in swing, one hit application, facing-side rect bounded vertically | yes | Godot hero_strike (chest-relative band); JS tightening this round |
| Damage: hit state + knockback + separate i-frames timer | yes | Godot take_hit (iframes, hit state); knockback pending; JS pending |
| Roll/dash with i-frames + cooldown | yes | Godot hero.gd; JS pending |
| Block with stamina trade | partial (SotN shield) | Godot hero.gd block state; JS pending |
| Stats/leveling (XP -> level -> stat growth) | yes (structure) | Godot: add_xp -> level-up growth (+8 HP, +6 MP, +4 stam, +2 atk, +1 def), xp_need = 40+60*lv, gear screen shows level/xp-next; JS port pending |
| HP/MP/hearts economies (separate pools, hearts as ammo) | yes | Godot: 3 pools live - HP life, MP regen resource for fang bolt (25 MP), hearts as scavenged ammo for power slash (3 hearts, 2x dmg), drops from enemies (35%) and breakables (30%); JS port pending |
| Damage formulas & defence (ATK vs DEF, elemental resists) | partial | Godot: flat DEF subtracts, min 1 dmg; resists pending |
| Equipment slots & stat effects | yes | partial: JS gear/forge exists; Godot gear screen exists; effects pass pending |
| Subweapons on a resource | yes | Godot: fang bolt (MP) + power slash (hearts) implemented as the two-resource special pair; JS pending |
| HUD layout (top-left vitals, minimal chrome) | yes | both builds; Godot vitals panel redesigned: HP/MP/stam bars + LV/hearts/potions/gold lines |
| Map screen (castle map, explored vs unexplored) | yes | JS full map; Godot zone list (upgrade to visual map pending) |
| Menus (pause/equip/config style) | yes | partial: overlays in both builds |
| Boss structure (telegraphs, phases, arena seal) | yes | phases + telegraphs in both; arena seal JS-only, open-world pass this round |
| Progression: open castle, relic-gated branches | yes | open-world gate removal this round (both builds) |
| Room/zone transitions | yes | both builds (door/edge transitions) |
