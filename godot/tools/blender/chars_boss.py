"""THE ROTFATHER in three stages (one skeleton, three glbs), and the soul pump heart.
1: a mountain of sewn together guests in bathroom armour. 2: armour gone, on all fours. 3: the chest opens, the clog in the drain looks out."""
from chars_human import *
from chars_outfits import Torso, H
import chars_anim as A
from chars_anim import Pose, Rig, keyed, P, foot_cycle, S, C, ss, lerp

SPEC = dict(k=4., limb=1.22, hs=3.05, hip=(.64, 2.70), knee=(.78, 1.52, .10), ankle=(.84, .44, -.02), spine=3.30, chest=4.20, neck=(5.45, .45), head=(5.62, .72), sh=(1.50, 5.05), elbow=(2.10, 3.70, -.04), wrist=(2.32, 2.36, .26), knuckle=(2.36, 1.86, .40), hc=(0, 6.18, .98), tz=1.10)
TOR = [(2.15, .72, .62, 0), (2.65, 1.06, .96, .06), (3.20, 1.36, 1.28, .22), (3.80, 1.50, 1.36, .24), (4.40, 1.62, 1.22, .08), (5.00, 1.62, 1.06, -.14), (5.40, 1.26, .92, -.14), (5.70, .78, .66, .14), (5.95, .46, .44, .42)]
EXTRA = dict(rib_l=((1.02, 4.15, .80), 'chest'), rib_r=((-1.02, 4.15, .80), 'chest'), inner=((0, 3.95, .40), 'chest'), inner2=((0, 4.05, 1.00), 'inner'), ijaw=((0, 3.72, 1.00), 'inner2'), tent_l=((.50, 3.55, .85), 'chest'), tent_r=((-.50, 3.55, .85), 'chest'))
SKINS = ('9fb88a', '7f9fb0', 'c9a58c', 'a98cb0', '8fb0a0', 'd0b27a', '7d8f6e', 'b87f86'); ENAMEL, COPPER = 'f2efe4', 'c9743a'

def body():
    b = Body(Spec(**SPEC)); b.B.update({n: (tuple(map(float, p)), q) for n, (p, q) in EXTRA.items()}); b.J.update({n: V(p) for n, (p, _) in EXTRA.items()}); f = 4. * 1.25
    b.limbs = {**{'foot_' + t: ('thigh_' + t, 'shin_' + t, None, .125 * f, .07 * f) for t in 'lr'}, **{'hand_' + t: ('arm_' + t, 'fore_' + t, (.8, .15, -1), 0, 0) for t in 'lr'}}; return b

_rs = np.random.default_rng(21); SEED = np.c_[_rs.uniform(-2.6, 2.6, 150), _rs.uniform(0, 7.4, 150), _rs.uniform(-1.6, 1.8, 150)]; SCOL = np.array([rgb(SKINS[i % len(SKINS)]) for i in range(150)])
def quilt(raw=0., k=4.):
    """Sewn together guests: every patch is somebody else, dark seams, cross stitches, a few still wear their swimsuit."""
    def f(c):
        Q = c.P + .10 * np.stack([np.sin(c.P[..., 1] * 5), np.sin(c.P[..., 2] * 6), np.sin(c.P[..., 0] * 5)], -1); p = Q.reshape(-1, 3); near = SEED[np.linalg.norm(SEED - p.mean(0), axis=1) < np.linalg.norm(np.ptp(p, axis=0)) / 2 + 1.6] if len(p) else SEED
        idx = [int(np.where((SEED == s).all(1))[0][0]) for s in near]; d = np.linalg.norm(p[:, None] - near[None], axis=-1); o = np.argsort(d, axis=1)[:, :2]; a = d[np.arange(len(p)), o[:, 0]]; b_ = d[np.arange(len(p)), o[:, 1]]; e = ((b_ - a) / 2).reshape(c.U.shape); own = np.array(idx)[o[:, 0]].reshape(c.U.shape)
        c.C[:] = SCOL[own]; r = own * 37 % 11
        over(c, (r == 3) * (np.sin((c.Y + c.X * .3) * 26) > 0) * .9, 'e2483e'); over(c, (r == 3) * (np.sin((c.Y + c.X * .3) * 26) <= 0) * .8, 'f4ead2'); over(c, (r == 7) * 1., '2f7fb8'); over(c, (r == 7) * (np.hypot((c.X * 5) % 1 - .5, (c.Y * 5) % 1 - .5) < .24) * .9, 'ffe08a')
        sk = (r != 3) & (r != 7); n = wave(c, k * .8, 2.); over(c, clamp(n - .2) * .5 * sk, '6b4f86'); mul(c, clamp(-n - .25) * .8 * sk, (1.14, 1.15, 1.0)); over(c, clamp(wave(c, k * 1.6, 5) - .1) * raw, '9c2f3e')
        mul(c, smooth(.11, .03, e) * .6, (.66, .52, .62)); over(c, smooth(.026, .012, e), '4a1a30'); over(c, smooth(.095, .080, e) * (np.sin((c.X + c.Y * 1.3 + c.Z) * 34) > .72) * .95, '2a1020')
    return f

def facep(c):
    skin('6a5a96', 3.)(c); x = c.X + .10 * np.sin(c.Y * 7); a = x - .16 * np.sin(c.Y * 3); top = (a > .10) * (c.Y > 6.2); over(c, top * 1., '86aebb'); jaw = (c.Y < 5.86 + .05 * np.sin(c.X * 9)); over(c, jaw * .8, 'c9a58c')
    for e, on, u in ((np.abs(a - .10), c.Y > 6.2, c.Y), (np.abs(c.Y - 6.2), a > .10, c.X), (np.abs(c.Y - 5.86 - .05 * np.sin(c.X * 9)), c.Y > 0, c.X)): over(c, smooth(.024, .010, e) * on, '4a1a30'); over(c, smooth(.075, .062, e) * (np.sin(u * 40) > .6) * on * .95, '2a1020')
def deadface(m, c, R, s, col, bone, eyes='glow', cap=None, tongue=False):
    """A guest who became building material."""
    at = lambda *p: V(c) + R @ (V(*p) * s); sp = skin('6b4f86', s * 2)
    with m.on(bone=bone, tag='guest_'):
        m.ball(at(0, 0, 0), (.30 * s, .33 * s, .30 * s), col, 11, 7, R=R, name='head', paint=sp, brushes=[(at(q * .12, .06, .30), .09 * s, R @ V(0, 0, -.06 * s)) for q in (1, -1)] + [(at(0, -.20, .24), (.16 * s,) * 3, R @ V(0, 0, .05 * s))], keep=m.q < 2)
        m.ball(at(0, -.18, .20), (.17 * s, .09 * s, .13 * s), '2a0a1c', 9, 4, R=R, name='mouth', shade=.4, lod=1)
        for i, x in enumerate((-.09, .0, .10)): m.box(at(x, -.13 + .01 * i, .31), (.055 * s, .07 * s, .04 * s), 'fbeec6', R @ rot('z', i * 9 - 8), .3, name='tooth', n=4, paint=toothp, lod=0)
        for q in (1, -1):
            if eyes == 'x':
                for a in (45, -45): m.box(at(q * .12, .07, .285), (.13 * s, .026 * s, .02 * s), '1c0c18', R @ rot('z', a), .2, name='x', n=4, lod=0)
            else: m.ball(at(q * .12, .06, .25), .082 * s, 'ffb02a', 8, 5, name='eye', glow=.9, paint=eye_paint(R @ V(q * .2, .1, 1), 'ff7a12', r=.62), res=1.6, shade=.3, lod=1)
            m.tube([at(q * .03, .12, .32), at(q * .13, .17, .31), at(q * .22, .16, .22)], [.02 * s, .032 * s, .01 * s], '2a1d33', 5, 1, name='brow', lod=1)
        m.ball(at(0, -.02, .32), .05 * s, col, 6, 4, name='nose', paint=sp, lod=0)
        if cap: m.ball(at(0, .10, -.02), (.33 * s, .30 * s, .33 * s), cap, 11, 5, R=R, part=(5, 90), name='cap', paint=lambda q_: over(q_, (np.hypot((q_.A / s * 7) % 1 - .5, (q_.L / s * 7) % 1 - .5) < .26) * 1., 'fff6ea'), lod=1)
        if tongue: m.tube([at(0, -.18, .28), at(.02, -.20, .40), at(.05, -.34, .40)], [(.07 * s, .02 * s), (.07 * s, .02 * s), (.04 * s, .015 * s)], 'f0627e', 6, 2, front=R @ V(0, 1, 0), name='tongue', lod=1)
def deadarm(m, pts, r, col, bone, sleeve=None, name='guestarm', fingers=True):
    P_ = [V(p) for p in pts]; m.tube(P_, [r * 1.15, r, r * .92, r * .75][:len(P_)] + [r * .7] * max(0, len(P_) - 4), col, 8, 2, name=name, bone=bone, paint=skin('6b4f86', 2.), keep=m.q < 2)
    if sleeve: m.tube([P_[0], mix(P_[0], P_[1], .75)], [r * 1.5, r * 1.45], sleeve, 8, 1, name='sleeve', bone=bone, paint=cloth(k=2.), lod=1)
    d = norm(P_[-1] - P_[-2]); x = norm(np.cross(d, V(.2, .3, 1.))); w = P_[-1]; m.ball(w + d * r * .7, r * 1.15, col, 7, 5, name='palm', bone=bone, lod=1)
    if fingers:
        for f in (-1, 0, 1): o = w + d * r * 1.5 + x * f * r * .8; m.tube([o, o + d * r * 1.3 + x * f * r * .3, o + d * r * 2. + np.cross(x, d) * r * .9], [r * .40, r * .42, r * .28], col, 5, 1, name='finger', bone=bone, lod=0)

def pipe(m, pts, r, c, bone, name='pipe', n=9, sub=2, open_=True, rings=(), **k):
    P_ = [V(p) for p in pts]; m.tube(P_, [r] * len(P_), c, n, sub, name=name, bone=bone, paint=metal(4.), cap=(None, [(0, 1.25), (r * 1.2 / r, 1.25), (1.2, .82), (.2, .78), (.2, .001)] if open_ else 'soft'), crease=48, **k)
    for i in rings: a = P_[i]; d = norm(P_[min(i + 1, len(P_) - 1)] - P_[max(0, i - 1)]); m.tube([a - d * r * .7, a + d * r * .7], [r * 1.35] * 2, c, n, 1, name=name + 'ring', bone=bone, paint=metal(4.), cap=('bevel', 'bevel'), lod=1)
