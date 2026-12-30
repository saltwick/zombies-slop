"""Clothes and accessories. Every optional piece is one accessory group (UV2.x = id / 16)."""
from chars_human import *

class Torso:
    """Body profile: rings (y, half width, half depth, z). Garments are the same profile, grown."""
    def __init__(s, rings): s.r = np.array(sorted(rings), float)
    def at(s, y): return tuple(np.interp(y, s.r[:, 0], s.r[:, i]) for i in (1, 2, 3))
    def rings(s, y0, y1, grow=0., n=5, flare=0., sq=2.3, x=0.):
        out = []
        for i, y in enumerate(np.linspace(y0, y1, n)):
            w, d, z = s.at(y); f = flare * (1 - i / (n - 1)) ** 2 if flare > 0 else 0; out.append((y, w + grow + f, d + grow + f, z, x, sq))
        return out
    def front(s, y, x=0., grow=0.):
        w, d, z = s.at(y); w += grow; d += grow; return V(x, y, z + d * sqrt(max(0., 1 - min(1, abs(x) / w) ** 2.3)) ** (2 / 2.3))

G = dict(hat1=1, hat2=2, hat3=3, hat4=4, hair1=5, hair2=6, face=7, kit1=8, kit2=9, kit3=10, kit4=11, tie=12, forearm=13, stump=14, joke=15)

# ---------------------------------------------------------------- things on heads. h(x, y, z): head space, metres before scaling
def H(b):
    s = b.s; x, y, z = s.hc; k = s.hs
    return (lambda a, c, d: V(x + a * k, y + c * k, z + d * k)), k

def hatring(m, h, k, rows, c, n=16, cap=('flat', 'soft'), tilt=0, name='hat', **kw):
    """Lathe around the skull: rows (y, half width, half depth, z)."""
    p0 = h(0, .12, -.02)
    P = [h(0, r[0], r[3] if len(r) > 3 else -.015) for r in rows]
    Q = rot('z', tilt) @ rot('x', -tilt * .4)
    P = [p0 + Q @ (p - p0) for p in P]
    return m.tube(P, [(r[1] * k, r[2] * k) for r in rows], c, n, kw.pop('sub', 1), cap=cap, front=Q @ V(0, 0, 1), along=Q @ V(0, 1, 0), sq=kw.pop('sq', 2.1), name=name, bone='hat', keep=True, lo=7, lo2=6, **kw), (lambda a, y, z: p0 + Q @ (h(a, y, z) - p0)), Q

def band(c, y, w, col): over(c, (np.abs(c.V - y) < w), col)

def hair_tufts(m, b, c='54332c', blots=7):
    """Bald on top, wild on the sides."""
    h, k = H(b)
    with m.on(tag='hair_', bone='head'):
        for q in (1, -1):
            for i in range(5):
                a = q * (62 + i * 27); x, z = sin(radians(a)), cos(radians(a)); o = h(x * .162, .045 - .008 * i, z * .150 - .01); L = .055 + .018 * ((i * 3) % 4) / 3
                m.tube([o - V(x, 0, z) * .02 * k, o + V(x, .25, z) * L * .5 * k, o + V(x * 1., -.15 + .5 * ((i + (q > 0)) % 2), z) * L * k], [(.042 * k, .034 * k), (.036 * k, .028 * k), .004 * k], c, 6, 1, name='tuft', paint=hairpaint, cap=(None, 'point'), lo=4, lo2=3, lod=2, keep=i % 2 == 0)
        for i in range(3): m.tube([h(-.03 + i * .03, .178, -.03), h(-.05 + i * .045, .225, -.01 + .02 * i), h(-.07 + i * .06, .205, .06)], [.004 * k, .0035 * k, .001 * k], c, 3, 2, name='strand', lod=0)
def hair_mop(m, b, c='c2623a'):
    h, k = H(b)
    with m.on(tag='hair_', bone='head'):
        m.ball(h(0, .098, -.012), (.179 * k, .112 * k, .178 * k), c, 12, 6, R=rot('x', -20), name='cap', paint=hairpaint, keep=True)
        for i in range(11):
            a = i * 34 + 14; x, z = sin(radians(a)), cos(radians(a)); f = z > .4
            o = h(x * .15, .155, z * .132 - .005) if f else h(x * .15, .10, z * .14 - .02); L = (.085 if f else .13) * (1 + .25 * sin(i * 5))
            m.tube([o, o + V(x * .05, .012 if f else -.03, z * (.042 if f else .07)) * k, o + V(x * .07, -L * .55, z * (.056 if f else .085)) * k, o + V(x * .06 + .02 * sin(i * 3), -L, z * (.050 if f else .075)) * k], [(.040 * k, .020 * k), (.042 * k, .020 * k), (.030 * k, .015 * k), .003 * k], c, 5, 1, front=norm(V(x, .02, z)), name='lock', paint=hairpaint, cap=(None, 'point'), lod=1, lo=4)
def hair_mohawk(m, b, c='2b2438', tip='e2553c', n=6):
    h, k = H(b)
    with m.on(tag='hair_', bone='head'):
        for i in range(n):
            a = radians(-52 + i * 150 / (n - 1)); o = h(0, .02 + .165 * cos(a), -.02 - .155 * sin(a)); d = V(0, cos(a), -sin(a)); L = (.11 + .03 * (i % 2)) * k; w = V(.012 * (-1) ** i, 0, 0) * k
            m.tube([o - d * .02 * k, o + d * L * .45 + w, o + d * L + V(0, -.01, -.035) * k], [(.024 * k, .040 * k), (.019 * k, .032 * k), .002 * k], c, 6, 1, front=(0, d[2], -d[1]), name='spike', paint=lambda q: (hairpaint(q), over(q, smooth(.4, .9, q.V), tip)), cap=(None, 'point'), lo=4, lo2=3, keep=i % 2 == 0)

def goggles(m, b, c='20c3b4', lens='ff9d2e', shades=False):
    h, k = H(b)
    with m.on(tag='face_', bone='head'):
        for q in (1, -1):
            e = h(q * .074, .05, .158)
            if shades: m.ball(e + V(0, -.003, .02) * k, (.060 * k, .044 * k, .016 * k), '17131f', 10, 6, name='lens', paint=lambda c_: (over(c_, lines(c_.X * .7 + c_.Y, .06 * k, .013 * k) * (c_.N[..., 2] > .2) * .8, 'c9b8ff')), res=1.4, sq=2.6, keep=True)
            else:
                m.tube([e + V(0, 0, -.01) * k, e + V(0, 0, .03) * k], [(.060 * k, .054 * k), (.056 * k, .05 * k)], c, 12, 1, cap=(None, [(.0, .82), (-.12, .78), (-.12, .001)]), name='rim', keep=True)
                m.ball(e + V(0, 0, .022) * k, (.045 * k, .041 * k, .010 * k), lens, 10, 5, name='glass', glow=.35, paint=lambda c_: over(c_, lines(c_.X * .7 + c_.Y, .05 * k, .01 * k), 'fff3c8'))
        m.tube([h(-.03, .058, .178), h(0, .066, .19), h(.03, .058, .178)], [.009 * k] * 3, '17131f' if shades else c, 5, 1, name='bridge')
        m.tube([h(.128, .055, .13), h(.176, .06, .06), h(.174, .062, -.03)] if shades else [h(.128, .055, .12), h(.178, .06, .03), h(.15, .066, -.11), h(0, .07, -.178), h(-.15, .066, -.11), h(-.178, .06, .03), h(-.128, .055, .12)], [(.016 * k, .005 * k)] * (3 if shades else 7), '17131f' if shades else '2a2438', 4, 1, front=(0, 1, 0), name='strap')
        if shades: m.tube([h(-.128, .055, .13), h(-.176, .06, .06), h(-.174, .062, -.03)], [(.016 * k, .005 * k)] * 3, '17131f', 4, 1, front=(0, 1, 0), name='strap')
