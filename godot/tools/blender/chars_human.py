"""Two legged cast: skeleton, body, heads, hands, paint recipes. Roles and outfits live in chars_zombies.py / chars_player.py."""
from chars_lib import *

INK, IVORY, BRASS, LEATHER, GORE = '1b1626', 'f3e2b8', 'e2a03e', '6b3b2e', '7c1f38'
SIDES = ((1, 'l'), (-1, 'r'))

class Spec:
    """Proportions. Defaults are the walker, 1.8 m."""
    hip = (.105, .80); knee = (.118, .445, .018); ankle = (.125, .095, -.005)
    spine = .93; chest = 1.09; neck = (1.335, .01); head = (1.415, .05); sh = (.232, 1.250)
    elbow = (.296, .995, -.012); wrist = (.328, .745, .03); knuckle = (.337, .645, .055)
    hc = (0, 1.545, .055); hs = 1.; limb = 1.; hand = 1.; k = 1.
    def __init__(s, **k): s.__dict__.update(k)
    def bones(s):
        hx, hy, hz = s.hc; B = {'root': ((0, 0, 0), None), 'hips': ((0, s.hip[1] + .02, 0), 'root'), 'spine': ((0, s.spine, 0), 'hips'), 'chest': ((0, s.chest, 0), 'spine'),
             'neck': ((0, *s.neck), 'chest'), 'head': ((0, *s.head), 'neck'), 'jaw': ((hx, hy - .035 * s.hs, hz - .055 * s.hs), 'head'), 'hat': ((hx, hy + .15 * s.hs, hz - .02), 'head'), 'tie': ((0, s.neck[0] - .02, s.tz), 'chest')}
        for q, t in SIDES:
            m = lambda p: (p[0] * q, p[1], p[2])
            B.update({'shoulder_' + t: ((q * s.sh[0] * .4, s.sh[1] + .01, 0), 'chest'), 'arm_' + t: ((q * s.sh[0], s.sh[1], 0), 'shoulder_' + t), 'fore_' + t: (m(s.elbow), 'arm_' + t), 'hand_' + t: (m(s.wrist), 'fore_' + t), 'fingers_' + t: (m(s.knuckle), 'hand_' + t),
                      'thigh_' + t: ((q * s.hip[0], s.hip[1], 0), 'hips'), 'shin_' + t: (m(s.knee), 'thigh_' + t), 'foot_' + t: (m(s.ankle), 'shin_' + t), 'tail_' + t: ((q * s.hip[0] * 1.1, s.hip[1] + .06, -.13 * s.k), 'hips')})
        return {b: (tuple(float(x) for x in p), par) for b, (p, par) in B.items()}
    tz = .16

class Body:
    """Weights and joints for one skeleton."""
    def __init__(s, spec):
        s.s = spec; s.B = spec.bones(); J = {b: V(p) for b, (p, _) in s.B.items()}; s.J = J; k = spec.k
        s.torso = chain([('hips', J['hips']), ('spine', J['spine']), ('chest', J['chest']), (None, J['neck'])], .075 * k)
        s.neckw = chain([('chest', J['neck'] - V(0, .06 * k, 0)), ('neck', J['neck']), ('head', J['head']), (None, J['head'] + V(0, .1 * k, 0))], .035 * k)
        s.arm = {}; s.leg = {}
        for q, t in SIDES:
            s.arm[t] = chain([('arm_' + t, J['arm_' + t]), ('fore_' + t, J['fore_' + t]), ('hand_' + t, J['hand_' + t]), (None, J['fingers_' + t])], [0, .045 * k, .03 * k])
            s.leg[t] = chain([('thigh_' + t, J['thigh_' + t]), ('shin_' + t, J['shin_' + t]), ('foot_' + t, J['foot_' + t]), (None, J['foot_' + t] - V(0, .1 * k, 0))], [0, .055 * k, .03 * k])
        def pelvis(p):          # trousers top: hips, sliding into the thighs
            w = {'hips': 1.}
            for q, t in SIDES:
                a = float(smooth(.035 * k, -.12 * k, p[1] - spec.hip[1]) * smooth(-.01 * k, .06 * k, p[0] * q)) * .85
                if a > .01: w['thigh_' + t] = a; w['hips'] -= a
            return w
        s.pelvis = pelvis
        def coat(p):            # torso above the belt, coat tails below it
            y = spec.hip[1] + .06 * k; d = float(smooth(.03 * k, -.10 * k, p[1] - y))
            w = {b: v * (1 - d) for b, v in s.torso(p).items()}
            if d > 0:
                a = float(smooth(-.05 * k, .05 * k, p[0])); back = float(smooth(.10 * k, -.02 * k, p[2]))
                for t, x in (('l', a), ('r', 1 - a)): w['tail_' + t] = w.get('tail_' + t, 0) + d * x * back; w['hips'] = w.get('hips', 0) + d * x * (1 - back)        # never the thighs: they twist in the clips and carry flat cloth round to the back
            return w
        s.coat = coat
        def sleeve(t):          # shoulder ball blends into the chest a little
            q = 1 if t == 'l' else -1; a = s.arm[t]
            def f(p):
                w = a(p); d = float(smooth(.05 * k, -.05 * k, (p[0] * q - spec.sh[0]) + .35 * (spec.sh[1] - p[1]))) * .8
                if d > .01: w = {b: v * (1 - d) for b, v in w.items()}; w['shoulder_' + t] = d
                return w
            return f
        s.sleeve = {t: sleeve(t) for _, t in SIDES}

