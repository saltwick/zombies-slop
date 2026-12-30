"""Four legged cast: hound (the wrong poodle) and llama (SUGAR CRASH, a pinata). Skeleton, models and clips."""
from chars_human import *
import chars_anim as A
from chars_anim import Pose, Rig, keyed, P, foot_cycle, S, C, ss, lerp, EASE

class QBody:
    """Joints are written for the left side. Front legs: arm fore fpaw, hind legs: thigh shin foot (the hock)."""
    def __init__(s, k, J, size=1.):
        class Sp: pass
        s.s = Sp(); s.s.k = k; f = lambda p: tuple(float(x) * size for x in p); par = dict(hips='root', spine='hips', chest='spine', neck='chest', head='neck', jaw='head', ear_l='head', ear_r='head', tail='hips', tail2='tail')
        B = {'root': ((0., 0., 0.), None)}
        for n in ('hips', 'spine', 'chest', 'neck', 'head', 'jaw', 'ear', 'tail', 'tail2', 'arm', 'fore', 'fpaw', 'thigh', 'shin', 'foot'):
            if n not in J: continue
            for q, t in (SIDES if n in ('ear', 'arm', 'fore', 'fpaw', 'thigh', 'shin', 'foot') else ((1, ''),)):
                p = f(J[n]); nm = n + ('_' + t if t else ''); up = {'arm': 'chest', 'fore': 'arm_' + t, 'fpaw': 'fore_' + t, 'thigh': 'hips', 'shin': 'thigh_' + t, 'foot': 'shin_' + t}.get(n) or par[nm]; B[nm] = ((p[0] * q, p[1], p[2]), up)
        s.B = B; s.J = {b: V(p) for b, (p, _) in B.items()}; j = s.J
        s.limbs = {**{'foot_' + t: ('thigh_' + t, 'shin_' + t, None, J['ball'][1] * size, J['ball'][1] * .1 * size) for t in 'lr'}, **{'fpaw_' + t: ('arm_' + t, 'fore_' + t, (.12, -.2, -1), J['ball'][0] * size, J['ball'][0] * .5 * size) for t in 'lr'}}
        bl = .10 * k; s.torso = chain([('hips', j['hips']), ('spine', j['spine']), ('chest', j['chest']), (None, j['chest'] + V(0, .0, .3 * k))], bl)
        s.neckw = chain([('chest', j['neck'] - (j['head'] - j['neck']) * .6), ('neck', j['neck']), ('head', j['head']), (None, j['head'] + (j['head'] - j['neck']))], .05 * k)
        s.fl = {t: chain([('arm_' + t, j['arm_' + t]), ('fore_' + t, j['fore_' + t]), ('fpaw_' + t, j['fpaw_' + t]), (None, j['fpaw_' + t] - V(0, .1 * k, 0))], [0, .05 * k, .035 * k]) for t in 'lr'}
        s.hl = {t: chain([('thigh_' + t, j['thigh_' + t]), ('shin_' + t, j['shin_' + t]), ('foot_' + t, j['foot_' + t]), (None, j['foot_' + t] - V(0, .1 * k, -.04 * k))], [0, .05 * k, .035 * k]) for t in 'lr'}
        s.tail = chain([('tail', j['tail']), ('tail2', j['tail2']), (None, j['tail2'] * 2 - j['tail'])], .05 * k)

# ================================================================ hound
def fluff(k=1., dirt='6a4a5e'):
    """Curly pom-pom paint: little spirals."""
    def f(c):
        s = .040 * k; x, y = c.A / s, c.L / s; x = x + .5 * (np.floor(y) % 2); q = cells(x, y, 1.); u, v = x % 1 - .5, y % 1 - .5; r = np.hypot(u, v); a = np.arctan2(v, u) * (1 - 2 * (q > .5))
        w = np.sin(r * 20 + a + q * 6); mul(c, clamp(-w) * .55, (.74, .68, .80)); mul(c, clamp(w) * .5, (1.14, 1.12, 1.08)); mul(c, smooth(.38, .62, r) * .6, (.70, .64, .76)); over(c, clamp(wave(c, k * .8, 4) - .3) * .45, dirt)
    return f
def pom(m, c, r, col, bone, name='pom', n=12, h=8, seed=0., k=1., amp=.10, **kw):
    r = V(r, r, r) if np.isscalar(r) else V(r)
    p = m.ball(c, r, col, n, h, name=name, tint='a', paint=fluff(k), bone=bone, crease=80, keep=True, **kw)
    q = p.P - V(c); d = q / np.maximum(1e-6, np.linalg.norm(q / r, axis=-1, keepdims=True)) / r
    lump = np.sin(d[..., 0] * 7 + seed) * np.sin(d[..., 1] * 8 + seed * 2.) + np.sin(d[..., 2] * 8 + seed * 3) * np.sin(d[..., 0] * 5 + 1); p.P = V(c) + q * (1 + amp * lump[..., None] * (1 if m.q < 2 else .4)); return p