def spectacles(m, b, c='d8a03c'):
    h, k = H(b)
    with m.on(tag='face_', bone='head'):
        for q in (1, -1):
            e = h(q * .074, .046, .192); r = (.055 if q > 0 else .05) * k; P = [e + V(cos(a) * r, sin(a) * r * .95, -.02 * k * abs(cos(a)) * (cos(a) * q > 0)) for a in np.linspace(0, 2 * pi, 11 if m.q == 0 else 7)]
            m.tube(P, [.0062 * k] * len(P), c, 5, 1, cap=(None, None), front=(0, 0, 1), name='rim', paint=metal(k), keep=m.q == 1, lo=3)
            m.tube([h(q * .125, .05, .178), h(q * .176, .055, .05), h(q * .178, .05, -.02)], [.005 * k] * 3, c, 4, 1, name='arm', lod=0)
        m.tube([h(-.022, .055, .2), h(0, .064, .208), h(.022, .055, .2)], [.0055 * k] * 3, c, 4, 1, name='bridge', lod=0)
        m.stroke([h(.05, .07, .21), h(.09, .02, .21)], .003 * k, 'ffffff', 'face_')

# ---------------------------------------------------------------- hats
def bellhop_hat(m, b, c='c8323c'):
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.145, .112, .112, -.02), (.152, .116, .116, -.02), (.172, .116, .116, -.02), (.178, .110, .110, -.02), (.252, .102, .102, -.02), (.262, .096, .096, -.02)], c, 16, tilt=-11, paint=lambda q: (cloth(seam=False, folds=.2, dirt=0)(q), over(q, lines(q.A, .038 * k, .006 * k) * (q.V > .5) * 0, 'ffd36a')), tint='a', crease=40)
        m.tube([p(0, .151, -.02), p(0, .173, -.02)], [.1195 * k] * 2, 'f0b93e', 16, 1, cap=(None, None), front=Q @ V(0, 0, 1), name='braid', bone='hat', paint=lambda q: mul(q, smooth(.4, .9, np.sin(q.A / k * 260 + q.L / k * 260)), (.7, .6, .5)))
        button(m, p(0, .268, -.02), (0, 1, 0), .016 * k, bone='hat', name='knob')
        m.tube([p(.112, .16, -.01), p(.135, .02, .05), p(.085, -.115, .11), p(0, -.15, .135), p(-.085, -.115, .11), p(-.135, .02, .05), p(-.112, .16, -.01)], [(.007 * k, .003 * k)] * 7, '2a1f2c', 3, 1, name='strap', bone='head', lod=0)
def toque(m, b, c='f4efe2'):
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.10, .158, .152, -.02), (.108, .162, .156, -.02), (.165, .162, .156, -.02), (.172, .158, .152, -.02), (.20, .185, .180, -.03), (.265, .205, .195, -.04), (.32, .165, .155, -.055), (.338, .08, .08, -.06)], c, 18, tilt=9, sub=1, fold=lambda a, t: 1 + (.055 * sin(a * 9) * smooth(.35, .7, t)), paint=lambda q: (mul(q, clamp(-np.sin(q.U * 2 * pi * 9)) * smooth(.42, .6, q.V), (.74, .7, .82)), over(q, clamp(wave(q, k, 5) - .45) * 1.2, 'c8894a')), crease=65)
        m.dot(p(.09, .24, .13), .022 * k, 'b03a2e', 'hat_'); m.dot(p(.05, .28, .12), .012 * k, 'b03a2e', 'hat_')
def bucket_hat(m, b, c='f2c84b', stripe='e9573f'):
    h, k = H(b)
    with m.on(tag='hat_'):
        hatring(m, h, k, [(.080, .238, .235, .0), (.092, .234, .23, -.005), (.130, .172, .168, -.015), (.135, .165, .160, -.018), (.205, .142, .138, -.02), (.222, .11, .108, -.02)], c, 18, tilt=7, paint=lambda q: (straw(q), over(q, (np.abs(q.V - .60) < .06), stripe), mul(q, lines(q.L / k, .017, .003), (.7, .62, .55))), cap=([(-.05, .8), (.04, .001)], 'soft'), crease=60)
def shower_cap(m, b, c='ff9ec1', lift=0.):
    h0, k = H(b); h = lambda x, y, z: h0(x, y + lift, z)
    with m.on(tag='hat_'):
        dots = lambda q: (over(q, (np.hypot((q.A / k / .06 + .5 * (np.floor(q.L / k / .06) % 2)) % 1 - .5, q.L / k / .06 % 1 - .5) < .25) * 1., 'fff6ea'), mul(q, clamp(np.sin(q.U * 2 * pi * 12)) * smooth(.45, .1, q.V), (.75, .62, .78)))
        hatring(m, h, k, [(.062, .183, .172, -.012), (.082, .176, .166, -.014), (.10, .196, .188, -.02), (.16, .205, .196, -.03), (.225, .165, .155, -.035), (.25, .08, .08, -.035)], c, 18, tilt=0, sub=2, fold=lambda a, t: 1 + .035 * sin(a * 12) * (1 - smooth(.3, .8, t)), paint=dots, crease=70)
def plunger(m, b, c='c8402e'):
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.155, .098, .098, -.02), (.165, .104, .104, -.02), (.21, .092, .092, -.02), (.245, .055, .055, -.02), (.262, .028, .028, -.02), (.29, .024, .024, -.02)], c, 14, tilt=-13, sub=1, crease=60, paint=lambda q: mul(q, smooth(.5, 1, np.sin(q.N[..., 0] * 4 + 1)), (1.5, 1.35, 1.3)))
        m.tube([p(0, .28, -.02), p(0, .50, -.02)], [.015 * k, .0135 * k], 'd99b55', 7, 1, name='stick', bone='hat', paint=lambda q: mul(q, clamp(np.sin(q.A * 700 + 4 * np.sin(q.L * 40))) * .6, (.7, .6, .5)), keep=True)