# ---------------------------------------------------------------- paint recipes. c.C is the colour image of one part
def cells(x, y, seed=0):
    r = np.abs(np.sin(np.floor(x) * 127.1 + np.floor(y) * 311.7 + seed) * 43758.5453); return r - np.floor(r)
def lines(x, period, width): return smooth(width, 0, np.abs((x / period + .5) % 1 - .5) * period)
def over(c, a, col): c.C = c.C + ((rgb(col) if isinstance(col, str) else col) - c.C) * np.clip(a, 0, 1)[..., None]
def mul(c, a, f): c.C = c.C * (1 + (np.asarray(f, float) - 1) * np.clip(a, 0, 1)[..., None])
def wave(c, s=1, seed=0.):
    X, Y, Z = c.X / s, c.Y / s, c.Z / s
    return (np.sin(X * 37 + 3 * np.sin(Y * 21 + seed) + seed) * np.sin(Y * 31 + 2.6 * np.sin(Z * 26 + seed)) + np.sin(Z * 43 + X * 19 + seed * 2) * .5) / 1.5

def cloth(seam=True, hem=0., wear=.5, dirt=.4, folds=1., stripe=None, plaid=None, dots=None, k=1.):
    """Fabric: drag folds, seam with stitches, frayed pale edges, mud from the floor up. stripe=(colour, period, width)."""
    def f(c):
        if stripe: over(c, lines(c.A, stripe[1], stripe[2]) * .92, stripe[0])
        if plaid:
            over(c, lines(c.A, plaid[1], plaid[1] * .3) * .5, plaid[0]); over(c, lines(c.L, plaid[1], plaid[1] * .3) * .5, plaid[0]); over(c, np.maximum(lines(c.A + plaid[1] / 2, plaid[1], .004 * k), lines(c.L + plaid[1] / 2, plaid[1], .004 * k)) * .7, plaid[2])
        if dots: x, y = c.A / dots[1], c.L / dots[1]; over(c, (np.hypot((x + .5 * (np.floor(y) % 2)) % 1 - .5, y % 1 - .5) < dots[2]) * .95, dots[0])
        fo = clamp(.35 + 1.1 * wave(c, k * 2.6, 9)); w = fo * np.sin(c.L / k * (44 + 9 * np.sin(c.A / k * 5)) + 3.1 * np.sin(c.A / k * 11 + c.L / k * 9) + 1.3 * np.sin(c.A / k * 29 + c.L / k * 13)); mul(c, clamp(-w) ** 2 * .55 * folds, (.72, .68, .82)); mul(c, clamp(w - .35) * .6 * folds, (1.12, 1.11, 1.06))
        if seam:
            d = np.abs(c.U - .5) * c.part.w / k if not c.part.closed else np.minimum(c.U, 1 - c.U) * c.part.w / k
            mul(c, smooth(.005, .001, d) * .8, (.55, .5, .62)); mul(c, (np.abs(d - .010) < .0022) * (lines(c.L / k, .018, .010) > .2) * .8, (1.35, 1.32, 1.2))
        if hem: 
            e = (1 - c.V) * c.part.h / k if hem > 0 else c.V * c.part.h / k
            mul(c, (np.abs(e - .02) < .0024) * (lines(c.A / k, .016, .008) > .2) * .8, (1.4, 1.35, 1.2)); mul(c, smooth(.009, 0, e) * wear, (1.3, 1.28, 1.2))
        n = wave(c, k); mul(c, clamp(n - .35) * wear * .6, (1.18, 1.16, 1.12)); mul(c, clamp(-n - .4) * .8, (.8, .76, .8))
        if dirt: over(c, smooth(.5 * k, .05 * k, c.Y + .07 * k * n) * dirt, '4b3a3c')
    return f

def skin(blotch='6b4f86', k=1., amount=.5, veins=True):
    def f(c):
        n = wave(c, k, 2.); over(c, clamp(n - .25) * amount * .8, blotch); mul(c, clamp(-n - .3) * .9, (1.12, 1.14, .98))
        if veins:
            v = np.abs(np.sin(c.X / k * 47 + 4 * np.sin(c.Y / k * 23) + 2 * np.sin(c.Z / k * 57))); over(c, smooth(.09, .02, v) * smooth(-.1, .5, wave(c, k * 1.7, 5)) * .35, blotch)
        x, y = c.A / k / .017, c.L / k / .017; r = cells(x, y, 3.); over(c, (r > .93) * smooth(.34, .2, np.hypot(x % 1 - .5, y % 1 - .5)) * .5, blotch)
    return f

def leather(k=1., scuff=.6):
    def f(c):
        n = wave(c, k * .6, 1.); mul(c, clamp(n - .3) * scuff, (1.4, 1.32, 1.2)); mul(c, clamp(-n - .3), (.72, .68, .74))
        mul(c, smooth(.94, .99, np.sin(c.L / k * 210 + 9 * np.sin(c.A / k * 30))) * smooth(.2, .7, wave(c, k, 8)) * scuff, (1.5, 1.4, 1.25))
    return f
