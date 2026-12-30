"""Build characters: blender -b --factory-startup -P chars_build.py -- [--fast] [--noanim] name name ..."""
import sys, os, time, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from chars_lib import *
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
fast = '--fast' in args; noanim = '--noanim' in args; names = [a for a in args if not a.startswith('-')]
STATS = os.path.join(OUT, 'stats.json')

def ground(m, bones, clips, name, fix=('death', 'death2', 'trip', 'vault', 'flat', 'downed_idle', 'downed_crawl', 'slide', 'sit', 'dance1', 'dance2', 'victory')):
    """Skin the mesh with every clip. Clips in fix are lifted so nothing goes through the floor, the rest is reported."""
    from mathutils import Matrix, Quaternion
    M, _ = assemble(m, bones, 1024); keep = [i for i, t in enumerate(M['T2']) if not t[1] or round(t[0] * 16) == 13][::6]; nb = list(bones)
    Pt = np.c_[np.array(M['P'])[keep], np.ones(len(keep))]; J = np.array(M['J'])[keep]; Wt = np.array(M['W'])[keep]; bad = []
    inv = {b: Matrix.Translation([-x for x in bones[b][0]]) for b in nb}
    for c, tr in clips.items():
        n = len(tr['root'][0]); low = np.zeros(n)
        for f in range(n):
            W = {}; A = []
            for b in nb:
                T, R, Sc = tr[b]; L = Matrix.Translation(T[f]) @ Quaternion((R[f][3], *R[f][:3])).to_matrix().to_4x4() @ Matrix.Diagonal((*Sc[f], 1)); par = bones[b][1]; W[b] = W[par] @ L if par else L; A.append(np.array(W[b] @ inv[b]))
            low[f] = np.einsum('nk,nkj,nj->n', Wt, np.array(A)[J][:, :, 1], Pt).min()
        if c in fix:
            need = np.maximum(0, -low - .004); need = np.array([need[max(0, i - 1):i + 2].max() for i in range(n)]); sm = np.array([need[max(0, i - 1):i + 2].mean() for i in range(n)]); need = np.maximum(sm, np.maximum(0, -low - .004))
            if c.startswith('death'): need[-1] = need[-2] = max(need[-1], need[-2]); need[-3:] -= max(0, low[-1])          # and the corpse rests on the floor
            tr['root'][0][:, 1] += need; low = low + need
        if low.min() < -.04: bad.append(f'{c} {low.min():.2f}')
    print(name, 'below floor:', ', '.join(bad) or 'ok')

def zombie(name):
    import chars_zombies as Z
    parts = name.split('_'); role = parts[1]; theme = parts[2] if len(parts) > 2 else Z.ROLE[role].get('theme', 'resort')
    t0 = time.time(); m, b = Z.build(role, theme, 0); orient(m); size = 512 if fast else 1024
    img, glow = bake(m, size, rays=8 if fast else 16); print('paint', round(time.time() - t0, 1), 's')
    clips = {}
    if not noanim:
        import chars_anim as A; clips = A.clips(b, role)
    if clips and not fast: ground(m, b.B, clips, name)
    out = dict(near=export(f'{OUT}/{name}.glb', m, b.B, img, glow, clips))
    for q, s in ((1, 256), (2, 128)):
        if fast: break
        l, _ = Z.build(role, theme, q); orient(l); im, gl = project(l, m, img, glow, s); out[f'lod{q}'] = export(f'{OUT}/{name}_lod{q}.glb', l, b.B, im, gl, clips, glow_size=s)
    print('total', round(time.time() - t0, 1), 's'); return out

def simple(name, build, clips, lods=True, size=1024, fix=None, glow=256, dye=None, variants=None, extra=None, rays=None):
    """build(q) -> (model, body), clips(body) -> tracks"""
    t0 = time.time(); m, b = build(0); orient(m); sz = 512 if fast else size; img, gl = bake(m, sz, rays=rays or (8 if fast else 16)); print('paint', round(time.time() - t0, 1), 's')
    cl = clips(b) if not noanim else {}
    if cl and not fast: ground(m, b.B, cl, name, *([fix] if fix else []))
    out = dict(near=export(f'{OUT}/{name}.glb', m, b.B, img, gl, cl, glow_size=glow, dye=dye))
    for q, s in ((1, 256), (2, 128)):
        if fast or not lods: break
        l, _ = build(q); orient(l); im, g2 = project(l, m, img, gl, s); out[f'lod{q}'] = export(f'{OUT}/{name}_lod{q}.glb', l, b.B, im, g2, cl, glow_size=s, dye=dye)
    print('total', round(time.time() - t0, 1), 's'); save(name, out, variants=variants, extra=extra)