def valve(m, c, R, r, bone, col='e23a2e'):
    at = lambda *p: V(c) + R @ (V(*p) * r); m.tube([at(sin(a), cos(a), 0) for a in np.linspace(0, 2 * pi, 15 if m.q == 0 else 9)], [r * .15] * (15 if m.q == 0 else 9), col, 7, 1, cap=(None, None), front=R @ V(0, 0, 1), name='wheel', bone=bone, paint=metal(4.), keep=True)
    for i in range(3): a = i * pi / 3 + .3; m.tube([at(sin(a), cos(a), 0), at(-sin(a), -cos(a), 0)], [r * .10] * 2, col, 6, 1, cap=(None, None), name='spoke', bone=bone, paint=metal(4.), lod=1)
    m.tube([at(0, 0, -.35), at(0, 0, .22)], [r * .24, r * .22], BRASS, 9, 1, name='hub', bone=bone, paint=metal(4.), cap=(None, 'bevel'), lod=1)

def boss(stage):
    def build(q):
        b = body(); m = Model(q, 4.); T = Torso(TOR); h, k = H(b); J = b.J; hy = 2.70; raw = (0, .15, .75, .6)[stage]; ql = quilt(raw); glo = ('', 'ff9a1c', 'ff2a14', 'b9ff2a')[stage]
        # ---- the head everybody agreed on
        head(m, b, '9fb08e', glo, jaw_w=1.14, brow='1f1624', nose='hole' if stage > 1 else 'bulb', teeth_up=(1.2, 1, 0, 1.3, 1, .9), teeth_low=(2.0, 1.1, .8, 0, 1.2, .9, 2.1), eyes=(1.16, .90), lid=.45 if stage == 1 else .15, blotch='5a4a86', skull=(1.02, 1.04, 1.02), underbite=.040, tongue=1.3 if stage > 1 else None, brow_tilt=27, brow_w=1.35, tint=0, paint=facep, look=(0, -.12, 1), glow=1., gape=.012 * stage)
        m.tube([V(0, 5.30, .26), V(0, 5.62, .56), V(0, 5.86, .78), V(0, 6.0, .88)], [.62, .52, .44, .42], '9fb08e', 13, 1, cap=(None, None), name='neck', paint=ql, bone=b.neckw, front=(0, 0, 1), keep=True)
        for i in range(9): a = -1.9 + i * .47; o = h(sin(a) * .155, .11 - .01 * (i % 3), -cos(a) * .15 - .02); m.tube([o, o + V(sin(a) * .22, -.12, -cos(a) * .22), o + V(sin(a) * .26, -.62 - .22 * (i % 3), -cos(a) * .28)], [(.10, .05), (.11, .05), (.02, .02)], '2b2434', 5, 2, front=(sin(a), .2, -cos(a)), name='hair', bone='head', paint=hairpaint, lod=1)
        # ---- torso
        if stage < 3: m.loft([(y, w, d, z, 0, 2.25) for y, w, d, z in TOR], SKINS[0], 26, 2, name='body', bone=b.torso, paint=ql, keep=True, brushes=[(V(0, 3.3, 1.5), (.9, .6, .5), (0, -.05, .16)), (V(.9, 4.9, .7), (.6, .45, .5), (.04, 0, .16)), (V(-.9, 4.9, .7), (.6, .45, .5), (-.04, 0, .16)), (V(.1, 5.35, -.9), (1., .5, .5), (0, .22, -.20))])
        else:
            gp = lambda t: .07 + .86 * max(0., sin(pi * min(1., max(0., (t - .13) / .66)))) ** .8
            m.shell([(y, w, d, z, 0, 2.25) for y, w, d, z in TOR], SKINS[0], n=26, gap=gp, thick=.16, sub=2, name='body', bone=b.torso, paint=lambda c: (ql(c), over(c, smooth(.40, .47, np.abs(c.U - .5) * -1 + .5 + .0) * 0, '000000')), keep=True, tol=.6)
            m.loft([(y, w * .90, d * .86, z - .10, 0, 2.2) for y, w, d, z in TOR[1:-2]], '3a0f2a', 16, 1, name='cave', bone=b.torso, keep=True, shade=.7, paint=lambda c: (over(c, smooth(-.2, .8, wave(c, 5.)) * .6, '7a1f48'), over(c, smooth(.55, .95, np.sin(c.Y * 14 + np.sin(c.X * 6))) * .5, 'a83a5a')))
        for q_, t in SIDES:                              # legs under giant swimming trunks
            leg(m, b, t, '2f8f98' if stage == 1 else '27666e', SKINS[q_], to=.50 if t == 'l' else .43, r=(.150, .148, .140, .1), tint=0, paint=lambda c: (over(c, (np.sin(c.L * 9 + 1.2 * np.sin(c.A * 7)) > .35) * .85, 'ffb84a'), cloth(hem=1, k=4.)(c)), ragged=True, skin_r=(.092, .078))
            for p in m.parts:
                if p.name.startswith(f'leg_shin_{t}'): p.paint = ql
        m.loft([(y, w + .06, d + .06, z, 0, 2.3) for y, w, d, z in ((2.02, .92, .66, 0), (2.35, .98, .78, .02), (2.75, 1.14, 1.04, .08))], '2f8f98' if stage == 1 else '27666e', 18, 1, name='trunks', bone=b.pelvis, paint=lambda c: (over(c, (np.sin(c.L * 9 + 1.2 * np.sin(c.A * 7)) > .35) * .85, 'ffb84a'), cloth(k=4.)(c)), cap=('soft', 'flat'), keep=True)
        # left foot in a boot, right foot stuck in a bucket
        A_ = J['foot_l']; x, z = A_[0], A_[2]
        with m.on(tag='boot_', bone='foot_l'):
            m.loft([(0, .40, .78, z + .24, x, 2.6), (.16, .42, .80, z + .24, x, 2.6)], '1d1822', 14, 1, cap=('flat', 'flat'), name='sole', crease=40); m.loft([(y, w, d, z + dz, x, 2.3) for y, w, d, dz in ((.14, .36, .74, .24), (.34, .38, .72, .22), (.52, .35, .55, .10), (.72, .32, .40, .0), (1.02, .34, .40, 0), (1.12, .38, .44, 0))], '5a3328', 14, 2, name='upper', paint=leather(4.), cap=('flat', [(0, .85), (-.3, .001)]), keep=True, bone=lambda p, f=b.leg['l']: f(p) if p[1] > .6 else {'foot_l': 1.})
            for i in range(3): m.tube([V(x - .22, .52 + i * .15, z + .50 - .13 * i), V(x, .58 + i * .15, z + .58 - .13 * i), V(x + .22, .52 + i * .15, z + .50 - .13 * i)], [.035] * 3, 'e8d8b0', 5, 1, name='lace', lod=0)
        A_ = J['foot_r']; x, z = A_[0], A_[2]
        with m.on(tag='bucket_', bone='foot_r'):
            m.loft([(0, .40, .40, z + .12, x, 2), (.06, .42, .42, z + .12, x, 2), (.40, .48, .48, z + .10, x, 2), (.46, .52, .52, z + .10, x, 2), (.52, .50, .50, z + .10, x, 2), (.86, .56, .56, z + .08, x, 2), (.92, .60, .60, z + .08, x, 2)], '9aa6b4', 16, 1, cap=('flat', [(.02, .94), (-.25, .85), (-.26, .001)]), name='tin', paint=lambda c: (metal(4.)(c), over(c, clamp(wave(c, 3.) - .3) * 1.2, '8a4a2c')), keep=True, crease=40)
            m.tube([V(x - .6, .86, z + .08), V(x - .5, .62, z + .62), V(x, .50, z + .80), V(x + .5, .62, z + .62), V(x + .6, .86, z + .08)], [.03] * 5, '5a6472', 5, 2, name='handle', lod=1)
        # ---- arms: right one is all muscle, left one is partly plumbing
        for q_, t in SIDES:
            A0, E, W_ = J['arm_' + t], J['fore_' + t], J['hand_' + t]; d = norm(W_ - E)
            m.tube([A0 + V(-q_ * .30, .16, 0), A0 + V(q_ * .02, .02, 0), mix(A0, E, .40), mix(A0, E, .75), E, mix(E, W_, .30), mix(E, W_, .70), W_ + d * .06], [(.58, .60), (.56, .60), (.46, .50), (.40, .42), (.37, .39), (.46, .47), (.37, .38), (.29, .30)], SKINS[1], 15, 2, name='arm_' + t, bone=b.sleeve[t], paint=ql, front=(0, 0, 1), keep=True, brushes=[(mix(A0, E, .4) + V(0, 0, .4), .4, (0, 0, .12)), (E + V(0, 0, -.35), .25, (0, 0, -.10))])
            hand(m, b, t, SKINS[2 if t == 'l' else 4], tint=0, size=1.52, blotch='6b4f86', paint=ql, nails='3a2436')
        E, W_ = J['fore_l'], J['hand_l']; d = norm(W_ - E); s1, s2 = norm(np.cross(d, V(0, 0, 1))), norm(np.cross(d, V(1, 0, 0)))
        for i in range(3):
            a = i * 2.1 + .4; o = (s1 * cos(a) + s2 * sin(a)); pipe(m, [E - d * .25 + o * .30, E + d * .05 + o * .52, mix(E, W_, .5) + o * .50, mix(E, W_, .85) + o * .42, W_ + d * .02 + o * .28], .095, (COPPER, '8fa0ae', COPPER)[i], b.arm['l'], open_=False, rings=(2,), keep=i == 0, lod=1)
        valve(m, mix(E, W_, .45) + V(.62, .02, .10), rot('y', 80), .24, 'fore_l', 'ffb52a')
        m.tube([mix(J['fore_r'], J['hand_r'], x) for x in (.45, .60, .78, .92)], [.45, .42, .38, .335], 'e8dcc0', 13, 1, name='wrap', bone=b.arm['r'], paint=bandage(4., 'a8323e'), cap=('flat', 'flat'), keep=True)
        # ---- guests: still here, still complaining
        deadface(m, (1.12, 4.98, .72), rot('y', 34) @ rot('x', -8) @ rot('z', 12), 1.02, 'b7c98a', b.torso, cap='ff8fc0' if stage == 1 else None); deadface(m, (-.62, 3.42, 1.36), rot('y', -20) @ rot('z', -24), 1.12, '8fb4c4', b.torso, tongue=True) if stage < 3 else None
        deadface(m, (.35, 4.55, -1.18), rot('y', 172) @ rot('x', -10) @ rot('z', 16), 1.1, 'd0b27a', b.torso, eyes='x', cap='ffd23a'); deadface(m, (-1.42, 4.25, .22), rot('y', -80) @ rot('z', 10), .95, 'c08fb0', b.torso, eyes='x')
        if stage < 3: deadface(m, (.92, 2.98, .92), rot('y', 40) @ rot('x', 14) @ rot('z', 30), .85, 'c9a58c', b.torso, eyes='x')
        deadarm(m, [(-1.10, 4.72, -.80), (-1.46, 4.80, -1.40), (-1.30, 5.35, -1.78), (-1.10, 5.85, -1.72)], .17, 'a9c08a', 'tail_r' if 0 else 'chest', 'f2c84b'); deadarm(m, [(1.02, 3.55, -.85), (1.42, 3.20, -1.36), (1.50, 2.60, -1.50), (1.40, 2.10, -1.44)], .17, 'c9a58c', 'spine', 'e2483e')
        deadarm(m, [(1.20, 3.72, .90), (1.62, 3.52, 1.36), (1.40, 3.20, 1.86), (1.10, 3.06, 2.02)], .15, '8fb0a0', 'spine', '5a7fd0') if stage < 3 else None; deadarm(m, [(-.45, 2.95, -1.0), (-.62, 2.50, -1.52), (-.60, 1.80, -1.62), (-.62, 1.25, -1.50)], .18, 'b7a08c', 'tail_r', '3fae7a')
        # belt: life line with floats
        n_ = 25 if q == 0 else 13; pth = [V(sin(a) * 1.20, 2.82 - .10 * cos(a), .06 + cos(a) * 1.10) for a in np.linspace(pi, 3 * pi, n_)]; m.tube(pth, [.10] * n_, 'e8d2a0', 7, 1, cap=(None, None), front=(0, 1, 0), name='rope', bone='hips', keep=True, paint=lambda c: mul(c, lines(c.L + c.U * .25, .20, .07), (.62, .52, .5)))
        for i in range(8 if q < 2 else 0): a = .62 + i * .72; o = V(sin(a) * 1.22, 2.82 - .10 * cos(a), .06 + cos(a) * 1.12); m.ball(o, (.20, .17, .20), 'ff6a2a' if i % 2 else 'fff4e0', 9, 5, name='float', bone='hips', lod=1)
        valve(m, (0, 2.76, 1.26), np.eye(3), .36, 'hips')
        if stage == 1:
            # ---- shower curtain cloak on its rings, ducks all over
            duck = lambda c: (over(c, (np.hypot((c.A / .55 + .5 * (np.floor(c.L / .5) % 2)) % 1 - .5, (c.L / .5) % 1 - .45) < .20) * 1., 'ffd84a'), over(c, (np.hypot((c.A / .55 + .5 * (np.floor(c.L / .5) % 2)) % 1 - .62, (c.L / .5) % 1 - .66) < .12) * 1., 'ffd84a'), over(c, (np.hypot(((c.A / .55 + .5 * (np.floor(c.L / .5) % 2)) % 1 - .77) * .7, ((c.L / .5) % 1 - .65) * 1.6) < .055) * 1., 'ff7a1f'), mul(c, clamp(-np.sin(c.U * 2 * pi * 17)) * .8, (.66, .58, .74)), over(c, smooth(3.2, 1.2, c.Y + .3 * wave(c, 4.)) * .45, '4a4a2c'))
            m.shell([(y, *(v + g for v in T.at(max(y, 2.6))[:2]), T.at(max(y, 2.6))[2] - .10, 0, 2.2) for y, g in ((1.05, .42), (1.7, .34), (2.4, .26), (3.2, .20), (4.0, .17), (4.7, .15), (5.2, .13), (5.48, .10))], '3fb0c8', n=34, gap=lambda t: .95 - .22 * t, thick=.05, sub=1, name='curtain', bone=b.coat, paint=duck, keep=True, fold=lambda a, t: 1 + .035 * sin(a * 17) * (1.2 - .7 * t), edge=lambda a, t: (.30 * abs(sin(a * 3.7)) + .22 * sin(a * 11)) * (1 - t) ** 6, crease=75)
            for i in range(9): a = .82 + i * .575; w, d_, z_ = T.at(5.46); o = V(sin(a) * (w + .16), 5.50, z_ - .1 + cos(a) * (d_ + .16)); m.tube([o + rot('y', degrees_(a)) @ V(0, cos(u) * .13, sin(u) * .13) for u in np.linspace(0, 2 * pi, 8)], [.032] * 8, 'e2a03e', 5, 1, cap=(None, None), front=rot('y', degrees_(a)) @ V(1, 0, 0), name='cring', bone='chest', lod=0, paint=metal(4.))
            # toilet seat for a collar
            N_ = 21 if q == 0 else 11; m.tube([V(sin(a) * .98, 5.62 + .34 * -cos(a) * .55, .38 + cos(a) * .86) for a in np.linspace(pi, 3 * pi, N_)], [(.10, .21)] * N_, ENAMEL, 9, 1, cap=(None, None), front=(0, 1, 0), name='seat', bone='chest', keep=True, paint=lambda c: (mul(c, clamp(wave(c, 5.) - .1), (.90, .86, .74)), over(c, smooth(.8, 1, np.sin(c.L * 7) * wave(c, 2.)) * .8, 'b98f4a')))
            # bathtubs on the shoulders
            for q_, t in SIDES:
                R = rot('z', -q_ * 24) @ rot('y', 0); o = J['arm_' + t] + V(q_ * .16, .22, 0)
                with m.on(bone='arm_' + t, tag='tub_'):
                    m.ball(o, (.78, .66, 1.06), ENAMEL, 18, 7, R=R, part=(-4, 90), sq=2.5, name='tub', keep=True, paint=lambda c: (mul(c, smooth(.55, .95, np.sin(c.N[..., 1] * 5 + 1)), (1.06, 1.05, 1.0)), over(c, smooth(.05, .55, wave(c, 4., 3.) - .25), 'a8703a'), over(c, smooth(.02, .0, np.abs(wave(c, 6., 1.) - .1)) * .6, '4a4a5a')))
                    M_ = 21 if q == 0 else 11; sh = lambda a: (abs(cos(a)) ** 2.5 + abs(sin(a)) ** 2.5) ** (-1 / 2.5); m.tube([o + R @ V(sin(a) * sh(a) * .80, -.05, cos(a) * sh(a) * 1.08) for a in np.linspace(0, 2 * pi, M_)], [.085] * M_, ENAMEL, 7, 1, cap=(None, None), front=(0, 1, 0), name='rim', keep=True)
                    for z_ in (.62, -.62): p_ = o + R @ V(q_ * .10, .52, z_); u = R @ V(0, 1, 0); m.tube([p_, p_ + u * .16 + R @ V(0, 0, .05 * np.sign(z_)), p_ + u * .36 + R @ V(0, 0, .16 * np.sign(z_)), p_ + u * .44 + R @ V(0, 0, .30 * np.sign(z_))], [.12, .09, .07, .11], 'e2a03e', 7, 2, name='claw', paint=metal(4.), lod=1, keep=True)
                    pipe(m, [o + R @ V(0, .30, .98), o + R @ V(0, .46, 1.20), o + R @ V(0, .30, 1.38)], .075, 'b8c2cc', 'arm_' + t, 'tap', 8, 2, rings=(0,), lod=1)
            # crown: a drain grate and six taps, worn with pride
            c_ = h(0, .150, -.018)[1]; o = V(0, 0, h(0, 0, -.02)[2]); m.loft([(c_, .56, .54, o[2], 0, 2), (c_ + .06, .60, .58, o[2], 0, 2), (c_ + .30, .60, .58, o[2], 0, 2), (c_ + .36, .57, .55, o[2], 0, 2)], 'f0b43c', 18, 1, cap=('flat', [(0, .86), (-.12, .84), (-.12, .001)]), name='crown', bone='hat', paint=lambda c: (metal(4.)(c), over(c, (np.abs((c.U * 14) % 1 - .5) < .17) * (np.abs(c.V - .45) < .10) * 1., '2a1420')), keep=True, crease=40)
            for i in range(6): a = i * pi / 3 + .52; p_ = V(sin(a) * .57, c_ + .32, o[2] + cos(a) * .55); u = norm(V(sin(a) * .25, 1, cos(a) * .25)); L_ = (.30, .34, .28, .36, .30, .20)[i]; m.tube([p_, p_ + u * L_], [.055, .045], 'f0b43c', 7, 1, name='prong', bone='hat', paint=metal(4.), keep=True, lod=1); [m.tube([p_ + u * L_ + rot('y', degrees_(a) + v) @ V(-.13, 0, 0), p_ + u * L_ + rot('y', degrees_(a) + v) @ V(.13, 0, 0)], [.042, .042], ('e23a2e', '3a9fe2')[i % 2], 6, 1, name='tapcross', bone='hat', paint=metal(4.), lod=1) for v in (0, 90)]
            # the family medallion: a bath plug on its chain
            for q_ in (1, -1): m.tube([V(q_ * .74, 5.42, .80), V(q_ * .50, 4.92, 1.28), V(q_ * .10, 4.50, 1.52)], [.045] * 3, 'c8d0d8', 5, 3, name='chain', bone=b.torso if 0 else 'tie', paint=lambda c: mul(c, lines(c.L, .10, .035), (.45, .42, .5)), lod=1, keep=True)
            m.tube([V(0, 4.36, 1.50), V(0, 4.36, 1.66)], [.27, .24], '2a2632', 14, 1, front=(0, 1, 0), name='plug', bone='tie', cap=('bevel', 'bevel'), keep=True, paint=rubberish); m.tube([V(0, 4.36, 1.65), V(0, 4.36, 1.70)], [.13, .11], 'e2a03e', 10, 1, front=(0, 1, 0), name='plugtop', bone='tie', paint=metal(4.), lod=1)
        else:
            # ---- naked fury: broken pipes down the back, ribs through the sides, hoses for guts
            for i in range(7):
                y = 5.62 - i * .46; w, d_, z_ = T.at(y); o = V(.10 * (-1) ** i, y, z_ - d_ + .12); L_ = (.55, .95, 1.15, 1.0, .85, .65, .45)[i] * (1.25 if stage == 3 else 1); u = norm(V(.16 * (-1) ** i, .50, -1)); pipe(m, [o, o + u * L_ * .6, o + u * L_ * .85 + V(0, .12, 0) * L_, o + u * L_ + V(0, .30, 0) * L_], .135 - .008 * i, (COPPER, '8fa0ae', '9a5a3a')[i % 3], b.torso, 'spine', 9, 1, rings=(1,), keep=i % 2 == 0, lod=1)
            for q_ in (1, -1):
                for i in range(4): y = 4.72 - i * .34; w, d_, z_ = T.at(y); m.tube([V(q_ * (w + .02) * sin(a), y - .10 * (a - 1.0), z_ + (d_ + .06) * cos(a)) for a in (.95, 1.25, 1.6, 1.95)], [(.075, .06), (.10, .08), (.10, .08), (.05, .04)], IVORY, 7, 2, front=(0, 1, 0), name='rib', bone=b.torso, paint=bone_paint, lod=1, keep=i % 2 == 0)
            if stage == 2:
                for i, (x0, y0, L_) in enumerate(((-.35, 3.0, 1.0), (.18, 2.9, 1.35), (.5, 3.1, .8))): z0 = T.front(y0, x0)[2]; m.tube([V(x0, y0, z0 - .1), V(x0 + .05, y0 + .02, z0 + .24), V(x0 + .10, y0 - L_ * .5, z0 + .26), V(x0 + .02, y0 - L_, z0 + .10)], [.10, .10, .095, .09], ('4fbf4a', '3f9fd8', '4fbf4a')[i], 8, 2, name='hose', bone='tie' if 0 else 'hips', paint=lambda c: (over(c, (np.abs(c.U - .3) < .06) * .8, 'f4f0c0'), mul(c, lines(c.L, .07, .015) * .4, (.7, .65, .7))), lod=1, keep=i == 1)
                m.patch('body', T.front(4.25, .25), (.1, 0, 1), 1.2, 1.3, '5a1030', lift=.03, nu=7, nv=7, shape=lambda u, v: (u * (.75 + .25 * sin(v * 7)) * sqrt(1 - v * v / 2), v * sqrt(1 - u * u / 2)), name='wound', bone=b.torso, far=.6, keep=True, glow=.35, paint=lambda c: (over(c, smooth(-.3, .7, wave(c, 2.5)) * .8, 'ff5a2a'), over(c, smooth(.10, .02, np.minimum(np.minimum(c.U, 1 - c.U), np.minimum(c.V, 1 - c.V))), '2a0a1c')))
                for i in range(5): m.tube([T.front(4.72 - i * .24, -.36 + .03 * i, .02), T.front(4.70 - i * .24, .22, .14), T.front(4.66 - i * .24, .84 - .04 * i, .02)], [(.05, .04), (.085, .06), (.05, .04)], IVORY, 7, 2, front=(0, 1, 0), name='chestrib', bone=b.torso, paint=bone_paint, keep=i % 2 == 0, lod=1)
            m.tube([V(sin(a) * .20 + .30, 6.18 + .52 * 3.05 * .1 + 1.0 * 0, 0) for a in (0, 1)], [.01, .01], INK, 4, 1, name='none', lod=-1) if False else None
        if stage == 3: thing(m, b, T)
        return m, b
    return build