def metal(k=1.):
    def f(c):
        g = .5 + .5 * np.sin(c.N[..., 1] * 5.5 + c.N[..., 0] * 3 + .6); mul(c, smooth(.72, 1, g), (1.45, 1.42, 1.35)); mul(c, smooth(.35, 0, g), (.6, .55, .66)); over(c, clamp(wave(c, k * .5, 4) - .45) * .8, '6a3a30')
    return f
def bandage(k=1., stain=None):
    def f(c):
        x = c.L / k + .012 * np.sin(c.U * 2 * pi); b = lines(x, .026, .0045); mul(c, b, (.62, .58, .66)); mul(c, lines(x + .007, .026, .004) * .5, (1.12, 1.1, 1.05)); mul(c, (cells(c.A / k / .003, x / .026) > .8) * .3, (.86, .84, .86))
        if stain: over(c, clamp(wave(c, k, 6) - .25) * 1.5, stain)
    return f
def bone_paint(c): n = wave(c, 1, 3); over(c, clamp(n) * .4, 'b98f5c'); mul(c, smooth(.93, .99, np.sin(c.L * 150 + 6 * np.sin(c.A * 60))) * .8, (.6, .5, .5))
def straw(c): a = np.sin(c.L * 420) * np.sin(c.A * 260); mul(c, clamp(-a), (.7, .62, .5)); mul(c, clamp(a) * .6, (1.15, 1.12, 1.0))
def hairpaint(c): s = np.sin(c.A * 330 + 3 * np.sin(c.L * 30)); mul(c, clamp(-s) * .8, (.6, .56, .62)); mul(c, clamp(s - .3), (1.35, 1.3, 1.2))

def eye_paint(look, iris, white='ffd977', r=.42, pupil=.5, rim='8a1c10', at=None, rad=None):
    """Bulging eye: cream ball, burning iris, slit or dot pupil. look = unit direction of the gaze."""
    d = norm(look)
    def f(c):
        o = c.P.reshape(-1, 3); ctr = (o.min(0) + o.max(0)) / 2 if at is None else at; q = (c.P - ctr) / (np.ptp(o, axis=0) / 2 if rad is None else rad); q = q / np.maximum(1e-6, np.linalg.norm(q, axis=-1, keepdims=True))
        a = np.arccos(clamp(q @ d, -1, 1)); c.C[:] = rgb(white)
        v = np.abs(np.sin(np.arctan2(q[..., 1], q[..., 0]) * 5 + 3 * a)); over(c, smooth(.16, .03, v) * smooth(r * 1.3, 1.3, a) * .7, 'c33a2a')
        over(c, smooth(r + .06, r, a), rim); over(c, smooth(r - .06, r - .12, a), iris); over(c, smooth(r - .1, 0, a) * .5, 'fff3a0'); over(c, smooth(r * pupil + .03, r * pupil - .03, a), '1a0a12')
        h = np.arccos(clamp(q @ norm(d + V(.28, .38, 0)), -1, 1)); over(c, smooth(.15, .1, h), 'ffffff')
        c.G = c.G * (.25 + .75 * smooth(r, r - .1, a))
    return f