# ---------------------------------------------------------------- kits
def short_sleeves(m, b, sleeve_c, skin_c, right=.42, left=.36, **k):
    for q, t in SIDES:
        x = right if t == 'r' else left
        if t == 'l':                    # sleeve and upper arm stay, the forearm is group 13
            arm(m, b, t, sleeve_c, None, sleeve_to=x, **k)
        else: arm(m, b, t, sleeve_c, None, sleeve_to=x, **k)

def bare_arms(m, b, skin_c, blotch, r=(.047, .038), size=1., wraps=True, wpaint=None):
    k = b.s.k * b.s.limb
    for q, t in SIDES:
        A, E, W = b.J['arm_' + t], b.J['fore_' + t], b.J['hand_' + t]; at = lambda x: mix(A, E, x * 2) if x < .5 else mix(E, W, x * 2 - 1)
        def seg(ys, name, **kw):
            sr = lambda x: np.interp(x, [0, .3, .44, .5, .57, .70, .9, 1.04], np.array([1.05, 1.0, .9, .98, .94, 1.12, r[1] / r[0], r[1] / r[0]]) * r[0]) * k
            m.tube([at(min(y, 1)) + norm(W - E) * max(0, y - 1) * .2 * k for y in ys], [sr(y) for y in ys], skin_c, 10, 2, tag=None, name=name, tint='skin', paint=skin(blotch, k), bone=b.arm[t], front=(0, 0, 1), **kw) if 0 else m.tube([at(min(y, 1)) + norm(W - E) * max(0, y - 1) * .2 * k for y in ys], [sr(y) for y in ys], skin_c, 10, 2, name=name, tint='skin', paint=skin(blotch, k), bone=b.arm[t], front=(0, 0, 1), **kw)
        if t == 'r':
            seg((.22, .34, .44, .5, .56, .68, .84, 1.04), 'arm_r', cap=(None, 'soft')); hand(m, b, t, skin_c, size=size, blotch=blotch)
            if wraps: m.tube([at(.70), at(.74), at(.9), at(.93)], [r[0] * 1.14 * k, r[0] * 1.17 * k, r[1] * 1.22 * k, r[1] * 1.12 * k], 'e8dcc0', 10, 1, cap=('flat', 'flat'), name='wrap_r', bone=b.arm[t], paint=bandage(k, 'a8476a'), front=(0, 0, 1))
        else:
            seg((.22, .34, .44, .5, .545), 'arm_l', cap=(None, 'round'))
            with m.on(group=G['forearm']): seg((.49, .54, .60, .70, .84, 1.04), 'arm_l2', cap=(None, 'soft')); hand(m, b, t, skin_c, size=size, blotch=blotch)
            with m.on(group=G['stump'], bone='fore_l'):
                e, d = at(.54), norm(W - E); m.tube([e - d * .02 * k, e + d * .05 * k, e + d * .075 * k], [.016 * k, .015 * k, .022 * k], IVORY, 7, 1, name='stumpbone', paint=bone_paint, cap=(None, 'round'), keep=True)
                m.tube([e - d * .012 * k, e + d * .012 * k], [r[0] * 1.06 * k, r[0] * .9 * k], 'e8dcc0', 9, 1, name='stumpwrap', paint=bandage(k, 'c03a55'), cap=('flat', 'soft'))

def swim_ring(m, b, T, y=.90, c='ff5a4a', c2='fff4e0', R=.075, duck=True):
    k = b.s.k; w, d, z = T.at(y); n = 18 if m.q == 0 else 12 if m.q == 1 else 8
    P = [V(sin(a) * (w + R * .75), y + .012 * sin(a * 2 + 1) * k, z + cos(a) * (d + R * .75)) for a in np.linspace(0, 2 * pi, n + 1)]
    def p(q):
        over(q, (np.sin(q.V * 2 * pi * 6) > 0) * 1., c2); s = np.cos((q.U - .5) * 2 * pi); mul(q, smooth(.965, .995, np.cos((q.U) * 2 * pi - 1.0)) * .9, (1.5, 1.4, 1.4)); mul(q, smooth(.006, .001, np.minimum(np.abs(q.U - .5), 1) * q.part.w), (.7, .6, .7))
    with m.on(tag='ring_'):
        m.tube(P, [R] * (n + 1), c, 9, 1, cap=(None, None), front=(0, 1, 0), name='tube', shade=.5, paint=p, bone=b.torso, keep=True, brush=.5, lo=6, lo2=4)
        if duck:                        # it has a face, and the face regrets everything
            o = P[0] + V(0, .03, R * .55) * 1.; m.tube([o + V(0, -.02, -.02) * k, o + V(0, .05, .015) * k, o + V(0, .10, .03) * k], [.045 * k, .034 * k, .032 * k], 'ffd23a', 9, 1, name='neck', bone='spine')
            m.ball(o + V(0, .135, .045) * k, .056 * k, 'ffd23a', 11, 8, name='duck', bone='spine', keep=True); m.ball(o + V(0, .122, .098) * k, (.034 * k, .012 * k, .028 * k), 'ff7a1f', 9, 5, name='beak', bone='spine')
            for q in (1, -1): m.ball(o + V(q * .026, .152, .088) * k, .012 * k, '1a1020', 6, 5, name='deye', bone='spine', lod=0)

def camera(m, b, T, y=1.10):
    k = b.s.k; f = T.front(y, 0, .03 * k); n = b.s.neck[0] + .03 * k
    with m.on(tag='cam_'):
        m.box(f + V(0, 0, .02 * k), (.115 * k, .075 * k, .045 * k), '3b3f55', bev=.25, name='body', bone='tie', paint=lambda q: (leather(k)(q), over(q, (q.Y > f[1] + .018 * k) * 1., 'b9bed0')), keep=True)
        m.tube([f + V(0, -.005, .03) * k, f + V(0, -.005, .072) * k], [.030 * k, .027 * k], '23202e', 10, 1, cap=(None, [(0, .8), (-.3, .75), (-.3, .001)]), name='lens', bone='tie'); m.ball(f + V(0, -.005, .062) * k, (.02 * k, .02 * k, .008 * k), '7fe0ff', 8, 4, name='glass', bone='tie', lod=0)
        m.box(f + V(-.03, .046, .015) * k, (.03 * k, .018 * k, .03 * k), 'e0503c', name='flash', bone='tie', lod=0)
        for q in (1, -1): m.tube([f + V(q * .055, .03, .02) * k, T.front(mix(y, n, .55), q * .085 * k, .022 * k), V(q * .078 * k, n - .01 * k, .02), V(q * .05 * k, n + .015 * k, -.06 * k)], [(.009 * k, .003 * k)] * 4, 'e8b23a', 4, 2, front=(0, 0, 1), name='strap', bone=b.torso, lod=1, keep=True)

