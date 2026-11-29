#!/usr/bin/env python3
"""Transpiles the JS build's world data (zones.json) into Godot resources:
- src/sprites/en_<etype>.tres SpriteFrames for every enemy type
- src/zone_data.gd: full zone/sub/enemy-type data as GDScript consts"""
import json, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = json.load(open(os.path.join(ROOT, 'tools/zones.json')))
SHEETS = json.load(open(os.path.join(ROOT, 'tools/sheets.json')))['SHEETS']
ET, ZONES, SUBS = D['ETYPES'], D['ZONES'], D['SUBS']

def frames_for(spec):
    p = os.path.join(ROOT, spec['src'])
    if not os.path.exists(p): return None
    w, h = Image.open(p).size
    cw, ch, n = spec['cw'], spec['ch'], spec.get('n', 1)
    cols = max(1, w // cw); rows = max(1, h // ch)
    n = min(n, cols * rows)
    return [((i % cols) * cw, (i // cols) * ch, cw, ch) for i in range(n)]

def write_tres(path, anims):
    ext = []; subs = []; k = 0
    order = []
    for a, (src, frames, fps, loop) in anims.items():
        rid = f"tex_{len(ext)}"
        ext.append((rid, src))
        ids = []
        for (x, y, cw, ch) in frames:
            sid = f"at_{k}"; k += 1
            subs.append((sid, rid, (x, y, cw, ch))); ids.append(sid)
        order.append((a, ids, fps, loop))
    L = [f'[gd_resource type="SpriteFrames" load_steps={len(ext)+len(subs)+1} format=3]', '']
    for rid, src in ext:
        L.append(f'[ext_resource type="Texture2D" path="res://{src}" id="{rid}"]')
    L.append('')
    for sid, rid, (x, y, cw, ch) in subs:
        L += [f'[sub_resource type="AtlasTexture" id="{sid}"]', f'atlas = ExtResource("{rid}")', f'region = Rect2({x}, {y}, {cw}, {ch})', '']
    L.append('[resource]')
    parts = []
    for a, ids, fps, loop in order:
        fr = ', '.join('{"duration": 1.0, "texture": SubResource("%s")}' % s for s in ids)
        parts.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (fr, 'true' if loop else 'false', a, fps))
    L.append('animations = [%s]' % ',\n'.join(parts))
    open(path, 'w').write('\n'.join(L) + '\n')

# --- SpriteFrames per etype
built = 0
for key, e in ET.items():
    anims = {}
    for anim, skey in [('idle', e.get('idle')), ('run', e.get('run')), ('attack', e.get('attack')), ('death', e.get('death'))]:
        if not skey or skey not in SHEETS: continue
        fr = frames_for(SHEETS[skey])
        if fr: anims[anim] = (SHEETS[skey]['src'], fr, SHEETS[skey].get('fps', 10), anim in ('idle', 'run'))
    if not anims: continue
    write_tres(os.path.join(ROOT, 'src/sprites/en_%s.tres' % key), anims)
    built += 1
print('etype SpriteFrames:', built)

# --- zone_data.gd
def gdv(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str): return '"%s"' % v
    if isinstance(v, list): return '[%s]' % ', '.join(gdv(x) for x in v)
    if isinstance(v, dict): return '{%s}' % ', '.join('%s: %s' % (gdv(str(k)), gdv(x)) for k, x in v.items())
    if v is None: return 'null'
    raise TypeError(v)

def zrec(z):
    terra = z.get('terra') or {}
    return {
        'name': z.get('name'), 'w': z.get('w'),
        'floor': z.get('floor', '#1c1426'), 'edge': z.get('floorEdge', '#2e2040'),
        'sky': z.get('sky', ''), 'tint': z.get('tint', ''),
        'zbg': z.get('zbg', -1), 'sublayers': z.get('sublayers', []),
        'layout': [[e, x] for e, x in z.get('layout', [])],
        'chests': [[c.get('x'), c.get('loot', 'p_heal')] for c in z.get('chests', [])],
        'urns': z.get('urns', []), 'ores': z.get('ores', []),
        'walls': [[w.get('x'), w.get('loot', 'gold_big')] for w in z.get('walls', [])],
        'doors': [[d.get('x'), d.get('to', '')] for d in z.get('doors', [])],
        'plats': [[p.get('x'), p.get('y'), p.get('w')] for p in z.get('plats', [])],
        'segs': [[s.get('x0'), s.get('x1'), s.get('y')] for s in terra.get('segs', []) if not s.get('dflt')],
        'pits': [[p.get('x0'), p.get('x1')] for p in terra.get('pits', [])],
    }

zones_out = [zrec(z) for z in ZONES]
subs_out = {k: zrec(v) for k, v in SUBS.items()}
et_out = {k: {'hp': e.get('hp'), 'atk': e.get('atk'), 'spd': e.get('spd', 1), 'sc': e.get('sc', 1),
              'fly': bool(e.get('fly')), 'gold': e.get('gold', 0), 'xp': e.get('xp', 0),
              'name': e.get('name', k), 'boss': bool(e.get('boss')), 'w': e.get('w', 40), 'h': e.get('h', 40)}
          for k, e in ET.items()}

gd = []
gd.append('extends RefCounted')
gd.append('class_name ZoneData')
gd.append('')
gd.append('const FLOOR := 470.0')
gd.append('const ZONES := ' + gdv(zones_out))
gd.append('')
gd.append('const SUBS := ' + gdv(subs_out))
gd.append('')
gd.append('const ETYPES := ' + gdv(et_out))
open(os.path.join(ROOT, 'src/zone_data.gd'), 'w').write('\n'.join(gd) + '\n')
print('zone_data.gd written:', len(zones_out), 'zones,', len(subs_out), 'subs,', len(et_out), 'etypes')