# ---------------------------------------------------------------- head
def head(m, b, skin_c, eye_c, jaw_w=1., brow='241a2c', nose='bulb', teeth_up=(1, 1, 0, 1, 1), teeth_low=(1.5, .8, 0, 1, .7, 1.6), eyes=(1.18, .92), lid=.5, blotch='6b4f86', skull=(1, 1, 1), underbite=.026, tongue=None,
         ears=True, brow_tilt=22, gape=.0, paint=None, look=(0, -.05, 1), socket='241227', white='ffd977', pupil=.5, tint='skin', glow=1., extra_brush=(), brow_w=1., lidc=None):
    """Upper skull with a palate, separate bowl jaw (bone jaw) with rim, teeth, eyes in dark sockets, lids, brows."""
    s = b.s; k = s.hs; hx, hy, hz = s.hc; sx, sy, sz = skull
    def h(x, y, z): return V(hx + x * k * sx, hy + y * k * sy, hz + z * k * sz)
    sp = paint or skin(blotch, k)
    def inside(c, t): over(c, smooth(t + .01, t - .01, c.V), '3a0f22'); mul(c, smooth(t + .06, t, c.V), (.72, .6, .68))
    def upper(c): sp(c); inside(c, vv[0]); over(c, smooth(.045 * k, .02 * k, np.abs(c.Y - (hy - .03 * k * sy))) * smooth(.1 * k, .15 * k, c.Z - hz) * .4, '6a2f49')
    vv = [.2]
    rows = [(-.052, .128, .118, .012), (-.034, .150, .139, .006), (.005, .167, .152, 0), (.055, .173, .160, -.008), (.105, .166, .158, -.014), (.155, .134, .134, -.02), (.182, .096, .10, -.024)]
    br = [(h(q * .072, .052, .17), .052 * k, (0, 0, -.034 * k)) for q in (1, -1)] + [(h(0, .083, .165), (.12 * k, .026 * k, .05 * k), (0, .004 * k, .021 * k))] + [(h(q * .118, .0, .115), .045 * k, (q * .014 * k, 0, .012 * k)) for q in (1, -1)] + [(h(q * .15, .06, .05), .04 * k, (-q * .014 * k, 0, 0)) for q in (1, -1)] + [(h(.05, .19, -.02), .07 * k, (.006 * k, .012 * k, 0))] + list(extra_brush)
    with m.on(bone='head', tag='head_'):
        up = m.loft([(hy + y * k * sy, w * k * sx, d * k * sz, hz + z * k * sz, hx, 2.25) for y, w, d, z in rows], skin_c, 20, 2, cap=([(-.035 / .118, .72), (-.045 / .118, .3), (-.045 / .118, .001)], 'soft'), name='skull', tint=tint, paint=upper, brushes=br, res=1.7, crease=70, tol=.35)
        # where the palate ends in v
        l = np.linalg.norm(np.diff(up.P, axis=0), axis=-1).mean(1); vv[0] = l[:3].sum() / l.sum()
        m.ball(h(0, -.06, -.01), (.118 * k * sx, .06 * k, .10 * k), '2a0a1c', 8, 4, name='throat', shade=.4, res=.5, keep=True)
        for i, q in enumerate((1, -1)):
            r = .044 * k * eyes[i]; e = h(q * .074, .05, .128)
            m.ball(e + V(0, 0, -.004 * k), (r * 1.42, r * 1.30, r * .92), socket, 11, 4, axis='z', part=(-10, 90), name='socket', res=1.2, keep=m.q == 1, lod=1)
            m.ball(e + V(0, -.001 * k, .011 * k), (r * 1.1, r * .98, r * 1.02), eye_c, 12, 5, axis='z', part=(-5, 90), name='eye', glow=glow, paint=eye_paint(V(*look) + V(-q * .10, 0, 0), eye_c, white, r=.62, pupil=pupil, rim='8a1c10' if glow else '2c3358', at=e + V(0, -.001 * k, .011 * k), rad=V(r * 1.1, r * .98, r * 1.02)), res=2.4, brush=.3, shade=.25, keep=True, lo=7, lo2=5)
            R = rot('z', -q * brow_tilt * .62) @ rot('x', -58 + 60 * lid)
            if lid: m.ball(e + V(0, 0, .010 * k), (r * 1.2, r * 1.1, r * 1.14), lidc or skin_c, 9, 3, R=R, part=(4, 90), name='lid', tint=tint if not lidc else 0, paint=lambda c: over(c, smooth(.25, .0, c.V) * .7, blotch), res=1.5, lod=0)
            # brow: a fat furry wedge, angry in the middle
            if brow:
                a, c0, d = h(q * .008, .062, .182), h(q * .072, .094, .186), h(q * .150, .120, .122)
                t = brow_tilt / 22; a = a + V(0, .032 * k * (1 - t), 0); d = d - V(0, .03 * k * (1 - t), 0)
                m.tube([a, mix(a, c0, .55) + V(0, .003 * k, .006 * k), c0, d], [(.018 * k * brow_w, .017 * k), (.027 * k * brow_w, .022 * k), (.026 * k * brow_w, .021 * k), (.007 * k, .008 * k)], brow, 7, 2, front=(0, 0, 1), name='brow', paint=hairpaint, keep=True, sq=2.6, lo=4, lo2=3)
        if nose == 'bulb':
            m.ball(h(0, .012, .182), (.030 * k, .034 * k, .036 * k), skin_c, 9, 5, name='nose', tint=tint, keep=m.q == 1, paint=lambda c: (sp(c), over(c, smooth(.9, .2, c.V) * .45, 'b5485a')), brushes=[(h(q * .024, .0, .19), .014 * k, (q * .010 * k, -.004 * k, 0)) for q in (1, -1)], res=1.5)
            for q in (1, -1): m.dot(h(q * .014, -.014, .212), .0085 * k, '2a0f1e', 'head_nose')
        elif nose == 'hole':
            for q in (1, -1): m.tube([h(q * .003, .028, .160), h(q * .014, -.008, .166)], [.006 * k, .013 * k], '1c0c1c', 6, name='nose', lod=1, keep=True)
        if ears:
            for q in (1, -1):
                bite = [(h(q * .205, .055, .0), .018 * k, (-q * .03 * k, -.004 * k, 0))] if q > 0 else []
                m.ball(h(q * .178, .022, -.005), (.018 * k, .042 * k, .031 * k), skin_c, 8, 5, R=rot('y', q * 28), name='ear', tint=tint, keep=m.q == 1, paint=lambda c: (sp(c), over(c, smooth(.018 * k, .006 * k, np.hypot(c.Y - (hy + .024 * k), c.Z - hz + .0)) * .8, '8c3d58')), brushes=bite)
        if m.q == 2 and any(teeth_up): m.box(h(0, -.064, .118), (.155 * k, .046 * k, .040 * k), 'fbeec6', bev=.3, name='tooth', n=4, keep=True)      # far away a row of teeth is one light bar
        n = len(teeth_up)
        for i, t in enumerate(teeth_up):
            if not t: continue
            a = (i - (n - 1) / 2) * .30; x, z = sin(a) * .118, cos(a) * .118 + .012
            m.box(h(x, -.046 - .014 * t, z), (.036 * k, .040 * k * t, .022 * k), 'fbeec6', rot('y', a * 57) @ rot('z', (i * 37 % 11) - 5), .3, taper=1.12, hide=1, shade=.55, name='tooth', n=8, paint=toothp, lod=1, keep=t > 1.1, brush=.5, res=1.2)
    with m.on(bone='jaw', tag='jaw_'):
        jx = jaw_w; u = underbite; g = -.052 - gape
        rj = [(-.128, .062, .050, .040 + u), (-.112, .104, .088, .028 + u), (-.072, .143, .128, .014 + u * .8), (-.030, .151, .137, .008 + u * .6), (-.012, .146, .132, .008 + u * .6)]
        jaw_br = [(h(0, -.10 + g, .13), (.05 * k, .04 * k, .06 * k), (0, -.004 * k, .016 * k)), (h(0, -.066 + g, .16), (.09 * k, .016 * k, .05 * k), (0, 0, -.012 * k))] + [(h(q * .13 * jx, -.05 + g, .04), .045 * k, (q * .012 * k, 0, 0)) for q in (1, -1)]
        jv = [.8]
        def low(c): sp(c); over(c, smooth(jv[0] - .01, jv[0] + .02, c.V), '3a0f22'); over(c, smooth(jv[0] - .09, jv[0] - .03, c.V) * smooth(jv[0] + .04, jv[0], c.V) * .55, '7a2c4c')
        lo_ = m.loft([(hy + (y + g) * k * sy, w * k * sx * jx, d * k * sz, hz + z * k * sz, hx, 2.35) for y, w, d, z in rj], skin_c, 18, 2, cap=('soft', [(.0, .84), (-.03 / .132, .78), (-.052 / .132, .5), (-.055 / .132, .001)]), name='bowl', tint=tint, paint=low, brushes=jaw_br, res=1.5, crease=70, tol=.3)
        l = np.linalg.norm(np.diff(lo_.P, axis=0), axis=-1).mean(1); jv[0] = 1 - l[-4:].sum() / l.sum()
        n = len(teeth_low)
        for i, t in enumerate(teeth_low):
            if not t: continue
            a = (i - (n - 1) / 2) * .30; x, z = sin(a) * .130 * jx, cos(a) * .116 + .006 + u
            m.box(h(x, g - .012 + .016 * t, z), (.034 * k, .044 * k * t, .022 * k), 'fbeec6', rot('y', a * 57) @ rot('z', (i * 53 % 13) - 6), .3, hide=-1, shade=.55, taper=.72 if t > 1.2 else .95, name='tooth', n=8, paint=toothp, lod=1, keep=t > 1.1, brush=.5, res=1.2)
        if tongue:
            L = tongue; m.tube([h(0, -.03 + g, .03), h(.01, .0 + g, .10), h(.02, -.005 + g, .165 + u), h(.028, -.05 * L + g, .20 + u), h(.034, -.11 * L + g, .195 + u)], [(.045 * k, .012 * k), (.05 * k, .014 * k), (.046 * k, .013 * k), (.042 * k, .013 * k), (.026 * k, .01 * k)], 'f0627e', 8, 2, front=(0, 1, 0), name='tongue', paint=lambda c: mul(c, smooth(.006 * k, .001 * k, np.abs(c.X - hx - .02 * k)), (.6, .5, .55)), keep=True)