def degrees_(a): return a * 180 / pi
def rubberish(c): mul(c, smooth(.5, 1, c.N[..., 1]) * .8, (1.7, 1.65, 1.8))

def thing(m, b, T):
    """The clog. Forty years of hair, one eye the size of the plughole it grew behind, and everybody's lost property."""
    J = b.J; g = 'b9ff2a'; hair = '3a2a1f'; o = J['inner2'] + V(0, 0, .08)
    def furp(c): s = np.sin(c.A * 38 + 5 * np.sin(c.L * 7)); mul(c, clamp(-s) * .8, (.5, .45, .55)); mul(c, clamp(s - .2), (1.7, 1.55, 1.2)); over(c, clamp(wave(c, 3., 4.) - .35), '5a7a2a')
    m.ball(o + V(0, .02, -.25), (.80, .86, .72), hair, 16, 10, name='clog', bone='inner2', paint=furp, keep=True, brushes=[(o + V(.5, .5, .2), .4, (.10, .10, .05)), (o + V(-.55, -.3, .1), .4, (-.12, -.05, .05)), (o + V(0, .75, 0), .4, (0, .14, 0))])
    for i in range(16 if m.q == 0 else 8):
        a = i * 2.4; r = .55 + .18 * sin(i * 3.1); p = o + V(sin(a) * r, cos(a) * r, .22 - .35 * r); d = norm(V(sin(a), cos(a) - .15, .45)); m.tube([p, p + d * .34, p + d * .46 + V(0, -.32, .05), p + d * .42 + V(.05 * sin(i), -.66, .02)], [(.09, .05), (.08, .045), (.055, .035), (.01, .01)], ('4a3626', '2e2230', '5a6a2a')[i % 3], 5, 2, front=(sin(a), cos(a), .3), name='strand', bone='inner2', paint=hairpaint, lod=1)
    e = o + V(.0, .20, .38); r = .50
    m.ball(e - V(0, 0, .02), r * 1.20, '1a0f16', 14, 5, axis='z', part=(-90, 12), name='esock', bone='inner2', keep=True)
    def eye(c):                                                        # iris = brass plughole with its cross, light comes from below
        d = c.P - e; x, y = d[..., 0] / r, d[..., 1] / r; rad = np.hypot(x, y); a = np.arctan2(y, x); c.C[:] = rgb('fff2a0'); over(c, smooth(.55, 1., rad) * .8, 'd9472a'); over(c, smooth(.10, .02, np.abs(np.sin(a * 4 + 3 * rad))) * smooth(.55, .8, rad), 'b02a2a'); over(c, smooth(.60, .56, rad), 'd9922e'); over(c, smooth(.46, .42, rad), g); hole = (rad < .40) & ((np.abs(x) > .055) & (np.abs(y) > .055)); over(c, hole * 1., '14200a'); over(c, (np.abs(rad - .52) < .03) * (np.abs(np.sin(a * 3)) > .94) * 1., '5a3a18'); over(c, smooth(.13, .09, np.hypot(x - .30, y - .34)), 'ffffff'); c.G = .25 + .75 * smooth(.62, .5, rad)
    m.ball(e, r, g, 18, 9, axis='z', part=(-10, 90), name='eye', bone='inner2', glow=1., paint=eye, res=1.8, brush=.3, shade=.2, keep=True)
    m.tube([e + V(-.52, .20, .10), e + V(-.25, .50, .28), e + V(.10, .52, .30), e + V(.54, .26, .10)], [(.10, .08), (.15, .11), (.15, .11), (.08, .07)], '2e2230', 8, 2, front=(0, 0, 1), name='lid', bone='inner2', paint=hairpaint, keep=True)
    # its mouth: broken tiles for teeth
    j = J['ijaw']; m.ball(o + V(0, -.52, .16), (.52, .26, .40), '20061a', 12, 6, name='gob', bone='inner2', keep=True, shade=.4); m.tube([j + V(-.56, .10, .10), j + V(-.36, -.24, .52), j + V(0, -.32, .66), j + V(.36, -.24, .52), j + V(.56, .10, .10)], [.12, .15, .16, .15, .12], '4a3626', 8, 2, front=(0, 1, 0), name='lip', bone='ijaw', paint=furp, keep=True)
    for i in range(7): a = (i - 3) * .30; m.box(j + V(sin(a) * .54, -.06 - .10 * cos(a), .06 + cos(a) * .56), (.15, .22 + .10 * (i % 2), .06), ('e8f4f0', '7fd0d8')[i % 2], rot('y', degrees_(a)) @ rot('z', i * 37 % 17 - 8), .15, taper=.55, hide=-1, name='tile', bone='ijaw', n=4, keep=True, lod=1); m.box(o + V(sin(a) * .50, -.34 - .02 * (i % 3), .16 + cos(a) * .40), (.14, .20 + .08 * ((i + 1) % 2), .06), ('7fd0d8', 'e8f4f0')[i % 2], rot('y', degrees_(a)) @ rot('x', 180) @ rot('z', i * 23 % 13 - 6), .15, taper=.5, name='tile', bone='inner2', n=4, keep=True, lod=1)
    # lost property
    m.tube([o + V(-.62, .30, .10), o + V(-.95, .55, .42)], [.035, .03], 'ff6ad0', 6, 1, name='brush', bone='inner2', lod=1); m.box(o + V(-.93, .58, .40), (.09, .20, .10), 'ffffff', rot('z', 50), .2, name='bristle', bone='inner2', lod=1)
    D = o + V(.66, .52, .10); m.ball(D, (.17, .14, .20), 'ffd23a', 9, 6, name='duck', bone='inner2', lod=1); m.ball(D + V(0, .18, .12), .11, 'ffd23a', 8, 5, name='duckh', bone='inner2', lod=1); m.ball(D + V(0, .16, .23), (.07, .025, .06), 'ff7a1f', 7, 4, name='duckb', bone='inner2', lod=0)
    F = o + V(-.60, -.10, .38); m.tube([F, F + V(-.34, -.22, .12)], [.025, .02], IVORY, 5, 1, name='fish', bone='inner2', lod=1, keep=True); [m.tube([F + V(-.34, -.22, .12) * t + V(-.05, .10, 0) * (1.2 - t), F + V(-.34, -.22, .12) * t - V(-.05, .10, 0) * (1.2 - t)], [.016, .016], IVORY, 4, 1, name='fishr', bone='inner2', lod=0) for t in (.3, .5, .7, .9)]; m.ball(F + V(.02, .02, 0), (.10, .08, .05), IVORY, 7, 4, name='fishh', bone='inner2', lod=1, paint=bone_paint)
    Z = o + V(.52, -.36, .36); m.tube([Z, Z + V(.30, -.14, .10)], [(.015, .02), (.18, .03)], 'ffc24a', 4, 1, front=(-.2, .3, 1), name='pizza', bone='inner2', lod=1, paint=lambda c: (over(c, (np.hypot((c.A * 9) % 1 - .5, (c.L * 9) % 1 - .5) < .3) * 1., 'd23a2a'), over(c, (c.V > .85) * 1., 'a8703a')))
    # rib gate: five ribs a side that end in points. rib_l and rib_r swing it
    for q_, t in SIDES:
        for i in range(5):
            y = 5.02 - i * .44; w, d_, z_ = T.at(y); L_ = (.80, 1., 1.05, .95, .70)[i]; a0 = V(q_ * w * .74, y, z_ + d_ * .72)
            m.tube([a0 - V(q_ * .10, 0, .30), a0, a0 + V(q_ * .10, .02, .42 * L_), a0 + V(-q_ * .20 * L_, -.03, .80 * L_), a0 + V(-q_ * .56 * L_, -.10, .92 * L_)], [(.10, .09), (.15, .12), (.14, .11), (.10, .08), (.012, .012)], IVORY, 8, 2, front=(0, 1, 0), name='gate', bone='rib_' + t, paint=bone_paint, keep=True, cap=(None, 'point'))
        # shower hoses with a mind of their own; the beams leave from their roses
        for i, (dx, dy, dz) in enumerate(((1.15, .55, 1.25), (.85, -.55, 1.35))):
            a = J['tent_' + t] + V(q_ * .10, -.2 * i, 0); p = [a - V(0, 0, .3), a + V(q_ * dx * .35, dy * .2 - .12, dz * .45), a + V(q_ * dx * .85, dy * .55 - .10, dz * .72), a + V(q_ * dx, dy, dz)]; m.tube(p, [.075, .075, .07, .065], 'aeb8c4', 8, 3, name='showerhose', bone='tent_' + t, paint=lambda c: (metal(4.)(c), mul(c, lines(c.L, .055, .02), (.5, .48, .58))), keep=True)
            u = norm(p[-1] - p[-2]); u = norm(u + V(0, -.25, .6)); m.tube([p[-1] - u * .04, p[-1] + u * .14, p[-1] + u * .30, p[-1] + u * .36], [.08, .10, .24, .25], 'c8d0da', 12, 1, front=(0, 1, 0), name='rose', bone='tent_' + t, paint=metal(4.), cap=(None, 'flat'), keep=True, crease=50); m.tube([p[-1] + u * .355, p[-1] + u * .375], [.205, .19], g, 12, 1, front=(0, 1, 0), name='rosef', bone='tent_' + t, glow=1., shade=.1, paint=lambda c: over(c, (np.hypot((c.X * 16) % 1 - .5, (c.Y * 16) % 1 - .5) < .22) * 1., '2a5a10'), cap=('flat', 'flat'), keep=True)

