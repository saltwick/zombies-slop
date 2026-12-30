"""Shared toolkit for the characters: grid modelling, hand painted atlas, LODs, skinning, glb export.

Everything is a Part: a grid of points (rows x columns). A grid gives a clean UV rectangle, so the painter
can evaluate every texel in 3D and paint folds, stitches and dirt straight into the atlas.
Units metres, y up, facing +Z, x > 0 is the character's LEFT.
"""
import json, math, struct, zlib, os
from math import pi, sin, cos, sqrt, radians, exp
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get('CHARS_OUT') or os.path.normpath(os.path.join(HERE, '../../assets/models/chars'))       # CHARS_OUT=/tmp/x: previews

# ---------------------------------------------------------------- small maths
def V(*a): return np.array(a if len(a) > 1 else a[0], dtype=float)
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def lin(c): c = np.asarray(c, float); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def mix(a, b, k): return a + (b - a) * k
def clamp(x, a=0., b=1.): return np.clip(x, a, b)
def smooth(a, b, x): x = clamp((x - a) / (b - a)); return x * x * (3 - 2 * x)
def norm(v): v = np.asarray(v, float); return v / max(1e-9, np.linalg.norm(v))
def rot(axis, deg):
    a = radians(deg); c, s = cos(a), sin(a); x, y, z = norm({'x': (1, 0, 0), 'y': (0, 1, 0), 'z': (0, 0, 1)}.get(axis, axis) if isinstance(axis, str) else axis)
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s], [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s], [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])
def catmull(P, sub):
    P = np.asarray(P, float)
    if sub <= 1 or len(P) < 3: return P
    out = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(0, i - 1)], P[i], P[i + 1], P[min(len(P) - 1, i + 2)]
        for k in range(sub):
            t = k / sub
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])

# ---------------------------------------------------------------- part and model
class Part:
    def __init__(s, P, color, closed, name, **k):
        s.P = np.asarray(P, float); s.color = color; s.closed = closed; s.name = name
        s.bone = k.get('bone'); s.group = k.get('group', 0); s.opt = k.get('opt', 0); s.tint = k.get('tint', 0)
        s.glow = k.get('glow', 0.); s.paint = k.get('paint'); s.res = k.get('res', 1.); s.crease = k.get('crease', 52)
        s.lod = k.get('lod', 2); s.flip = k.get('flip', False); s.keep = k.get('keep', False); s.brush = k.get('brush', 1.); s.shade = k.get('shade', 1.)
        s.rowbone = k.get('rowbone'); s.two = k.get('two', False)

TINT = {'': 0, 'skin': .33, 'b': .67, 'a': 1.}