def toothp(c): over(c, smooth(.55, .95, np.abs(c.Y - c.Y.mean()) / max(1e-6, np.ptp(c.Y) / 2)) * .45, 'b8803e'); n = wave(c, .5, 3); over(c, clamp(n - .3), 'c79a52')

# ---------------------------------------------------------------- limbs
def hand(m, b, t, skin_c, tint='skin', size=1., curl=.35, blotch='6b4f86', fingers=3, paint=None, nails='4a3350', knuckles=True):
    """Big cartoon hand hanging down: palm (bone hand_*), three fat fingers (fingers_*), thumb."""
    q = 1 if t == 'l' else -1; k = b.s.k * size; W, K = b.J['hand_' + t], b.J['fingers_' + t]; d = norm(K - W); fw = norm(V(0, 0, 1) - d * d[2]); sd = np.cross(d, fw)  # sd points inwards or outwards
    if sd[0] * q < 0: sd = -sd
    sp = paint or skin(blotch, k, .6); L = np.linalg.norm(K - W)
    if m.q == 2:
        m.tube([W, W + d * L * .7, K + d * .055 * k + fw * .02 * k], [(.036 * k, .034 * k), (.036 * k, .056 * k), (.026 * k, .042 * k)], skin_c, 5, name='palm', tint=tint, bone='hand_' + t, cap=(None, 'point')); return
    with m.on(tag='hand_'):
        m.tube([W - d * .012 * k, W + d * L * .3, W + d * L * .72, W + d * L * 1.04], [(.031 * k, .034 * k), (.036 * k, .050 * k), (.040 * k, .062 * k), (.033 * k, .057 * k)], skin_c, 10, 2, sq=2.6, front=fw, name='palm', tint=tint, paint=sp, bone='hand_' + t, cap=(None, 'round'))
        F = [(-1, .92), (0, 1.06), (1, .95)] if fingers == 3 else [(-1.35, .85), (-.45, 1.03), (.45, 1.05), (1.35, .9)]
        w = .025 if fingers == 3 else .018
        for f, l in F:
            o = K - d * .008 * k + fw * f * .036 * k; c1 = d * .046 * k * l + sd * .006 * k; c2 = d * .034 * k * l - sd * (.018 + .05 * curl) * k; c3 = d * .022 * k * l - sd * (.024 + .05 * curl) * k
            f_ = fw * f * .008 * k
            m.tube([o, o + c1 * .55 + f_ * .5, o + c1 + f_, o + c1 + c2 + f_, o + c1 + c2 + c3 + f_], [w * k * 1.02, w * k * .92, w * k * 1.12, w * k * .92, w * k * .74], skin_c, 6, 1, front=fw, name='finger', tint=tint, paint=lambda c: (sp(c), over(c, smooth(.86, .93, c.V) * .8, nails)), bone='fingers_' + t, cap=(None, 'round'), keep=True, lo=4)
        o = W + d * L * .32 + fw * .048 * k
        m.tube([o - fw * .014 * k, o + fw * .022 * k + d * .022 * k, o + fw * .034 * k + d * .055 * k - sd * .008 * k, o + fw * .026 * k + d * .083 * k - sd * .018 * k], [.024 * k, .024 * k, .024 * k, .017 * k], skin_c, 7, 1, front=sd, name='thumb', tint=tint, paint=lambda c: (sp(c), over(c, smooth(.86, .93, c.V) * .8, nails)), bone='hand_' + t, cap=(None, 'round'), keep=True, lo=4)

