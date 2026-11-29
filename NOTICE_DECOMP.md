# Notice on the Castlevania decompilation
The sotn-decomp project (AGPL-3.0) was consulted only at search-result level for general understanding of how
the original game structures player physics. No code, assets, audio, names or data tables were copied.
All gameplay code in this repo is original. Jump/hit tuning here (lower rise gravity, apex hang, delayed hit
frames, air control) is based on generic platformer feel, not adapted decomp logic.

## Reference read (ideas only, nothing copied)
- frameadvance.net "Jump" mechanics page (summary of sotn-decomp measurements): SotN uses one fixed take-off
  speed (~4.875 px/frame at native res), no run-dependent take-off, and a variable-height cut. Our jump keeps a single
  take-off speed and a release-cut, with our own numbers scaled for a 960x540 canvas.
- No code from Xeeynamo/sotn-decomp (AGPL-3.0-or-later) is included. No permissive-licence code is included either so far.

## Behaviour read from sotn-decomp (AGPL-3.0-or-later), logic ideas only, re-implemented in our own code
Files read (via raw.githubusercontent.com, Xeeynamo/sotn-decomp master): src/dra/6E42C.c, 6FDF8.c, 71830.c, 692E8.c,
src/st/e_bone_scimitar.h, e_bat.h. No source text, identifiers, tables, art, audio or names were copied.
Behaviours adopted as our own numbers (scaled x2.4 to our 960x540 canvas):
- Jump: one fixed take-off speed; gravity identical rising and falling (~0.172 native -> 0.413 here);
  gravity cut to 1/5 near the apex while the jump button is held (the "float"); terminal speed 7 -> 16.8;
  releasing the button caps the rise speed to about 20% of take-off (hard variable-height cut).
- Enemy melee cadence: grunt melee enemies attack in a cycle of short-short-long gaps (skeleton idea).
- Enemy spacing: ground grunts back off slowly while their attack timer is running (skeleton idea).
- Bat/hawk pattern (from src/st e_bat.h behaviour): hangs dormant, drops when the player is inside a proximity box, levels out at player height, then sweeps horizontally with a vertical wobble, no homing. Numbers are our own (x2.4 scaled).
Ideas noted, not yet implemented: occasional hop with random
direction flip, bats stay dormant until the player is within a proximity box then swoop.
Licence position: AGPL code is not included; only observed behaviour and numeric feel are reused. Repo stays private.

## Permissive-licence projects reviewed
- Ev01/PlatformerController2D (MIT, github.com/Ev01/PlatformerController2D) and marianokpo/coyote_jump (MIT): licences confirmed on the repo pages.
  Both are Godot/GDScript controllers built on coyote time and jump buffering, which our JS player already had before this review
  (coyote 7 frames, jump buffer 7 frames). No code was copied from either. If code is adapted later, add the MIT copyright line here.
- Listed but NOT licence-checked, nothing taken: JSLegendDev/JavaScript-Metroidvania, laamp/TinyVania, Viet281101/CastlevaniaJS, kwarc87/lost-days-of-spring.

## Audio / asset packs used
- "80 CC0 creature SFX" (opengameart.org/content/80-cc0-creature-sfx), licence CC0 (stated on the page). hurt_01..03 are used as the
  player hit sound (assets/sfx_cHurt1-3.ogg). Credited on the load screen. Our own synthesized growl (assets/sfx_pain.ogg) is unused now.
- Candidates found, NOT downloaded or used yet (licence to verify per page before use): OpenGameArt "2D Platformer Enemies",
  "Animated Monsters", "GothicVania Cemetery/Church packs" (ansimuz), "Tiny Creatures", "Monster Sound Pack, Volume 1", "Hurt Sound Effects".

## Officially open / fully open-source games surveyed (nothing taken)
- Konami: no official open-source release of any game found. The only Konami code in public is accidental leaks (Wikipedia list: Beatmania 5th Mix, Lethal Enforcers, Pachinko Dream, found in dummy files). Not usable, not touched.
- Fully open-source Metroidvanias: mdsteele/azimuth (GPL-3.0), mdsteele/annalog (GPL-3.0). GPL means ideas re-implemented only. Bauxitedev/meteorite and TheSeekerGame/the-seeker (licence "Other") not checked further. Nothing from them is in the build.
- Big-studio open releases found (Wolfire Lugaru/Overgrowth, Frictional Penumbra/Amnesia, Running With Scissors Postal, Microsoft Zork): not Metroidvania/2D relevant, not used.

## NPCs / side quests / village raid
Original names, dialogue and quest text written for this game (Marna, Old Teodor, Sister Ilse, Elder Brannoc, villagers Pip/Hesta/Doran).
Art for them is reused from our existing enemy/hero sprite sheets as placeholders (no new third-party assets). No reference code used.