class Model:
    """Collects parts for one LOD level (q = 0 near, 1 mid, 2 far)."""
    def __init__(m, q=0, scale=1.):
        m.q = q; m.k = scale; m.parts = []; m.decals = []; m.ctx = {}; m.rng = np.random.default_rng(7)
        m.group = 0; m.opt = 0; m.bone = None; m.tag = ''
        m.dropped = 0

    # context: everything built inside "with m.on(group=3, bone='head')" inherits those
    class _On:
        def __init__(s, m, k): s.m, s.k = m, k
        def __enter__(s): s.old = {i: getattr(s.m, i) for i in s.k}; [setattr(s.m, i, j) for i, j in s.k.items()]
        def __exit__(s, *a): [setattr(s.m, i, j) for i, j in s.old.items()]
    def on(m, **k):
        if 'group' in k and 'opt' not in k: k['opt'] = 1
        return Model._On(m, k)

    def n(m, n, lo=5, lo2=4):
        return n if m.q == 0 else max(lo, round(n * .46)) if m.q == 1 else max(lo2, round(n * .3))

    def add(m, P, color, closed=True, name='', **k):
        k.setdefault('bone', m.bone); k.setdefault('group', m.group); k.setdefault('opt', m.opt)
        if isinstance(k.get('tint'), str): k['tint'] = TINT[k['tint']]
        p = Part(P, color, closed, m.tag + name, **k)
        if m.q > p.lod: m.dropped += 1; return p
        size = np.ptp(p.P.reshape(-1, 3), axis=0)
        mid = sorted(size)[1]                       # the second largest side decides if you would ever see it
        if m.q and not p.keep and (size.max() < (.055, .11)[m.q - 1] * m.k or mid < (.018, .045)[m.q - 1] * m.k): m.dropped += 1; return p
        tol = (.0026, .011, .03)[m.q] * m.k * k.get('tol', 1.)
        p.P = simplify(p.P, tol)
        if closed and p.P.shape[1] > 6: p.P = simplify_cols(p.P, tol)
        m.parts.append(p)
        return p

    # ---- shapes
    def tube(m, path, r, color, n=10, sub=1, cap=('round', 'round'), sq=2., front=None, fold=None, closed=True, arc=None, name='', brushes=(), lo=5, lo2=4, twist=0, along=None, **k):
        """Swept tube. r: list of radius or (side, front). sq: superellipse exponent. fold(a, t) -> radius factor."""
        path = [np.asarray(p, float) for p in path]
        R = np.array([(x, x) if np.isscalar(x) else x for x in r], float)
        s = np.array([sq] * len(path)) if np.isscalar(sq) else np.array(sq, float)
        D = np.concatenate([np.array(path), R, s[:, None]], 1)
        D = catmull(D, sub if m.q == 0 else max(1, sub - 1) if m.q == 1 else 1)
        C, R, s = D[:, :3], np.maximum(D[:, 3:5], .0005), np.maximum(D[:, 5], 1.2)
        n = m.n(n, lo, lo2); k.setdefault('crease', max(52, 360 / n + 14))
        T = np.gradient(C, axis=0) if len(C) > 1 else np.array([[0, 1., 0]])
        if len(C) > 5 and np.allclose(C[0], C[-1], atol=1e-6): T[0] = T[-1] = C[1] - C[-2]                     # closed loop
        T /= np.maximum(1e-9, np.linalg.norm(T, axis=1))[:, None]
        if along is not None: T = np.repeat(norm(along)[None], len(C), 0)      # stacked rings that never tilt
        f = np.array(front if front is not None else ((0, 0, 1) if abs(T[0][2]) < .8 else (0, 1, 0)), float)
        rows = []; fr = []
        for i in range(len(C)):
            f = norm(f - T[i] * f.dot(T[i])); fr.append((f.copy(), np.cross(T[i], f) if i or True else 0))
        a = np.linspace(0, 2 * pi, n + 1) if arc is None else np.linspace(arc[0], arc[1], n + 1)
        def ring(c, i, kr, t):
            f, g = fr[i]; e = s[i]
            aa = a + twist * t
            q = (np.abs(np.cos(aa)) ** e + np.abs(np.sin(aa)) ** e) ** (-1 / e)
            if fold: q = q * np.array([fold(x, t) for x in aa])
            return c + (np.cos(aa) * q * R[i][1] * kr)[:, None] * f + (np.sin(aa) * q * R[i][0] * kr)[:, None] * g
        N = max(1, len(C) - 1)
        for end in (0, 1):
            i = 0 if end == 0 else len(C) - 1
            if end: rows += [ring(C[j], j, 1, j / N) for j in range(len(C))]
            kind = cap[end]
            if kind is None: continue
            d = T[i] * (1 if end else -1) * min(R[i]); c = C[i]; t = i / N
            if kind == 'round': steps = [(.38, .93), (.72, .70), (.93, .36), (1, 0)] if m.q == 0 and n > 7 else [(.55, .8), (1, 0)] if m.q < 2 else [(.8, 0)]
            elif kind == 'soft': steps = [(.12, .9), (.2, .55), (.22, 0)] if m.q == 0 else [(.2, 0)]
            elif kind == 'flat': steps = [(0, .001)]
            elif kind == 'bevel': steps = [(.16, .86), (.16, .001)] if m.q == 0 else [(.1, .001)]
            elif kind == 'point': steps = [(0, .001)]
            else: steps = kind                      # explicit list of (out, scale)
            extra = [ring(c + d * o, i, kr, t) for o, kr in steps]
            rows += extra if end else extra[::-1]
        return m.add(sculpt(np.array(rows), brushes), color, closed and arc is None, name, **k)

    def loft(m, rings, color, n=14, sub=1, **k):
        """Horizontal rings (y, half width, half depth[, z[, x[, squareness]]])."""
        path = [(r[4] if len(r) > 4 else 0, r[0], r[3] if len(r) > 3 else 0) for r in rings]
        k.setdefault('cap', ('soft', 'soft'))
        return m.tube(path, [(r[1], r[2]) for r in rings], color, n, sub, sq=[r[5] if len(r) > 5 else 2.2 for r in rings], front=(0, 0, 1), along=(0, 1, 0), **k)

    def ball(m, c, r, color, n=12, h=8, brushes=(), R=None, axis='y', sq=2., name='', part=None, lo=6, lo2=5, **k):
        """Ellipsoid with sculpt brushes: (centre, radius, push vector) in world metres."""
        c = V(c); r = V(r, r, r) if np.isscalar(r) else V(r)
        n = m.n(n, lo, lo2); h = h if m.q == 0 else max(4, round(h * .62)) if m.q == 1 else 3
        a = np.linspace(0, 2 * pi, n + 1); b = np.linspace(-pi / 2, pi / 2, h + 1)
        k.setdefault('crease', max(52, 360 / n + 14, 180 / h + 14))
        if part: b = np.linspace(radians(part[0]), radians(part[1]), h + 1)
        A, B = np.meshgrid(a, b)
        X = np.stack([np.sin(A) * np.cos(B), np.sin(B), np.cos(A) * np.cos(B)], -1)
        if sq != 2: X = X * ((np.abs(X) ** sq).sum(-1, keepdims=True)) ** (-1 / sq) * np.linalg.norm(X, axis=-1, keepdims=True)
        if axis == 'z': X = np.stack([X[..., 0], -X[..., 2], X[..., 1]], -1)
        if axis == 'x': X = np.stack([X[..., 1], X[..., 0], -X[..., 2]], -1)
        P = X * r
        if R is not None: P = P @ np.asarray(R).T
        P = P + c
        P = sculpt(P, brushes)
        return m.add(P, color, True, name, **k)

    def box(m, c, size, color, R=None, bev=.18, taper=1., lean=(0, 0), name='', n=8, axis='y', hide=0, **k):
        """Chamfered box, size = full size. taper scales the top (or the +axis end)."""
        w, h, d = V(size) / 2; b = min(w, d, h) * bev * 2
        if m.q >= 1 or n == 4: sec = [(w, d), (-w, d), (-w, -d), (w, -d)]; ins = 0
        else: sec = [(w - b, d), (-w + b, d), (-w, d - b), (-w, -d + b), (-w + b, -d), (w - b, -d), (w, -d + b), (w, d - b)]; ins = b
        sec = np.array(sec + sec[:1])
        rows = []
        levels = [(-h, -1, 0), (-h, 0, ins), (-h + ins, 0, 0), (h - ins, 1, 0), (h, 1, ins), (h, -1, 0)] if ins else [(-h, -1, 0), (-h, 0, 0), (h, 1, 0), (h, -1, 0)]
        if hide < 0: levels = levels[2:] if ins else levels[1:]        # the bottom is buried in something
        if hide > 0: levels = levels[:-2] if ins else levels[:-1]
        if hide and ins: levels[0 if hide < 0 else -1] = (-h, 0, 0) if hide < 0 else (h, 1, 0)
        for y, top, i in levels:
            t = taper if y > 0 else 1.
            q = sec * 0 if top < 0 else sec * np.array([(w - i) / w, (d - i) / d]) * t
            rows.append(np.stack([q[:, 0] + (lean[0] if y > 0 else 0), np.full(len(q), y), q[:, 1] + (lean[1] if y > 0 else 0)], -1))
        P = np.array(rows)
        if axis == 'z': P = np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)
        if axis == 'x': P = np.stack([P[..., 1], P[..., 0], -P[..., 2]], -1)
        if R is not None: P = P @ np.asarray(R).T
        k.setdefault('crease', 35)
        return m.add(P + V(c), color, True, name, **k)

    def shell(m, rings, color, n=14, gap=.5, thick=.018, sub=1, name='', edge=None, fold=None, **k):
        """Open garment (coat, waistcoat, apron): rings like loft, open at the front by gap(t) radians each side of +Z."""
        D = np.array([list(r) + [0, 0, 2.2][len(r) - 3:] for r in rings], float)
        D = catmull(D, sub if m.q == 0 else 1)
        n = m.n(n, 7, 5); rows = []
        for i, (y, w, d, z, x, e) in enumerate(D):
            t = i / max(1, len(D) - 1); g = gap(t) if callable(gap) else gap
            a = np.linspace(g, 2 * pi - g, n + 1)
            q = (np.abs(np.cos(a)) ** e + np.abs(np.sin(a)) ** e) ** (-1 / e)
            if fold is not None: q = q * np.array([fold(v, t) for v in a])
            yy = np.full(n + 1, y) + (np.array([edge(v, t) for v in a]) if edge else 0)
            o = np.stack([x + np.sin(a) * q * w, yy, z + np.cos(a) * q * d], -1)
            inn = np.stack([x + np.sin(a) * q * (w - thick), yy, z + np.cos(a) * q * (d - thick)], -1)
            rows.append(np.concatenate([o, inn[::-1], o[:1]]))
        P = np.array(rows)
        # close the hem and the collar by collapsing the last ring onto the middle of the cloth
        def lid(row):
            c = len(row) // 2; o = row[:c]; mid = (o + row[c:2 * c][::-1]) / 2
            return np.concatenate([mid, mid[::-1], mid[:1]])
        P = np.concatenate([lid(P[0])[None], P, lid(P[-1])[None]])
        k.setdefault('crease', 62)
        return m.add(P, color, True, name, **k)

    def patch(m, host, c, direction, w, h, color, roll=0, lift=.008, nu=4, nv=4, shape=None, name='', far=.3, **k):
        """A flat piece of cloth or bandage pressed onto other parts. shape(u, v) in -1..1 -> (x, y) factor."""
        nu, nv = (nu, nv) if m.q == 0 else (max(1, nu // 2), max(1, nv // 2)) if m.q == 1 else (1, 1)
        d = norm(direction); up = V(0, 1, 0) if abs(d[1]) < .85 else V(0, 0, 1)
        x = norm(np.cross(up, d)); y = np.cross(d, x); Q = rot(d, roll); x, y = Q @ x, Q @ y
        tree = m.tree(host)
        def put(u, v, l):
            su, sv = shape(u, v) if shape else (u, v)
            p = V(c) + x * su * w / 2 + y * sv * h / 2
            hit = tree.ray_cast(Vector(p + d * far), Vector(-d), far * 2)
            q = np.array(hit[0]) if hit[0] is not None else p
            return q + d * l
        us = np.linspace(-1, 1, nu + 1); vs = np.linspace(-1, 1, nv + 1)
        rows = [[put(u, v, lift) for u in us] for v in vs]
        rows = np.array(rows)
        # skirt so it has thickness
        L = np.concatenate([rows[:1], rows, rows[-1:]]); G = np.concatenate([L[:, :1], L, L[:, -1:]], 1)
        G[0] -= d * lift * 1.3; G[-1] -= d * lift * 1.3; G[1:-1, 0] -= d * lift * 1.3; G[1:-1, -1] -= d * lift * 1.3
        k.setdefault('crease', 70)
        return m.add(G, color, False, name, flip=np.dot(np.cross(G[1, 2] - G[1, 1], G[2, 1] - G[1, 1]), d) < 0, **k)

    def tree(m, host):
        hosts = [p for p in m.parts if any(p.name.startswith(h) for h in ([host] if isinstance(host, str) else host))]
        assert hosts, host
        vs = []; fs = []
        for p in hosts:
            R, C, _ = p.P.shape; o = len(vs)
            vs += [Vector(q) for q in p.P.reshape(-1, 3)]
            for i in range(R - 1):
                for j in range(C - 1): fs.append((o + i * C + j, o + i * C + j + 1, o + (i + 1) * C + j + 1, o + (i + 1) * C + j))
        return BVHTree.FromPolygons(vs, fs)

    def snap(m, host, c, direction, lift=0., far=.3):
        d = norm(direction); hit = m.tree(host).ray_cast(Vector(V(c) + d * far), Vector(-d), far * 2)
        return (np.array(hit[0]) if hit[0] is not None else V(c)) + d * lift

    # ---- paint that lives in 3D space: only the near model paints, the LODs are projected from it
    def stroke(m, pts, w, color, on='', k=.9, soft=.35, sub=6, jitter=0.):
        P = catmull(np.asarray(pts, float), sub)
        if jitter: P = P + m.rng.normal(0, jitter, P.shape)
        m.decals.append(('s', P, w, rgb(color) if isinstance(color, str) else color, on, k, soft))
    def dot(m, c, r, color, on='', k=.9, soft=.4): m.decals.append(('d', V(c)[None], r, rgb(color) if isinstance(color, str) else color, on, k, soft))
    def stitch(m, a, b, n, on='', size=.02, color='2a1c26', w=.0032, cross=True, host=None):
        """A sewn line from a to b: dark seam plus n cross threads."""
        a, b = V(a), V(b)
        m.stroke([a, b], w, color, on, .75)
        d = norm(b - a); up = norm(np.cross(d, V(0, 0, 1) if abs(d[2]) < .8 else V(1, 0, 0)))
        for i in range(n):
            p = mix(a, b, (i + .5) / n)
            m.stroke([p - up * size + d * size * .25, p + up * size - d * size * .25], w * 1.05, color, on, .95, sub=1)

def sculpt(P, brushes):
    for c, r, push in brushes:
        d = np.linalg.norm((P - V(c)) / (np.asarray(r, float)), axis=-1)
        P = P + np.exp(-d * d * 1.6)[..., None] * V(push)
    return P

def simplify(P, tol, least=3):
    """Drop rows that lie on the line between their neighbours."""
    P = list(P); i = 1
    while len(P) > least:
        best, bi = 1e9, 0
        for i in range(1, len(P) - 1):
            a, b, c = P[i - 1], P[i], P[i + 1]
            la, lc = np.linalg.norm(b - a, axis=-1).mean(), np.linalg.norm(c - b, axis=-1).mean()
            e = np.linalg.norm(b - mix(a, c, la / max(1e-9, la + lc)), axis=-1).max()
            if e < best: best, bi = e, i
        if best > tol: break
        P.pop(bi)
    return np.array(P)

def simplify_cols(P, tol):
    """The same for columns, seam kept."""
    Q = simplify(P.transpose(1, 0, 2), tol, 6); return Q.transpose(1, 0, 2)

def tris(p):
    a, b, c, d = p.P[:-1, :-1], p.P[:-1, 1:], p.P[1:, 1:], p.P[1:, :-1]; area = lambda x, y, z: np.linalg.norm(np.cross(y - x, z - x), axis=-1)
    return int((area(a, b, c) > 1e-9).sum() + (area(a, c, d) > 1e-9).sum())
def fit(m, limits):
    """Coarser rows and columns until this LOD is inside its triangle budget (near, mid, far). Heads, hats and limbs (they bend) keep their shape, and so does thin cloth over a belly."""
    left = sum(map(tris, m.parts)) - limits[m.q]
    for f in 1.12 ** np.arange(1, 18):
        tol = (.0026, .011, .03)[m.q] * m.k * f
        for p in m.parts:
            if left <= 0: return m
            if p.name.startswith(('head_', 'jaw_', 'hat_', 'leg_', 'shin_', 'arm_', 'sleeve_', 'forearm_', 'fl_', 'hl_', 'apron_', 'placket', 'braid', 'cape_', 'blazer_', 'coat_', 'robe_', 'leo_')): continue
            was = tris(p); p.P = simplify(p.P, tol)
            if p.closed and p.P.shape[1] > 6: p.P = simplify_cols(p.P, tol)
            left -= was - tris(p)
    return m

# ---------------------------------------------------------------- weights
def chain(joints, blend):
    """joints: [(bone, start position), ...] plus a last (None, end). Smooth two bone blends around every joint."""
    J = [V(p) for _, p in joints]; names = [b for b, _ in joints if b]
    bl = [blend] * len(names) if np.isscalar(blend) else blend
    ds = [norm(J[min(i + 1, len(J) - 1)] - J[i - 1]) for i in range(len(names))]
    def f(p):
        out = {}; left = 1.
        for i in range(len(names)):
            nxt = float(smooth(-1, 1, (p - J[i + 1]).dot(ds[i + 1]) / bl[i + 1])) if i + 1 < len(names) else 0.
            w = left * (1 - nxt); left *= nxt
            if w > .004: out[names[i]] = out.get(names[i], 0) + w
        return out
    return f

# ---------------------------------------------------------------- mesh assembly
def grid_normals(P, closed):
    du = np.empty_like(P); dv = np.gradient(P, axis=0) if len(P) > 1 else P * 0
    if closed:
        Q = P[:, :-1]; d = np.roll(Q, -1, 1) - np.roll(Q, 1, 1); du = np.concatenate([d, d[:, :1]], 1)
    else: du = np.gradient(P, axis=1)
    N = np.cross(du, dv); l = np.linalg.norm(N, axis=-1, keepdims=True)
    N = N / np.maximum(l, 1e-12); bad = l[..., 0] < 1e-9
    for i in range(len(P)):                          # poles take the average of the next row
        if bad[i].any():
            j = i + 1 if i < len(P) / 2 else i - 1
            N[i][bad[i]] = norm(N[j].mean(0))
    return N

def volume(P):
    a, b, c, d = P[:-1, :-1], P[:-1, 1:], P[1:, 1:], P[1:, :-1]; o = P.reshape(-1, 3).mean(0)
    a, b, c, d = a - o, b - o, c - o, d - o
    return (np.einsum('...i,...i', a, np.cross(b, c)) + np.einsum('...i,...i', a, np.cross(c, d))).sum()

def orient(m):
    for p in m.parts:
        if (volume(p.P) < 0) if p.closed else p.flip: p.P = p.P[:, ::-1]
        p.N = grid_normals(p.P, p.closed)
        q = p.P[:, :-1] if p.closed else p.P
        du = np.linalg.norm(np.diff(p.P, axis=1), axis=-1).max(0); dv = np.linalg.norm(np.diff(p.P, axis=0), axis=-1).mean(1)
        du = np.maximum(du, du.max() * .12); dv = np.maximum(dv, dv.max() * .06) if len(dv) else dv
        p.us = np.concatenate([[0], np.cumsum(du)]); p.vs = np.concatenate([[0], np.cumsum(dv)])
        p.w, p.h = p.us[-1], p.vs[-1]; p.us /= p.w; p.vs /= p.h

def pack(m, size, pad):
    """Shelf packing, biggest density that fits."""
    ps = m.parts
    def attempt(k):
        x = y = shelf = 0
        for p in order:
            w = min(size, max(3, math.ceil(p.w * p.res * k)) + 2 * pad); h = min(size, max(3, math.ceil(p.h * p.res * k)) + 2 * pad); p.turn = h > w
            a, b = (h, w) if p.turn else (w, h)
            if x + a > size: x = 0; y += shelf; shelf = 0
            if y + b > size: return False
            p.at = (x + pad, y + pad, a - 2 * pad, b - 2 * pad); x += a; shelf = max(shelf, b)
        return True
    order = sorted(ps, key=lambda p: -min(p.w * p.res, p.h * p.res))
    lo, hi = 1., size * 20.
    for _ in range(30):
        k = (lo + hi) / 2
        if attempt(k): lo = k
        else: hi = k
    assert attempt(lo)
    return lo

def uv_of(p, u, v, size):
    x, y, a, b = p.at
    s, t = (v, u) if p.turn else (u, v)
    return (x + .5 + s * (a - 1)) / size, (y + .5 + t * (b - 1)) / size

def texels(p, step=1):
    """Position, normal, u, v for the texel block of a part (always oriented v rows, u columns)."""
    a, b = p.at[2], p.at[3]
    if p.turn: a, b = b, a
    nu, nv = max(2, math.ceil(a / step)), max(2, math.ceil(b / step))
    u, v = np.linspace(0, 1, nu), np.linspace(0, 1, nv)
    j = np.clip(np.searchsorted(p.us, u, 'right') - 1, 0, len(p.us) - 2); i = np.clip(np.searchsorted(p.vs, v, 'right') - 1, 0, len(p.vs) - 2)
    fu = ((u - p.us[j]) / (p.us[j + 1] - p.us[j]))[None, :, None]; fv = ((v - p.vs[i]) / (p.vs[i + 1] - p.vs[i]))[:, None, None]
    def s(G): return (G[i][:, j] * (1 - fu) + G[i][:, j + 1] * fu) * (1 - fv) + (G[i + 1][:, j] * (1 - fu) + G[i + 1][:, j + 1] * fu) * fv
    P = s(p.P); N = s(p.N); N /= np.maximum(1e-9, np.linalg.norm(N, axis=-1, keepdims=True))
    return P, N, u[None].repeat(nv, 0), v[:, None].repeat(nu, 1)

def resize(A, h, w):
    y = np.linspace(0, A.shape[0] - 1, h); x = np.linspace(0, A.shape[1] - 1, w)
    i = np.minimum(y.astype(int), max(0, A.shape[0] - 2)); j = np.minimum(x.astype(int), max(0, A.shape[1] - 2))
    fy = (y - i)[:, None]; fx = (x - j)[None]
    if A.ndim == 3: fy, fx = fy[..., None], fx[..., None]
    i1 = np.minimum(i + 1, A.shape[0] - 1); j1 = np.minimum(j + 1, A.shape[1] - 1)
    return (A[i][:, j] * (1 - fx) + A[i][:, j1] * fx) * (1 - fy) + (A[i1][:, j] * (1 - fx) + A[i1][:, j1] * fx) * fy

def blur(A, r):
    if r < 1: return A
    k = np.ones(2 * r + 1) / (2 * r + 1)
    B = np.pad(A, r, mode='edge')
    B = np.apply_along_axis(lambda x: np.convolve(x, k, 'valid'), 0, B); return np.apply_along_axis(lambda x: np.convolve(x, k, 'valid'), 1, B)

def bvh_of(parts):
    vs = []; fs = []; own = []
    for k, p in enumerate(parts):
        R, C, _ = p.P.shape; o = len(vs); vs += [Vector(q) for q in p.P.reshape(-1, 3)]
        for i in range(R - 1):
            for j in range(C - 1):
                a, b, c, d = o + i * C + j, o + i * C + j + 1, o + (i + 1) * C + j + 1, o + (i + 1) * C + j
                fs += [(a, b, c), (a, c, d)]; own += [(k, i, j, 0), (k, i, j, 1)]
    return BVHTree.FromPolygons(vs, fs), own

SHADOW = rgb('4a3a78'); WARM = rgb('fff0cf')

class Ctx: pass

def bake(m, size, ao_dist=.3, rays=14, floor=.72):
    """Paint the atlas of the near model. Returns (albedo, glow) as float arrays 0..1, sRGB."""
    k = pack(m, size, 3 if size >= 512 else 2)
    rng = np.random.default_rng(11)
    img = np.zeros((size, size, 3)); glow = np.zeros((size, size, 3)); fill = np.zeros((size, size), bool)
    top = max(p.P[..., 1].max() for p in m.parts)
    # hemisphere directions
    g = (1 + 5 ** .5) / 2; dirs = []
    for i in range(rays):
        z = 1 - (i + .5) / rays * .93; a = 2 * pi * i / g; r = sqrt(1 - z * z); dirs.append((r * cos(a), r * sin(a), z))
    trees = {}
    for p in m.parts:
        gid = p.group if p.opt else 0
        if gid not in trees: trees[gid] = bvh_of([q for q in m.parts if not q.opt or q.group == gid])[0]
    for p in m.parts:
        P, N, U, Vv = texels(p); H, W = U.shape
        # occlusion on a coarse grid
        step = max(3, round(size / 256)); Pa, Na, _, _ = texels(p, step); h, w = Pa.shape[:2]; tr = trees[p.group if p.opt else 0]
        ao = np.ones((h, w)); far = ao_dist * m.k
        for i in range(h):
            for j in range(w):
                nn = Vector(Na[i, j]); o = Vector(Pa[i, j]) + nn * .003 * m.k; t = nn.orthogonal().normalized(); b = nn.cross(t); s = 0.
                for x, y, z in dirs:
                    hit = tr.ray_cast(o, t * x + b * y + nn * z, far)
                    if hit[0] is not None: s += 1 - (hit[3] / far) * .8
                ao[i, j] = 1 - s / rays
        ao = clamp(resize(blur(ao, 1), H, W))
        # curvature: worn bright edges and dark creases
        dP = np.gradient(P, axis=1), np.gradient(P, axis=0); dN = np.gradient(N, axis=1), np.gradient(N, axis=0); cu = 0
        for a, b in zip(dP, dN): cu = cu + (a * b).sum(-1) / np.maximum((a * a).sum(-1), 1e-9)
        px = max(1, min(int(size / 340), min(H, W) // 3)); cu = blur(np.clip(cu, -160, 160), px) * m.k
        c = Ctx(); c.P, c.N, c.U, c.V, c.rng, c.part, c.m = P, N, U, Vv, rng, p, m
        c.X, c.Y, c.Z = P[..., 0], P[..., 1], P[..., 2]; c.L = Vv * p.h; c.A = (U - .5) * p.w      # metres along and around
        c.A3 = np.arctan2(N[..., 0], N[..., 2])
        base = V(.93, .92, .9) if p.tint else rgb(p.color)
        c.C = np.ones((H, W, 3)) * base; c.G = np.ones((H, W)) * p.glow
        if p.paint: p.paint(c)
        C = c.C
        # visible brush strokes: two layers of stretched noise, softly posterised
        mpx = 1 / k / p.res                                                     # metres per texel
        def noise(lu, lv):
            a = rng.random((max(2, int(p.h / lv) + 2), max(2, int(p.w / lu) + 2)))
            return resize(a, H, W) - .5
        s = m.k; nz = noise(.02 * s, .10 * s) * .55 + noise(.055 * s, .018 * s) * .45 + noise(.2 * s, .2 * s) * .5
        nz = np.round(nz * 7) / 7 * .6 + nz * .4
        C = C * (1 + .17 * p.brush * nz[..., None])
        C = C + p.brush * .035 * (noise(.12 * s, .12 * s)[..., None] * V(1., .1, -1.))
        for kind, Q, r, col, on, kk, soft in m.decals:
            if on and not any(p.name.startswith(x) for x in on.split('|')): continue
            lo, hi = P.reshape(-1, 3).min(0) - r * 2, P.reshape(-1, 3).max(0) + r * 2
            if (Q.min(0) > hi).any() or (Q.max(0) < lo).any(): continue
            d = np.full((H, W), 1e9)
            if kind == 'd': d = np.linalg.norm(P - Q[0], axis=-1)
            else:
                for a, b in zip(Q, Q[1:]):
                    ab = b - a; t = clamp(((P - a) @ ab) / max(1e-12, ab @ ab)); d = np.minimum(d, np.linalg.norm(P - a - t[..., None] * ab, axis=-1))
            al = kk * (1 - smooth(r * (1 - soft), r * (1 + soft) + mpx * .7, d + r * .5 * nz * (kind == 'd')))
            C = C * (1 - al[..., None]) + (col if not p.tint else col) * al[..., None]
        light = .5 + .5 * N[..., 1]
        sh = p.shade
        # painted light: warm from above, violet below, darker to the floor
        a3 = ao[..., None]; C = C * mix(SHADOW * 1.15, V(1, 1, 1), 1 - sh * (1 - a3) * 1.05)
        C = C * mix(V(.80, .78, .93), V(1.07, 1.05, 1.0), light[..., None]) ** sh
        C = C * mix(1, mix(floor, 1.04, smooth(-.1 * top, .75 * top, P[..., 1])), sh)[..., None]
        edge = clamp(cu / 90, -1, 1)[..., None]
        C = np.where(edge > 0, C + edge * .20 * sh * (WARM - C * .4) * (.35 + C), C * (1 + edge * .38 * sh))
        C = clamp(C)
        E = clamp(c.C) * c.G[..., None]
        x, y, aa, bb = p.at
        if p.turn: C, E = C.transpose(1, 0, 2), E.transpose(1, 0, 2)
        img[y:y + bb, x:x + aa] = C; glow[y:y + bb, x:x + aa] = E; fill[y:y + bb, x:x + aa] = True
    return bleed(img, fill), glow

def bleed(img, fill):
    """Grow islands so mip maps do not pull in black."""
    img = img.copy(); fill = fill.copy()
    for _ in range(6):
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            f2 = np.roll(fill, d, ax); im2 = np.roll(img, d, ax); t = f2 & ~fill; img[t] = im2[t]; fill |= t
    img[~fill] = img[fill].mean(0)
    return img

def project(m, near, img, glow, size):
    """Paint a LOD atlas from the near model: nearest surface of the same group."""
    pack(m, size, 1 if size <= 128 else 2)
    S = img.shape[0]; out = np.zeros((size, size, 3)); og = np.zeros((size, size, 3)); fill = np.zeros((size, size), bool); trees = {}
    # box filtered source so small textures do not alias
    f = max(1, int(S / size / 2)); src = img; srg = glow
    if f > 1:
        n = S // f; src = img[:n * f, :n * f].reshape(n, f, n, f, 3).mean((1, 3)); srg = glow[:n * f, :n * f].reshape(n, f, n, f, 3).mean((1, 3))
    for p in m.parts:
        key = (p.group if p.opt else 0, p.tint > 0, p.glow > 0)
        if key not in trees:
            for test in (lambda q: (q.group if q.opt else 0, q.tint > 0, q.glow > 0) == key, lambda q: (q.group if q.opt else 0) == key[0] and (q.tint > 0) == key[1], lambda q: (q.tint > 0) == key[1], lambda q: True):
                sel = [q for q in near.parts if test(q)]
                if sel: break
            trees[key] = (sel, *bvh_of(sel))
        sel, tr, own = trees[key]
        same = [q for q in sel if q.name == p.name]
        if same and p.name:
            kk = ('n', p.name) + key
            if kk not in trees: trees[kk] = (same, *bvh_of(same))
            sel, tr, own = trees[kk]
        P, N, U, Vv = texels(p); H, W = U.shape; C = np.zeros((H, W, 3)); E = np.zeros((H, W, 3))
        for i in range(H):
            for j in range(W):
                loc, nn, idx, d = tr.find_nearest(Vector(P[i, j]))
                kq, r, c, t = own[idx]; q = sel[kq]; a, b = q.P[r, c], q.P[r, c + 1]; dd = q.P[r + 1, c]; cc = q.P[r + 1, c + 1]; L = np.array(loc)
                # inverse bilinear is overkill: project on the cell axes
                e1 = (b - a) + (cc - dd); e2 = (dd - a) + (cc - b); fu = clamp((L - (a + dd) / 2) @ e1 / max(1e-12, e1 @ e1) * 2); fv = clamp((L - (a + b) / 2) @ e2 / max(1e-12, e2 @ e2) * 2)
                u, v = uv_of(q, mix(q.us[c], q.us[c + 1], fu), mix(q.vs[r], q.vs[r + 1], fv), 1)
                x, y = min(src.shape[1] - 1, int(u / f)), min(src.shape[0] - 1, int(v / f))
                C[i, j] = src[y, x]; E[i, j] = srg[y, x]
        x, y, aa, bb = p.at
        if p.turn: C, E = C.transpose(1, 0, 2), E.transpose(1, 0, 2)
        out[y:y + bb, x:x + aa] = C; og[y:y + bb, x:x + aa] = E; fill[y:y + bb, x:x + aa] = True
    return bleed(out, fill), og

def png(A):
    A = (clamp(A) * 255 + .5).astype(np.uint8); h, w = A.shape[:2]
    raw = np.concatenate([np.zeros((h, 1), np.uint8), A.reshape(h, -1)], 1).tobytes()
    def ch(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    return b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw, 9)) + ch(b'IEND', b'')

def assemble(m, bones, size):
    """Vertices with hard/soft normals, uvs, colours, weights, triangle list."""
    names = list(bones); out = dict(P=[], N=[], T=[], T2=[], C=[], J=[], W=[], I=[]); per = {}
    for p in m.parts:
        R, Cn, _ = p.P.shape; P = p.P; key = np.round(P / (.0004 * m.k)).astype(int); ids = {}
        wid = np.zeros((R, Cn), int)
        for i in range(R):
            for j in range(Cn): wid[i, j] = ids.setdefault(tuple(key[i, j]), len(ids))
        tris = []
        for i in range(R - 1):
            for j in range(Cn - 1):
                a, b, c, d = (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
                if np.linalg.norm(P[a] - P[c]) <= np.linalg.norm(P[b] - P[d]) + 1e-6: q = [(a, b, c), (a, c, d)]
                else: q = [(a, b, d), (b, c, d)]
                for t in q:
                    if len({wid[x] for x in t}) == 3:
                        n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]); l = np.linalg.norm(n)
                        if l > 1e-10 * m.k: tris.append((t, n, n / l))
        by = {}
        for f, (t, n, u) in enumerate(tris):
            for x in t: by.setdefault(wid[x], []).append(f)
        lim = cos(radians(p.crease)); vid = {}
        colr = lin(rgb(p.color)) if p.tint else V(1, 1, 1)
        base = p.bone
        cache = {}
        def weights(pos, x):
            w = base(pos) if callable(base) else {base: 1.} if isinstance(base, str) else base
            w = sorted(w.items(), key=lambda q: -q[1])[:4]; s = sum(q[1] for q in w); return [(names.index(b), v / s) for b, v in w]
        group = {}                                   # smoothing: flood over edges flatter than the crease
        for w, fs in by.items():
            par = {f: f for f in fs}
            def root(f):
                while par[f] != f: f = par[f]
                return f
            edges = {}
            for f in fs:
                for x in tris[f][0]:
                    if wid[x] != w: edges.setdefault(wid[x], []).append(f)
            for e in edges.values():
                for g in e[1:]:
                    if tris[g][2].dot(tris[e[0]][2]) > lim: par[root(g)] = root(e[0])
            sums = {}
            for f in fs: r = root(f); sums[r] = sums.get(r, 0) + tris[f][1]
            for f in fs: group[(w, f)] = norm(sums[root(f)])
        for fi, (t, n, u) in enumerate(tris):
            for x in t:
                nn = group[(wid[x], fi)]
                kx = (x, tuple(np.round(nn * 40).astype(int)))
                if kx not in vid:
                    vid[kx] = len(out['P']); out['P'].append(P[x]); out['N'].append(nn)
                    out['T'].append(uv_of(p, p.us[x[1]], p.vs[x[0]], size)); out['T2'].append((p.group / 16., float(p.opt)))
                    out['C'].append((*colr, p.tint))
                    if x not in cache: cache[x] = weights(P[x], x)
                    w = cache[x] + [(0, 0.)] * (4 - len(cache[x])); out['J'].append([a for a, _ in w]); out['W'].append([b for _, b in w])
                out['I'].append(vid[kx])
        per[(p.group, p.opt)] = per.get((p.group, p.opt), 0) + len(tris)
    return out, per

def export(path, m, bones, img, glow, clips=None, glow_size=256, fps=30, material='char', dye=None):
    """Own glb writer: exact control over UV2, colour alpha, weights and tracks. clips: {name: {bone: (T, R, S)}} arrays per frame."""
    M, per = assemble(m, bones, img.shape[0]); names = list(bones); buf = bytearray(); views = []; acc = []
    def view(raw, target=None):
        v = dict(buffer=0, byteOffset=len(buf), byteLength=len(raw)); views.append(v if not target else {**v, 'target': target}); buf.extend(raw); buf.extend(bytes(-len(buf) % 4)); return len(views) - 1
    def ac(A, kind, dt='f4', target=None, mm=False, nrm=False):
        A = np.asarray(A, dtype='<' + dt); o = dict(bufferView=view(A.tobytes(), target), componentType={'f4': 5126, 'u1': 5121, 'u2': 5123, 'u4': 5125}[dt], count=len(A), type=kind)
        if mm: o.update(min=np.atleast_1d(A.min(0)).tolist(), max=np.atleast_1d(A.max(0)).tolist())
        if nrm: o['normalized'] = True
        acc.append(o); return len(acc) - 1
    C = np.array(M['C']); W = (np.array(M['W']) * 255).round().astype(int); W[:, 0] += 255 - W.sum(1)
    at = dict(POSITION=ac(M['P'], 'VEC3', target=34962, mm=True), NORMAL=ac(M['N'], 'VEC3', target=34962), TEXCOORD_0=ac(M['T'], 'VEC2', target=34962), TEXCOORD_1=ac(M['T2'], 'VEC2', target=34962),
              COLOR_0=ac((C * 255).round(), 'VEC4', 'u1', 34962, nrm=True), JOINTS_0=ac(M['J'], 'VEC4', 'u1', 34962), WEIGHTS_0=ac(W, 'VEC4', 'u1', 34962, nrm=True))
    I = np.array(M['I']); ty = 'u2' if len(M['P']) < 65536 else 'u4'; prim = [(I, 0)]
    if dye:                                          # tint slot A gets its own surface with the material "tint", white in the atlas and in the vertex colour
        t = (C[I.reshape(-1, 3)[:, 0], 3] > .83).repeat(3); prim = [(I[~t], 0), (I[t], 1)]
    prim = [dict(attributes=at, indices=ac(i, 'SCALAR', ty, 34963), material=k) for i, k in prim]
    nodes = []; inv = []
    for b, (pos, par) in bones.items():
        q = V(pos) - (V(bones[par][0]) if par else 0); nd = dict(name=b, translation=[float(x) for x in q]); ch = [i for i, c in enumerate(names) if bones[c][1] == b]
        if ch: nd['children'] = ch
        nodes.append(nd); inv.append([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -pos[0], -pos[1], -pos[2], 1])
    nm = os.path.basename(path)[:-4]; nodes.append(dict(mesh=0, skin=0, name=nm))
    mat = dict(name=material, pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.85, baseColorTexture=dict(index=0)))
    images = [dict(bufferView=view(png(img)), mimeType='image/png', name=nm + '_atlas')]; tex = [dict(source=0, sampler=0)]
    if glow.max() > 0:
        s = img.shape[0]; f = max(1, s // glow_size); g = glow.reshape(s // f, f, s // f, f, 3).mean((1, 3)); g = np.maximum(g, glow.reshape(s // f, f, s // f, f, 3).max((1, 3)) * .8)
        images.append(dict(bufferView=view(png(g)), mimeType='image/png', name=nm + '_glow')); tex.append(dict(source=1, sampler=0)); mat.update(emissiveTexture=dict(index=1), emissiveFactor=[1, 1, 1])
    mats = [mat] + ([dict(json.loads(json.dumps(mat)), name='tint')] if dye else [])
    if dye: mats[1]['pbrMetallicRoughness']['baseColorFactor'] = [*map(float, lin(rgb(dye))), 1.]
    anims = []
    for cn, tr in (clips or {}).items():
        N = len(next(iter(tr.values()))[1]); tm = ac(np.arange(N) / fps, 'SCALAR', mm=True); acc[tm]['min'] = [0.]; acc[tm]['max'] = [(N - 1) / fps]; chn = []; smp = []
        for i, b in enumerate(names):
            if b not in tr: continue
            T, Rr, Sc = tr[b]; rest = nodes[i]['translation']
            for path_, A, r0, kind in (('translation', T, rest, 'VEC3'), ('rotation', Rr, [0, 0, 0, 1], 'VEC4'), ('scale', Sc, [1, 1, 1], 'VEC3')):
                if A is None: continue
                A = np.asarray(A)
                if np.abs(A - np.array(r0)).max() < 1e-5: continue
                if path_ == 'rotation':
                    A = A.copy()
                    for f in range(1, len(A)):
                        if A[f] @ A[f - 1] < 0: A[f] *= -1
                chn.append(dict(sampler=len(smp), target=dict(node=i, path=path_))); smp.append(dict(input=tm, output=ac(A, kind), interpolation='LINEAR'))
        anims.append(dict(name=cn, channels=chn, samplers=smp))
    doc = dict(asset=dict(version='2.0', generator='chars_lib'), scene=0, scenes=[dict(nodes=[0, len(names)])], nodes=nodes, skins=[dict(joints=list(range(len(names))), skeleton=0, inverseBindMatrices=ac(inv, 'MAT4'))],
               meshes=[dict(name=nm, primitives=prim)], materials=mats, images=images, textures=tex, samplers=[dict(magFilter=9729, minFilter=9987)], accessors=acc, bufferViews=views)
    if anims: doc['animations'] = anims
    doc['buffers'] = [dict(byteLength=len(buf))]
    raw = json.dumps(doc, separators=(',', ':')).encode(); raw += b' ' * (-len(raw) % 4)
    os.makedirs(os.path.dirname(path), exist_ok=True); tmp = path + '.tmp'
    with open(tmp, 'wb') as f: f.write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(raw) + len(buf), len(raw), 0x4e4f534a) + raw + struct.pack('<II', len(buf), 0x004e4942) + buf)
    os.replace(tmp, path)
    tris = len(M['I']) // 3
    print(f'{nm}: {tris} tris, {len(M["P"])} verts, {len(names)} bones, {len(anims)} clips, {os.path.getsize(path) // 1024} KB, groups {({k[0]: v for k, v in sorted(per.items())})}')
    return dict(tris=tris, verts=len(M['P']), groups={int(k[0]): v for k, v in per.items() if k[1]}, base=sum(v for k, v in per.items() if not k[1]))