def whistle(m, b, T, y=1.13):
    k = b.s.k; f = T.front(y, .0, .025 * k); n = b.s.neck[0] + .02 * k
    with m.on(tag='whistle_'):
        for q in (1, -1): m.tube([f, T.front(mix(y, n, .5), q * .05 * k, .02 * k), V(q * .075 * k, n - .01 * k, .03), V(q * .05 * k, n + .01 * k, -.06 * k)], [.0055 * k] * 4, '3fd0c0', 4, 2, name='cord', bone=b.torso, lod=1, keep=True)
        m.tube([f + V(-.018, -.022, .012) * k, f + V(.018, -.022, .012) * k], [.022 * k] * 2, 'ff8a2a', 9, 1, name='drum', bone='tie', cap=('bevel', 'bevel')); m.box(f + V(0, -.012, .042) * k, (.02 * k, .016 * k, .045 * k), 'ff8a2a', name='pipe', bone='tie', lod=0)

def towel(m, b, T, c='46c3d8', c2='fff3dc'):
    k = b.s.k; n = b.s.neck[0]
    with m.on(tag='towel_'):
        P = [T.front(n - .30 * k, .10 * k, .035 * k), T.front(n - .16 * k, .10 * k, .035 * k), V(.105 * k, n + .005 * k, .055 * k), V(.09 * k, n + .045 * k, -.03 * k), V(0, n + .05 * k, -.095 * k), V(-.09 * k, n + .045 * k, -.03 * k), V(-.105 * k, n + .005 * k, .055 * k), T.front(n - .14 * k, -.11 * k, .035 * k), T.front(n - .24 * k, -.12 * k, .035 * k)]
        m.tube(P, [(.050 * k, .010 * k), (.046 * k, .014 * k), (.036 * k, .024 * k), (.032 * k, .026 * k), (.034 * k, .028 * k), (.032 * k, .026 * k), (.036 * k, .024 * k), (.046 * k, .014 * k), (.050 * k, .010 * k)], c, 8, 2, front=(0, .2, 1), name='roll', bone=b.torso, cap=('flat', 'flat'), sq=2.8, keep=True, paint=lambda q: (over(q, (np.sin(q.L / k * 60) > .2) * 1., c2), mul(q, (cells(q.A / k / .006, q.L / k / .006) > .6) * .4, (.86, .84, .9))))