HOUND_K = .93
def hound(q):
    K_ = HOUND_K; b = QBody(1., dict(hips=(0, .62, -.34), spine=(0, .645, -.10), chest=(0, .63, .16), neck=(0, .74, .34), head=(0, .90, .47), jaw=(0, .875, .52), ear=(.095, .985, .45), tail=(0, .69, -.45), tail2=(0, .84, -.56),
        arm=(.115, .555, .24), fore=(.130, .345, .17), fpaw=(.130, .125, .225), thigh=(.105, .56, -.335), shin=(.130, .355, -.225), foot=(.130, .175, -.42), ball=(.075, .115)), K_)
    m = Model(q, 1.); sk, bl = 'e0a3a0', '7a4a86'; fur, red = 'ff8fc4', 'c8323c'; g = lambda *a: V(*a) * K_; sp = skin(bl, .8)
    # greyhound body: deep ribcage, no waist, bony rump
    m.tube([g(0, .62, -.475), g(0, .625, -.37), g(0, .655, -.20), g(0, .66, -.06), g(0, .615, .10), g(0, .605, .22), g(0, .655, .30)], [(.060, .070), (.115, .120), (.092, .092), (.088, .090), (.130, .165), (.128, .165), (.075, .10)], sk, 14, 2, front=(0, 1, 0), name='body', tint='skin', paint=sp, bone=b.torso, keep=True, res=1.25,
           brushes=[(g(0, .80, z), (.03, .05, .035), (0, .018, 0)) for z in (-.36, -.27, -.18, -.09, 0)])
    m.tube([g(0, .66, .27), g(0, .76, .36), g(0, .87, .44), g(0, .94, .47)], [(.095, .105), (.080, .085), (.070, .075), (.06, .06)], sk, 10, 2, front=(0, 0, 1), name='neck', tint='skin', paint=sp, bone=b.neckw, keep=True)
    ribs(m, b, 'body', g(-.12, .62, .03), (-1, .1, 0), .17, .16, 3, bone='chest' if 0 else b.torso, k=.9)
    m.stitch(g(.118, .70, -.02), g(.125, .52, .04), 7, 'body', .02, '4a1f3c', .004); m.stitch(g(.06, .72, -.38), g(.12, .60, -.34), 5, 'body', .018, '4a1f3c', .004); m.stitch(g(-.05, .735, -.22), g(.05, .73, -.18), 5, 'body', .016, '4a1f3c', .004)
    m.patch('body', g(.09, .66, -.19), (1, .35, 0), .10, .09, 'f0c04a', roll=14, lift=.006, nu=2, nv=2, name='patch', paint=cloth(seam=False, dots=('d2553f', .02, .25)), bone=b.torso, lod=0)
    # legs: bare shins, pom cuffs, silly painted claws
    for s, t in SIDES:
        X_ = lambda p: V(p[0] * s, p[1], p[2])
        a, e, w = b.J['arm_' + t], b.J['fore_' + t], b.J['fpaw_' + t]
        m.tube([a + V(-s * .02, .05, -.01), a, mix(a, e, .55), e, mix(e, w, .35), w, w - V(0, .05, -.01)], [(.055, .085), (.056, .078), (.042, .055), (.034, .040), (.030, .034), (.026, .028), (.026, .028)], sk, 9, 2, front=(0, 0, 1), name='fl_' + t, tint='skin', paint=sp, bone=b.fl[t], keep=True)
        h, kn, hk = b.J['thigh_' + t], b.J['shin_' + t], b.J['foot_' + t]; toe = X_(g(.130, .05, -.335))
        m.tube([h + V(-s * .03, .06, -.02), h + V(0, -.02, .0), mix(h, kn, .6), kn, mix(kn, hk, .5), hk, mix(hk, toe, .5), toe], [(.055, .095), (.066, .108), (.052, .070), (.040, .046), (.030, .034), (.027, .032), (.026, .028), (.028, .028)], sk, 9, 2, front=(0, 0, 1), name='hl_' + t, tint='skin', paint=sp, bone=b.hl[t], keep=True)
        if t == 'l': m.tube([mix(e, w, x) for x in (.15, .35, .55)], [.043, .041, .040], 'e8dcc0', 9, 1, cap=('flat', 'flat'), name='wrap', paint=bandage(1., 'a33a4a'), bone=b.fl[t], lod=1)
        for c, bn, ky in ((w + V(0, .045, 0), b.fl[t], 'f'), (mix(hk, kn, .16), b.hl[t], 'h')): pom(m, c, (.080, .072, .080), fur, bn, 'cuff', 10, 6, s + (ky == 'f') * 2)
        for c, bn in ((V(w[0], .036, w[2] + .035), 'fpaw_' + t), (V(toe[0], .036, toe[2] + .02), 'foot_' + t)):
            m.ball(c, (.050, .036, .070), sk, 9, 5, name='paw_', tint='skin', paint=sp, bone=bn, keep=True, brushes=[(c + V(x, .01, .06), .02, (0, .006, .012)) for x in (-.028, 0, .028)])
            for x in (-.028, 0, .028): m.box(c + V(x, -.006, .074), (.017, .036, .018), 'ff5a8c', rot('x', 112), .3, taper=.35, name='claw', bone=bn, lod=1, n=4)
        pom(m, g(s * .085, .665, -.37), .088, fur, 'hips', 'rump', 10, 7, 3 + s)
    pom(m, g(0, .655, .315), (.185, .215, .175), fur, b.torso, 'mane', 14, 9, 1.3)
    # tail: thin and proud, one pom
    m.tube([g(0, .68, -.44), g(0, .77, -.52), g(0, .86, -.56), g(0, .96, -.55)], [.030, .023, .019, .017], sk, 7, 2, name='tail', tint='skin', paint=sp, bone=b.tail, front=(0, 0, 1), keep=True); pom(m, g(0, 1.0, -.545), .085, fur, 'tail2', 'tailpom', 10, 7, 5.)
    # collar with spikes and a bone tag
    a, d = g(0, .815, .395), norm(V(0, .11, .085)); m.tube([a - d * .022, a + d * .022], [(.088, .092), (.088, .092)], red, 14, 1, front=(0, 0, 1), cap=('bevel', 'bevel'), name='collar', tint='b', paint=leather(), bone='neck', keep=True); f_ = norm(np.cross(V(1, 0, 0), d))
    for i in range(8):
        o = V(sin(i * pi / 4), 0, 0) + f_ * cos(i * pi / 4) * (-1); o = norm(o)
        if i != (0 if f_[2] < 0 else 4): m.tube([a + o * .080, a + o * .150], [.018, .002], 'e6d9b0', 6, 1, name='spike', paint=metal(), bone='neck', cap=(None, None), lod=1, keep=True)
    m.box(a - d * .055 + V(0, 0, .098), (.075, .045, .014), 'e2a03e', rot('x', -20), .3, name='tag', paint=metal(), bone='neck', lod=1)
    # head: long snout, underbite, eyes that disagree
    with m.on(bone='head', tag='head_'):
        up = m.tube([g(0, .915, .385), g(0, .935, .47), g(0, .915, .575), g(0, .885, .67), g(0, .878, .775), g(0, .880, .835)], [(.055, .060), (.098, .092), (.080, .072), (.056, .046), (.052, .042), (.040, .034)], sk, 14, 2, front=(0, 1, 0), sq=2.3, name='skull', tint='skin', paint=lambda c: (sp(c), over(c, smooth(.02, -.03, c.N[..., 1] + .75) * (c.Z > .55 * K_), '5a1730')), res=1.6, keep=True, brushes=[(g(0, .95, .66), (.05, .03, .02), (0, .008, 0)), (g(0, .945, .72), (.05, .03, .02), (0, .008, 0))])
        m.ball(g(0, .905, .845), (.040, .032, .034), '2a1626', 9, 5, name='nose', keep=True, res=1.4)
        for i, (s, t) in enumerate(SIDES):
            r = (.046, .036)[i]; e = g(s * .052, .965, .575); m.ball(e + V(0, 0, -.004), r * 1.28, '3a1530', 9, 5, name='socket', lod=1)
            m.ball(e + V(0, .004, .014), r * 1.06, 'ffb21a', 10, 7, name='eye', glow=1., paint=eye_paint(V(s * (.05 if i else -.25), .0 if i else .12, 1), 'ff7a12', 'ffe9a0', r=.60, pupil=.45), res=2.2, brush=.3, shade=.25, keep=True)
            m.ball(e + V(0, .004, .013), r * 1.16, sk, 8, 3, R=rot('z', -s * 14) @ rot('x', -20), part=(8, 90), name='lid', tint='skin', paint=lambda c: over(c, smooth(.3, 0, c.V) * .7, bl), lod=0)
            m.tube([g(s * .008, .985, .640), g(s * .045, 1.010, .632), g(s * .100, 1.035, .575)], [(.012, .012), (.021, .017), (.006, .006)], '3a1f36', 6, 2, name='brow', paint=hairpaint, keep=True)
            for j, z in enumerate((.66, .72, .78)): m.box(g(s * .048, .850 - .004 * j, z), (.016, .030 + .008 * (j == 1), .018), 'fbeec6', rot('x', 180), .3, taper=.4, name='tooth', n=4, paint=toothp, lod=1)
        pom(m, g(0, 1.055, .445), (.118, .100, .112), fur, 'head', 'topknot', 12, 8, 2.)
        for s in (1, -1): m.box(g(s * .042, 1.125, .555), (.066, .052, .026), red, rot('z', s * 16) @ rot('y', s * 14), .3, name='bow', tint='b', paint=cloth(seam=False, dirt=0), lod=1)
        m.ball(g(0, 1.12, .565), .018, 'ffd23e', 6, 4, name='knot', lod=0)
    for s, t in SIDES:
        e = b.J['ear_' + t]; m.tube([e, e + V(s * .055, -.03, -.005), e + V(s * .080, -.115, .0)], [(.030, .014), (.036, .013), (.030, .012)], sk, 7, 2, front=(s, .4, 0), name='ear', tint='skin', paint=sp, bone='ear_' + t, keep=True); pom(m, e + V(s * .088, -.165, 0), (.056, .078, .062), fur, 'ear_' + t, 'earpom', 10, 7, s * 2. + 4)
    with m.on(bone='jaw', tag='jaw_'):
        m.tube([g(0, .862, .50), g(0, .818, .60), g(0, .800, .71), g(0, .806, .82), g(0, .826, .875)], [(.060, .030), (.066, .032), (.058, .030), (.052, .028), (.036, .020)], sk, 12, 2, front=(0, 1, 0), sq=2.4, name='bowl', tint='skin', paint=lambda c: (sp(c), over(c, smooth(.5, .8, c.N[..., 1]), '7a1c38')), res=1.4, keep=True)
        for s in (1, -1):
            m.box(g(s * .036, .878, .868), (.028, .105 if s > 0 else .085, .026), 'fbeec6', rot('z', -s * 9), .3, taper=.30, hide=-1, name='fang', paint=toothp, keep=True, res=1.3)
            for j, z in enumerate((.66, .73, .80)): m.box(g(s * .047, .835 + .006 * (j % 2), z), (.018, .036 + .012 * (j % 2), .018), 'fbeec6', rot('y', j * 9), .3, taper=.5, hide=-1, name='tooth', n=4, paint=toothp, lod=1)
        m.tube([g(0, .832, .62), g(.02, .845, .76), g(.052, .835, .845), g(.074, .765, .865), g(.078, .705, .85)], [(.034, .009), (.036, .010), (.034, .010), (.032, .010), (.018, .007)], 'f0627e', 7, 2, front=(0, 1, 0), name='tongue', keep=True)
    return m, b
HOUND_VARIANTS = [('pink', 0, None, None, None), ('mint', 0, '6fe0b0', '6a3fb0', 'c9a0b8'), ('lemon', 0, 'ffd84a', '2f6fd0', 'd99a86'), ('lilac', 0, 'b48aff', 'd23a4a', 'a8b0c8'), ('peach', 0, 'ffa66b', '1f9a8c', 'd9b0a0'), ('dirty', 0, 'e8dfd0', 'c8323c', 'b89ab0'), ('blue', 0, '6ab8ff', 'e8a02a', 'e0a3a0')]

