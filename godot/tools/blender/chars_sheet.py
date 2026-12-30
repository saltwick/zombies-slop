"""Contact sheets: python3 chars_sheet.py turn|cast|pose|face NAME [out] [--night] (needs no Blender, Godot renders)."""
import json, os, subprocess, sys
D = os.path.dirname(os.path.abspath(__file__)); G = os.path.normpath(D + '/../..'); C = os.environ.get('CHARS_OUT', G + '/assets/models/chars') + '/'; S = G + '/.shots/chars/'
FRAME = {'zombie_brute': (3.6, 1.5), 'hound': (2.0, .55), 'llama': (6.2, 2.3), 'boss': (9.5, 3.8), 'heart': (2.8, 1.1), 'goose': (1.6, .58), 'duck': (.56, .2), 'gary': (8.5, 0), 'landlord': (11.5, 4.6), 'bunny': (.95, .32), 'mothilda': (2.6, 1.05), 'kettle': (3.6, .1)}
def frame(n):
    for k, v in FRAME.items():
        if n.startswith(k): return v
    return (2.25, .97)
def variants(n):
    try: return json.load(open(C + 'chars.json'))[n].get('variants', [])
    except Exception: return []
def look(v): return dict(mask=v['mask'], a=v.get('a'), b=v.get('b'), skin=v.get('skin'))
def render(cells, out, cell=(300, 400), cols=6, light='studio'):
    p = f'/tmp/chars_{os.getpid()}.json'; json.dump(dict(out=out, cell=cell, cols=cols, cells=cells, light=light), open(p, 'w')); subprocess.run([D + '/chars_view.sh', p]); os.remove(p); print(out)
def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]; light = 'night' if '--night' in sys.argv else 'studio'; kind, n = a[0], a[1]; h, y = frame(n); vs = variants(n); glb = C + n + '.glb'; out = a[2] if len(a) > 2 else f'{S}{n}_{kind}{"_night" if light == "night" else ""}.png'
    base = look(vs[0]) if vs else {}; base.update(dict(lift=1.4 if n == 'kettle' else 3.) if n in ('gary', 'kettle') else {}); y += base.get('lift', 0); g = next((x[6:] for x in sys.argv if x.startswith('--gun=')), None); base.update(dict(gun=f'{G}/assets/models/arms/{g}.glb') if g else {})
    if kind == 'turn': render([dict(glb=glb, yaw=q, look=[0, y, 0], h=h, **base) for q in (0, 35, 90, 145, 180, 270)], out, (420, 560), 3, light)
    elif kind == 'cast': render([dict(glb=glb, yaw=(-20, 15, 30)[i % 3], look=[0, y, 0], h=h, label=v['name'], clip='idle' if '--idle' in sys.argv else '', t=-(i * .13 % 1), **look(v)) for i, v in enumerate(vs)], out, (330, 440), 6, light)
    elif kind == 'face': render([dict(glb=glb, yaw=q, look=[0, h * .725, .05], h=h * .30, pitch=4, **look(vs[i % len(vs)] if vs else {})) for i, q in enumerate((0, 30, -40, 80, 10, -15))], out, (440, 440), 3, light)
    elif kind == 'lod': render([dict(glb=C + n + s + '.glb', yaw=30, look=[0, y, 0], h=h * z, label=s or 'near', clip='walk', t=.2, **base) for z in (1, 3) for s in ('', '_lod1', '_lod2')], out, (420, 560), 3, light)
    elif kind == 'pose':
        clips = a[3].split(','); k = int(a[4]) if len(a) > 4 else 6; yaw = float(a[5]) if len(a) > 5 else 55
        render([dict(glb=glb, clip=c, t=-(i / k if k > 1 else 0) - 1e-4, yaw=yaw, look=[0, y, 0], h=h * 1.12, label=f'{c} {i}/{k}', **base) for c in clips for i in range(k)], out, (240, 300), k, light)
if __name__ == '__main__': main()