# ================================================================ clips. contact = seconds of the hit, equal to what the server sends
CONTACT = dict(swipe=.7, stomp=1.2, throw=.8, scream=.9, crawl_swipe=.45, crawl_scream=.9, rain=.5); SWAP = dict(stage2=2.7, stage3=3.4)
def boss_clips(b):
    J = b.J; k = 4.; D = {}
    def clip(name, secs, loop, metres=0., sim=1.):
        def deco(f): D[name] = (f, secs, loop, metres, sim); return f
        return deco
    ft = lambda x=.0, z=0., p=0, y=0., yaw=12: (x, y, z, p, yaw); Hd = lambda t, x, y, z, pitch=8, yaw=0, roll=0: (x - abs(J['hand_' + t][0]), y - J['hand_' + t][1], z - J['hand_' + t][2], pitch, yaw, roll)
    st = dict(loc=(0, -.12, 0), hips=(6, 0, 0), spine=(7, 0, 0), chest=(9, 0, 0), neck=(4, 0, 0), head=(-14, 0, 0), jaw=(4, 0, 0), arm_l=(12, 8, 0), arm_r=(18, 8, 0), fore_l=(24, 8, 0), fore_r=(32, 10, 0), hand_l=(6, 0, 0), hand_r=(8, 0, 0), fingers_l=(24, 0), fingers_r=(24, 0), shoulder_l=(0, 0, 0), shoulder_r=(0, 0, 0), foot_l=ft(.10, .20), foot_r=ft(.10, -.20, yaw=18),
              rib_l=(0, 0, 0), rib_r=(0, 0, 0), inner=(0, 0, 0), inner2=(0, 0, 0), ijaw=(0, 0, 0), tent_l=(0, 0, 0), tent_r=(0, 0, 0), root=(0, 0, 0), root_r=(0, 0, 0))
    def life(p, t, n=1, open_=0.):                      # the thing keeps moving whatever the body does
        return p.add(inner2=(7 * S(n * t, .1), 16 * S(n * t), 8 * S(2 * n * t, .2)), ijaw=(10 + 9 * S(3 * n * t), 0, 0), rib_l=(0, 10 * S(2 * n * t) + open_, 0), rib_r=(0, 10 * S(2 * n * t, .08) + open_, 0), tent_l=(12 * S(n * t), 14 * S(2 * n * t), 10 * S(n * t, .3)), tent_r=(12 * S(n * t, .4), 14 * S(2 * n * t, .5), 10 * S(n * t, .8)))
    @clip('idle', 3., True)
    def idle(t): br = S(t); return life(Pose(st).add(loc=(.10 * S(t), -.05 * br, 0), hips=(0, 3 * S(t), 2 * S(t)), spine=(2 * br, 0, -1.5 * S(t)), chest=(3 * br, -4 * S(t), -2 * S(t)), neck=(2 * br, 0, 0), head=(-2 * br, 12 * S(t, .1), 7 * S(t, .15)), jaw=(6 + 5 * S(2 * t), 0, 0), arm_l=(5 * S(t, -.1), 3 * br, 0), arm_r=(5 * S(t, .3), 3 * br, 0), fore_l=(7 * S(t, -.2), 0, 0), fore_r=(7 * S(t, .2), 0, 0), shoulder_l=(0, 0, 5 * br), shoulder_r=(0, 0, 5 * br), fingers_l=(14 * S(2 * t), 0), fingers_r=(14 * S(2 * t, .3), 0)), t)
    @clip('walk', 40 / 30, True, 3.6)
    def walk(t):                                        # the floor has to come to him
        du = .62; s = 3.6 * du; p = Pose(st); p.update(foot_l=foot_cycle(t, s, .62, du, 26, 16, .05, 10), foot_r=foot_cycle(t + .5, s, .62, du, 26, 16, .05, 14)); d = C(2 * t, -.10); sw = S(t, .10)
        return life(p.add(loc=(.32 * sw, -.10 - .14 * d, .05), hips=(3, 9 * C(t), -7 * sw), spine=(2 * d, -4 * C(t), 5 * sw), chest=(3 + 5 * C(2 * t, -.18), -14 * C(t, -.05), 8 * sw), neck=(4 * C(2 * t, -.25), 5 * C(t), 0), head=(-4 + 6 * C(2 * t, -.32), 8 * C(t, -.1), 6 * S(t, -.05)), jaw=(8 + 7 * C(2 * t, -.4), 0, 0), arm_l=(4 + 30 * -C(t, -.06), 8, 0), arm_r=(30 * C(t, -.06), 8, 0), fore_l=(8 + 14 * -C(t, -.18), 0, 0), fore_r=(8 + 14 * C(t, -.18), 0, 0), hand_l=(14 * C(2 * t, -.4), 0, 0), hand_r=(14 * C(2 * t, -.4), 0, 0), shoulder_l=(0, 0, 7 * d), shoulder_r=(0, 0, 7 * d)), t)
    fw = dict(foot_l=ft(.12, .75), foot_r=ft(.12, -.55, -14, yaw=26))
    # swipe: whole right side goes round, .7 s
    w0 = P(st, loc=(-.35, -.20, -.25), hips=(0, -26, 4), spine=(0, -18, 0), chest=(-4, -40, -6), head=(-10, 60, 6), arm_r=(56, 76, 0), fore_r=(46, 0, 0), hand_r=(-30, 0, 0), fingers_r=(-10, 0), arm_l=(30, 20, 0), fore_l=(60, 16, 0), jaw=(10, 0, 0), **fw); w1 = P(st, loc=(.35, -.55, .55), hips=(14, 28, -4), spine=(14, 18, 0), chest=(16, 44, 8), head=(-34, -46, -10), arm_r=(80, -26, 0), fore_r=(8, 8, 0), hand_r=(24, 0, 0), fingers_r=(30, 0), arm_l=(-34, 26, 0), fore_l=(30, 0, 0), jaw=(30, 0, 0), **fw)
    clip('swipe', 1.4, False)(keyed((0, st), (.34, w0, 'o'), (.42, w0, 's'), (.5, w1, 'i'), (.66, P(w1, chest=(18, 54, 8), arm_r=(56, -34, 0), jaw=(14, 0, 0)), 'o'), (1, st), lag={'fore': .02, 'hand': .04, 'head': .02}))
    # stomp: leg to the chest, wobble, everything into the floor, 1.2 s
    s0 = P(st, loc=(-.45, .05, -.15), hips=(-10, 0, 9), spine=(-6, 0, -6), chest=(-14, 0, -8), head=(6, 0, 0), arm_l=(50, 84, 0), arm_r=(50, 84, 0), fore_l=(50, 0, 0), fore_r=(50, 0, 0), jaw=(16, 0, 0), foot_l=ft(.15, .95, 18, 1.55), foot_r=ft(.02, -.05, yaw=24)); s1 = P(st, loc=(.10, -.75, .30), hips=(20, 0, -3), spine=(16, 0, 0), chest=(22, 0, 0), head=(-44, 0, 0), arm_l=(34, 30, 0), arm_r=(34, 30, 0), fore_l=(20, 0, 0), fore_r=(20, 0, 0), jaw=(34, 0, 0), foot_l=ft(.15, .95), foot_r=ft(.02, -.05, yaw=24))
    clip('stomp', 2.0, False)(keyed((0, st), (.12, P(st, loc=(-.3, -.3, 0)), 'o'), (.38, s0, 'o'), (.50, P(s0, loc=(-.45, .16, -.15), arm_l=(70, 90, 0), arm_r=(70, 90, 0))), (.6, s1, 'i'), (.70, P(s1, loc=(.05, -.45, .2)), 'o'), (1, st), lag={'arm': .015, 'fore': .03, 'hand': .05, 'head': .02}))
    # throw: scoops up guests, hurls them overhead, .8 s
    t0 = P(st, loc=(0, -.62, .0), hips=(46, 0, 0), spine=(22, 0, 0), chest=(18, 0, 0), neck=(-10, 0, 0), head=(-46, 0, 0), arm_l=(66, 14, 0), arm_r=(66, 14, 0), fore_l=(44, 10, 0), fore_r=(44, 10, 0), fingers_l=(50, 0), fingers_r=(50, 0), **fw); t1 = P(st, loc=(0, -.10, -.35), hips=(-14, 0, 0), spine=(-14, 0, 0), chest=(-22, 0, 0), head=(-4, 0, 0), jaw=(20, 0, 0), arm_l=(168, 16, 0), arm_r=(168, 16, 0), fore_l=(50, 0, 0), fore_r=(50, 0, 0), hand_l=(-24, 0, 0), hand_r=(-24, 0, 0), fingers_l=(50, 0), fingers_r=(50, 0), **fw); t2 = P(st, loc=(0, -.5, .5), hips=(20, 0, 0), spine=(18, 0, 0), chest=(22, 0, 0), head=(-46, 0, 0), jaw=(36, 0, 0), arm_l=(86, 10, 0), arm_r=(86, 10, 0), fore_l=(4, 0, 0), fore_r=(4, 0, 0), hand_l=(30, 0, 0), hand_r=(30, 0, 0), fingers_l=(-14, 0), fingers_r=(-14, 0), **fw)
    clip('throw', 1.5, False)(keyed((0, st), (.20, t0, 'o'), (.26, t0), (.42, t1, 'o'), (.533, t2, 'i'), (.68, P(t2, arm_l=(50, 14, 0), arm_r=(50, 14, 0), jaw=(16, 0, 0)), 'o'), (1, st), lag={'fore': .015, 'hand': .03}))
    c0 = P(st, loc=(0, -.5, -.1), hips=(12, 0, 0), spine=(14, 0, 0), chest=(18, 0, 0), head=(20, 0, 0), jaw=(-2, 0, 0), arm_l=(40, 10, 0), arm_r=(40, 10, 0), fore_l=(90, 30, 0), fore_r=(90, 30, 0), fingers_l=(70, 0), fingers_r=(70, 0)); c1 = P(st, loc=(0, -.05, .1), hips=(-10, 0, 0), spine=(-12, 0, 0), chest=(-24, 0, 0), neck=(-10, 0, 0), head=(-26, 0, 0), jaw=(46, 0, 0), arm_l=(20, 74, 0), arm_r=(20, 74, 0), fore_l=(40, 0, 0), fore_r=(40, 0, 0), hand_l=(-30, 0, 0), hand_r=(-30, 0, 0), fingers_l=(-16, 0), fingers_r=(-16, 0), rib_l=(0, 34, 0), rib_r=(0, 34, 0), ijaw=(40, 0, 0))
    sh = lambda a, s, **q_: P(a, head=(a['head'][0], 9 * s, 7 * s), jaw=(a['jaw'][0] - 6 * (s < 0), 5 * s, 0), **q_)
    clip('scream', 2.0, False)(keyed((0, st), (.34, c0, 'o'), (.45, c1, 'i'), *[(.45 + .06 * i, sh(c1, (-1) ** i)) for i in range(1, 7)], (1, st)))
    @clip('stun', 1.8, True)
    def stun(t):
        return life(Pose(P(st, loc=(0, -.80, 0), hips=(20, 0, 0), spine=(16, 0, 0), chest=(20, 0, 0), neck=(20, 0, 0), head=(16, 0, 0), jaw=(24, 0, 0), arm_l=(30, 10, 0), arm_r=(30, 10, 0), fore_l=(-10, 0, 0), fore_r=(-10, 0, 0), foot_l=ft(.35, .35, yaw=26), foot_r=ft(.35, -.3, yaw=30))).add(loc=(.26 * S(t), .05 * C(2 * t), .16 * C(t)), hips=(3 * C(t), 0, -6 * S(t)), spine=(5 * C(t), 0, 6 * S(t)), chest=(6 * C(t, -.1), 6 * S(t), 8 * S(t, -.1)), head=(12 * C(t, -.25), 18 * S(t, -.1), 22 * S(t, -.25)), jaw=(0, 0, 8 * S(t)), arm_l=(16 * C(t, -.2), 12 * S(t, -.2), 0), arm_r=(16 * C(t, -.25), -12 * S(t, -.2), 0)), t)
    # ---- on all fours
    cr = P(st, loc=(0, -.62, -1.35), hips=(56, 0, 0), spine=(8, 0, 0), chest=(4, 0, 0), neck=(-22, 0, 0), head=(-42, 0, 0), jaw=(12, 0, 0), foot_l=ft(.30, -1.25, yaw=22), foot_r=ft(.30, -1.55, yaw=24), hand_l=Hd('l', 1.75, .92, 1.75), hand_r=Hd('r', 1.75, .92, 1.45), fingers_l=(80, 0), fingers_r=(80, 0))
    @clip('crawl_idle', 1.8, True)
    def crawl_idle(t): br = S(2 * t); return life(Pose(cr).add(loc=(.14 * S(t), -.07 * br, 0), chest=(3 * br, -6 * S(t), 5 * S(t)), hips=(0, 4 * S(t), -4 * S(t)), neck=(3 * br, 8 * S(t, .1), 0), head=(3 * br, 14 * S(t, .1), 10 * S(t)), jaw=(10 + 9 * br, 0, 0)), t)
    def crawl_run(t, dist, low=0.):
        du = .38; s = dist * du; p = Pose(cr); a = S(t, .28)
        for n, ph in (('foot_l', 0.), ('foot_r', -.10)): x, y, z, a_, w = foot_cycle(t + ph, s, .85, du, 40, 6, .30, 20); p[n] = (x, y, z - 1.30, a_, w)
        for n, ph in (('l', .48), ('r', .38)): x, y, z, a_, w = foot_cycle(t + ph, s, 1.05, du, 0, 0, 0, 0); q_ = Hd(n, 1.70, .92 + y, 1.75 + z, 8 + 26 * sin(pi * min(1, y / 1.05))); p['hand_' + n] = q_
        return life(p.add(loc=(0, .10 + .34 * C(2 * t, -.62), .1 * a), hips=(-10 * a, 0, 4 * S(t)), spine=(12 * a, 0, 0), chest=(-8 * a, 6 * S(t), 5 * S(t)), neck=(10 * a + low, 0, 0), head=(-8 * a + low * .7, 8 * S(t), 7 * S(t)), jaw=(14 + 12 * S(2 * t), 0, 6 * S(t))), t, 1)
    clip('crawl', 1.0, True, 5.6)(lambda t: crawl_run(t, 5.6)); clip('crawl_charge', 18 / 30, True, 10.8)(lambda t: crawl_run(t, 10.8 * .62, 16.))
    D['crawl_charge'] = (D['crawl_charge'][0], 18 / 30, True, 10.8, 1.)
    @clip('charge_wind', .6, True)
    def cw(t):
        p = Pose(P(cr, loc=(0, -1.05, -1.75), hips=(50, 0, 0), chest=(14, 0, 0), neck=(-4, 0, 0), head=(-46, 0, 0), jaw=(26, 0, 0))); p['hand_r'] = Hd('r', 1.75, .92 + .55 * max(0, S(t, .5)), 1.60 + .55 * C(t), 8); return life(p.add(loc=(.05 * S(4 * t), 0, 0), hips=(0, 0, 4 * S(2 * t)), head=(3 * S(4 * t), 0, 6 * S(2 * t)), chest=(0, 0, 3 * S(2 * t))), t)
    ca = P(cr, loc=(-.2, -.40, -1.6), hips=(40, -14, 0), chest=(-6, -26, -8), neck=(-14, 10, 0), head=(-36, 34, 0), hand_r=Hd('r', 3.1, 3.3, 1.3, 60, 40), fingers_r=(-10, 0)); cb = P(cr, loc=(.3, -.80, -.95), hips=(60, 14, 0), chest=(6, 26, 6), neck=(-20, -10, 0), head=(-40, -20, 0), jaw=(34, 0, 0), hand_r=Hd('r', -.75, 1.35, 3.1, 80, -50), fingers_r=(30, 0))
    clip('crawl_swipe', 1.0, False)(keyed((0, cr), (.28, ca, 'o'), (.45, cb, 'i'), (.62, P(cb, hand_r=Hd('r', -.6, .95, 2.5, 40, -40)), 'o'), (1, cr), lag={'head': .02}))
    cs = P(cr, loc=(0, -.35, -1.5), hips=(36, 0, 0), chest=(-12, 0, 0), neck=(-34, 0, 0), head=(-44, 0, 0), jaw=(48, 0, 0)); clip('crawl_scream', 2.0, False)(keyed((0, cr), (.32, P(cr, loc=(0, -1.0, -1.5), neck=(10, 0, 0), head=(-10, 0, 0), jaw=(0, 0, 0)), 'o'), (.45, cs, 'i'), *[(.45 + .06 * i, sh(cs, (-1) ** i)) for i in range(1, 7)], (1, cr)))
    sw = P(cr, loc=(0, -.9, -2.1), hips=(40, 0, 14), chest=(10, 0, 10), neck=(-30, 0, 0), head=(-60, 0, 30), jaw=(40, 0, 0), hand_l=Hd('l', 2.2, .92, 1.1), hand_r=Hd('r', 2.0, .92, .8)); clip('slamwall', 2.2, False)(keyed((0, cr), (.05, P(cr, loc=(0, -.5, -.9), head=(-20, 0, 0)), 'l'), (.14, sw, 'o'), (.30, P(sw, head=(-20, 24, -24), loc=(.2, -1.1, -2.1))), (.48, P(sw, head=(-10, -24, 24), loc=(-.2, -1.15, -2.1))), (.66, P(sw, head=(-24, 14, -14), loc=(.1, -1.1, -2.0))), (.80, P(cr, head=(-42, 26, 20))), (.86, P(cr, head=(-42, -26, -20))), (.92, P(cr, head=(-42, 18, 14))), (1, cr)))
    # ---- stage three: the owner of the chest is awake
    op = P(st, loc=(0, -.40, 0), hips=(-4, 0, 0), spine=(-8, 0, 0), chest=(-10, 0, 0), neck=(24, 0, 0), head=(22, 18, 26), jaw=(26, 0, 0), arm_l=(-16, 40, 0), arm_r=(-16, 40, 0), fore_l=(46, 0, 0), fore_r=(46, 0, 0), rib_l=(0, 22, 0), rib_r=(0, 22, 0), ijaw=(14, 0, 0), foot_l=ft(.30, .25, yaw=24), foot_r=ft(.30, -.2, yaw=26))
    @clip('idle3', 2.4, True)
    def idle3(t): br = S(2 * t); return life(Pose(op).add(loc=(.12 * S(t), -.06 * br, 0), chest=(3 * br, 5 * S(t), 3 * S(t)), neck=(5 * S(t), 6 * S(t), 0), head=(9 * S(t, .2), 0, 9 * S(t)), arm_l=(9 * S(t), 5 * br, 0), arm_r=(9 * S(t, .5), 5 * br, 0), fore_l=(14 * S(t, .2), 0, 0), fore_r=(14 * S(t, .7), 0, 0), fingers_l=(20 * br, 0), fingers_r=(20 * br, 0)), t)
    @clip('walk3', 1.1, True, 3.74)
    def walk3(t):                                       # dragged forward by his own chest
        du = .58; s = 3.74 * du; p = Pose(op); p.update(foot_l=foot_cycle(t, s, .55, du, 34, 12, .15, 14), foot_r=foot_cycle(t + .5, s, .40, du, 40, 6, .15, 24)); d = C(2 * t, -.1); sw_ = S(t, .1)
        return life(p.add(loc=(.24 * sw_, -.06 - .12 * d, .15), hips=(6, 9 * C(t), -6 * sw_), chest=(-6 + 5 * C(2 * t, -.2), -8 * C(t), 7 * sw_), neck=(8 * C(2 * t, -.3), 0, 10 * S(t, -.1)), head=(8 * C(2 * t, -.4), 0, 14 * S(t, -.2)), jaw=(6 * d, 0, 0), arm_l=(16 * -C(t, -.2), 6 * d, 0), arm_r=(16 * C(t, -.2), 6 * d, 0), fore_l=(16 * -C(t, -.35), 0, 0), fore_r=(16 * C(t, -.35), 0, 0), inner2=(-8, 0, 0)), t)
    wd = P(op, loc=(0, -.75, .1), hips=(-8, 0, 0), spine=(-10, 0, 0), chest=(-16, 0, 0), arm_l=(10, 78, 0), arm_r=(10, 78, 0), fore_l=(30, 0, 0), fore_r=(30, 0, 0), hand_l=(-30, 0, 0), hand_r=(-30, 0, 0), fingers_l=(-10, 0), fingers_r=(-10, 0), rib_l=(0, 58, 0), rib_r=(0, 58, 0), ijaw=(46, 0, 0), foot_l=ft(.55, .55, yaw=28), foot_r=ft(.55, -.45, yaw=30))
    clip('pull', 1.0, True)(lambda t: life(Pose(wd).add(loc=(.05 * S(6 * t), .06 * S(2 * t), 0), chest=(3 * S(2 * t), 2 * S(5 * t), 0), head=(10 * S(2 * t), 12 * S(3 * t), 8 * S(5 * t)), arm_l=(5 * S(4 * t), 5 * S(3 * t), 0), arm_r=(5 * S(4 * t, .3), 5 * S(3 * t, .4), 0), inner2=(-10, 0, 0), tent_l=(0, -20, 0), tent_r=(0, -20, 0)), t, 2))
    bm = P(op, loc=(0, -1.15, .25), hips=(16, 0, 0), spine=(4, 0, 0), chest=(6, 0, 0), neck=(-10, 0, 0), head=(-26, 0, 20), jaw=(40, 0, 0), arm_l=(30, 58, 0), arm_r=(30, 58, 0), fore_l=(-6, 0, 0), fore_r=(-6, 0, 0), rib_l=(0, 66, 0), rib_r=(0, 66, 0), ijaw=(40, 0, 0), tent_l=(24, 24, 0), tent_r=(24, 24, 0), foot_l=ft(.60, .75, yaw=30), foot_r=ft(.60, -.60, yaw=34))
    clip('sweep', .8, True)(lambda t: life(Pose(bm).add(loc=(.04 * S(8 * t), .03 * S(6 * t), -.05), chest=(0, 5 * S(t), 2 * S(7 * t)), head=(4 * S(6 * t), 10 * S(t), 6 * S(7 * t)), arm_l=(3 * S(7 * t), 0, 0), arm_r=(3 * S(6 * t), 0, 0)), t, 1))
    r0 = P(op, loc=(0, -.10, -.15), hips=(-14, 0, 0), spine=(-14, 0, 0), chest=(-26, 0, 0), neck=(-10, 0, 0), head=(-10, 0, 10), arm_l=(170, 20, 0), arm_r=(170, 20, 0), fore_l=(24, 0, 0), fore_r=(24, 0, 0), rib_l=(0, 60, 0), rib_r=(0, 60, 0), ijaw=(44, 0, 0), jaw=(44, 0, 0), tent_l=(-60, 0, 0), tent_r=(-60, 0, 0)); r1 = P(r0, chest=(-20, 0, 6), arm_l=(150, 34, 0), arm_r=(178, 14, 0))
    clip('rain', 1.6, False)(keyed((0, op), (.16, P(op, loc=(0, -.8, 0), chest=(14, 0, 0), arm_l=(20, 20, 0), arm_r=(20, 20, 0), rib_l=(0, -10, 0), rib_r=(0, -10, 0)), 'o'), (.312, r0, 'i'), (.45, r1), (.58, r0), (.70, r1), (1, op), lag={'fore': .02, 'tent': .03}))
    clip('rage', 1.8, False)(keyed((0, op), (.20, P(bm, rib_l=(0, -16, 0), rib_r=(0, -16, 0), chest=(24, 0, 0)), 'o'), (.32, P(r0, arm_l=(60, 96, 0), arm_r=(60, 96, 0)), 'b'), *[(.32 + .07 * i, P(r0, arm_l=(60 + 14 * (-1) ** i, 96, 0), arm_r=(60 - 14 * (-1) ** i, 96, 0), chest=(-26, 10 * (-1) ** i, 6 * (-1) ** i), head=(-10, 24 * (-1) ** i, 0))) for i in range(1, 7)], (1, op)))
    ht = P(st, loc=(0, -.16, -.2), chest=(-4, 8, 4), head=(-26, 14, 12), jaw=(20, 0, 0)); clip('hit', .4, False)(keyed((0, st), (.25, ht, 'o'), (1, st)))
    # ---- arrivals and changes
    dn = P(st, root=(0, -8.2, 0), arm_l=(172, 16, 0), arm_r=(172, 16, 0), fore_l=(6, 0, 0), fore_r=(6, 0, 0), hand_l=(-10, 0, 0), hand_r=(-10, 0, 0), foot_l=(0, 12, 0), foot_r=(0, 12, 0), thigh_l=(4, 4, 0), thigh_r=(4, 4, 0), shin_l=(8,), shin_r=(8,), head=(-10, 0, 0)); gr = P(dn, root=(0, -5.3, 0), arm_l=(118, 40, 0), arm_r=(118, 40, 0), fore_l=(66, 0, 0), fore_r=(66, 0, 0), hand_l=(-60, 0, 0), hand_r=(-60, 0, 0), head=(-20, 0, 0), jaw=(10, 0, 0)); pu = P(dn, root=(0, -2.3, 0), arm_l=(14, 44, 0), arm_r=(14, 44, 0), fore_l=(20, 0, 0), fore_r=(20, 0, 0), hand_l=(-70, 0, 0), hand_r=(-70, 0, 0), hips=(20, 0, 0), chest=(20, 0, 0), head=(-34, 0, 0), jaw=(24, 0, 0), thigh_l=(90, 10, 0), thigh_r=(10, 6, 0), shin_l=(90,), shin_r=(20,)); st0 = P(st, foot_l=(0, 12, 0), foot_r=(0, 12, 0), thigh_l=(2, 4, 0), thigh_r=(-4, 4, 0), shin_l=(6,), shin_r=(6,))
    cq = P(st0, loc=(0, -1.0, .1), hips=(36, 0, 0), spine=(14, 0, 0), chest=(16, 0, 0), head=(-20, 0, 0), arm_l=(40, 20, 0), arm_r=(40, 20, 0), thigh_l=(76, 10, 0), thigh_r=(60, 10, 0), shin_l=(74,), shin_r=(66,)); c1f = P(c1, foot_l=(0, 12, 0), foot_r=(0, 12, 0), thigh_l=(-4, 6, 0), thigh_r=(-8, 6, 0), shin_l=(4,), shin_r=(4,))
    clip('rise', 4.5, False)(keyed((0, dn), (.12, dn), (.26, P(gr, root=(0, -6.2, 0), arm_l=(168, 20, 0), arm_r=(168, 20, 0), fore_l=(10, 0, 0), fore_r=(10, 0, 0)), 'o'), (.34, gr, 'i'), (.42, gr), (.56, pu, 's'), (.66, cq, 's'), (.76, st0, 'o'), (.80, P(st0, chest=(20, 0, 0), head=(14, 0, 0))), (.86, c1f, 'i'), (.90, sh(c1f, 1)), (.93, sh(c1f, -1)), (.96, sh(c1f, 1)), (1, st0), lag={'head': .01}))
    cv = [P(st, loc=(.2 * (-1) ** i, -.4, 0), chest=(14, 26 * (-1) ** i, 10 * (-1) ** i), head=(20 * (-1) ** i, -30 * (-1) ** i, 0), jaw=(30, 0, 0), arm_l=(60, 20, 0), arm_r=(60, 20, 0), fore_l=(100, 40, 0), fore_r=(100, 40, 0), fingers_l=(70, 0), fingers_r=(70, 0), foot_l=ft(.3, .2, yaw=20), foot_r=ft(.3, -.2, yaw=20)) for i in range(8)]
    FL = dict(foot_l=ft(.3, .2, yaw=20), foot_r=ft(.3, -.2, yaw=20)); rip = P(c1, **FL); preC = P(cr, hand_l=(6, 0, 0), hand_r=(8, 0, 0), arm_l=(92, 14, 0), arm_r=(92, 14, 0), fore_l=(20, 0, 0), fore_r=(20, 0, 0))
    clip('stage2', 6.0, False)(keyed((0, st), (.08, P(st, loc=(0, -1.0, 0), hips=(24, 0, 0), chest=(24, 0, 0), head=(30, 0, 0), **FL), 'o'), *[(.12 + .035 * i, c) for i, c in enumerate(cv)], (.42, P(cv[0], chest=(34, 0, 0), loc=(0, -.9, 0)), 's'), (.45, rip, 'i'), (.50, sh(rip, 1)), (.54, sh(rip, -1)), (.60, rip), (.72, preC, 'i'), (.75, P(preC, loc=(0, -.95, -1.35)), 'o'), (.80, cr), (.84, P(cs), 'o'), (.88, sh(cs, 1)), (.91, sh(cs, -1)), (.94, sh(cs, 1)), (1, cr)))
    hu = [P(st, loc=(.15 * (-1) ** i, -.7, 0), hips=(16, 0, 0), chest=(26, 12 * (-1) ** i, 8 * (-1) ** i), head=(30, 20 * (-1) ** i, 20 * (-1) ** i), jaw=(30, 0, 0), arm_l=(56, 0, 0), arm_r=(56, 0, 0), fore_l=(96, 60, 0), fore_r=(96, 60, 0), fingers_l=(40, 0), fingers_r=(40, 0), rib_l=(0, -20 + 14 * (i % 2), 0), rib_r=(0, -20 + 14 * (i % 2), 0), **FL) for i in range(6)]; bu = P(r0, arm_l=(30, 100, 0), arm_r=(30, 100, 0), **FL)
    clip('stage3', 6.0, False)(keyed((0, cr), (.10, P(cr, loc=(0, -.9, -1.35), head=(-10, 0, 20))), (.24, hu[0], 's'), *[(.28 + .05 * i, c) for i, c in enumerate(hu)], (.563, P(hu[1], loc=(0, -1.0, 0), chest=(36, 0, 0)), 's'), (.60, bu, 'i'), (.66, P(bu, chest=(-30, 8, 0))), (.72, P(bu, chest=(-24, -8, 0))), (.80, P(wd, **FL)), (.90, P(op, chest=(-14, 10, 0), head=(30, 0, 40))), (1, op), lag={'arm': .006, 'fore': .012, 'tent': .01}))
    # ---- death: down the drain with him
    Z_ = {'s:root': (1, 1, 1)}; d0 = P(op, **Z_, foot_l=(0, 20, 0), foot_r=(0, 20, 0), thigh_l=(6, 8, 0), thigh_r=(0, 8, 0), shin_l=(12,), shin_r=(12,)); d1 = P(d0, chest=(20, -20, 0), head=(20, 20, 20), arm_l=(60, 0, 0), arm_r=(60, 0, 0), fore_l=(90, 60, 0), fore_r=(90, 60, 0), rib_l=(0, -20, 0), rib_r=(0, -20, 0)); d2 = P(d0, loc=(0, -1.72, 0), hips=(6, 0, 0), chest=(-16, 0, 10), head=(-20, 0, 24), jaw=(40, 0, 0), arm_l=(20, 60, 0), arm_r=(20, 60, 0), thigh_l=(6, 12, 0), thigh_r=(2, 12, 0), shin_l=(92,), shin_r=(90,), foot_l=(56, 10, 0), foot_r=(56, 10, 0))
    up = P(d2, arm_l=(160, 30, 0), arm_r=(160, 30, 0), fore_l=(0, 0, 0), fore_r=(0, 0, 0), head=(-40, 0, 0), chest=(-10, 0, 0))
    def die(t):
        base = keyed((0, d0), (.08, d1, 'o'), (.14, P(d0, chest=(-24, 20, 0), head=(-20, -30, 0), jaw=(40, 0, 0)), 'o'), (.20, d1, 's'), (.32, d2, 'i'), (.36, P(d2, loc=(0, -1.55, 0)), 'o'), (.40, d2, 'i'), (.52, P(d2, head=(10, 30, 20))), (.62, up, 's'), (1, up))(t); q_ = max(0, (t - .54) / .46); e = q_ ** 2.0; Wd = 1 - .86 * ss(.1, 1, q_); base['root'] = (.5 * sin(9 * q_) * (1 - q_) * q_, -9.5 * e, .5 * cos(9 * q_) * (1 - q_) * q_); base['root_r'] = (0, 1260 * q_ ** 1.7, 0); base['s:root'] = (Wd, 1 + .25 * sin(pi * q_), Wd); return base
    clip('die', 5.0, False)(die)
    return D