# ================================================================ SUGAR CRASH
ORANGE, LIME, YELLOW, CREAM, CARD = 'ff7a1a', '9fe02a', 'ffd21f', 'fff2d6', 'c08a50'
def paper(k=1.):
    """Tissue paper fringe: cut strips, curled bright tips, dark roots."""
    def f(c):
        s = np.abs(((c.U * c.part.cuts) % 1) - .5) * 2; mul(c, smooth(.72, .98, s) * .75, (.58, .46, .52)); mul(c, smooth(.45, 0, c.V), (.72, .62, .66)); mul(c, smooth(.62, 1, c.V) * (.5 + .5 * cells(c.U * c.part.cuts, c.V * 0)), (1.22, 1.20, 1.14)); mul(c, (cells(c.U * c.part.cuts, c.V * 0, 5.) > .72) * .5, (.86, .84, .82))
    return f
def fringe(m, path, R, cols, n, step, bone, front=(0, 0, 1), name='fringe', start=.0, flare=1.10, tip=1.55, shift=0, squ=2.2, skip=None, stop=1.):
    """Rows of hanging paper along a tube. The path runs in the direction the paper hangs."""
    D = catmull(np.concatenate([np.array([V(p) for p in path]), np.array(R, float)], 1), 8); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(D[:, :3], axis=0), axis=1))]); T = np.gradient(D[:, :3], axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    f = V(front); F = []
    for t in T: f = norm(f - t * f.dot(t)); F.append(f)
    F = np.array(F); step = step * (1, 1.7, 3.)[m.q]; n = max(5, round(n * (1, .62, .4)[m.q])); num = max(1, round(L[-1] * (stop - start) / step)); a = np.linspace(0, 2 * pi, 2 * n + 1)
    def at(l): return [np.array([np.interp(l, L, A_[:, i]) for i in range(A_.shape[1])]) for A_ in (D, T, F)]
    for i in range(num):
        l = L[-1] * start + i * step; d, t, f = at(l); t = norm(t); f = norm(f - t * f.dot(t)); g = np.cross(t, f); d2 = at(min(L[-1], l + step))[0]; e = squ
        sh = (np.abs(np.cos(a)) ** e + np.abs(np.sin(a)) ** e) ** (-1 / e); ln = np.where(np.arange(2 * n + 1) % 2 == i % 2, 1., .55) * (1 + .12 * np.sin(np.arange(2 * n + 1) * 2.3 + i)); ln[-1] = ln[0]
        def ring(dd, kr, off): return dd[:3] + off[:, None] * t + (np.cos(a) * sh * dd[4] * kr)[:, None] * f + (np.sin(a) * sh * dd[3] * kr)[:, None] * g
        p = m.add(np.array([ring(d, 1.0, ln * 0 - .04 * step), ring(d2, flare, step * tip * ln - step)]), cols[(i + shift) % len(cols)], True, name, bone=bone, paint=paper(), crease=25, tol=0., keep=True, brush=.8); p.cuts = n * 2

def sweet(m, c, r, col, bone, R=None, kind=0, glow=.0):
    if kind == 0:                                                    # wrapped candy
        R = np.eye(3) if R is None else R; m.ball(c, (r * 1.1, r, r), col, 8, 5, R=R, name='sweet', bone=bone, glow=glow, lod=1, paint=lambda k_: over(k_, (np.sin(np.arctan2(k_.N[..., 1], k_.N[..., 2]) * 4) > 0) * .9, CREAM))
        for s in (1, -1): m.tube([V(c) + R @ V(s * r * .9, 0, 0), V(c) + R @ V(s * r * 2., 0, 0)], [r * .28, r * .85], col, 6, 1, name='wrap', bone=bone, cap=(None, 'flat'), lod=0)
    else: m.ball(c, r, col, 7, 5, name='sweet', bone=bone, glow=glow, lod=1)

def llama(q):
    """SUGAR CRASH. The llama of the browser game (tools/blender/chars.py in the repo root), measure for measure, with finer paper and paint."""
    b = QBody(3.6, dict(hips=(0, 1.95, -.80), spine=(0, 2.0, -.20), chest=(0, 2.0, .45), neck=(0, 2.20, .92), head=(0, 3.40, 1.30), jaw=(0, 3.36, 1.72), ear=(.29, 3.98, 1.30), tail=(0, 2.17, -1.15), tail2=(0, 2.55, -1.70),
        arm=(.436, 1.62, .84), fore=(.45, .88, .76), fpaw=(.45, .32, .82), thigh=(.436, 1.62, -.86), shin=(.45, .92, -.74), foot=(.45, .34, -.90), ball=(.16, .22)))
    m = Model(q, 3.); purple, navy, pink, cyan, blue, violet = '8a42d6', '3d2470', 'ff4c98', '2ce4f4', '5764dc', 'b456ec'; hide, gold, ivory, ink, rope = '4a2733', 'df9441', 'f9e5bb', '1a1626', 'd99f5d'
    two = lambda *c: tuple(x for x in c for _ in (0, 1)); card = lambda c: mul(c, clamp(wave(c, 2.5) - .2), (.80, .74, .84)); brass = metal(3.); lea = leather(4.)
    twist = lambda c: mul(c, smooth(-.2, .5, np.sin(c.L * 60 + c.U * 2 * pi)) * .7, (.62, .52, .50))
    # body: a barrel of navy card under five bands of paper, pink on top
    m.ball((0, 1.89, 0), (.70, .76, 1.34), navy, 16, 9, name='body', paint=card, bone=b.torso, keep=True, res=.5)
    fringe(m, [(0, 2.74, 0), (0, 2.66, 0), (0, 2.50, 0), (0, 2.27, 0), (0, 2.03, 0), (0, 1.78, 0), (0, 1.54, 0), (0, 1.40, 0)], [(.24, .60), (.46, .96), (.63, 1.16), (.745, 1.34), (.77, 1.40), (.73, 1.32), (.59, 1.10), (.42, .90)],
           two(pink, violet, cyan, blue, purple), 30, .128, b.torso, name='coat', flare=1.06, tip=2.1, squ=2.1)
    # torn sides: ribs, darkness, sweets falling out
    oval = lambda u, v: (u * sqrt(1 - v * v / 2) * (1 + .07 * sin(v * 8)), v * sqrt(1 - u * u / 2) * (1 + .09 * sin(u * 9 + 1)))
    pal = (cyan, 'ffc323', pink, '56f581', 'f87d18')
    for s, t in SIDES:
        m.ball((s * .735, 1.90, .05), (.205, .50, .90), '5e173b', 16, 7, name='edge', paint=lambda c: (mul(c, clamp(wave(c, 1.8)), (.72, .66, .74)), over(c, smooth(.25, .5, wave(c, 1., 3)) * .5, 'a02c5a')), bone=b.torso, keep=True, brush=.6)
        m.ball((s * .805, 1.905, .04), (.165, .415, .78), '1d0d28', 16, 7, name='hole', bone=b.torso, keep=True, paint=lambda c: over(c, smooth(.1, .6, wave(c, 1.4)) * .5, '3c1440'))
        for j in range(4):
            z = .61 - j * .264; x = s * (.935 - .19 * z * z); e = .073 * sin(j)
            m.tube([V(x - .11 * s, 2.33, z + .02), V(x + .02 * s, 2.23, z - .01), V(x + .075 * s, 2.05, z - .055), V(x + .075 * s, 1.90 + e * .5, z - .11), V(x + .05 * s, 1.77 + e, z - .165)], [(.080, .066), (.074, .062), (.068, .058), (.054, .048), (.018, .018)], ivory, 8, 2, name='rib', bone=b.torso, paint=lambda c: (mul(c, clamp(wave(c, .8)) * .8, (.86, .78, .70)), over(c, smooth(.25, 0, c.V) * .7, '8a5a4a')), keep=True, cap=('round', 'round'))
        for j in range(5):
            c_ = V(s * (.985 - .085 * abs(j - 2)), 1.66 - .137 * cos(4 * j), .39 - .215 * j); sweet(m, c_, .115, pal[j], b.torso, rot('x', (64, 40, 118, 75, 20)[j]) @ rot('y', 90) @ rot('z', 0), 0, .25)
        for j in range(4): sweet(m, V(s * (.955 - .02 * j), 1.76 + .06 * sin(j * 5), .27 - .21 * j), .072, pal[(j * 2 + 1) % 5], b.torso, None, 1, .35)
        for j in range(2):                                              # straps that hold the chest
            z = -.94 + j * 1.13; m.tube([V(s * .50, 2.70, z + .02), V(s * .66, 2.56, z), V(s * .80, 2.24, z - .01), V(s * .80, 1.90, z - .02)], [(.095, .035)] * 4, hide, 6, 2, front=(s, .2, 0), sq=3., cap=('flat', 'flat'), name='strap', paint=lea, bone=b.torso, keep=True)
            m.box((s * .815, 2.20, z), (.05, .17, .24), gold, rot('z', s * 5), .25, name='buckle', paint=brass, bone=b.torso, lod=1)
    # the chest: iron bound, full of gold, two glowing bottles
    by, bz = 2.86, -.384; bb = 'spine'
    m.box((0, by, bz), (1.22, .60, 1.24), hide, None, .05, name='box', paint=lambda c: (lea(c), mul(c, lines(c.P[..., 1] - 2.56, .15, .012) * .9, (.45, .40, .46))), bone=bb, keep=True, n=8)
    for i in (-1, 1):
        for s in (-1, 1):
            m.box((s * .60, by + i * .27, bz), (.13, .13, 1.34), gold, None, .2, name='rim', paint=brass, bone=bb, keep=True, n=6); m.box((0, by + i * .27, bz + s * .61), (1.32, .13, .13), gold, None, .2, name='rim', paint=brass, bone=bb, keep=True, n=6)
            m.box((s * .60, by, bz + i * .61), (.13, .52, .13), gold, None, .2, name='rim', paint=brass, bone=bb, keep=True, n=6)
            for h in (-1, 1): m.ball((s * .675, by + h * .27, bz + i * .61), (.03, .045, .045), 'ffd98a', 7, 4, name='rivet', paint=brass, bone=bb, lod=0)
    for s in (-1, 1):
        m.box((s * .625, by, bz), (.09, .32, .30), ink, None, .2, name='lock', bone=bb, keep=True); m.box((s * .675, by + .01, bz), (.05, .13, .11), gold, None, .3, name='key', paint=brass, bone=bb, lod=1)
    m.ball((0, by + .28, bz), (.52, .16, .54), 'c98a1c', 12, 5, name='heap', paint=brass, bone=bb, keep=True, glow=.12)
    for j in range(15):                                                 # coins as thick as ducats in a cartoon
        a = j * 2.4; r_ = .46 * sqrt((j + .4) / 15); c_ = V(r_ * sin(a), by + .43 - .30 * r_ * r_ + .03 * sin(j * 3), bz + r_ * cos(a) * 1.05); up = norm(V(.7 * sin(a) * r_ + .12 * sin(j * 5), 1, .7 * cos(a) * r_ + .15 * cos(j * 7)))
        m.tube([c_ - up * .038, c_ + up * .038], [.150, .150], 'ffca22', 10, 1, name='coin', cap=('bevel', 'bevel'), paint=lambda c: (brass(c), mul(c, lines(c.U, .05, .02) * .4, (.75, .6, .4))), bone=bb, glow=.16, lod=1 if j % 2 else 2, keep=j % 2 == 0)
    for s in (-1, 1):
        lo, hi = V(s * .356, 3.16, -.43), V(s * .43, 3.50, -.49); d = norm(hi - lo)
        m.tube([lo, lo + d * .06, mix(lo, hi, .75), hi, hi + d * .05], [.10, .108, .108, .062, .058], '35e4ff', 10, 1, name='bottle', bone=bb, glow=.9, keep=True); m.tube([hi + d * .03, hi + d * .15], [.066, .074], 'b9793f', 8, 1, name='cork', cap=('bevel', 'bevel'), bone=bb, lod=1, keep=True)
    # tail: a purple stick with a fistful of streamers
    j1, j2 = b.J['tail'], b.J['tail2']; m.tube([j1 + V(0, -.05, .22), j1, mix(j1, j2, .5) + V(0, .05, 0), j2, j2 + V(0, .0, -.08)], [.19, .178, .15, .124, .09], purple, 9, 2, name='tail', bone=b.tail, paint=card, keep=True)
    for j in range(7):
        e = V(.27 * sin(2.4 * j), 1.92 + .12 * sin(j * 2), -1.90 + .17 * cos(2.4 * j)); m.tube([j2 + V(0, .03, -.02), mix(j2, e, .4) + V(e[0] * .4, .12, -.06), e], [(.075, .03), (.085, .026), (.045, .016)], (purple, blue, cyan, violet, pink)[j % 5], 5, 3, front=(sin(2.4 * j), 0, cos(2.4 * j)), name='streamer', bone='tail2', keep=j < 5, lod=2 if j < 5 else 0)
    # neck: long, upright, in rows of the same five colours
    np_ = [(0, 3.72, 1.32), (0, 3.52, 1.30), (0, 3.25, 1.25), (0, 2.90, 1.18), (0, 2.55, 1.10), (0, 2.25, 1.00), (0, 2.02, .96)]; nr = [(.38, .39), (.405, .40), (.43, .415), (.465, .44), (.50, .47), (.53, .50), (.50, .46)]
    m.tube([V(p) for p in np_[::-1]], [(x * .92, z * .92) for x, z in nr[::-1]], navy, 12, 1, cap=(None, 'soft'), name='neck', paint=card, bone=b.neckw, keep=True, res=.4)
    fringe(m, np_, nr, two(cyan, blue, purple, pink, violet, cyan), 17, .125, b.neckw, name='ruff', start=.0, flare=1.09, tip=2.0, squ=2.05)
    for bn, sh, c_ in (('neck', 0, gold),): m.tube([V(0, 3.07, 1.225), V(0, 3.11, 1.232), V(0, 3.20, 1.246), V(0, 3.24, 1.252)], [(.50, .49), (.555, .54), (.555, .54), (.50, .49)], c_, 18, 1, cap=('flat', 'flat'), name='collar', paint=brass, bone=b.neckw, keep=True)
    m.ball((0, 3.02, 1.80), (.145, .155, .09), 'ffbf1c', 12, 7, name='medal', paint=brass, bone=b.neckw, keep=True, glow=.1); m.ball((0, 3.02, 1.875), (.075, .085, .03), 'c98a1c', 8, 4, name='medal', paint=brass, bone=b.neckw, lod=0)
    # legs: paper over purple, brass rings, black hooves
    for s, t in SIDES:
        for nm, wt, foot, js in (('fl', b.fl[t], 'fpaw_' + t, ('arm_', 'fore_', 'fpaw_')), ('hl', b.hl[t], 'foot_' + t, ('thigh_', 'shin_', 'foot_'))):
            a, e, w = (b.J[x + t] for x in js); end = V(w[0], .24, w[2]); pth = [a + V(-s * .06, .22, 0), a, mix(a, e, .5), e, mix(e, w, .5), w, end]; rad = [(.29, .32), (.31, .33), (.285, .30), (.245, .25), (.215, .22), (.185, .19), (.175, .18)]
            m.tube(pth, [(x * .9, z * .9) for x, z in rad], navy, 10, 1, name=nm, paint=card, bone=wt, keep=True, res=.4)
            fringe(m, pth, rad, two(purple, blue, cyan, violet, pink), 11, .128, wt, name=nm + '_paper', start=.10, stop=.98, flare=1.12, tip=2.0, squ=2.05)
            m.tube([V(w[0], .20, w[2]), V(w[0], .30, w[2])], [.205, .195], gold, 12, 1, cap=('bevel', 'bevel'), name='ring', paint=brass, bone=foot, keep=True, lod=1)
            m.loft([(.0, .245, .305, w[2] + .055, w[0], 2.3), (.05, .268, .325, w[2] + .055, w[0], 2.3), (.13, .255, .305, w[2] + .045, w[0], 2.2), (.25, .175, .205, w[2] + .01, w[0], 2.)], ink, 12, 1, cap=('flat', None), name='hoof', bone=foot, paint=lambda c: (mul(c, clamp(wave(c, 1.) - .1), (1.5, 1.45, 1.5)), over(c, (np.abs(c.X - c.X.mean()) < .018) * (c.N[..., 2] > .2) * .9, '05040a')), keep=True)
    # head
    def zig(c):                                                         # printed rows of paper: the face stays as smooth as the old one
        a = np.arctan2(c.P[..., 0], c.P[..., 2] - 1.42) * 5.5; y = c.P[..., 1] / .155 + .32 * np.abs(((a / pi) % 1) - .5) * 2; f = y % 1; mul(c, smooth(.22, .0, f) * .75, (.58, .50, .66)); mul(c, smooth(.55, .95, f) * .5, (1.22, 1.2, 1.12)); card(c)
    with m.on(bone='head', tag='head_'):
        m.loft([(3.27, .345, .37, 1.40, 0, 2.2), (3.40, .46, .50, 1.44, 0, 2.3), (3.56, .532, .60, 1.475, 0, 2.4), (3.80, .545, .59, 1.44, 0, 2.4), (3.99, .533, .555, 1.398, 0, 2.3), (4.09, .43, .46, 1.36, 0, 2.2), (4.13, .28, .31, 1.35, 0, 2.)], purple, 18, 1, name='skull', cap=(None, 'soft'), paint=zig, keep=True)
        fringe(m, [(0, 4.14, 1.37), (0, 4.09, 1.375), (0, 3.98, 1.395), (0, 3.86, 1.41)], [(.32, .35), (.45, .485), (.545, .575), (.565, .60)], (violet, pink, pink), 17, .115, 'head', name='paper', flare=1.05, tip=1.8, squ=2.3)
        m.ball((0, 3.505, 2.0), (.455, .195, .40), 'eb69b8', 16, 8, name='muzzle', paint=lambda c: (mul(c, clamp(wave(c, 1.3)) * .8, (.88, .74, .86)), over(c, smooth(-.35, -.75, c.N[..., 1]), '7a1c4c')), keep=True, res=1.3, brushes=[(V(s * .17, 3.60, 2.33), .13, (0, .03, .03)) for s in (1, -1)])
        m.box((0, 3.355, 2.03), (.64, .22, .44), '250f29', None, .3, name='maw', keep=True)
        for j in range(7):                                              # seven fangs above
            x = (j - 3) * .109; z = 2.335 - 1.05 * x * x; m.tube([V(x, 3.475, z), V(x + .006, 3.36, z + .03), V(x + .018, 3.20 + .085 * (j % 2), z + .04)], [(.062, .05), (.052, .042), (.006, .006)], ivory, 7, 2, name='tooth', paint=toothp, keep=True, res=1.2)
        for i, (s, t) in enumerate(SIDES):
            m.ball((s * .17, 3.572, 2.355), (.082, .05, .05), ink, 8, 5, name='nostril', lod=1)
            m.ball((s * .29, 3.765, 1.89), (.262, .212, .185), ink, 14, 7, name='socket', keep=True); e = V(s * .296, 3.752, 2.005)
            def eye(c, e=e, s=s):
                x, y = (c.P[..., 0] - e[0]) / .168, (c.P[..., 1] - e[1]) / .142; r = np.hypot(x, y); c.C[:] = rgb('ff0a14'); over(c, smooth(.55, .2, r) * .75, 'ff5a1e'); over(c, smooth(.86, 1., r), '7a0010'); sl = np.hypot(x / .30, y / .92); over(c, smooth(1.05, .92, sl), '05020a'); over(c, smooth(.17, .11, np.hypot(x + .46, y - .40)), 'ffe9d8'); c.G = c.G * (1 - .9 * smooth(1.05, .92, sl))
            m.ball(e, (.168, .142, .112), 'ff0714', 14, 8, axis='z', name='eye', glow=.75, paint=eye, res=1.9, brush=.2, shade=.2, keep=True)
            m.tube([V(s * .03, 3.80, 2.10), V(s * .20, 3.875, 2.10), V(s * .42, 3.965, 1.995), V(s * .60, 4.04, 1.86)], [(.055, .065), (.088, .085), (.098, .085), (.045, .045)], ink, 8, 2, name='brow', paint=hairpaint, keep=True)
    for s, t in SIDES:
        e = b.J['ear_' + t]; m.tube([e + V(-s * .03, -.10, .0), e + V(s * .035, .14, -.02), e + V(s * .095, .40, -.055), e + V(s * .155, .66, -.09)], [(.175, .13), (.170, .115), (.115, .08), (.02, .02)], purple, 9, 2, front=(0, 0, 1), name='ear', bone='ear_' + t, keep=True,
            paint=lambda c: (mul(c, lines(c.L, .13, .03) * .6, (.62, .54, .7)), over(c, smooth(.45, .70, c.N[..., 2]) * smooth(.97, .86, c.V) * smooth(.02, .12, c.V), pink)))
    with m.on(bone='jaw', tag='jaw_'):
        m.ball((0, 3.195, 2.03), (.395, .112, .335), pink, 16, 7, name='bowl', keep=True, paint=lambda c: (mul(c, clamp(wave(c, 1.3)) * .7, (.86, .72, .84)), over(c, smooth(.55, .8, c.N[..., 1]), '5a1434')))
        m.tube([V(0, 3.27, 1.80), V(.02, 3.31, 2.05), V(.05, 3.27, 2.25)], [(.15, .05), (.16, .055), (.09, .04)], 'c8326e', 9, 2, front=(0, 1, 0), name='tongue', keep=True, lod=1)
        for j in range(6): x = (j - 2.5) * .115; z = 2.325 - x * x * 1.05; m.tube([V(x, 3.225, z - .01), V(x, 3.31, z + .02), V(x + .008, 3.395 + .03 * (j % 2), z + .035)], [(.055, .045), (.044, .038), (.005, .005)], ivory, 7, 2, name='tooth', paint=toothp, keep=True)
    # the cord it was torn down from
    cord = [V(0, 4.05, 1.30), V(-.03, 4.30, 1.17), V(-.075, 4.50, 1.00), V(-.17, 4.53, .76), V(-.225, 4.34, .49)]; m.tube(cord, [.060, .060, .062, .062, .058], rope, 8, 3, name='cord', bone='head', paint=twist, keep=True, cap=('flat', 'flat')); m.tube([V(0, 4.06, 1.31), V(-.01, 4.14, 1.27)], [.115, .10], rope, 9, 1, name='cord', bone='head', paint=twist, lod=1)
    for j in range(5): m.tube([cord[-1] + V(0, .02, .01), cord[-1] + V(.05 * sin(j * 2.2), -.10, -.05 + .04 * cos(j * 2)), V(-.23 + .13 * sin(j * 2.2), 4.11 + .06 * cos(j), .32 + .10 * sin(j))], [.024, .020, .007], rope, 5, 1, name='fibre', bone='head', lod=0)
    return m, b

# ================================================================ clips
class QStyle:
    k = 1.; stride = .85; walk_t = .62; stride2 = .7; walk2_t = .72; run = 2.5; run_t = .40; run2 = 2.3; run2_t = .42; lift = 1.; heavy = 0.; side = .13; body = .17
    def __init__(s, **k): s.__dict__.update(k)
QSTYLE = dict(hound=QStyle(), llama=QStyle(k=3.6, stride=2.1, walk_t=1.05, stride2=1.7, walk2_t=1.2, run=4.4, run_t=.62, run2=4.4, run2_t=.66, heavy=1., lift=.85, side=.8, body=.9))

def quad_clips(v):
    k = v.k; H = v.heavy; D = {}
    def clip(name, secs, loop, metres=0., sim=1.):
        def deco(f): D[name] = (f, secs, loop, metres, sim); return f
        return deco
    fr = lambda x=0, y=0, z=0, p=0: (x * k, y * k, z * k, p, 4); st = dict(loc=(0, -.012 * k, 0), hips=(0, 0, 0), spine=(-4, 0, 0), chest=(4, 0, 0), neck=(4, 0, 0), head=(4, 0, 0), jaw=(6, 0, 0), tail=(0, 0, 0), foot_l=fr(.01, 0, -.02), foot_r=fr(.01, 0, .02), fpaw_l=fr(.01, 0, .02), fpaw_r=fr(.01, 0, -.01), arm_l=None, arm_r=None)
    st = {a: b for a, b in st.items() if b is not None}
    @clip('idle', 2., True)
    def idle(t):
        p = Pose(st); b = S(2 * t); tw = ss(.4, .44, t) * (1 - ss(.52, .58, t)); return p.add(loc=(.012 * k * S(t), -.006 * k * b, 0), hips=(0, 3 * S(t), 2 * S(t)), chest=(1.5 * b, -4 * S(t), 0), neck=(3 * b, 6 * S(t, .1), 0), head=(3 * S(2 * t, -.1), 10 * S(t, .1), 12 * tw + 4 * S(t)), jaw=(7 + 7 * S(4 * t), 0, 0), tail=(6 * S(4 * t), 26 * S(4 * t) * (1 - H * .6), 0), tail2=(0, 20 * S(4 * t, -.12), 0), ear_l=(0, 0, 8 * b + 40 * tw), ear_r=(0, 0, 8 * b))
    def legs(p, t, step, lift, du, ph, toe=26, heel=8):
        for n, q in zip(('foot_l', 'foot_r', 'fpaw_l', 'fpaw_r'), ph): x, y, z, a, w = foot_cycle(t + q, step, lift, du, toe, heel, 0., 4); p[n] = (x, y, z, a, w)
        return p
    @clip('walk', v.walk_t, True, v.stride)
    def walk(t):
        # hound: an insulted trot. SUGAR CRASH: a lumbering four beat walk with a swinging head.
        du = .56 + .06 * H; p = legs(Pose(st), t, v.stride * du, .12 * k * v.lift * (1 - .25 * H), du, (0, .5, .5 + .22 * H, .22 * H)); b = C(2 * t, -.1)
        return p.add(loc=(.02 * k * S(t, .1), (-.02 - .016 * b) * k, 0), hips=(1.5 * b, 5 * C(t), -5 * S(t, .1)), spine=(0, -5 * C(t), 3 * S(t)), chest=(2 * b, 5 * C(t, .5), 5 * S(t, .1)), neck=(-6 + 6 * C(2 * t, -.2) + 8 * H, 4 * S(t), 0), head=(6 * C(2 * t, -.3) + 2, 6 * S(t, -.1), 6 * S(t) * (1 + H)), jaw=(8 + 6 * C(2 * t), 0, 0), tail=(8 * b, 18 * S(t), 0), tail2=(0, 20 * S(t, -.15), 0), ear_l=(0, 0, 14 * C(2 * t, -.3)), ear_r=(0, 0, 14 * C(2 * t, -.3)))
    @clip('walk2', v.walk2_t, True, v.stride2)
    def walk2(t):
        # show ring prance: knees to the chin, nose in the air
        du = .5; p = legs(Pose(st), t, v.stride2 * du, .22 * k * v.lift, du, (0, .5, .5, 0), 34, 0); b = C(2 * t, -.2)
        return p.add(loc=(0, (.006 - .022 * b) * k, 0), hips=(-2, 8 * C(t), -7 * S(t)), chest=(-6 + 3 * b, -8 * C(t), 6 * S(t)), neck=(-16, 0, 0), head=(4 + 5 * b, 12 * S(t), 8 * S(t)), jaw=(2, 0, 0), tail=(-14 + 8 * b, 0, 24 * S(t)), tail2=(0, 0, 20 * S(t, -.1)), ear_l=(0, 0, 18 * b), ear_r=(0, 0, 18 * b))
    def gallop(t, dist, extra):
        du = .30 + .04 * H; p = legs(Pose(st), t, dist * du, .20 * k * v.lift, du, (.0, -.09, .46, .38), 44, 0); a = S(t, .28)                      # +1 stretched, -1 gathered
        p.add(loc=(0, (.015 + .055 * C(2 * t, -.62) * (1 - .3 * H)) * k, 0), hips=(-7 * a + 3, 0, 2 * S(t)), spine=(13 * a - 3, 0, 0), chest=(-11 * a + 2, 0, 0), neck=(8 + 10 * a, 0, 0), head=(-10 - 7 * a, 0, 5 * S(t)), jaw=(14 + 8 * S(2 * t), 0, 0), tail=(-24 + 20 * a, 14 * S(2 * t), 0), tail2=(-14 * a, 0, 0), ear_l=(0, 0, 38 + 26 * a), ear_r=(0, 0, 38 + 26 * a)); return extra(p, a)
    clip('run', v.run_t, True, v.run)(lambda t: gallop(t, v.run, lambda p, a: p))
    clip('run2', v.run2_t, True, v.run2)(lambda t: gallop(t, v.run2, lambda p, a: p.add(neck=(-10, 14 * S(t), 0), head=(-4, 18 * S(t, -.1), 22 * S(t)), jaw=(12, 0, 14 * S(2 * t)), chest=(0, 9 * S(t), 0))))
    clip('burn_run', v.run2_t * .9, True, v.run2)(lambda t: gallop(t, v.run2, lambda p, a: p.add(hips=(12, 0, 6 * S(2 * t)), neck=(-26, 0, 0), head=(-22, 20 * S(2 * t), 0), jaw=(20, 0, 0), tail=(50, 40 * S(3 * t), 0))))
    # ---- attacks, contact at 45 percent
    cr = P(st, loc=(0, -.13 * k, -.12 * k), hips=(-6, 0, 0), spine=(0, 0, 0), chest=(6, 0, 0), neck=(20, 0, 0), head=(-30, 0, 0), jaw=(2, 0, 0), tail=(20, 0, 0), fpaw_l=fr(0, 0, .05), fpaw_r=fr(0, 0, .03), ear_l=(0, 0, 50), ear_r=(0, 0, 50))
    lu = P(st, loc=(0, .03 * k, .20 * k), hips=(-12, 0, 0), spine=(-8, 0, 0), chest=(-10, 0, 0), neck=(10, 0, 0), head=(-20, 0, 0), jaw=(44, 0, 0), tail=(-20, 0, 0), foot_l=fr(0, 0, .02, -40), foot_r=fr(0, 0, -.02, -40), fpaw_l=fr(.02, .20, .24), fpaw_r=fr(.02, .14, .20))
    bi = P(lu, loc=(0, -.04 * k, .20 * k), hips=(4, 0, 0), chest=(8, 0, 0), neck=(26, 0, 0), head=(6, 0, 0), jaw=(-4, 0, 0), fpaw_l=fr(.02, 0, .20), fpaw_r=fr(.02, 0, .14))
    clip('attack', .62 + .48 * H, False)(keyed((0, st), (.28, cr, 'o'), (.42, lu, 'i'), (.48, bi, 'i'), (.62, P(bi, head=(6, 20, 20)), 's'), (.72, P(bi, head=(6, -20, -20))), (1, st), lag={'tail': .05, 'ear': .05}))
    sw = P(st, loc=(-.03 * k, -.04 * k, -.05 * k), hips=(-14, 6, 0), chest=(-10, -14, 0), neck=(-14, -10, 0), head=(-10, -34, -10), jaw=(16, 0, 0), fpaw_r=fr(.06, .30, .10), fpaw_l=fr(.02, 0, .02)); s2 = P(st, loc=(.03 * k, -.03 * k, .08 * k), hips=(-6, -8, 0), chest=(4, 18, 0), neck=(16, 12, 0), head=(-6, 34, 14), jaw=(34, 0, 0), fpaw_r=fr(-.14, .16, .30), fpaw_l=fr(.02, 0, .02))
    clip('attack2', .66 + .44 * H, False)(keyed((0, st), (.32, sw, 'o'), (.45, s2, 'i'), (.62, P(s2, fpaw_r=fr(-.06, 0, .16)), 'o'), (1, st), lag={'tail': .05, 'ear': .06, 'head': .02}))
    ht = P(st, loc=(0, -.03 * k, -.10 * k), hips=(-4, 10, 0), chest=(-10, 12, 8), neck=(-20, 14, 0), head=(-20, 26, 24), jaw=(26, 0, 0), ear_l=(0, 0, 70), ear_r=(0, 0, 70), tail=(40, 0, 0)); clip('hit', .38 + .1 * H, False)(keyed((0, st), (.22, ht, 'o'), (1, st, 'b'), lag={'ear': .08, 'tail': .08}))
    # ---- deaths: over on the side with four stiff legs / belly flop
    no = dict(foot_l=(0, 0, 0), foot_r=(0, 0, 0), fpaw_l=(0, 0, 0), fpaw_r=(0, 0, 0)); go = {**st, **no, 'arm_l': (2, 2, 0), 'arm_r': (-2, 2, 0), 'fore_l': (0, 0), 'fore_r': (0, 0), 'thigh_l': (-2, 2, 0), 'thigh_r': (2, 2, 0), 'shin_l': (0,), 'shin_r': (0,), 'root': (0, 0, 0), 'root_r': (0, 0, 0)}
    stiff = P(go, root=(.36 * k, 0, 0), root_r=(0, 0, 90), neck=(-14, 0, 0), head=(-18, 0, -10), jaw=(30, 0, 0), arm_l=(34, 14, 0), arm_r=(26, 4, 0), fore_l=(-14, 0), fore_r=(-10, 0), thigh_l=(-22, 14, 0), thigh_r=(-30, 4, 0), shin_l=(-16,), shin_r=(-12,), tail=(30, 0, 0), ear_l=(0, 0, -30), ear_r=(0, 0, 60))
    up_ = P(go, loc=(0, .04 * k, 0), chest=(-20, 0, 0), neck=(-20, 0, 0), head=(-30, 0, 20), jaw=(40, 0, 0), arm_l=(40, 14, 0), arm_r=(30, 14, 0), thigh_l=(-20, 10, 0), thigh_r=(-10, 10, 0), root_r=(0, 0, 14), root=(.05 * k, .04 * k, 0))
    clip('death', 1.2 + .5 * H, False)(keyed((0, go), (.18, up_, 'o'), (.42, stiff, 'i'), (.52, P(stiff, root=(.36 * k, .05 * k, 0), root_r=(0, 0, 84), arm_l=(50, 24, 0), thigh_l=(-40, 24, 0)), 'o'), (.62, stiff, 'i'), (.72, P(stiff, arm_l=(44, 20, 0), thigh_l=(-34, 20, 0), arm_r=(20, 4, 0))), (.80, stiff), (1, stiff), lag={'ear': .04, 'tail': .04, 'head': .02}))
    flop = P(go, loc=(0, -.40 * k, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(4, 0, 0), neck=(34, 0, 0), head=(-14, 20, 14), jaw=(20, 0, 0), arm_l=(74, 34, 0), arm_r=(70, 40, 0), fore_l=(8, 0), fore_r=(12, 0), fpaw_l=(-60, 0, 0), fpaw_r=(-60, 0, 0), thigh_l=(-74, 30, 0), thigh_r=(-70, 34, 0), shin_l=(-24,), shin_r=(-24,), foot_l=(60, 0, 0), foot_r=(60, 0, 0), tail=(20, 0, 0))
    clip('death2', 1.1 + .4 * H, False)(keyed((0, go), (.14, P(go, loc=(0, .05 * k, 0), neck=(-20, 0, 0), jaw=(30, 0, 0), arm_l=(20, 20, 0), arm_r=(20, 20, 0), thigh_l=(-20, 20, 0), thigh_r=(-20, 20, 0)), 'o'), (.40, flop, 'i'), (.48, P(flop, loc=(0, -.36 * k, 0), neck=(20, 0, 0)), 'o'), (.58, flop, 'i'), (1, flop), lag={'tail': .1, 'ear': .08, 'neck': .03, 'head': .06}))
    @clip('climb', .5, True, .8)
    def climb(t):                                                       # straight up the wall, scrabbling
        a, b = S(t), S(t, .5); return P(go, root=(0, .10 * k, .28 * k), root_r=(-78, 0, 6 * a), hips=(0, 0, 0), spine=(-6, 6 * a, 0), chest=(-4, -8 * a, 0), neck=(-20, 0, 0), head=(-10, 10 * a, 0), jaw=(16, 0, 0), arm_l=(70 + 34 * a, 14, 0), arm_r=(70 + 34 * b, 14, 0), fore_l=(20 - 26 * a, 0), fore_r=(20 - 26 * b, 0), thigh_l=(20 + 40 * b, 16, 0), thigh_r=(20 + 40 * a, 16, 0), shin_l=(24 - 20 * b,), shin_r=(24 - 20 * a,), tail=(-30, 30 * a, 0))
    lp = P(go, loc=(0, .30 * k, .06 * k), hips=(-16, 0, 0), chest=(6, 0, 0), neck=(6, 0, 0), head=(-10, 0, 0), jaw=(20, 0, 0), arm_l=(74, 6, 0), arm_r=(64, 6, 0), fore_l=(-50, 0), fore_r=(-40, 0), thigh_l=(-50, 6, 0), thigh_r=(-60, 6, 0), shin_l=(-20,), shin_r=(-10,), ear_l=(0, 0, 60), ear_r=(0, 0, 60), tail=(-20, 0, 0))
    ld = P(lp, loc=(0, .10 * k, .10 * k), hips=(14, 0, 0), arm_l=(30, 6, 0), arm_r=(24, 6, 0), fore_l=(0, 0), fore_r=(0, 0), thigh_l=(40, 8, 0), thigh_r=(30, 8, 0), shin_l=(30,), shin_r=(30,)); clip('vault', .62, False)(keyed((0, go), (.16, P(go, loc=(0, -.12 * k, -.05 * k), hips=(-8, 0, 0)), 'o'), (.45, lp, 'o'), (.78, ld, 'i'), (1, go), lag={'ear': .05, 'tail': .05}))
    @clip('stun', 1.5, True)
    def stun(t):
        p = P(st, loc=(.05 * k * S(t), -.05 * k + .012 * k * C(2 * t), .03 * k * C(t)), hips=(0, 0, -8 * S(t)), spine=(0, 8 * S(t), 0), chest=(4 * C(t), -8 * S(t), 10 * S(t, -.1)), neck=(16 + 12 * C(t, -.15), 14 * S(t, -.15), 0), head=(10 * C(t, -.25), 16 * S(t, -.25), 26 * S(t, -.25)), jaw=(20, 0, 12 * S(t)), tail=(30, 10 * S(t), 0), ear_l=(0, 0, 20 * S(t, -.3)), ear_r=(0, 0, 20 * S(t, .2)))
        for n in ('foot_l', 'foot_r', 'fpaw_l', 'fpaw_r'): p[n] = (.05 * k, 0, 0, 0, 12)
        return p
    sk = P(flop, loc=(0, -.30 * k, 0), hips=(16, 0, 0), chest=(6, 0, 0), neck=(20, 0, 0), head=(-20, 0, 24), arm_l=(-60, 30, 0), arm_r=(-60, 30, 0), thigh_l=(-50, 20, 0), thigh_r=(-20, 20, 0), shin_l=(20,), shin_r=(-20,))
    clip('trip', 1.5, False)(keyed((0, go), (.16, sk, 'i'), (.24, P(sk, hips=(30, 0, 0)), 'o'), (.34, sk, 'i'), (.55, P(sk, head=(-10, 20, -20))), (.72, P(go, loc=(0, -.16 * k, 0), hips=(-14, 0, 0)), 's'), (.80, P(go, hips=(0, 0, 10), chest=(0, 0, 10), head=(0, 0, 24))), (.86, P(go, hips=(0, 0, -10), chest=(0, 0, -10), head=(0, 0, -24))), (.92, P(go, chest=(0, 0, 8), head=(0, 0, 20))), (1, go), lag={'ear': .03}))
    @clip('fall', .5, True)
    def fall(t): return P(go, root_r=(10 * S(t), 0, 8 * C(t)), neck=(-14, 0, 0), head=(-10, 10 * S(t), 0), jaw=(30, 0, 0), arm_l=(20 + 50 * S(t), 16, 0), arm_r=(20 + 50 * S(t, .5), 16, 0), fore_l=(-20 + 20 * C(t), 0), fore_r=(-20 - 20 * C(t), 0), thigh_l=(50 * S(t, .3), 16, 0), thigh_r=(50 * S(t, .8), 16, 0), shin_l=(20 * C(t),), shin_r=(-20 * C(t),), ear_l=(0, 0, 80 + 10 * S(2 * t)), ear_r=(0, 0, 80 + 10 * S(2 * t)), tail=(-40, 30 * S(2 * t), 0))
    @clip('flat', 1.2, True)
    def flat(t): b = lambda ph, a: a * S(t, -ph); return P(go, **{'s:root': (1.25, .10, 1.10)}, root=(0, .01 * k, 0), root_r=(0, 4 * S(t), 0), hips=(0, b(.0, 6), 0), spine=(0, b(.1, 6), 0), chest=(0, b(.2, 6), 0), neck=(20, b(.3, 10), 0), head=(10, b(.4, 14), 0), arm_l=(66 + b(0, 10), 40, 0), arm_r=(66 + b(.5, 10), 40, 0), thigh_l=(-66 + b(.2, 10), 40, 0), thigh_r=(-66 + b(.7, 10), 40, 0), tail=(20, b(0, 30), 0))
    sit = P(st, loc=(0, -.26 * k, .02 * k), hips=(-44, 0, 0), spine=(4, 0, 0), chest=(14, 0, 0), neck=(16, 0, 0), head=(20, 0, 0), foot_l=(.03 * k, -.005 * k, .16 * k, 0, 12), foot_r=(.03 * k, -.005 * k, .16 * k, 0, 12), fpaw_l=fr(.0, 0, -.12), fpaw_r=fr(0, 0, -.13), tail=(10, 0, 0))
    if not H:
        clip('think', 2.4, False)(keyed((0, st), (.18, sit), (.34, P(sit, head=(20, 0, 30))), (.52, P(sit, head=(20, 0, -30), ear_l=(0, 0, 60))), (.66, P(sit, head=(20, 0, 26))), (.74, P(sit, head=(-14, 0, 0), jaw=(30, 0, 0), ear_l=(0, 0, 60), ear_r=(0, 0, 60)), 'o'), (.86, P(sit, head=(-14, 0, 0), jaw=(20, 0, 0))), (1, st), lag={'ear': .02}))
        w = P(sit, fpaw_r=fr(.10, .36, .10), chest=(10, 0, 6), head=(12, 0, 14), jaw=(22, 0, 0)); clip('wave', 1.6, False)(keyed((0, st), (.18, sit), (.30, w, 'o'), (.42, P(w, fpaw_r=fr(.10, .24, .14))), (.54, w), (.66, P(w, fpaw_r=fr(.10, .24, .14))), (.76, w), (1, st)))
    # ---- spit. SUGAR CRASH vomits sweets five times from .35 s on
    re = P(st, loc=(0, -.02 * k, -.07 * k), hips=(-4, 0, 0), chest=(-12, 0, 0), neck=(-30, 0, 0), head=(10, 0, 0), jaw=(0, 0, 0), **{'s:chest': (1.08, 1.08, 1.)}); br = P(st, loc=(0, -.04 * k, .06 * k), hips=(4, 0, 0), chest=(6, 0, 0), neck=(22, 0, 0), head=(-26, 0, 0), jaw=(38, 0, 0), **{'s:chest': (.97, .97, 1)}); n1 = {**st, 's:chest': (1, 1, 1)}
    if not H: clip('spit', .9, False)(keyed((0, n1), (.38, re, 'o'), (.52, br, 'i'), (1, n1)))
    else:
        T = 1.3; ks = [(0, n1), (.22 / T, re, 'o'), (.35 / T, br, 'i')]
        for i in range(1, 5): h = (.35 + i * .16) / T; ks += [(h - .08 / T, P(br, neck=(6, 0, 0), chest=(-2, 0, 0), jaw=(20, 0, 0), head=(-18, 16 * (-1) ** i, 0))), (h, P(br, head=(-26, 14 * (-1) ** i, 0)), 'i')]
        clip('spit', T, False)(keyed(*ks, (1, n1), lag={'ear': .03}))
        # stomp: rears up and lands with both front hooves at .95 s
        rear = P(st, loc=(0, -.03 * k, -.10 * k), hips=(-46, 0, 0), spine=(-6, 0, 0), chest=(-4, 0, 0), neck=(10, 0, 0), head=(20, 0, 0), jaw=(36, 0, 0), fpaw_l=fr(.02, .46, .00, 30), fpaw_r=fr(.02, .40, .06, 30), ear_l=(0, 0, 30), ear_r=(0, 0, 30)); sl = P(st, loc=(0, -.13 * k, .04 * k), hips=(8, 0, 0), chest=(8, 0, 0), neck=(26, 0, 0), head=(0, 0, 0), jaw=(10, 0, 0), fpaw_l=fr(.05, 0, .06), fpaw_r=fr(.05, 0, .04))
        clip('stomp', 1.3, False)(keyed((0, st), (.12, P(st, loc=(0, -.08 * k, 0), hips=(4, 0, 0)), 'o'), (.42, rear, 'o'), (.58, P(rear, fpaw_l=fr(.02, .40, .05, 30), fpaw_r=fr(.02, .46, 0, 30), head=(10, 0, 0))), (.73, sl, 'i'), (.84, P(sl, loc=(0, -.05 * k, .02 * k)), 'o'), (1, st), lag={'ear': .03, 'tail': .04}))
        @clip('charge_wind', .6, True)
        def cw(t):                                                          # scrapes the floor, steam coming
            p = Pose(P(st, loc=(0, -.06 * k, -.06 * k), hips=(2, 0, 0), chest=(8, 0, 0), neck=(34, 0, 0), head=(16, 0, 0), jaw=(4, 0, 0), ear_l=(0, 0, 50), ear_r=(0, 0, 50))); u = t; p['fpaw_r'] = fr(.01, .10 * max(0, sin(2 * pi * (u + .5))), .10 * cos(2 * pi * u), -20); return p.add(head=(4 * S(2 * t), 0, 6 * S(t)), hips=(0, 0, 3 * S(2 * t)), tail=(0, 40 * S(t), 0), loc=(.01 * k * S(4 * t), 0, 0))
        clip('charge', v.run_t * .85, True, v.run * 1.1)(lambda t: gallop(t, v.run * 1.1, lambda p, a: p.add(neck=(30, 0, 0), head=(26, 0, 0), jaw=(-10, 0, 0), chest=(6, 0, 0))))
        @clip('sugar_rush', 1.2, False)
        def rush(t): e = sin(pi * t); return Pose(st).add(loc=(0, .06 * k * abs(S(3 * t)) * e, 0), hips=(-10 * e, 0, 10 * S(5 * t) * e), chest=(-14 * e, 0, -12 * S(5 * t) * e), neck=(-24 * e, 0, 0), head=(-10 * e, 30 * S(6 * t) * e, 20 * S(5 * t, .2) * e), jaw=(40 * e, 0, 0), ear_l=(0, 0, 60 * e), ear_r=(0, 0, 60 * e), fpaw_l=(0, .10 * k * max(0, S(3 * t)) * e, 0, 0, 0), fpaw_r=(0, .10 * k * max(0, -S(3 * t)) * e, 0, 0, 0))
        # spawn: comes down on its rope, lands, bounces
        dr = P(go, root=(0, 2.2, 0), root_r=(0, -40, 10), arm_l=(20, 20, 0), arm_r=(-10, 20, 0), thigh_l=(10, 20, 0), thigh_r=(-20, 20, 0), head=(20, 0, 20)); la = P(go, loc=(0, -.12 * k, 0), arm_l=(30, 14, 0), arm_r=(30, 14, 0), fore_l=(-40, 0), fore_r=(-40, 0), thigh_l=(20, 14, 0), thigh_r=(20, 14, 0), shin_l=(30,), shin_r=(30,), chest=(10, 0, 0), neck=(20, 0, 0), jaw=(30, 0, 0))
        clip('spawn', 2.0, False)(keyed((0, dr), (.18, P(dr, root=(0, 1.9, 0), root_r=(0, 20, -12))), (.34, P(dr, root=(0, 2.0, 0), root_r=(0, 0, 8))), (.48, la, 'i'), (.58, P(go, root=(0, .3, 0)), 'o'), (.68, P(la, loc=(0, -.07 * k, 0)), 'i'), (.80, P(go, chest=(-10, 0, 0), neck=(-26, 0, 0), head=(-10, 0, 0), jaw=(40, 0, 0))), (.90, P(go, chest=(-10, 0, 0), neck=(-26, 0, 0), head=(-10, 16, 14), jaw=(36, 0, 0))), (1, go), lag={'ear': .03, 'tail': .04}))
        # burst: swells like a balloon, then holds. The game pops it and throws the sweets
        clip('burst', 1.1, False)(keyed((0, {**go, 's:spine': (1, 1, 1)}), (.30, P(go, loc=(0, -.05 * k, 0), jaw=(30, 0, 0), head=(-20, 0, 0), **{'s:spine': (1.18, 1.18, 1.05)}), 'o'), (.42, P(go, **{'s:spine': (1.05, 1.05, 1)})), (.66, P(go, neck=(-30, 0, 0), head=(-20, 0, 0), jaw=(44, 0, 0), arm_l=(14, 30, 0), arm_r=(14, 30, 0), thigh_l=(-14, 30, 0), thigh_r=(-14, 30, 0), **{'s:spine': (1.32, 1.32, 1.12)}), 'o'), (.74, P(go, **{'s:spine': (1.16, 1.16, 1.05)})), (1, P(go, loc=(0, .10 * k, 0), neck=(-40, 0, 0), head=(-30, 0, 0), jaw=(50, 0, 0), arm_l=(20, 50, 0), arm_r=(20, 50, 0), thigh_l=(-20, 50, 0), thigh_r=(-20, 50, 0), **{'s:spine': (1.62, 1.62, 1.3)}), 'i')))
    return D
def clips(b, name):
    v = QSTYLE[name]; k = v.k; d = {'tail2': ((0, 1, 0) if name == 'hound' else (0, -1, 0), .2 * k, 200 if name == 'hound' else 90, .80, 45), 'ear_l': ((0, -1, 0) if name == 'hound' else (0, 1, 0), .16 * k, 180, .82, 50), 'ear_r': ((0, -1, 0) if name == 'hound' else (0, 1, 0), .16 * k, 180, .82, 50)}
    return A.bake_all(Rig(b, d), quad_clips(v))
