"""Geometry helpers for the architecture kit. A module is built from chunky primitives with bevels, then written to one glb per theme.
Space: Godot axes (x right, y up, z towards the viewer = into the room). A wall module has its back at z=0 and is centred on x=0, floor y=0.
Vertex data: COLOR_0 rgb = tint (gamma, 0.5 texture mean), a = shade (1 clean, lower = painted shadow), UV0 = metres, UV1 = (texture layer, glow code)."""
import math, os, random
import numpy as np

LAYERS = ['paint', 'planks', 'beam', 'dockwood', 'cobble', 'brick', 'ashlar', 'plaster', 'pooltile', 'wardtile', 'checker', 'terrazzo',
          'funkcarpet', 'rug', 'plate', 'rust', 'shingle', 'moss', 'concrete', 'damask', 'stripes', 'flagstone', 'books', 'canvas']
L = {n: i for i, n in enumerate(LAYERS)}
PI = math.pi
# glow codes, see world.gdshader
LIT, POWER, NEON = 1.0, 2.0, 3.0


def col(c, k=1.0):
    if isinstance(c, str):
        c = c.lstrip('#'); c = [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return np.clip(np.array(c, float) * k, 0, 1)


def rot(rx=0.0, ry=0.0, rz=0.0):
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


class M:
    """One mesh under construction. push/pop a transform, add primitives."""

    def __init__(s, seed=1):
        s.p, s.n, s.c, s.uv, s.uv2, s.t = [], [], [], [], [], []
        s.r = random.Random(seed); s.X = [(np.eye(3), np.zeros(3))]
        s.shade_y = None            # (y0, y1, dark): darker towards y0

    def push(s, x=0, y=0, z=0, rx=0, ry=0, rz=0, sc=1.0):
        A, b = s.X[-1]; s.X.append((A @ rot(rx, ry, rz) * sc, A @ np.array([x, y, z], float) + b)); return s

    def pop(s): s.X.pop(); return s

    def face(s, pts, c, layer, glow=0.0, shade=1.0, nrm=None, uvs=None, axis=None):
        """Convex polygon, counter clockwise seen from outside. pts in local space."""
        A, b = s.X[-1]; q = [np.array(p, float) for p in pts]
        n = np.cross(q[1] - q[0], q[2] - q[0]); ln = np.linalg.norm(n)
        if ln < 1e-9 and len(q) > 3: n = np.cross(q[2] - q[0], q[3] - q[0]); ln = np.linalg.norm(n)
        if ln < 1e-9: return
        n = n / ln; i0 = len(s.p); a = np.abs(n); k = int(np.argmax(a)) if axis is None else axis
        for j, p in enumerate(q):
            w = A @ p + b; nn = n if nrm is None else np.array(nrm[j], float); wn = A @ nn; wn = wn / np.linalg.norm(wn)
            s.p.append(w); s.n.append(wn); sh = shade if not isinstance(shade, (list, tuple)) else shade[j]
            if s.shade_y: y0, y1, d = s.shade_y; sh = sh * (d + (1 - d) * min(1, max(0, (w[1] - y0) / (y1 - y0))))
            s.c.append((*c, sh)); s.uv2.append((float(L[layer]), glow))
            if uvs is not None: s.uv.append(uvs[j])
            elif k == 0: s.uv.append((p[2], -p[1]))
            elif k == 1: s.uv.append((p[0], p[2]))
            else: s.uv.append((p[0], -p[1]))
        for j in range(1, len(q) - 1): s.t.append((i0, i0 + j, i0 + j + 1))

    def box(s, x, y, z, w, h, d, c='#888888', layer='paint', bev=.02, wob=.0, glow=0.0, rx=0, ry=0, rz=0, grain='auto', dark=.72, edge=1.22, taper=1.0, skip='', var=.05, taperz=None):
        """Bevelled box, centre x,y,z. wob moves corners (crooked). grain: axis the wood runs along. skip: faces not needed, letters of -x+x-y+y-z+z as l r d u b f."""
        s.push(x, y, z, rx, ry, rz); c = col(c, 1 + (s.r.random() - .5) * 2 * var); e = col(c, edge); b = min(bev, w * .45, h * .45, d * .45); H = np.array([w, h, d]) / 2; tz = taper if taperz is None else taperz
        cor = {}
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    t = taper if sy > 0 else 1; t2 = tz if sy > 0 else 1
                    cor[sx, sy, sz] = np.array([sx * H[0] * t, sy * H[1], sz * H[2] * t2]) + np.array([s.r.uniform(-1, 1) for _ in range(3)]) * wob
        if grain == 'auto' and layer in ('brick', 'ashlar', 'wardtile', 'pooltile', 'checker'): grain = 'h'          # courses lie flat
        g = {'x': 0, 'y': 1, 'z': 2, 'h': 3}[grain] if grain != 'auto' else int(np.argmax([w, h, d])); off = (s.r.random() * 3, s.r.random() * 3)
        def v(sx, sy, sz, ax):          # corner pulled in on the two axes that are not ax
            p = cor[sx, sy, sz].copy(); sg = (sx, sy, sz)
            for k in range(3):
                if k != ax: p[k] -= sg[k] * b
            return p
        def uv(p, n):
            k = int(np.argmax(np.abs(n))); o = [i for i in range(3) if i != k]
            if g == 3: a = 0 if k != 0 else 2; bb = 1 if k != 1 else 2; return (p[a] + off[0], p[bb] + off[1])
            if g in o: a = g; bb = o[0] if o[1] == g else o[1]; return (p[a] + off[0], p[bb] + off[1])
            return (p[o[0]] + off[0], p[o[1]] + off[1])
        def put(ps, n, cc, sh):
            pv = [np.asarray(p) for p in ps]; nn = np.cross(pv[1] - pv[0], pv[2] - pv[0])
            if np.dot(nn, n) < 0: pv = pv[::-1]; sh = sh[::-1] if isinstance(sh, list) else sh
            s.face(pv, cc, layer, glow, sh, None, [uv(p, n) for p in pv])
        names = {(0, -1): 'l', (0, 1): 'r', (1, -1): 'd', (1, 1): 'u', (2, -1): 'b', (2, 1): 'f'}
        for ax in range(3):
            o = [i for i in range(3) if i != ax]
            for sg in (-1, 1):
                if names[ax, sg] in skip: continue
                ps = []; sh = []
                for a, bb in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = [0, 0, 0]; q[ax] = sg; q[o[0]] = a; q[o[1]] = bb; ps.append(v(*q, ax)); sh.append(dark if q[1] < 0 else 1.0)
                n = np.zeros(3); n[ax] = sg; put(ps, n, c, sh if ax != 1 else (1.0 if sg > 0 else dark * .8))
        if b > .001:
            for ax in range(3):         # the 12 edges
                o = [i for i in range(3) if i != ax]
                for a in (-1, 1):
                    for bb in (-1, 1):
                        if names[o[0], a] in skip and names[o[1], bb] in skip: continue
                        q0 = [0, 0, 0]; q0[o[0]] = a; q0[o[1]] = bb; q1 = list(q0); q0[ax] = -1; q1[ax] = 1
                        n = np.zeros(3); n[o[0]] = a; n[o[1]] = bb; up = q0[1] if ax != 1 else 0
                        put([v(*q0, o[0]), v(*q1, o[0]), v(*q1, o[1]), v(*q0, o[1])], n * .7, e if up >= 0 else c, 1.0 if up >= 0 else dark)
            for q in cor:
                if any(names[k, q[k]] in skip for k in range(3)): continue
                put([v(*q, 0), v(*q, 1), v(*q, 2)], np.array(q) * .577, e if q[1] > 0 else c, 1.0 if q[1] > 0 else dark)
        s.pop(); return s

    def lathe(s, prof, c='#888888', layer='paint', seg=12, x=0, y=0, z=0, rx=0, ry=0, rz=0, glow=0.0, smooth=True, a0=0.0, a1=2 * PI, cols=None, sq=1.0, var=.04, shade=1.0, grain=False):
        """Revolve [(r, y), ...] bottom to top around y. A repeated point makes a hard edge. cols: colour per ring segment."""
        s.push(x, y, z, rx, ry, rz); c = col(c, 1 + (s.r.random() - .5) * 2 * var); closed = abs(a1 - a0 - 2 * PI) < 1e-6; o = s.r.random() * 3
        for i in range(len(prof) - 1):
            (r0, y0), (r1, y1) = prof[i], prof[i + 1]
            if abs(r0 - r1) + abs(y0 - y1) < 1e-6: continue
            cc = c if not cols or cols[i] is None else col(cols[i]); nr, ny = (y1 - y0), -(r1 - r0); ln = math.hypot(nr, ny); nr /= ln; ny /= ln; sl = math.hypot(r1 - r0, y1 - y0)
            for k in range(seg):
                a, b = a0 + (a1 - a0) * k / seg, a0 + (a1 - a0) * (k + 1) / seg; ca, sa, cb, sb = math.sin(a), math.cos(a) * sq, math.sin(b), math.cos(b) * sq
                P = [(r0 * ca, y0, r0 * sa), (r0 * cb, y0, r0 * sb), (r1 * cb, y1, r1 * sb), (r1 * ca, y1, r1 * sa)]; m = (a + b) / 2
                N = [(nr * ca, ny, nr * sa), (nr * cb, ny, nr * sb), (nr * cb, ny, nr * sb), (nr * ca, ny, nr * sa)] if smooth else [(nr * math.sin(m), ny, nr * math.cos(m))] * 4
                rr = max(r0, r1, .05); U = [(rr * a + o, -y0), (rr * b + o, -y0), (rr * b + o, -y1), (rr * a + o, -y1)] if abs(ny) < .8 else [(p[0] + o, p[2]) for p in P]
                if grain: U = [(q[1], q[0]) for q in U]
                if r0 < 1e-5: P, N, U = P[1:] , N[1:], U[1:]
                elif r1 < 1e-5: P, N, U = P[:3], N[:3], U[:3]
                s.face(P, cc, layer, glow, shade, N, U)
        s.pop(); return s

    def cyl(s, x, y, z, r, h, c='#888888', layer='paint', seg=12, bev=.02, glow=0.0, rx=0, ry=0, rz=0, r2=None, smooth=True, sq=1.0, grain=False, shade=1.0, open=False):
        """Centre x,y,z, along y before rotation."""
        r2 = r if r2 is None else r2; b = min(bev, r * .4, h * .4); ce = [None, None, None, None, None]
        p = [(0, -h / 2), (r - b, -h / 2), (r - b, -h / 2), (r, -h / 2 + b), (r, -h / 2 + b), (r2, h / 2 - b), (r2, h / 2 - b), (r2 - b, h / 2), (r2 - b, h / 2), (0, h / 2)]
        if open: p = p[2:-2]
        return s.lathe(p, c, layer, seg, x, y, z, rx, ry, rz, glow, smooth, sq=sq, grain=grain, shade=shade)

    def ball(s, x, y, z, r, c='#888888', layer='paint', seg=10, rings=6, glow=0.0, sx=1, sy=1, sz=1, lump=0.0, rz=0):
        s.push(x, y, z, 0, 0, rz); c = col(c); g = {}
        def pt(i, k):
            k %= seg
            if (i, k) not in g: a = -PI / 2 + PI * i / rings; q = 2 * PI * k / seg; f = 1 + (s.r.random() - .5) * 2 * lump if 0 < i < rings else 1; g[i, k] = np.array([math.cos(a) * math.sin(q) * sx * r * f, math.sin(a) * sy * r * f, math.cos(a) * math.cos(q) * sz * r * f])
            return g[i, k]
        for i in range(rings):
            for k in range(seg):
                P = [pt(i, k), pt(i, k + 1), pt(i + 1, k + 1), pt(i + 1, k)]
                if i == 0: P = [P[0], P[2], P[3]]
                elif i == rings - 1: P = P[:3]
                N = [np.array([p[0] / sx ** 2, p[1] / sy ** 2, p[2] / sz ** 2]) + 1e-9 for p in P] if lump == 0 else None
                s.face(P, c, layer, glow, 1.0 if i > rings / 2 - 1 else .8, N)
        s.pop(); return s

    def tube(s, pts, r, c='#333333', layer='paint', seg=6, glow=0.0, caps=True, shade=1.0):
        """Round tube through points."""
        pts = [np.array(p, float) for p in pts]; c = col(c); rings = []; up = np.array([0, 1, 0.0]); dist = 0; ds = []
        for i, p in enumerate(pts):
            d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d) + 1e-9
            a = np.cross(d, up if abs(d[1]) < .9 else np.array([1, 0, 0.0])); a /= np.linalg.norm(a); b = np.cross(d, a)
            rings.append([(p + (a * math.cos(q) + b * math.sin(q)) * r, a * math.cos(q) + b * math.sin(q)) for q in [2 * PI * k / seg for k in range(seg)]])
            if i: dist += np.linalg.norm(p - pts[i - 1])
            ds.append(dist)
        for i in range(len(pts) - 1):
            for k in range(seg):
                k2 = (k + 1) % seg; A, B, C, D = rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]; w = 2 * PI * r / seg
                s.face([A[0], B[0], C[0], D[0]], c, layer, glow, shade, [A[1], B[1], C[1], D[1]], [(ds[i], k * w), (ds[i], (k + 1) * w), (ds[i + 1], (k + 1) * w), (ds[i + 1], k * w)])
        if caps: s.face([q[0] for q in rings[0]][::-1], c, layer, glow); s.face([q[0] for q in rings[-1]], c, layer, glow)
        return s

    def ring(s, x, y, z, R, r, c='#888888', layer='paint', seg=20, ts=6, glow=0.0, rx=0, ry=0, a0=0.0, a1=2 * PI):
        """Torus in the xy plane."""
        s.push(x, y, z, rx, ry); n = seg; full = abs(a1 - a0 - 2 * PI) < 1e-6; c = col(c)
        P = lambda i, k: (np.array([math.cos(a0 + (a1 - a0) * i / n) * (R + r * math.cos(2 * PI * k / ts)), math.sin(a0 + (a1 - a0) * i / n) * (R + r * math.cos(2 * PI * k / ts)), r * math.sin(2 * PI * k / ts)]))
        N = lambda i, k: (np.array([math.cos(a0 + (a1 - a0) * i / n) * math.cos(2 * PI * k / ts), math.sin(a0 + (a1 - a0) * i / n) * math.cos(2 * PI * k / ts), math.sin(2 * PI * k / ts)]))
        for i in range(n):
            for k in range(ts): q = [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]; s.face([P(*a) for a in q], c, layer, glow, 1.0, [N(*a) for a in q])
        s.pop(); return s

    def slab(s, poly, z0, z1, c='#888888', layer='paint', bev=.015, glow=0.0, edge=1.2, back=False, grain='x', shade=1.0):
        """Extruded polygon (counter clockwise xy) from z0 to z1 with a bevel on the front."""
        c = col(c, 1 + (s.r.random() - .5) * .08); e = col(c, edge); n = len(poly); P = np.array(poly, float); cen = P.mean(0); ins = []
        for i in range(n):
            a, b, d = P[i - 1], P[i], P[(i + 1) % n]; e1 = (b - a) / (np.linalg.norm(b - a) + 1e-9); e2 = (d - b) / (np.linalg.norm(d - b) + 1e-9); m = np.array([-e1[1], e1[0]]) + np.array([-e2[1], e2[0]]); m = m / (np.linalg.norm(m) + 1e-9); k = max(.35, m @ np.array([-e1[1], e1[0]])); ins.append(b + m * bev / k)
        g = lambda p: (p[0], -p[1]) if grain == 'x' else (p[1], p[0])
        s.face([(p[0], p[1], z1) for p in ins], c, layer, glow, shade, None, [g(p) for p in ins]) if _convex(P) else [s.face([(ins[i][0], ins[i][1], z1) for i in t], c, layer, glow, shade, None, [g(ins[i]) for i in t]) for t in _ears(P)]
        for i in range(n):
            j = (i + 1) % n; a, b, ai, bi = P[i], P[j], ins[i], ins[j]; d = np.hypot(*(b - a))
            s.face([(*a, z1 - bev), (*b, z1 - bev), (*bi, z1), (*ai, z1)], e, layer, glow, shade, None, [(0, 0), (d, 0), (d, bev), (0, bev)])
            s.face([(*a, z0), (*b, z0), (*b, z1 - bev), (*a, z1 - bev)], c, layer, glow, shade * .85, None, [(0, 0), (d, 0), (d, z1 - z0), (0, z1 - z0)])
        if back: s.face([(p[0], p[1], z0) for p in P][::-1], c, layer, glow, .6) if _convex(P) else None
        return s

    def nail(s, x, y, z, r=.018, c='#3a3a44', rx=PI / 2, ry=0): return s.lathe([(r, 0), (r * .75, r * .5), (0, r * .7)], c, 'paint', 6, x, y, z, rx, ry)

    def bolt(s, x, y, z, r=.03, c='#6a6a78', ry=0): return s.lathe([(r, 0), (r, r * .6), (r, r * .6), (r * .7, r * .85), (r * .7, r * .85), (0, r * .85)], c, 'paint', 6, x, y, z, PI / 2, ry, smooth=False)