def clips(b):
    d = {'tail_l': ((0, -1, 0), 1., 60, .86, 50), 'tail_r': ((0, -1, 0), 1., 60, .86, 50), 'tie': ((0, -1, -.2), .9, 60, .88, 40), 'hat': ((0, 1, 0), .6, 300, .74, 7)}; d['tie'] = ((0, -1, 0), *d['tie'][1:]); return A.bake_all(Rig(b, d), boss_clips(b))

# ================================================================ heart
_vs = np.random.default_rng(5).normal(size=(46, 3)); VEIN = _vs / np.linalg.norm(_vs, axis=1)[:, None] * [.55, .58, .45] + [0, 1.15, 0]
def heart(q):
    """Soul pump: a heart wired into the plumbing, standing in a drain."""
    class B_: pass
    b = B_(); b.B = {'root': ((0., 0., 0.), None), 'pump': ((0., 1.15, 0.), 'root'), 'lobe_l': ((.18, 1.25, 0.), 'pump'), 'lobe_r': ((-.18, 1.25, 0.), 'pump'), 'top': ((0., 1.75, 0.), 'pump')}; b.J = {n: V(p) for n, (p, _) in b.B.items()}; m = Model(q, 1.4); red = 'c9203c'
    def flesh(c):
        n = wave(c, 1.6, 2.); over(c, clamp(n) * .6, '7a1038'); mul(c, clamp(-n - .2), (1.3, 1.15, 1.1)); p = (c.P + .035 * np.sin(c.P[..., [1, 2, 0]] * 19)).reshape(-1, 3); d = np.sort(np.linalg.norm(p[:, None] - VEIN[None], axis=-1), axis=1); v = ((d[:, 1] - d[:, 0]) / 2).reshape(c.U.shape); g = smooth(.022, .010, v); mul(c, smooth(.07, .02, v) * .5, (.7, .45, .5)); over(c, g, 'ff8a2a'); c.G = g * .9
    def wt(p): a = float(smooth(-.22, .22, p[0])); t = float(smooth(1.45, 1.75, p[1])); return {'lobe_l': a * (1 - t), 'lobe_r': (1 - a) * (1 - t), 'top': t}
    m.loft([(.52, .05, .05, .02, -.10), (.66, .22, .20, .02, -.07), (.90, .42, .36, .02, -.03), (1.15, .56, .46, .02), (1.40, .60, .47, .01), (1.60, .50, .40, 0), (1.72, .30, .26, 0)], red, 20, 2, name='heart', bone=wt, paint=flesh, glow=.01, keep=True, cap=('soft', 'soft'), brushes=[(V(s * .36, 1.52, .10), .26, (s * .06, .10, .06)) for s in (1, -1)] + [(V(0, 1.62, .35), (.10, .30, .25), (0, -.06, -.12)), (V(0, 1.2, .52), (.05, .4, .2), (0, 0, -.06))])
    m.stitch((-.20, 1.42, .44), (.05, 1.05, .52), 6, 'heart', .05, '2a0a18', .012); m.patch('heart', (.27, 1.18, .42), (.4, 0, 1), .26, .24, 'f0c04a', roll=12, lift=.03, nu=4, nv=4, name='patch', bone='lobe_l', lod=1, paint=cloth(seam=False, dots=('d2553f', .05, .25), k=2.))
    for i, (x, z, c, r) in enumerate(((.20, .0, COPPER, .10), (-.18, .08, '8fa0ae', .115), (.02, -.16, COPPER, .09))): s = 1 if x > 0 else -1; pipe(m, [(x, 1.62, z), (x * 1.2, 1.88, z), (x * 1.7, 2.05, z * 1.5), (x * 2.6 + .05 * s, 2.03 - .04 * i, z * 2)], r, c, 'top', 'pipe', 10, 3, rings=(1,), keep=True)
    valve(m, (-.02, 1.90, .22), rot('x', -20), .15, 'top'); m.tube([V(-.02, 1.72, .10), V(-.02, 1.88, .20)], [.035, .035], BRASS, 7, 1, name='stem', bone='top', lod=1)
    g = V(.0, 1.30, .50); m.tube([V(-.40, 1.22, .34), V(-.44, 1.24, .42)], [.12, .115], 'f0e8d0', 12, 1, front=(0, 1, 0), name='gauge', bone='lobe_r', cap=('bevel', 'flat'), paint=lambda c: over(c, (c.V < .5) * 1., BRASS), lod=1, keep=True); m.box(V(-.435, 1.26, .428), (.016, .10, .012), 'e23a2e', rot('z', -40), .2, name='needle', bone='lobe_r', lod=0)
    # drain it stands in, hoses feeding it
    m.loft([(0, .98, .98, 0, 0, 2), (.07, .98, .98, 0, 0, 2), (.10, .92, .92, 0, 0, 2)], '9aa6b4', 24, 1, name='drain', bone='root', cap=('flat', [(0, .80), (-.03, .78), (-.03, .001)]), keep=True, crease=40, paint=lambda c: (metal(3.)(c), over(c, (np.hypot(c.X, c.Z) < .74) * (np.abs((np.arctan2(c.X, c.Z) * 8 / pi) % 1 - .5) < .26) * (np.hypot(c.X, c.Z) > .28) * (c.N[..., 1] > .5) * 1., '16202a')))
    for i in range(7):
        a = i * .9 + .3; r = .80; p = V(sin(a) * r, .05, cos(a) * r); w = .30 + .06 * (i % 3); q_ = V(sin(a) * w, .85 + .10 * (i % 3), cos(a) * w * .8)
        m.tube([p, p + V(sin(a) * .10, .28, cos(a) * .10), mix(p, q_, .55) + V(sin(a) * .16, -.02, cos(a) * .16), q_ + V(sin(a) * .06, 0, cos(a) * .06), q_ * V(.6, 1, .6)], [.075, .06, .055, .05, .045], ('6a1f48', '4fbf4a', '8a2a50', '3f9fd8')[i % 4], 8, 3, name='hose', bone=lambda p_: {'root': 1 - float(smooth(.45, .85, p_[1])), 'pump': float(smooth(.45, .85, p_[1]))}, keep=i % 2 == 0, lod=1, paint=lambda c: (mul(c, lines(c.L, .08, .02) * .6, (.62, .55, .65))))
    for i in range(3): R = rot('y', 40 + i * 120); o = R @ V(0, 0, .62); m.tube([V(o[0], .05, o[2]), V(o[0] * 1.02, .75, o[2] * 1.02), V(o[0] * .85, 1.02, o[2] * .85)], [.045, .04, .05], BRASS, 7, 1, name='stand', bone='root', paint=metal(3.), keep=True, lod=1)
    return m, b