def save(name, stats, clips=True, variants=None, extra=None):
    """chars.json: what a renderer needs to know, one entry per character."""
    import fcntl
    with open('/tmp/chars_json.lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX); p = OUT + '/chars.json'; d = json.load(open(p)) if os.path.exists(p) else {}
        e = d.setdefault(name, {}); e['tris'] = {k: v['tris'] for k, v in stats.items()}; e['visible_near'] = stats['near']['base']; e['groups'] = {str(k): v for k, v in stats['near']['groups'].items()}
        if clips and not noanim:
            import chars_anim as A; e['clips'] = A.META
        if variants: e['variants'] = [dict(name=v[0], mask=v[1], **{k: c for k, c in zip(('a', 'b', 'skin'), v[2:]) if c}) for v in variants]
        if extra: e.update(extra)
        d = dict(sorted(d.items())); json.dump(d, open(p + '.tmp', 'w'), indent=1); os.replace(p + '.tmp', p)
        if os.environ.get('CHARS_OUT'): return
        a = os.path.normpath(HERE + '/../../data/assets.json'); D = json.load(open(a)) if os.path.exists(a) else {}
        ch = D.setdefault('chars', {}); new = {name: f'res://assets/models/chars/{name}.glb'}
        for q in (1, 2):
            if os.path.exists(f'{OUT}/{name}_lod{q}.glb'): new[f'{name}_lod{q}'] = f'res://assets/models/chars/{name}_lod{q}.glb'
        if any(ch.get(k) != v for k, v in new.items()): ch.update(new); D['chars'] = dict(sorted(ch.items())); json.dump(D, open(a + '.tmp_chars', 'w'), indent=2); os.replace(a + '.tmp_chars', a)

for n in names:
    if n.startswith('zombie'):
        import chars_zombies as Z
        theme = (n.split('_') + ['', ''])[2] or Z.ROLE[n.split('_')[1]].get('theme', 'resort'); r = zombie(n); save(n, r, variants=Z.variants(n.split('_')[1], theme) if hasattr(Z, 'variants') else Z.VARIANTS.get(theme))
    elif n == 'llama' or n.startswith('hound'):          # hound = resort, hound_town, hound_pier
        import chars_quad as QD
        import chars_dogs as DG
        t = (n.split('_') + ['resort'])[1]
        simple(n, QD.llama if n == 'llama' else getattr(DG, 'hound_' + t), lambda b, n=n: QD.clips(b, n.split('_')[0]), fix=('death', 'death2', 'trip', 'vault', 'flat', 'climb', 'think', 'wave', 'spawn', 'burst'), variants=None if n == 'llama' else DG.VARIANTS[t])
    elif n == 'player':
        import chars_player as PL
        simple(n, PL.player, PL.clips, dye='ff7a1a', fix=('death', 'downed_idle', 'downed_crawl', 'slide', 'dance1', 'dance2', 'victory', 'revive', 'jump'), variants=[(f'colour{i}', 0, c) for i, c in enumerate(('ffb03a', '5ac8ff', '8cff6a', 'ff6ad5'))])
    elif n.startswith('boss'):
        import chars_boss as BO
        simple(n, BO.boss(int(n[-1])), BO.clips, size=2048, fix=('slamwall', 'hit'), extra=dict(contact=BO.CONTACT, swap=BO.SWAP))
    elif n == 'heart':
        import chars_boss as BO
        simple(n, BO.heart, BO.heart_clips, fix=('none',))
    else:
        import chars_pals as PA
        f, c, sz = PA.PALS[n]; simple(n, f, c, size=sz, fix=('none',), dye='ff7a1a' if n == 'decoy' else None, variants=[(f'colour{i}', 0, c) for i, c in enumerate(('ffb03a', '5ac8ff', '8cff6a', 'ff6ad5'))] if n == 'decoy' else None, extra=dict(contact=dict(goose=dict(attack=.32), landlord=dict(slam=.83), kettle=dict(spit=.5)).get(n, {})))