def arm(m, b, t, sleeve_c, skin_c, r=(.074, .062, .056, .050), sleeve_to=1., tint='a', skint='skin', paint=None, blotch='6b4f86', cuff=None, ragged=False, skin_r=(.043, .036), puff=.1, name='sleeve', up=None, flare=1.18):
    """Sleeve from shoulder to a fraction of the arm, bare arm below. sleeve_to 0..1 over shoulder-elbow-wrist."""
    q = 1 if t == 'l' else -1; k = b.s.k * b.s.limb; A, E, W = b.J['arm_' + t], b.J['fore_' + t], b.J['hand_' + t]
    def at(x): return mix(A, E, x * 2) if x < .5 else mix(E, W, x * 2 - 1)
    top = A + V(-q * .012, .012, 0) * k
    xs = [x for x in (.12, .26, .38, .47, .53, .62, .75, .88, 1.) if x < sleeve_to - .03] + [sleeve_to]
    def rad(x): return np.interp(x, [0, .25, .5, 1.], r) * k
    rs = []
    for i, x in enumerate(xs): rs.append(rad(x) * (1 + puff * (1 if i % 2 else -1) * (1 if .3 < x < .8 or x > .85 else .4)))
    if cuff is None and sleeve_to < 1: rs[-1] *= flare
    P = [top] + [at(x) for x in xs]; rr = [rad(0) * 1.03] + rs
    w = b.sleeve[t]
    with m.on(tag=name + '_'):
        endcap = [(0, .82), (-.35, .74), (-.36, .001)] if sleeve_to < 1 or cuff else 'soft'
        p = m.tube(P, rr, sleeve_c, 10, 2, name=t, tint=tint, paint=paint or cloth(hem=1), bone=w, cap=('round', endcap), front=(0, 0, 1))
        if ragged and m.q < 2:
            R = p.P.shape[0]; n = p.P.shape[1]
            for j in range(n):                       # chew the hem
                o = (.020 * ((j * 7) % 5) / 4) * k; p.P[-3:, j] -= norm(W - E) * o * V(1, 1, 1) * (1 if j < n - 1 else 0) if j not in (0, n - 1) else 0
        if up: up(at, rad)
        if cuff:
            c = at(sleeve_to); d = norm(W - E); m.tube([c - d * .055 * k, c - d * .01 * k, c + d * .012 * k], [rad(sleeve_to) * 1.10, rad(sleeve_to) * 1.26, rad(sleeve_to) * 1.27], cuff[0], 9, 1, name='cuff', tint=cuff[1] if len(cuff) > 1 else 0, paint=cloth(hem=1, dirt=0, folds=.3), bone=w, cap=('flat', [(0, .78), (-.2, .001)]))
    if skin_c and sleeve_to < .97:
        lo = max(0, sleeve_to - .16); ys = [lo] + [y for y in (.36, .46, .54, .66, .8, .92) if y > lo + .05] + [1.02]
        def sr(x): return np.interp(x, [0, .42, .5, .6, .68, .9, 1.02], [skin_r[0] * 1.1, skin_r[0], skin_r[0] * 1.02, skin_r[0] * 1.08, skin_r[0] * 1.1, skin_r[1], skin_r[1]]) * k
        m.tube([at(min(y, 1)) + (norm(W - E) * .012 * k if y > 1 else 0) for y in ys], [sr(y) for y in ys], skin_c, 9, 2, name='arm_' + t, tint=skint, paint=skin(blotch, k), bone=b.arm[t], cap=(None, 'soft'), front=(0, 0, 1))