def apron(m, b, T, c='f1ead8', hem=.60, top=1.26, lift=.018, stain='a83a30', stripe=None, trim=None, paint=None):
    """Bib apron with grim menu suggestions."""
    k = b.s.k; low = T.r[0][0]; hem = max(hem, b.s.hip[1] - .20 * k)      # short: it hangs from the hips and the knees come up
    ys = np.linspace(hem, top, 7 if m.q == 0 else 4)
    def wdt(y): return np.interp(y, [hem, .9 * k, 1.0 * k, top], [.175 * k, .175 * k, .150 * k, .085 * k])
    P = np.array([[T.front(max(y, T.r[0][0]), u * wdt(y), lift * k + (.045 * k if y < low + .1 else 0) + .30 * max(0, low + .05 * k - y)) * V(1, 0, 1) + V(0, y, 0) for u in np.linspace(-1, 1, (6 if m.q == 0 else 3) + 1)] for y in ys])
    B = P - V(0, 0, .010 * k); G_ = np.concatenate([P, B[:, ::-1], P[:, :1]], 1); G_ = np.concatenate([G_[:1] * .5 + G_[:1, ::-1] * .5 if 0 else G_[:1] * 1., G_, G_[-1:]], 0)
    mid = lambda r: np.concatenate([(r[:len(r) // 2] + r[len(r) // 2:-1][::-1]) / 2, ((r[:len(r) // 2] + r[len(r) // 2:-1][::-1]) / 2)[::-1], ((r[0] + r[-2]) / 2)[None]])
    G_[0] = mid(G_[1]); G_[-1] = mid(G_[-2])
    def pt(q):
        if stripe: over(q, (np.sin(q.X / k * 2 * pi / .034) > .2) * 1., stripe)
        (paint or cloth(seam=False, folds=.5, dirt=.5, k=k))(q)
        if stain: over(q, clamp(wave(q, k * 1.3, 4) - .2) * 1.3 * smooth(top, hem + .15, q.Y), stain)
        if trim: e = np.minimum(np.minimum(np.abs(q.Y - hem), np.abs(q.Y - top)), wdt(q.Y) - np.abs(q.X)); over(q, (np.abs(e - .012 * k) < .004 * k) * 1., trim)
        over(q, (np.abs(np.abs(q.X) - .055 * k) < .003 * k) * (q.Y < .93 * k) * (q.Y > .80 * k) * .8, 'b8a98c')
    with m.on(tag='apron_'):
        m.add(G_, c, True, 'bib', bone=b.coat, paint=pt, crease=60, keep=True)
        for q in (1, -1): m.tube([T.front(top - .01 * k, q * .078 * k, .02 * k), V(q * .085 * k, b.s.neck[0] + .01 * k, .045 * k), V(q * .05 * k, b.s.neck[0] + .03 * k, -.06 * k)], [(.012 * k, .004 * k)] * 3, c, 4, 2, front=(0, 0, 1), name='strap', bone=b.torso, lod=1)
        w, d, z = T.at(.97 * k); m.loft([(.95 * k, w + .012 * k, d + .012 * k, z), (.985 * k, w + .012 * k, d + .012 * k, z)], 'd8cfb8', 14, 1, cap=(None, None), name='tie', bone='spine')
        m.box(V(.12 * k, .93 * k, T.at(.93 * k)[1] + .02 * k), (.018 * k, .15 * k, .010 * k), 'c9ccd8', rot('z', 14), name='spoon', bone='hips', lod=0, paint=metal(k))

def jacket(m, b, T, c='c8323c', braid='f0b93e', buttons=True):
    """Short bellhop jacket with far too much gold."""
    k = b.s.k; y0, y1 = b.s.hip[1] - .018 * k, b.s.neck[0] + .012 * k
    with m.on(tag='jacket_'):
        m.loft(T.rings(y0, y1 - .02 * k, .016 * k, 7, flare=.022 * k), c, 18, 1, cap=([(0, .9), (-.02, .001)], 'soft'), name='body', tint='a', bone=b.coat, paint=lambda q: (cloth(k=k, hem=-1)(q), over(q, (np.abs(q.Y - y0 - .022 * k) < .006 * k), braid), over(q, (np.abs(q.X) < .004 * k) * (q.N[..., 2] > 0), '3a1a26')), keep=True)
        n = b.s.neck; m.loft([(y1 - .02 * k, .088 * k, .080 * k, n[1] + .012 * k), (y1 + .035 * k, .084 * k, .078 * k, n[1] + .018 * k)], c, 14, 1, cap=(None, [(0, .86), (-.3, .8), (-.3, .001)]), name='collar', tint='a', bone=b.neckw)
        m.loft([(y1 + .026 * k, .087 * k, .081 * k, n[1] + .018 * k), (y1 + .038 * k, .087 * k, .081 * k, n[1] + .018 * k)], braid, 14, 1, cap=('flat', 'flat'), name='collarbraid', bone=b.neckw, lod=1)
        for i in range(4):
            y = mix(y0 + .14 * k, y1 - .08 * k, i / 3); w = (.045 + .018 * i) * k
            P = [T.front(y + (.012 * k if abs(u) > .5 else 0), u * w, .020 * k) for u in (-1, -.4, .4, 1)]
            m.tube(P, [(.009 * k, .006 * k)] * 4, braid, 4, 1, cap=('flat', 'flat'), front=(0, 0, 1), name='frog', bone=b.torso, lod=1, keep=m.q == 1)
            for q in (1, -1) if buttons else (): button(m, T.front(y, q * w, .024 * k), (q * .3, 0, 1), .013 * k, bone=b.torso)
        for q, t in SIDES:
            s = b.J['arm_' + t]; m.ball(s + V(q * .012, .058, 0) * k, (.060 * k, .016 * k, .058 * k), braid, 10, 5, R=rot('z', -q * 26), name='epaulette', bone='shoulder_' + t, paint=metal(k), keep=m.q == 1)
            for i in range(4 if m.q == 0 else 0):
                a = radians(-54 + i * 36); p = s + V(q * (.012 + .058 * cos(a)), .044 - .03 * cos(a), .056 * sin(a)) * k; m.tube([p, p + V(q * .008, -.038, 0) * k], [.009 * k, .011 * k], braid, 3, 1, cap=(None, 'flat'), name='tassel', bone='shoulder_' + t, lod=0)

def tank_top(m, b, T, c='f04a35', badge='fff4e0'):
    k = b.s.k; y0, y1 = b.s.hip[1] - .018 * k, b.s.neck[0] - .02 * k
    with m.on(tag='tank_'):
        def p(q):
            cloth(hem=-1, k=k)(q); f = q.N[..., 2] > .2; r = np.hypot(q.X, (q.Y - 1.13 * k)); a = np.arctan2(q.Y - 1.13 * k, q.X)
            over(q, f * smooth(.071 * k, .066 * k, r) * smooth(.030 * k, .035 * k, r) * 1., badge); over(q, f * (r < .066 * k) * (r > .035 * k) * (np.abs((a / (pi / 2) + .5) % 1 - .5) < .17), 'e8503a'); over(q, (np.abs(q.Y - .99 * k) < .012 * k) * 1., badge)
        m.loft(T.rings(y0, y1, .016 * k, 7, flare=.022 * k), c, 18, 1, cap=([(0, .9), (-.02, .001)], 'soft'), name='body', bone=b.coat, paint=p, keep=True, res=1.2)
def necktie(m, b, T, c='e0503c', c2='ffd36a', L=.27):
    k = b.s.k; n = b.s.neck[0]; f = T.front(n - .055 * k, 0, .022 * k)
    with m.on(tag='tie_', bone='tie'):
        m.box(f + V(0, .01, .006) * k, (.045 * k, .042 * k, .028 * k), c, bev=.3, taper=1.25, name='knot', lod=1)
        P = [f, f + V(.004, -.10, .012) * k, f + V(-.004, -L * .78, .018) * k, f + V(-.004, -L, .016) * k]
        m.tube(P, [(.016 * k, .008 * k), (.028 * k, .008 * k), (.040 * k, .008 * k), (.003 * k, .004 * k)], c, 6, 1, front=(0, 0, 1), sq=3, name='blade', paint=lambda q: over(q, (np.sin((q.X * .8 + q.Y) / k * 190) > .35) * 1., c2), keep=True, lo=4, lo2=4)

# ================================================================ town, pier and the specialists
def coat(m, b, T, c, hem=.52, gap=None, tint='a', lapel='3a2a44', paint=None, rag=.05):
    """Long open coat with tails, lapels and a stand up collar."""
    k = b.s.k; n = b.s.neck; h = b.s.hip[1]; rg = []
    for y, g, fl in ((n[0] - .005 * k, .012, 0), (n[0] - .05 * k, .022, 0), (1.18 * k if k == 1 and n[0] > 1.3 else n[0] - .16 * k, .024, 0), (h + .22 * k, .020, 0), (h + .10 * k, .020, 0), (h - .02 * k, .034, .0), (h - .15 * k, .055, 0), (hem * k, .078, 0)):
        w, d, z = T.at(max(y, h - .02 * k)); rg.append((y, w + g * k, d + g * k, z, 0, 2.3))
    with m.on(tag='coat_'):
        m.shell(rg[::-1], c, n=15, gap=gap or (lambda t: .95 - .62 * smooth(.0, .55, t)), thick=.016 * k, name='body', tint=tint, paint=paint or cloth(hem=-1, k=k), bone=b.coat, keep=True, edge=lambda a, t: (-rag * k * abs(sin(a * 4.3 + 1)) if t < .05 else 0))
        for q in (1, -1):
            P = [T.front(y, q * x * k, g * k) for y, x, g in ((n[0] - .02 * k, .082, .030), (n[0] - .11 * k, .098, .034), (n[0] - .24 * k, .062, .034))]
            m.tube([V(q * .070 * k, n[0] + .030 * k, n[1] + .01 * k)] + P, [(.022 * k, .010 * k), (.040 * k, .010 * k), (.042 * k, .010 * k), (.008 * k, .006 * k)], lapel, 5, 1, front=(0, .1, 1), name='lapel', bone=b.torso, paint=cloth(seam=False, dirt=0, k=k), lod=1, keep=True)
        m.tube([V(.08 * k, n[0] + .015 * k, .055 * k), V(.098 * k, n[0] + .035 * k, -.01 * k), V(0, n[0] + .055 * k, -.095 * k), V(-.098 * k, n[0] + .035 * k, -.01 * k), V(-.08 * k, n[0] + .015 * k, .055 * k)], [(.034 * k, .012 * k)] * 5, lapel, 5, 1, front=(1, 0, 0), name='collar', bone=b.torso, lod=1, paint=cloth(seam=False, dirt=0, k=k))
        for i in range(3):
            for q in (1, -1): button(m, T.front(h + (.17 + .085 * i) * k, q * (.105 + .012 * i) * k, .024 * k), (q * .5, 0, 1), .014 * k, bone=b.torso)
        m.patch('coat_body', T.front(h + .02 * k, .15 * k), (.8, 0, .6), .10 * k, .045 * k, lapel, lift=.010 * k, nu=2, nv=1, name='flap', bone=b.coat, lod=0)
        m.patch('coat_body', V(-.12 * k, h + .30 * k, -.16 * k), (-.3, 0, -1), .11 * k, .10 * k, 'c98a4a', roll=8, lift=.008 * k, nu=2, nv=2, name='patch', bone=b.torso, lod=0, paint=cloth(seam=False, plaid=('7a3a2e', .03 * k, 'f3d9a0'), k=k))

def town_hat(m, b, kind, c, c2=INK):
    h, k = H(b)
    with m.on(tag='hat_'):
        if kind == 'bowler': hatring(m, h, k, [(.120, .222, .230, -.01), (.106, .236, .240, -.01), (.112, .200, .208, -.012), (.120, .170, .172, -.016), (.150, .166, .166, -.018), (.215, .150, .148, -.02), (.262, .095, .095, -.022)], c, 16, tilt=8, paint=lambda q: (cloth(seam=False, folds=.2, dirt=0)(q), over(q, (q.Y > b.s.hc[1] + .115 * k) * (q.Y < b.s.hc[1] + .150 * k) * (np.hypot(q.X, q.Z - b.s.hc[2]) < .185 * k), c2)), cap=([(-.03, .8), (.03, .001)], 'soft'), crease=62)
        if kind == 'shako':
            _, p, Q = hatring(m, h, k, [(.105, .172, .168, -.015), (.125, .174, .170, -.015), (.150, .168, .164, -.016), (.300, .150, .146, -.03), (.315, .162, .158, -.032), (.33, .158, .154, -.032)], c, 14, tilt=-7, tint='a', paint=lambda q: (cloth(seam=False, folds=.3, dirt=0)(q), over(q, (np.abs(q.V - .34) < .03) | (q.V > .70) * (q.V < .80), 'f0b93e')), crease=50)
            m.ball(p(0, .115, .145), (.13 * k, .012 * k, .07 * k), '1d1826', 10, 4, name='peak', bone='hat', keep=m.q == 1); m.ball(p(0, .225, .138), (.036 * k, .044 * k, .012 * k), 'f0b93e', 8, 5, name='plate', bone='hat', paint=metal(k))
            m.tube([p(0, .30, .11), p(0, .38, .125), p(.01, .46, .10), p(.03, .50, .04)], [.012 * k, .030 * k, .034 * k, .004 * k], 'f4efe2', 6, 1, name='plume', bone='hat', paint=hairpaint, keep=True)
        if kind == 'postie':
            _, p, Q = hatring(m, h, k, [(.110, .168, .164, -.015), (.150, .170, .166, -.015), (.165, .200, .196, -.02), (.190, .206, .200, -.025), (.215, .150, .150, -.03)], c, 16, tilt=-9, tint='a', paint=lambda q: (cloth(seam=False, folds=.4, dirt=0)(q), over(q, (q.V < .40) * (q.V > .1), '2a2238')), crease=58)
            m.ball(p(0, .112, .15), (.135 * k, .012 * k, .075 * k), '1d1826', 10, 4, name='peak', bone='hat', keep=m.q == 1); m.ball(p(0, .16, .168), (.034 * k, .026 * k, .012 * k), 'f0b93e', 8, 4, name='badge', bone='hat', lod=0, paint=metal(k))
        if kind == 'scarf':
            m.ball(h(0, .078, -.02), (.186 * k, .135 * k, .186 * k), c, 14, 6, R=rot('x', -14), name='wrap', bone='hat', keep=True, paint=cloth(seam=False, dots=('fff3dc', .06 * k, .24), dirt=0, k=k))
            for q in (1, -1): m.tube([h(q * .02, .02, -.195), h(q * .07, .03, -.24), h(q * .10, -.05, -.25)], [(.02 * k, .008 * k), (.034 * k, .008 * k), .003 * k], c, 5, 1, front=(0, 0, 1), name='tail', bone='hat', lod=1)
            m.ball(h(0, .02, -.20), .024 * k, c, 6, 4, name='knot', bone='hat', lod=0)
        if kind == 'sailor':
            _, p, Q = hatring(m, h, k, [(.125, .160, .156, -.02), (.135, .166, .162, -.02), (.175, .172, .168, -.02), (.185, .160, .156, -.02), (.215, .12, .118, -.022), (.225, .05, .05, -.022)], c, 16, tilt=-12, paint=lambda q: (cloth(seam=False, folds=.4, dirt=0)(q), over(q, (np.abs(q.V - .22) < .02), '3a62b8')), crease=50)
            m.ball(p(0, .235, -.022), .018 * k, '3a62b8', 6, 4, name='bobble', bone='hat', lod=0)
        if kind == 'boater':
            hatring(m, h, k, [(.128, .235, .235, -.01), (.142, .235, .235, -.01), (.144, .158, .156, -.015), (.222, .152, .150, -.02), (.228, .145, .143, -.02)], c, 18, tilt=9, paint=lambda q: (straw(q), over(q, (q.Y > b.s.hc[1] + .150 * k) * (np.hypot(q.X, q.Z - b.s.hc[2]) < .175 * k) * (q.V < .80), 'd23c3c')), cap=([(-.03, .74), (.03, .001)], 'flat'), crease=40)
        if kind == 'tiny':
            _, p, Q = hatring(m, h, k, [(.168, .098, .098, .02), (.176, .098, .098, .02), (.178, .060, .060, .02), (.250, .066, .066, .02), (.256, .06, .06, .02)], c, 12, tilt=17, paint=lambda q: over(q, (q.V > .50) * (q.V < .64), 'ffd23f'), cap=('flat', 'flat'), crease=40)
            m.tube([p(.05, .20, .03), p(.10, .26, .03), p(.11, .33, .05)], [.006 * k, .012 * k, .002 * k], '7fe05a', 5, 1, name='feather', bone='hat', lod=1)
        if kind == 'souwester':
            hatring(m, h, k, [(.030, .205, .25, -.06), (.045, .20, .24, -.055), (.105, .176, .180, -.02), (.170, .160, .156, -.02), (.225, .11, .11, -.025)], c, 16, tilt=0, paint=lambda q: (mul(q, smooth(.6, 1, np.sin(q.N[..., 0] * 4 + 1)), (1.25, 1.2, 1.1)), mul(q, lines(q.V, .16, .012), (.7, .6, .5))), brushes=[(h(0, .04, .2), .13 * k, (0, .085 * k, -.01 * k))], cap=([(-.03, .8), (.05, .001)], 'soft'), crease=62)
        if kind == 'beanie':
            _, p, Q = hatring(m, h, k, [(.090, .176, .170, -.015), (.105, .180, .174, -.015), (.16, .166, .162, -.018), (.21, .115, .115, -.02), (.232, .05, .05, -.02)], c, 16, tilt=5, paint=lambda q: over(q, (np.sin(q.U * 2 * pi * 4) > 0) * (q.V > .2) * 1., c2))
            m.tube([p(0, .23, -.02), p(0, .285, -.02)], [.008 * k, .007 * k], 'd8d3c8', 5, 1, name='pin', bone='hat', keep=True)
            for q in (1, -1): m.tube([p(0, .28, -.02), p(q * .05, .288, -.02), p(q * .125, .282, -.02), p(q * .145, .28, -.02)], [(.010 * k, .008 * k), (.030 * k, .006 * k), (.034 * k, .006 * k), (.012 * k, .004 * k)], 'ff5a4a' if q > 0 else '3fc0e8', 6, 1, front=(0, 1, .4 * q), name='blade', bone='hat', keep=True)
            m.ball(p(0, .29, -.02), .014 * k, 'ffd23f', 6, 4, name='nut', bone='hat', lod=0)
        if kind == 'hard':
            _, p, Q = hatring(m, h, k, [(.088, .205, .225, .0), (.100, .205, .225, .0), (.106, .178, .178, -.015), (.165, .170, .168, -.018), (.225, .125, .125, -.02), (.25, .05, .05, -.02)], c, 16, tilt=-5, paint=lambda q: (metal(k)(q), over(q, (np.abs(q.X) < .020 * k) * (q.Y > b.s.hc[1] + .12 * k) * 1., 'fff1c4')), cap=([(-.03, .8), (.05, .001)], 'soft'), crease=48)
        if kind == 'swimcap':
            m.ball(h(0, .070, -.018), (.188 * k, .148 * k, .190 * k), c, 14, 6, R=rot('x', -12), name='cap', bone='hat', keep=True, part=(-12, 90), paint=lambda q: (over(q, (np.abs(q.X) < .022 * k) * 1., c2), mul(q, smooth(.7, 1, np.sin(q.N[..., 0] * 3 + 1.2)), (1.3, 1.3, 1.3))))
        if kind == 'bucket':
            _, p, Q = hatring(m, h, k, [(.070, .205, .200, -.01), (.085, .210, .205, -.01), (.098, .200, .195, -.01), (.30, .150, .146, -.02), (.31, .142, .138, -.02)], 'a9b4c4', 16, tilt=12, paint=lambda q: (metal(k)(q), mul(q, lines(q.V, .30, .02), (.6, .6, .7))), cap=([(-.03, .85), (.2, .001)], 'flat'), crease=45)
            m.tube([p(.205, .10, -.01), p(.19, -.03, .10), p(0, -.10, .16), p(-.19, -.03, .10), p(-.205, .10, -.01)], [.0065 * k] * 5, '6d7484', 4, 2, name='handle', bone='hat', lod=1)

def sash(m, b, T, c='8a5a34', bag=True, side=1):
    """Satchel strap across the chest, bag on the hip with letters nobody will ever get."""
    k = b.s.k; y1 = b.s.neck[0] - .02 * k; y0 = b.s.hip[1] + .09 * k; pts = []
    for i in range(5):
        t = i / 4; pts.append(T.front(mix(y1, y0, t), side * mix(-.10, .13, t) * k, .030 * k))
    back = [V(side * .19 * k, y0 - .02 * k, -.02 * k), V(side * .06 * k, (y0 + y1) / 2, -T.at((y0 + y1) / 2)[1] - .02 * k), V(-side * .10 * k, y1 + .01 * k, -.07 * k)]
    with m.on(tag='sash_'):
        m.tube([back[2], V(-side * .11 * k, y1 + .025 * k, .0)] + pts + back[:2] + [back[2]], [(.020 * k, .006 * k)] * 10, c, 4, 1, cap=(None, None), front=(0, 0, 1), name='strap', bone=b.torso, paint=leather(k), keep=True)
        if bag:
            o = V(side * .235 * k, y0 - .13 * k, .02 * k); m.box(o, (.085 * k, .17 * k, .20 * k), c, rot('z', side * 6), bev=.25, name='bag', bone=b.coat, paint=leather(k), keep=True); m.box(o + V(side * .022, .035, 0) * k, (.055 * k, .11 * k, .21 * k), '6e4428', rot('z', side * 6), bev=.2, name='flap', bone=b.coat, lod=0, paint=leather(k))
            for i in range(3): m.box(o + V(side * .0, .10 + .012 * i, -.05 + .045 * i) * k, (.012 * k, .07 * k, .075 * k), 'fbf3dc', rot('x', -18 + 16 * i), n=4, name='letter', bone=b.coat, lod=0, paint=lambda q: over(q, (np.hypot(q.Y - q.Y.max() + .02 * k, q.Z - q.Z.mean() - .02 * k) < .010 * k) * 1., 'd83c3c'))

def crossbelts(m, b, T):
    k = b.s.k; sash(m, b, T, 'fbf5e4', bag=False, side=1); sash(m, b, T, 'fbf5e4', bag=False, side=-1)
    with m.on(tag='band_'):
        m.box(T.front(b.s.hip[1] + .31 * k, 0, .040 * k), (.055 * k, .06 * k, .014 * k), BRASS, name='plate', bone=b.torso, paint=metal(k))
        for q, t in SIDES: s = b.J['arm_' + t]; m.ball(s + V(q * .016, .058, 0) * k, (.074 * k, .020 * k, .068 * k), 'f0b93e', 10, 5, R=rot('z', -q * 26), name='epaulette', bone='shoulder_' + t, paint=metal(k), keep=m.q == 1)

def waistcoat(m, b, T, c, stripe=None):
    k = b.s.k; y0, y1 = b.s.hip[1] + .05 * k, b.s.neck[0] - .02 * k
    with m.on(tag='vest_'):
        m.loft(T.rings(y0, y1, .017 * k, 6), c, 16, 1, cap=([(0, .9), (-.02, .001)], 'soft'), name='body', bone=b.torso, keep=True, paint=lambda q: (cloth(k=k, stripe=stripe)(q), over(q, (np.abs(q.X) < .055 * k * smooth(y0 + .16 * k, y1, q.Y)) * (q.N[..., 2] > 0), 'f1e6cf'), over(q, (np.abs(q.X) < .004 * k) * (q.N[..., 2] > 0) * (q.Y < y0 + .2 * k), '20141c')))
        for i in range(3): button(m, T.front(y0 + (.05 + .06 * i) * k, .014 * k, .013 * k), (0, 0, 1), .011 * k, bone=b.torso)

def bowtie(m, b, T, c='d23c3c'):
    k = b.s.k; f = V(0, b.s.neck[0] - .005 * k, T.at(b.s.neck[0] - .03 * k)[1] + .035 * k)
    with m.on(tag='bow_', bone='tie'):
        for q in (1, -1): m.tube([f, f + V(q * .045, .004, 0) * k, f + V(q * .085, .010, .004) * k], [(.014 * k, .010 * k), (.030 * k, .014 * k), (.040 * k, .010 * k)], c, 6, 1, front=(0, 0, 1), name='wing', paint=cloth(seam=False, dots=('fff3dc', .025 * k, .26), dirt=0, k=k), keep=m.q == 1)
        m.ball(f + V(0, 0, .006) * k, (.016 * k, .020 * k, .014 * k), c, 6, 4, name='knot', lod=0)
def ruff(m, b, c='fdf3e2', c2='e8453c'):
    k = b.s.k; n = b.s.neck; N = 28 if m.q == 0 else 14 if m.q == 1 else 8
    P = np.array([[V(sin(a) * r * k, n[0] + (.012 + (.022 * (-1) ** i if r > .1 else 0) + dy) * k, n[1] + cos(a) * r * k) for i, a in enumerate(np.linspace(0, 2 * pi, N + 1))] for r, dy in ((.06, .014), (.155, .008), (.158, -.004), (.06, -.008))])
    m.add(P, c, True, 'ruff', bone=b.torso, crease=80, keep=True, tol=.01, paint=lambda q: over(q, (np.abs(q.V - .40) < .05) * 1., c2))
def clown_face(m, b):
    h, k = H(b)
    with m.on(tag='face_', bone='head'):
        m.ball(h(0, .008, .205), .044 * k, 'f0342c', 10, 6, name='clownnose', keep=True, glow=.12, paint=lambda q: mul(q, smooth(.8, 1, q.N[..., 1] * .7 + q.N[..., 0] * .5), (1.8, 1.8, 1.8)))
        for q in (1, -1): m.patch('head_skull', h(q * .098, -.022, .13), (q * .55, -.1, .85), .055 * k, .055 * k, 'f0688a', lift=.003 * k, nu=2, nv=2, shape=lambda u, v: (u * sqrt(1 - v * v / 2), v * sqrt(1 - u * u / 2)), name='cheek', lod=0)
def hair_clown(m, b, c='ff7a2a'):
    h, k = H(b)
    with m.on(tag='hair_', bone='head'):
        for q in (1, -1):
            for i, (a, y, r) in enumerate(((70, .085, .062), (100, .055, .070), (128, .10, .062), (92, .13, .055))):
                x, z = sin(radians(a)) * q, cos(radians(a)); m.ball(h(x * .185, y, z * .16 - .02), (r * k,) * 3, c, 8, 5, name='puff', paint=lambda p: mul(p, clamp(-np.sin(p.A / k * 130) * np.sin(p.L / k * 130)), (.7, .55, .5)), keep=i < 2, lod=2 if i < 2 else 1)
def ticket_roll(m, b, T, y):
    k = b.s.k; f = T.front(y, .06 * k, .03 * k)
    with m.on(tag='ticket_', bone='tie'):
        m.tube([f + V(-.022, 0, .03) * k, f + V(.022, 0, .03) * k], [.040 * k] * 2, 'ffb03a', 9, 1, name='roll', cap=('flat', 'flat'), crease=40, paint=lambda q: mul(q, lines(q.V, .1, .02), (.7, .6, .5)))
        m.tube([f + V(0, -.02, .068) * k, f + V(.006, -.10, .085) * k, f + V(-.008, -.20, .07) * k, f + V(.012, -.27, .09) * k], [(.021 * k, .003 * k)] * 4, 'ffc65a', 4, 1, front=(0, 0, 1), name='strip', keep=True, paint=lambda q: over(q, lines(q.L / k, .055, .006), 'a8442e'))
def sailor_collar(m, b, T, c='3a62b8'):
    k = b.s.k; n = b.s.neck
    with m.on(tag='scol_'):
        for q in (1, -1): m.tube([V(q * .06 * k, n[0] + .015 * k, -.055 * k), V(q * .10 * k, n[0] - .005 * k, .03 * k), T.front(n[0] - .10 * k, q * .065 * k, .018 * k), T.front(n[0] - .19 * k, q * .012 * k, .020 * k)], [(.036 * k, .009 * k), (.044 * k, .010 * k), (.036 * k, .009 * k), (.014 * k, .007 * k)], c, 5, 1, front=(q * .5, .5, .7), name='wing', bone=b.torso, paint=lambda p: over(p, (np.abs(np.abs(p.U - .5) - .16) < .025) * 1., 'fdf3e2'), keep=m.q == 1)
        m.patch(['shirt'], V(0, n[0] - .10 * k, -.13 * k), (0, .15, -1), .22 * k, .17 * k, c, lift=.012 * k, nu=4, nv=2, name='back', bone=b.torso, paint=lambda p: over(p, ((np.minimum(np.minimum(p.U, 1 - p.U), np.minimum(p.V, 1 - p.V)) > .10) & (np.minimum(np.minimum(p.U, 1 - p.U), np.minimum(p.V, 1 - p.V)) < .15)) * 1., 'fdf3e2'), keep=m.q == 1)
        m.ball(T.front(n[0] - .20 * k, 0, .026 * k), .020 * k, 'd23c3c', 6, 4, name='knot', bone='tie', lod=0)
        for q in (1, -1): m.tube([T.front(n[0] - .20 * k, 0, .026 * k), T.front(n[0] - .28 * k, q * .03 * k, .030 * k), T.front(n[0] - .33 * k, q * .035 * k, .028 * k)], [(.010 * k, .007 * k), (.022 * k, .006 * k), (.004 * k, .004 * k)], 'd23c3c', 5, 1, front=(0, 0, 1), name='tail', bone='tie', lod=1)
def braces(m, b, T, c='2e2a48', y0=None):
    k = b.s.k; n = b.s.neck; y0 = y0 or b.s.hip[1] + .10 * k
    with m.on(tag='braces_'):
        for q in (1, -1):
            F = [T.front(mix(y0, n[0] - .035 * k, t), q * mix(.095, .085, t) * k, .010 * k) for t in (0, .35, .7, 1)]; B = [V(p[0] * (.8 - .1 * i), p[1], -T.at(p[1])[1] * .97 + T.at(p[1])[2] - .010 * k) for i, p in enumerate(F[::-1])]
            m.tube(F + [V(q * .080 * k, n[0] + .004 * k, -.02 * k)] + B, [(.018 * k, .005 * k)] * 9, c, 4, 1, front=(0, 0, 1), cap=('flat', 'flat'), name='strap', bone=b.torso, keep=True); button(m, F[0] + V(0, .02 * k, .006 * k), (0, 0, 1), .014 * k, bone=b.torso)
def water_wings(m, b, c='ff8a1f', c2='fff3dc'):
    k = b.s.k
    with m.on(tag='wing_'):
        for q, t in SIDES:
            A, E = b.J['arm_' + t], b.J['fore_' + t]; d = norm(E - A); L = np.linalg.norm(E - A); o = A + d * L * .52
            for i in (0, 1): m.tube([o + d * (i - .5 - .46) * .115 * k, o + d * (i - .5) * .115 * k, o + d * (i - .5 + .46) * .115 * k], [(.118 * k, .118 * k), (.158 * k, .158 * k), (.118 * k, .118 * k)], c, 11, 2, cap=('soft', 'soft'), name=f'float{i}_{t}', bone='arm_' + t, keep=True, brush=.5, paint=lambda p: (over(p, (np.sin(p.U * 2 * pi * 4) > .55) * 1., c2), mul(p, smooth(.965, .995, np.cos(p.U * 2 * pi - 1)), (1.4, 1.4, 1.3))))
            m.tube([o + V(q * .150, 0, .04) * k, o + V(q * .178, .012, .05) * k], [.012 * k, .009 * k], c2, 5, 1, name='valve', bone='arm_' + t, lod=0)
def name_badge(m, b, host, p, d=(0, 0, 1), k=1., bone=None, roll=-7):
    m.patch(host, p, d, .085 * k, .055 * k, 'fdf8ea', roll=roll, lift=.009 * k, nu=2, nv=1, name='badge', bone=bone, lod=0, paint=lambda q: (over(q, (q.V > .66) * 1., 'e0432f'), over(q, (np.abs(q.V - .35 - .08 * np.sin(q.U * 26)) < .06) * (np.abs(q.U - .5) < .3), '2a2140')), res=2)