def _convex(P):
    n = len(P); return all((P[(i + 1) % n][0] - P[i][0]) * (P[(i + 2) % n][1] - P[(i + 1) % n][1]) - (P[(i + 1) % n][1] - P[i][1]) * (P[(i + 2) % n][0] - P[(i + 1) % n][0]) > -1e-9 for i in range(n))


def _ears(P):
    ix = list(range(len(P))); out = []; cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); guard = 0
    while len(ix) > 3 and guard < 500:
        for k in range(len(ix)):
            guard += 1; a, b, c = ix[k - 1], ix[k], ix[(k + 1) % len(ix)]
            if cr(P[a], P[b], P[c]) <= 1e-12: continue
            if any(cr(P[a], P[b], P[q]) >= 0 and cr(P[b], P[c], P[q]) >= 0 and cr(P[c], P[a], P[q]) >= 0 for q in ix if q not in (a, b, c)): continue
            out.append((a, b, c)); ix.pop(k); break
        else: break
    return out + [tuple(ix[:3])]


def write(path, parts):
    """parts: {name: M}. One glb, one mesh per part, all at the origin."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); mat = bpy.data.materials.new('kit')
    for name, m in parts.items():
        if not m.t: print('EMPTY', name); continue
        P = np.array(m.p); Nn = np.array(m.n); T = np.array(m.t); conv = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)       # Godot -> Blender axes
        me = bpy.data.meshes.new(name); me.vertices.add(len(P)); me.vertices.foreach_set('co', conv(P).ravel()); me.loops.add(len(T) * 3); me.loops.foreach_set('vertex_index', T.ravel()); me.polygons.add(len(T))
        me.polygons.foreach_set('loop_start', np.arange(len(T)) * 3); me.update(calc_edges=True); fl = T.ravel()
        for nm, src in (('UV0', m.uv), ('UV1', m.uv2)):
            a = np.array(src)[fl]; a = np.stack([a[:, 0], 1 - a[:, 1]], 1); me.uv_layers.new(name=nm).data.foreach_set('uv', a.ravel())
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(m.c).ravel()); me.color_attributes.active_color = ca
        me.normals_split_custom_set(conv(Nn)[fl].tolist()); me.materials.append(mat); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    tmp = os.path.join(os.path.dirname(path), '.tmp', os.path.basename(path)); os.makedirs(os.path.dirname(tmp), exist_ok=True)   # Godot skips dot folders
    bpy.ops.export_scene.gltf(filepath=tmp, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_materials='EXPORT', export_yup=True, export_animations=False, export_apply=False); os.replace(tmp, path)          # an import elsewhere must not read half a file
    print('KIT', path.split('/')[-1], len(parts), 'parts', sum(len(m.t) for m in parts.values()), 'tris')