def heart_clips(b):
    from mathutils import Quaternion
    D = {}
    def make(name, secs, loop, f):
        n = round(secs * 30) + 1; tr = {}
        for bn, (p, par) in b.B.items():
            r = V(p) - (V(b.B[par][0]) if par else 0); T = np.zeros((n, 3)); R = np.zeros((n, 4)); Sc = np.ones((n, 3))
            for i in range(n): t = (i / (n - 1)) % 1. if loop else i / (n - 1); dt, e, sc = f(bn, t); T[i] = r + V(*dt); x = Quaternion((0, 1, 0), radians(e[1])) @ Quaternion((1, 0, 0), radians(e[0])) @ Quaternion((0, 0, 1), radians(e[2])); R[i] = (x.x, x.y, x.z, x.w); Sc[i] = sc
            tr[bn] = (T, R, Sc)
        D[name] = tr; A.META[name] = dict(secs=round(secs, 4), loop=loop, metres=0.)
    bump = lambda t, c, w: exp(-((t - c) / w) ** 2)
    def beat(k):
        def f(n, t):
            a, c = bump(t, .17, .06), bump(t, .42, .07); z = (0, 0, 0)
            if n == 'lobe_l': s = 1 + .16 * k * a; return z, (0, 0, 4 * a * k), (s, s, s)
            if n == 'lobe_r': s = 1 + .16 * k * c; return z, (0, 0, -4 * c * k), (s, s, s)
            if n == 'pump': s = 1 + .07 * k * (a + c) - .03 * k; return (0, .03 * k * (a - c), 0), (3 * S(t), 5 * S(t), 5 * k * (a - c)), (s, 2 - s, s)
            if n == 'top': return z, (6 * k * (c - a), 0, 6 * S(t)), (1, 1 + .1 * k * a, 1)
            return z, z, (1, 1, 1)
        return f
    make('idle', 1.0, True, beat(1.)); make('pump', .6, True, beat(1.6))
    make('hit', .35, False, lambda n, t: ((0, 0, 0), ((14 * sin(pi * t) * cos(9 * t)) if n == 'pump' else 0, 0, 0), (1 + .18 * sin(pi * t),) * 3 if n[:4] == 'lobe' else (1, 1, 1)))
    make('spawn', 1.2, False, lambda n, t: ((0, -2.4 * (1 - EASEB(t)), 0) if n == 'root' else (0, 0, 0), (0, 200 * (1 - EASEB(t)), 0) if n == 'root' else (0, 0, 0), (1, 1, 1)))
    make('death', 1.2, False, lambda n, t: ((0, -.30 * ss(.5, 1, t), 0) if n == 'pump' else (0, 0, 0), (0, 0, 24 * ss(.5, 1, t)) if n == 'pump' else (0, 0, 0), ((1 + .7 * ss(0, .42, t) - 1.25 * ss(.44, .56, t),) * 3 if n[:4] == 'lobe' else (1, 1, 1))))
    return D
def EASEB(t): return A.EASE['b'](min(1, t))
