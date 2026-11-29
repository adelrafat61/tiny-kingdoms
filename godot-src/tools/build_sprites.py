#!/usr/bin/env python3
"""Crimson Echo asset pipeline (Python): converts the JS build's sheets.json
registry into Godot SpriteFrames .tres resources. Run after sheets.json changes."""
import json, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEETS = json.load(open(os.path.join(ROOT, 'tools/sheets.json')))['SHEETS']
OUT = os.path.join(ROOT, 'src/sprites')
os.makedirs(OUT, exist_ok=True)

def frames_for(key, spec):
    p = os.path.join(ROOT, spec['src'])
    if not os.path.exists(p): return None
    w, h = Image.open(p).size
    cw, ch, n = spec['cw'], spec['ch'], spec.get('n', 1)
    cols = max(1, w // cw)
    rows = max(1, h // ch)
    n = min(n, cols * rows)
    fr = []
    for i in range(n):
        x = (i % cols) * cw; y = (i // cols) * ch
        fr.append((x, y, cw, ch))
    return fr

def write_tres(name, anims):
    # anims: {anim_name: (src_path, frames, fps, loop)}
    res_ids = {}
    subs = []
    i = 0
    ext = []
    for a,(src,frames,fps,loop) in anims.items():
        rid = f"tex_{i}"
        ext.append((rid, src)); i += 1
        for j,(x,y,cw,ch) in enumerate(frames):
            subs.append((f"at_{i}_{j}", rid, (x,y,cw,ch)))
        i += 0
    lines = [f'[gd_resource type="SpriteFrames" load_steps={len(ext)+len(subs)+1} format=3]', '']
    for rid, src in ext:
        lines.append(f'[ext_resource type="Texture2D" path="res://{src}" id="{rid}"]')
    lines.append('')
    for sid, rid, (x,y,cw,ch) in subs:
        lines.append(f'[sub_resource type="AtlasTexture" id="{sid}"]')
        lines.append(f'atlas = ExtResource("{rid}")')
        lines.append(f'region = Rect2({x}, {y}, {cw}, {ch})')
        lines.append('')
    lines.append('[resource]')
    anim_chunks = []
    for a,(src,frames,fps,loop) in anims.items():
        ftxt = ', '.join('{"duration": 1.0, "texture": SubResource("%s")}' % sid
                         for (sid,_,_) in [s for s in subs if s[0].startswith('at_')]
                         if False)  # placeholder, rebuilt below
        anim_chunks.append((a,frames,fps,loop))
    # rebuild animation array properly
    lines.pop()  # remove [resource]; rewrite
    idx = {}
    k = 0
    for a,(src,frames,fps,loop) in anims.items():
        ids = []
        for j in range(len(frames)):
            ids.append(subs[k][0]); k += 1
        idx[a] = (ids, fps, loop)
    parts = []
    for a,(ids,fps,loop) in idx.items():
        fr = ', '.join('{"duration": 1.0, "texture": SubResource("%s")}' % s for s in ids)
        parts.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (fr, 'true' if loop else 'false', a, fps))
    lines.append('[resource]')
    lines.append('animations = [%s]' % ',\n'.join(parts))
    open(os.path.join(OUT, name + '.tres'), 'w').write('\n'.join(lines) + '\n')
    return len(subs)

# characters: group prefix_Name (hero) or prefix_anim (enemies)
HEROES = {'nero':'nero','hamo':'hamo','shadow':'shadow'}
built = 0
for char in HEROES:
    anims = {}
    for key, spec in SHEETS.items():
        if key.startswith(char + '_'):
            aname = key[len(char)+1:]
            fr = frames_for(key, spec)
            if fr: anims[aname] = (spec['src'], fr, spec.get('fps',10), aname in ('Idle','Run'))
    if anims:
        write_tres(char, anims); built += 1
        print(char, '->', list(anims.keys()))

# enemies: explicit anim maps
ENEMY_MAP = {
 'bat':   {'fly':'bat'},
 'skull': {'fly':'skull'},
 'ghost': {'fly':'ghost','shriek':'ghost_shriek'},
 'hound': {'idle':'hound_idle','run':'hound_run'},
 'wolf':  {'idle':'wolf_idle','run':'wolf_walk','atk':'wolf_atk','hit':'wolf_hit','dead':'wolf_dead'},
 'sent':  {'idle':'sent_idle','run':'sent_run','atk':'sent_atk','dead':'sent_dead'},
 'ewiz':  {'idle':'ewiz_idle','run':'ewiz_move','atk':'ewiz_atk','dead':'ewiz_dead'},
}
for ename, amap in ENEMY_MAP.items():
    anims = {}
    for aname, skey in amap.items():
        spec = SHEETS.get(skey)
        if not spec: continue
        fr = frames_for(skey, spec)
        if fr: anims[aname] = (spec['src'], fr, spec.get('fps',10), aname in ('idle','run','fly'))
    if anims:
        write_tres('en_' + ename, anims); built += 1
        print('en_'+ename, '->', list(anims.keys()))
print('built', built, 'SpriteFrames')