def leg(m, b, t, cl, skin_c=None, to=1., r=(.092, .076, .066, .070), tint='b', paint=None, blotch='6b4f86', ragged=False, skin_r=(.044, .034), puff=.06):
    q = 1 if t == 'l' else -1; k = b.s.k * b.s.limb; H, K, A = b.J['thigh_' + t], b.J['shin_' + t], b.J['foot_' + t]
    def at(x): return mix(H, K, x * 2) if x < .5 else mix(K, A, x * 2 - 1)
    xs = [x for x in (.02, .16, .32, .44, .52, .60, .74, .86, .95) if x < to - .04] + [to]
    def rad(x): return np.interp(x, [0, .4, .55, 1.], r) * k
    rs = [rad(x) * (1 + puff * (1 if i % 2 else -1) * (1 if x > .35 else .2)) for i, x in enumerate(xs)]
    if ragged: rs[-1] *= 1.15
    def wt(p):
        w = b.leg[t](p); d = float(smooth(-.05 * k, .06 * k, p[1] - H[1])) * .7
        if d > .01: w = {a: v * (1 - d) for a, v in w.items()}; w['hips'] = d
        return w
    with m.on(tag='leg_'):
        p = m.tube([H + V(-q * .012, .055, 0) * k] + [at(x) for x in xs], [rad(0) * .86] + rs, cl, 10, 2, name=t, tint=tint, paint=paint or cloth(hem=1), bone=wt, cap=('soft', [(0, .8), (-.3, .7), (-.31, .001)]), front=(0, 0, 1), sq=2.2)
        if ragged and m.q < 2:
            n = p.P.shape[1]
            for j in range(1, n - 1): p.P[-4:, j, 1] += .035 * ((j * 3) % 4) / 3 * k
    if skin_c and to < .95:
        lo = max(0, to - .15); ys = [lo] + [y for y in (.36, .45, .5, .56, .68, .82, .94) if y > lo + .05] + [1.05]
        def sr(x): return np.interp(x, [0, .42, .5, .57, .68, .9, 1.05], [skin_r[0] * 1.2, skin_r[0], skin_r[0] * 1.12, skin_r[0] * .95, skin_r[0] * 1.12, skin_r[1], skin_r[1]]) * k
        m.tube([at(y) if y <= 1 else A - V(0, .01, 0) * k for y in ys], [sr(y) for y in ys], skin_c, 9, 2, name='shin_' + t, tint='skin', paint=skin(blotch, k), bone=b.leg[t], cap=(None, 'soft'), front=(0, 0, 1))
        m.ball(at(.5) + V(0, .0, .030) * k, (.030 * k, .036 * k, .022 * k), skin_c, 7, 3, axis='z', part=(0, 90), name='knee_' + t, tint='skin', paint=skin(blotch, k), bone=b.leg[t], lod=0)

def boot(m, b, t, c='3a2a33', sole='1d1822', size=1., shaft=.16, toe=1., paint=None, lace='d8c49a', tint=0, wide=1.):
    k = b.s.k * size; A = b.J['foot_' + t]; q = 1 if t == 'l' else -1; x, z = A[0], A[2]
    with m.on(tag='boot_', bone='foot_' + t):
        m.loft([(.0, .054 * k * wide, .122 * k, z + .046 * k, x, 2.5), (.026 * k, .057 * k * wide, .126 * k, z + .047 * k, x, 2.5)], sole, 14, 1, cap=('flat', 'flat'), name='sole', crease=40, brushes=[(V(x, .012 * k, z - .01 * k), (.08 * k, .02 * k, .03 * k), (0, .006 * k, 0))])
        rows = [(.026, .050 * wide, .117, .046), (.050, .054 * wide, .118, .044), (.074, .050 * wide, .100, .030), (.098, .044, .066, .006), (.125, .044, .052, -.004), (shaft, .050, .056, -.004)]
        m.loft([(y * k, w * k, d * k, z + dz * k, x, 2.3) for y, w, d, dz in rows], c, 14, 2, cap=('flat', [(0, .8), (-.4, .7), (-.41, .001)]), name='upper', paint=paint or leather(k), tint=tint, bone=lambda p, f=b.leg[t], a='foot_' + t, y0=.115 * k: f(p) if p[1] > y0 else {a: 1.},
               brushes=[(V(x, .075 * k, z + .125 * k), .045 * k, (0, .020 * k * toe, .006 * k))])
        m.stroke([V(x - .05 * k, .045 * k, z + .115 * k), V(x, .072 * k, z + .098 * k), V(x + .05 * k, .045 * k, z + .115 * k)], .003 * k, '8b7466' if c < '7' else '3a2a33', 'boot_upper', .8)
        if lace and m.q == 0:
            for i in range(3):
                y = (.083 + i * .017) * k; zz = z + (.092 - i * .021) * k
                m.tube([V(x - .024 * k, y - .003 * k, zz + .006 * k), V(x, y + .009 * k, zz + .003 * k), V(x + .024 * k, y - .003 * k, zz + .006 * k)], [.0042 * k] * 3, lace, 4, 1, name='lace', lod=0)

