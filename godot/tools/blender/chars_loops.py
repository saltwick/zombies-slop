"""Set the loop flag of every looping clip in the .import files (python3 chars_loops.py, then tools/check.sh). Run after new glbs were imported once."""
import json, os, re
C = os.path.normpath(os.path.dirname(os.path.abspath(__file__)) + '/../../assets/models/chars/'); D = json.load(open(C + '/chars.json')); n = 0
for name, e in D.items():
    loops = [c for c, m in e.get('clips', {}).items() if m['loop']]; sub = '_subresources=' + json.dumps({'animations': {c: {'settings/loop_mode': 1} for c in loops}}) if loops else '_subresources={}'
    for s in ('', '_lod1', '_lod2'):
        p = f'{C}/{name}{s}.glb.import'
        if not os.path.exists(p): continue
        t = open(p).read(); u = re.sub(r'^_subresources=\{.*?\}$(?=\ngltf|\Z)', lambda _: sub, t, count=1, flags=re.M | re.S)
        if u != t: open(p, 'w').write(u); n += 1
print(n, 'import files changed')
