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


## Systems inventory checklist (clean-room, from public mechanics knowledge; no decomp code read)
Status: D = coded in Godot (NOT all live-verified), P = partial, T = not started. Items are our own implementations.

### A. Movement
- [D] Walk with acceleration/friction
- [D] Variable-height jump
- [D] Coyote time + jump buffer (modern add)
- [D] Facing follows input, attacks use stored facing
- [D] Backdash (quick retreat step)
- [D] Crouch / duck
- [T] Crouch attack
- [D] Jump attack / aerial strike
- [T] Downward stab / plunge
- [T] Slide / low dash
- [D] Roll with i-frames + cooldown
- [P] Fast-fall / air drift tuning
- [T] Ladders / climbable surfaces
- [T] One-way platforms (drop through)
- [T] Slopes / stairs
- [P] Wall-collision stop + ceiling bonk
- [P] Knockback on being hit + hit-stun
- [P] Death animation + respawn at save
- [D] Run/idle/jump/fall animation sets

### B. Combat
- [D] Basic melee swing with live window
- [D] Combo chain (2-3 hit) (Godot x1.0/1.15/1.4, 0.4s window; JS already had combos)
- [D] Chest-relative vertical-aware hitbox
- [D] Block / guard with stamina
- [D] Hit-stop (brief freeze on impact)
- [D] Screen shake on heavy hits
- [D] Invulnerability frames after damage
- [P] Damage = ATK vs DEF formula
- [T] Elemental damage types + resists/weaks
- [T] Status effects (poison, curse, stone, slow)
- [D] Critical / back-attack bonus (8% x1.75, back x1.25; both builds)
- [P] Enemy knockback/stagger
- [D] Damage numbers popup
- [T] Parry / counter window

### C. Stats and leveling
- [D] XP from kills
- [D] Level-up with stat growth
- [D] Level-up message + autosave
- [D] Max HP / MP / stamina growth
- [D] ATK and DEF growth
- [T] Extra stats: STR/CON/INT/LCK style attributes
- [T] Luck-driven drop rates
- [P] Level cap + XP curve tuning
- [P] Stat screen
- [D] Heal on level-up

### D. Resources (HP/MP/hearts)
- [D] HP life pool
- [D] MP regenerating pool
- [D] Hearts as ammo, scavenged
- [D] Hearts from kills
- [D] Hearts from breakables
- [T] Max hearts upgrade item
- [T] Max HP up / Max MP up pickups (hidden)
- [D] Potions / healing items
- [T] Resurrection item
- [P] Out-of-combat MP regen speed tuning

### E. Special attacks and subweapons
- [D] Ranged special on MP (fang bolt)
- [D] Heavy special on hearts (power slash)
- [D] Subweapon: thrown blade (arc) (Godot throwing axe, unverified live)
- [T] Subweapon: holy-water style burning pool
- [T] Subweapon: boomerang style cross
- [D] Subweapon: axe lob
- [T] Subweapon: time-stop
- [T] Subweapon pickup + swap
- [P] Heart cost per subweapon
- [T] Command-input specials (quarter-circle style)
- [T] Big-heart-cost super special

### F. Equipment and items
- [T] Weapon slot
- [T] Armor slot
- [T] Helm / cloak / accessory slots
- [T] Equipment stat effects
- [T] Multiple weapon types (blade, spear, club, whip)
- [T] Shields
- [P] Item inventory screen
- [P] Consumables (potions, antidotes)
- [T] Food / cure items
- [D] Gold pickups
- [P] Chest loot tables
- [T] Rare drop tables per enemy
- [T] Equipment comparison UI
- [T] Cursed/unique gear with trade-offs
- [D] Shop: buy items
- [T] Shop: sell items
- [T] Shop stock progression

### G. Relics and abilities
- [D] Double jump ability (Echo Leap, granted at level 3)
- [T] Dash/speed-dash ability
- [T] Bat form (flight)
- [T] Mist form (pass grates)
- [T] Wolf form (fast run)
- [T] Water-walk/swim ability
- [T] Wall-grab / high jump
- [T] Ability gates in map
- [T] Familiar/companion (follows, attacks, levels)
- [T] Relic pickup fanfare + prompt
- [T] Toggle / menu for relics

### H. Enemies
- [D] Enemy patrol/chase AI
- [D] Ranged enemies (archers)
- [D] Flying enemies (bats)
- [D] Burrowing enemies
- [D] Shielded knights (frontal guard)
- [P] Enemy hurt/death animations
- [P] Enemy variety per zone
- [T] Elite/mini-boss enemies
- [P] Respawn rules on re-entering room
- [P] Enemy drops (gold/hearts/items)
- [T] Bestiary / enemy log
- [P] Enemy telegraph (flash) before strike

### I. Bosses
- [D] Boss with phases
- [P] Attack telegraphs
- [P] Arena seal during fight
- [P] Boss health bar
- [P] Multiple distinct boss patterns (per boss) (Godot slam+volley, JS 7-move table)
- [P] Boss intro/defeat sequence (Godot name banner; JS has intro card + slain flash)
- [D] Boss reward (relic or max-HP) (+15 HP +10 MP vessel, both builds)
- [T] Recurring/rematch boss
- [T] Boss-specific arenas

### J. Map and structure
- [D] Multiple zones connected by exits
- [D] Open traversal (no clear-area gating)
- [D] Full castle map screen with explored rooms
- [D] Auto-map reveal on visit
- [T] Room-type icons (save, shop, boss, warp)
- [P] Save rooms
- [T] Warp rooms / fast travel
- [P] Hidden/secret rooms and breakable walls
- [T] Inverted/second-castle style remix
- [T] Locked doors + keys
- [D] Map completion %

### K. HUD
- [D] Top-left vitals (HP, MP, stamina bars)
- [D] Level, hearts, gold readout
- [T] Subweapon icon + heart count
- [P] Boss HP bar
- [D] Damage flash / low-HP warning (Godot pulse; JS pending)
- [P] Minimap
- [D] Zone name banner
- [D] Interact prompts
- [D] Touch controls
- [D] Desktop clickable special buttons

### L. Menus
- [D] Title screen
- [P] Pause menu
- [T] Equipment menu
- [T] Relic/ability menu
- [P] Status/stats menu
- [P] Map menu
- [P] Options (volume, FPS 60/90, controls)
- [P] Save/load menu
- [D] Credits
- [P] Game-over screen with continue

### M. Audio and feedback
- [D] Per-zone music
- [D] Swing/hit/hurt/jump sfx
- [D] Pickup/coin/heart sfx
- [P] Level-up jingle
- [T] Boss music
- [T] Low-HP heartbeat/warning cue
- [T] Menu navigation sfx
- [T] Ambient loops per zone

### N. Progression and meta
- [D] Save persistence (stats, items)
- [P] Checkpoint respawn
- [T] New Game+ / replay bonus
- [T] Multiple endings
- [T] Completion stats screen
- [T] Difficulty setting
- [P] Playable character variants

TOTAL 159 items: 46 coded, 34 partial, 79 not started.