def barefoot(m, b, t, skin_c, blotch='6b4f86', bandaged=True, size=1., tint='skin'):
    k = b.s.k * size; A = b.J['foot_' + t]; q = 1 if t == 'l' else -1; x, z = A[0], A[2]; sp = skin(blotch, k)
    with m.on(tag='foot_', bone='foot_' + t):
        rows = [(.003, .040, .098, .034), (.022, .046, .104, .036), (.045, .043, .092, .028), (.068, .038, .066, .012), (.095, .036, .042, -.002), (.125, .035, .038, -.002)]
        m.loft([(y * k, w * k, d * k, z + dz * k, x, 2.3) for y, w, d, dz in rows], skin_c, 12, 2, cap=('flat', None), name='skin', tint=tint, paint=sp, brushes=[(V(x - q * .03 * k, .02 * k, z + .02 * k), .03 * k, (q * .014 * k, .008 * k, 0))])
        for i in range(4):
            r = (.024, .018, .016, .013)[i] * k; m.ball(V(x + q * (-.030 + i * .0225) * k, r * .95, z + (.140 - i * i * .004) * k), (r, r * .95, r * 1.35), skin_c, 6, 4, name='toe', tint=tint, lod=1, paint=lambda c: (sp(c), over(c, smooth(.55, .7, c.N[..., 1]) * smooth(.2, .5, c.N[..., 2]) * .8, '4a3350')))
        if bandaged: m.loft([(y * k, w * k, d * k, z + dz * k, x, 2.3) for y, w, d, dz in ((.034, .049, .070, .02), (.062, .044, .060, .010), (.09, .041, .047, 0), (.13, .040, .043, -.002))], 'e8dcc0', 11, 1, cap=('flat', 'flat'), name='wrap', paint=bandage(k, 'b9a27a'), bone=b.leg[t] if 0 else 'foot_' + t)

# ---------------------------------------------------------------- odds and ends
def ribs(m, b, host, c, d, w=.15, h=.17, n=3, bone=None, k=1.):
    """A torn hole with cartoon ribs across it."""
    bone = bone or b.torso
    tear = lambda u, v: (u * (1 + .13 * sin(v * 9 + 1)), v * (1 + .14 * sin(u * 8)))
    m.patch(host, c, d, w, h, '3a0d22', lift=.004 * k, nu=6, nv=6, shape=lambda u, v: tear(u * sqrt(1 - v * v / 2), v * sqrt(1 - u * u / 2)), name='hole', bone=bone, paint=lambda c_: (over(c_, clamp(wave(c_, .6 * k)) * .8, '8c2440'), mul(c_, smooth(.12, 0, np.minimum(np.minimum(c_.U, 1 - c_.U), np.minimum(c_.V, 1 - c_.V))), (.4, .3, .4))), keep=True)
    dn = norm(d); sx = norm(np.cross((0, 1, 0), dn))
    for i in range(n):
        y = (i - (n - 1) / 2) * h * .27; a = [V(c) + V(0, y + (.012 * k if abs(u) < .5 else -.006 * k), 0) + sx * u * w * .56 for u in (-1, -.5, 0, .5, 1)]
        P = [m.snap(host, p, dn, .003 * k if abs(j - 2) < 2 else -.004 * k) for j, p in enumerate(a)]
        m.tube(P, [.008 * k, .0105 * k, .0095 * k, .0115 * k, .009 * k], IVORY, 5, 1, name='rib', paint=bone_paint, bone=bone, lod=1, keep=True, lo=4)

def button(m, p, d, r=.014, c=BRASS, bone=None, name='button', **k):
    m.tube([V(p) - norm(d) * r * .3, V(p) + norm(d) * r * .45], [r, r * .92], c, 6, 1, cap=(None, [(.12, .7), (.05, .001)]), name=name, bone=bone, paint=lambda q: (metal()(q), over(q, smooth(.25, .1, np.abs(q.V - .8)) * .4, '7a4a26')), lod=0, res=1.4, **k)

def buckle(m, c, w=.078, h=.062, bone='hips', d=(0, 0, 1), col=BRASS):
    with m.on(bone=bone, tag='buckle_'):
        c = V(c); m.box(c, (w, h, .014), col, bev=.4, name='plate', paint=metal(), keep=True)
        m.box(c + V(0, 0, .006), (w * .58, h * .5, .008), INK, bev=.2, name='slot', lod=0)
        m.tube([c + V(-w * .1, 0, .013), c + V(w * .36, .002, .013)], [.005, .0045], 'f4c873', 5, name='prong', lod=0)

def belt(m, y, w, d, z, c=LEATHER, h=.052, bone='hips', sq=2.2, x=0, R=None, name='belt', n=16, brass=True):
    def p(q): leather()(q); mul(q, (np.abs(np.abs(q.V - .5) - .33) < .035) * (lines(q.A, .018, .010) > .2), (1.7, 1.6, 1.4))
    return m.loft([(y - h / 2, w, d, z, x, sq), (y - h * .38, w + .007, d + .007, z, x, sq), (y + h * .38, w + .007, d + .007, z, x, sq), (y + h / 2, w, d, z, x, sq)], c, n, 1, cap=(None, None), name=name, paint=p, bone=bone, crease=40)
