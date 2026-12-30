"""The player: a friendly survivor who dressed for a water park and an emergency at the same time. Model and clips."""
from chars_human import *
from chars_outfits import *
from chars_zombies import neck, pelvis
import chars_anim as A
from chars_anim import Pose, Rig, keyed, P, foot_cycle, S, C, ss, lerp

SPEC = dict(hs=1.04, hc=(0, 1.555, .055), hip=(.108, .79))
TORSO = [(.68, .13, .115, 0), (.79, .172, .145, .008), (.90, .186, .162, .020), (1.00, .184, .160, .018), (1.09, .188, .146, .008), (1.19, .206, .132, -.004), (1.25, .198, .114, -.008), (1.305, .140, .090, -.004), (1.345, .076, .072, .008)]
SKIN, W = 'ffc79c', 'ffffff'

def rubber(k=1.):
    def f(c): n = c.N[..., 1] * .6 + c.N[..., 2] * .5 + .2 * wave(c, k); mul(c, smooth(.72, .95, n) * .55, (1.35, 1.35, 1.3)); mul(c, smooth(-.1, -.7, n) * .6, (.72, .66, .8)); over(c, smooth(.16, .02, c.Y + .03 * wave(c, k)) * .35, '4b3a3c')
    return f

def player(q):
    b = Body(Spec(**SPEC)); m = Model(q); T = Torso(TORSO); h, k = H(b); n = b.s.neck; hy = b.s.hip[1]; sk, bl = SKIN, 'e0705a'; sp = skin(bl, 1., .35, veins=False)
    # an open, trusting face
    head(m, b, sk, '4f9be0', jaw_w=.90, brow='7a3f22', nose='bulb', teeth_up=(0, 0, 1.5, 0, .9), teeth_low=(0, 0, 0, 0, 0), eyes=(1.30, 1.22), lid=.0, blotch=bl, skull=(.98, 1.06, 1.0), underbite=-.018, ears=True, brow_tilt=-20, paint=lambda c: (sp(c), over(c, smooth(.055, .02, np.minimum(np.linalg.norm(c.P - h(.105, -.005, .125), axis=-1), np.linalg.norm(c.P - h(-.105, -.005, .125), axis=-1))) * .45, 'e8604e')),
         socket='eaa885', white='fffdf4', pupil=.62, glow=0, brow_w=1.05, look=(.05, .10, 1), tint=0, tongue=None)
    for i in range(9): m.dot(h((-1) ** i * (.05 + .016 * (i % 4)), -.004 + .010 * (i % 3), .16), .0042, 'b8623e', 'head_skull', .8)
    m.patch('head_skull', h(-.118, .005, .115), (-.7, 0, 1), .058, .024, 'f6dcae', roll=-24, lift=.004, nu=2, nv=1, name='plaster', bone='head', lod=0, paint=lambda c: over(c, (np.abs(c.U - .5) < .18) * .5, 'c99a6a'))
    # sideburns, fringe that escaped the cap
    for s in (1, -1): m.tube([h(s * .163, .085, .055), h(s * .172, .03, .045), h(s * .160, -.02, .055)], [(.026, .016), (.024, .015), (.004, .004)], '8a4826', 6, 1, front=(0, 0, 1), name='burn', bone='head', paint=hairpaint, lod=1)
    m.tube([h(.0, .115, .150), h(.05, .118, .176), h(.085, .088, .178)], [(.03, .014), (.024, .012), (.003, .003)], '8a4826', 6, 2, name='fringe', bone='head', paint=hairpaint, lod=1)
    shower_cap(m, b, '46c8e0', .030)
    # snorkel set: goggles up on the cap, tube at the ear
    for s in (1, -1):
        e = h(s * .072, .150, .172); R = rot('x', -28) @ rot('y', s * 16); z = R @ V(0, 0, 1)
        m.tube([e - z * .014, e + z * .030], [(.060 * k, .050 * k), (.057 * k, .047 * k)], 'ff7a1a', 12, 1, front=R @ V(0, 1, 0), cap=(None, [(.0, .82), (-.12, .78), (-.12, .001)]), name='gog', bone='hat', keep=True, paint=rubber()); m.ball(e + z * .020, (.047 * k, .040 * k, .010), '9feaff', 10, 4, R=R, name='glass', bone='hat', glow=.12, res=1.4, paint=lambda c: over(c, lines(c.X * .8 + c.Y, .05, .012) * .9, 'ffffff'), lod=1)
    m.tube([h(-.03, .168, .195), h(0, .175, .20), h(.03, .168, .195)], [.011] * 3, 'ff7a1a', 5, 1, name='bridge', bone='hat', lod=1); m.tube([h(sin(a) * .206, .150 - .03 * (1 - cos(a)) / 2 * 1, cos(a) * .197 - .024) for a in np.linspace(.62, 2 * pi - .62, 11)], [(.016, .006)] * 11, '3a2a4a', 4, 1, front=(0, 1, 0), name='strap', bone='hat', lod=1)
    s_ = [h(.10, -.055, .175), h(.165, -.045, .13), h(.215, .01, .06), h(.228, .12, .02), h(.226, .27, .0), h(.216, .40, -.015)]
    m.tube(s_, [.015, .017, .018, .018, .018, .019], 'ffd21f', 8, 2, name='snorkel', bone='head', paint=lambda c: (rubber()(c), over(c, (c.V > .84) * 1., 'ff4a2a')), keep=True, cap=('round', [(0, .7), (-.6, .65), (-.6, .001)])); m.ball(s_[0], (.024, .016, .02), '2f3550', 7, 5, name='mouthpiece', bone='head', lod=0)
    neck(m, b, sk, bl); m.parts[-1].tint = 0
    # shirt in the player's colour, printed with pale palm leaves
    def print_(c): x, y = c.A / .15 + .5 * (np.floor(c.L / .13) % 2), c.L / .13; u, v = x % 1 - .5, y % 1 - .5; a = np.arctan2(v, u) + cells(x, y) * 6; r = np.hypot(u, v); c.C *= .80; over(c, (r < .16 + .22 * np.abs(np.cos(a * 2.5))) * .75, 'ffffff'); cloth(hem=-1, dirt=.15)(c)
    m.loft(T.rings(.80, n[0] - .012, .006, 9, flare=.018), W, 18, 1, name='shirt', tint='a', bone=b.coat, paint=print_, cap=([(0, .93), (-.03, .9), (-.03, .001)], 'soft'), keep=True)
    for s in (1, -1): m.tube([V(0, n[0] + .012, n[1] - .072), V(s * .075, n[0] + .014, n[1] - .02), V(s * .072, n[0] - .010, n[1] + .058), V(s * .040, n[0] - .072, n[1] + .098)], [(.022, .008), (.028, .009), (.034, .010), (.012, .006)], W, 5, 1, front=(s, 0, .3), name='collar', tint='a', paint=cloth(dirt=0), bone=b.torso, lod=1)
    m.patch('shirt', T.front(1.262), (0, .25, 1), .07, .09, sk, lift=.005, nu=2, nv=2, shape=lambda u, v: (u * (.5 + .5 * v), v), name='chestv', paint=sp, bone=b.torso, lod=0)
    # hi-vis vest, one reflective strip peeling off
    y0, y1 = hy + .175, n[0] - .02; refl = lambda q: (np.abs(q.Y - mix(y0, y1, .20)) < .019) | (np.abs(np.abs(q.X) - .112) < .016)
    m.shell([(y, *(x + .020 for x in T.at(y)[:2]), T.at(y)[2], 0, 2.3) for y in np.linspace(y0, y1, 6)], 'd9f21c', n=16, gap=lambda t: .36 + .30 * t, thick=.012, name='vest', bone=b.torso, keep=True, paint=lambda q: (cloth(dirt=.1)(q), over(q, refl(q) * 1., 'ffffff'), setattr(q, 'G', refl(q) * .25)))
    m.tube([T.front(y0 + .078, .10, .024), T.front(y0 + .06, .12, .05), T.front(y0 + .005, .125, .055)], [(.018, .003)] * 3, 'eef6d8', 4, 1, front=(0, 0, 1), name='peel', bone=b.torso, lod=0, glow=.15)
    m.patch('vest', T.front(1.165, .118, .02), (.5, 0, 1), .072, .062, 'fff6e0', lift=.006, nu=2, nv=2, name='badge', bone=b.torso, lod=1, res=2.2, paint=lambda q: (over(q, (q.V > .70) * 1., 'e83a3a'), over(q, (np.hypot((q.U - .32) * 1.2, q.V - .40) < .20) * 1., 'f2b48a'), over(q, ((q.U > .60) & (lines(q.V, .2, .05) > .4) & (q.V < .62)) * .9, '3a3550')))
    pelvis(m, b, T, '4a5fc8', hy - .11, hy + .06, grow=.010, tint=0)
    # shorts with a towel pattern, wellies, knee pads
    for s, t in SIDES:
        leg(m, b, t, '4a5fc8', sk, to=.42, r=(.104, .106, .108, .07), blotch=bl, tint=0, paint=cloth(hem=1, stripe=('fff0d0', .075, .010)), skin_r=(.050, .042))
        A_ = b.J['foot_' + t]; x, z = A_[0], A_[2]; yl = 'ffd021'
        with m.on(tag='welly_', bone='foot_' + t):
            m.loft([(.0, .060, .134, z + .048, x, 2.5), (.028, .063, .138, z + .049, x, 2.5)], '4a2c3a', 14, 1, cap=('flat', 'flat'), name='sole', crease=40)
            m.loft([(y, w, d, z + dz, x, 2.3) for y, w, d, dz in ((.026, .056, .130, .048), (.055, .061, .130, .046), (.085, .056, .108, .030), (.112, .052, .072, .006), (.17, .055, .064, .0), (.28, .064, .072, .004), (.335, .070, .078, .006))], yl, 14, 2, name='upper', paint=lambda c: (rubber()(c), over(c, (c.V > .90) * 1., 'ff5a2a')), bone=lambda p, f=b.leg[t], a='foot_' + t: f(p) if p[1] > .12 else {a: 1.}, cap=('flat', [(0, .86), (-.3, .80), (-.31, .001)]), keep=True, brushes=[(V(x, .08, z + .14), .05, (0, .022, .006))])
        K_ = b.J['shin_' + t]; m.ball(K_ + V(0, .005, .030), (.056, .062, .040), '35c0a0', 10, 5, axis='z', part=(-5, 90), name='kneepad', bone=b.leg[t], paint=lambda c, K_=K_: (rubber()(c), mul(c, smooth(.010, .004, np.abs(c.Y - K_[1])) * .7, (.6, .55, .7))), lod=1)
    # arms: short sleeves, dish gloves far too big
    for s, t in SIDES:
        arm(m, b, t, W, None, sleeve_to=.36, r=(.068, .078, .062, .05), tint='a', paint=print_, cuff=(W, 'a')); E, Wr = b.J['fore_' + t], b.J['hand_' + t]; AA = b.J['arm_' + t]
        m.tube([mix(AA, E, .55), mix(AA, E, .8), E, mix(E, Wr, .25), mix(E, Wr, .6)], [.046, .046, .046, .049, .044], sk, 9, 2, name='arm_' + t, paint=sp, bone=b.arm[t], cap=(None, 'soft'), front=(0, 0, 1), keep=True)
        m.tube([mix(E, Wr, .34), mix(E, Wr, .40), mix(E, Wr, .7), Wr + (Wr - E) * .02], [.066, .061, .050, .045], 'ff5fa2', 10, 2, name='glove_' + t, paint=rubber(), bone=b.arm[t], cap=([(0, .85), (-.2, .001)], None), front=(0, 0, 1), keep=True)
        hand(m, b, t, 'ff5fa2', tint=0, size=1.24, blotch='c83a80', paint=rubber(), nails='ff5fa2')
    m.ball(mix(b.J['fore_l'], b.J['hand_l'], .72) + V(.046, 0, .02), (.012, .026, .026), '2b3048', 8, 4, name='watch', bone='fore_l', lod=0, paint=lambda c: over(c, smooth(.3, .6, c.N[..., 0]), '7dffb0'))
    # the ring: player colour with white belts, wearing it since day one
    y, R = hy + .085, .082; w, d, z = T.at(y); w += .005; N = 20; f = lambda a: V(sin(a + pi) * (w + R * .72), y + .010 * sin(a * 2 + 1), z + cos(a + pi) * (d + R * .72))
    m.tube([f(a) for a in np.linspace(0, 2 * pi, N + 1 if q == 0 else 13 if q == 1 else 9)], [R] * (N + 1 if q == 0 else 13 if q == 1 else 9), W, 9, 1, cap=(None, None), front=(0, 1, 0), name='ring', shade=.45, tint='a', bone=b.torso, keep=True, brush=.5, lo=6, lo2=4, paint=lambda c: (mul(c, smooth(.965, .995, np.cos(c.U * 2 * pi - 1.)) * .9, (1.3, 1.3, 1.3)), mul(c, smooth(.008, .002, np.abs(c.U - .5) * c.part.w), (.6, .55, .65))))
    for a in (.78, 2.35, 3.93, 5.5): m.tube([f(a + e) for e in (-.17, 0, .17)], [R * 1.035] * 3, 'fff8ea', 9, 1, cap=('flat', 'flat'), front=(0, 1, 0), name='belt', shade=.45, bone=b.torso, keep=True, brush=.5, lo=6, lo2=4, paint=lambda c: mul(c, smooth(.965, .995, np.cos(c.U * 2 * pi - 1.)) * .9, (1.2, 1.2, 1.2)))
    o = f(pi) + V(0, .055, R * .3)                                  # duck head at the front: the honk
    m.tube([o + V(0, -.02, -.02), o + V(0, .03, .012), o + V(0, .065, .025)], [.042, .032, .030], 'ffd23a', 9, 1, name='duckneck', bone='tie', lod=1); m.ball(o + V(0, .098, .038), .053, 'ffd23a', 11, 7, name='duck', bone='tie', keep=True, paint=rubber()); m.ball(o + V(0, .085, .090), (.034, .012, .028), 'ff6a1f', 9, 4, name='beak', bone='tie', lod=1)
    for s in (1, -1): m.ball(o + V(s * .026, .114, .080), .011, '1a1020', 6, 4, name='deye', bone='tie', lod=0)
    # rucksack: roll, plunger, towel
    B_ = V(0, 1.12, -.215); m.box(B_, (.27, .31, .15), '8a5a3a', bev=.30, taper=.86, name='sack', bone='chest', paint=cloth(hem=1, dirt=.1), keep=True, crease=60); m.box(B_ + V(0, -.05, -.088), (.17, .13, .05), 'a8703f', bev=.35, name='pocket', bone='chest', paint=cloth(dirt=0), lod=1, crease=60)
    m.box(B_ + V(0, .135, -.005), (.27, .06, .175), '6b4028', bev=.35, name='flap', bone='chest', paint=leather(), lod=1, crease=60); m.tube([B_ + V(-.17, .205, 0), B_ + V(.17, .205, 0)], [.055, .055], 'fff0d0', 11, 1, name='towel', bone='chest', paint=lambda c: (over(c, lines(c.L, .085, .02) * 1., 'ff6a5a'), mul(c, lines(c.L, .02, .004) * .3, (.8, .75, .8))), cap=('flat', 'flat'), keep=True)
    m.tube([B_ + V(.155, -.14, -.02), B_ + V(.160, .30, -.03)], [.011, .011], 'd9a05a', 6, 1, name='stick', bone='chest', keep=True, lod=1); m.tube([B_ + V(.160, .29, -.03), B_ + V(.161, .315, -.03), B_ + V(.162, .36, -.03), B_ + V(.162, .378, -.03)], [.020, .046, .056, .060], 'e0402e', 10, 1, name='plunger', bone='chest', paint=rubber(), cap=('soft', [(0, .8), (-.3, .001)]), keep=True)
    for s in (1, -1): m.tube([V(s * .10, 1.02, -.15), V(s * .125, 1.20, -.150), V(s * .115, 1.315, -.05), V(s * .118, 1.27, .105), V(s * .13, 1.12, .150), V(s * .15, 1.02, .10)], [(.018, .008)] * 6, '6b4028', 4, 2, front=(0, .5, -1), name='sackstrap', bone=b.torso, lod=1, paint=leather())
    return m, b

# ================================================================ clips
def player_clips(b):
    D = {}; J = b.J; k = 1.
    def clip(name, secs, loop, metres=0., sim=1.):
        def deco(f): D[name] = (f, secs, loop, metres, sim); return f
        return deco
    def hd(t, x, y, z, pitch=90, yaw=0, roll=0): r = J['hand_' + t]; return (x - abs(r[0]), y - r[1], z - r[2], pitch, yaw, roll)          # absolute wrist position, x outwards
    def hold(x=.09, y=1.09, z=.29, lx=.0, ly=1.06, lz=.475, pitch=90, yaw=0, roll=0, lroll=-50): return dict(hand_r=hd('r', x, y, z, pitch, -yaw, roll), hand_l=hd('l', lx, ly, lz, pitch - 6, yaw + 10, lroll), fingers_r=(48, 0), fingers_l=(38, 0))
    F = lambda x=.02, z=0., p=0, y=0., yaw=12: (x, y, z, p, yaw)
    st = dict(loc=(0, -.035, 0), hips=(2, -8, 0), spine=(3, -6, 0), chest=(4, -14, 0), neck=(2, 10, 0), head=(-6, 18, 0), jaw=(0, 0, 0), shoulder_l=(0, 0, 0), shoulder_r=(0, 0, 0), foot_l=F(.03, .07), foot_r=F(.03, -.07, yaw=22), **hold(y=1.02, ly=.985, z=.27, lz=.45, pitch=76))
    ready = P(st, loc=(0, -.055, 0), hips=(3, -12, 0), spine=(4, -8, 0), chest=(7, -16, 0), neck=(4, 14, 0), head=(-10, 22, 5), **hold(y=1.215, ly=1.175, z=.30, lz=.475, x=.085))
    def sway(p, x=0., y=0., z=0.):
        for h in ('hand_l', 'hand_r'): v = list(p[h]); s = 1 if h[-1] == 'l' else -1; v[0] += x * s; v[1] += y; v[2] += z; p[h] = tuple(v)
        return p
    @clip('idle', 2.6, True)
    def idle(t):
        b_ = S(t); lk = ss(.30, .38, t) - ss(.52, .60, t) - ss(.62, .68, t) + ss(.86, .94, t)        # looks left, looks right, saw nothing
        return sway(Pose(st).add(loc=(.012 * S(t), -.006 * b_, 0), chest=(1.6 * b_, 0, 0), spine=(1., 0, -1.2 * S(t)), hips=(0, 0, 1.5 * S(t)), neck=(0, 12 * lk, 0), head=(-1.5 * b_, 22 * lk, 7 * lk), jaw=(3 + 3 * abs(lk), 0, 0)), .010 * S(t), .006 * S(t, -.1), 0)
    @clip('aim_idle', 2., True)
    def aim(t): return sway(Pose(ready).add(loc=(.004 * S(t), -.004 * S(2 * t), 0), chest=(1. * S(2 * t), 0, 0), head=(0, 0, 1.5 * S(t))), .003 * S(t), .004 * S(2 * t, -.1), 0)
    def move(t, base, stride, du, lift, toe, heel, dirx=0, rev=False, bob=.028, lean=0., yaw=6):
        u = (1 - t) if rev else t; p = Pose(base)
        for n, ph in (('foot_l', 0), ('foot_r', .5)):
            x, y, z, a, w = foot_cycle(u + ph, stride * du, lift, du, toe, heel, 0., yaw)
            m_ = 1 if n[-1] == 'l' else -1; p[n] = (dirx * z * m_ + .015, y, .05 * m_, a * .35, w) if dirx else (.0, y, z, a, w)
        return p
    @clip('walk', 22 / 30, True, 1.613)
    def walk(t):
        # bouncy tiptoe confidence
        p = move(t, st, 1.613, .56, .09, 30, 24); d = C(2 * t, -.12)
        return sway(p.add(loc=(.018 * S(t, .1), -.012 - .024 * d, .01), hips=(3, 10 * C(t), -4 * S(t, .1)), spine=(2, -5 * C(t), 2 * S(t)), chest=(2 + 2 * d, -9 * C(t, -.05), 3 * S(t, .1)), neck=(2 * C(2 * t, -.2), 4 * C(t), 0), head=(3 * C(2 * t, -.3), 5 * C(t), 5 * S(t)), jaw=(4 + 3 * d, 0, 0), shoulder_l=(0, 0, 3 * d), shoulder_r=(0, 0, 3 * d)), .018 * S(t, .05), -.016 * C(2 * t, -.25), .012 * C(t))
    @clip('run', 16 / 30, True, 3.2)
    def run(t):
        p = move(t, st, 3.2, .30, .24, 46, 16)
        for n, ph in (('foot_l', 0), ('foot_r', .5)):
            u = ((t + ph) % 1 - .30) / .70
            if u > 0: x, y, z, a, w = p[n]; p[n] = (x, y + .10 * sin(pi * min(1, u * 1.7)) ** 2, z - .14 * sin(pi * min(1, u * 1.9)), a - 32 * sin(pi * min(1, u * 1.7)), w)
        up = C(2 * t, -.41); p.update(hold(x=.15, y=1.10, z=.25, lx=-.01, ly=1.02, lz=.42, pitch=66, yaw=34))
        return sway(p.add(loc=(.02 * S(t, .1), -.03 + .05 * up, .02), hips=(12, 16 * C(t) + 4, -4 * S(t, .1)), spine=(8, -6 * C(t), 2 * S(t)), chest=(6 - 4 * up, -22 * C(t, -.03), 4 * S(t, .1)), neck=(-6, 6 * C(t), 0), head=(-14 + 6 * C(2 * t, -.05), 8 * C(t), 7 * S(t, -.08)), jaw=(12 + 7 * C(2 * t), 0, 5 * S(t))), .055 * S(t, .22), .022 * C(2 * t, -.2), .05 * C(t))
    def strafe(sg):
        def f(t):
            p = move(t, st, 1.3, .58, .075, 0, 0, dirx=sg, yaw=10); d = C(2 * t, -.12); return sway(p.add(loc=(sg * .02, -.03 - .02 * d, 0), hips=(2, 0, -5 * sg + 3 * S(t)), spine=(0, 0, 3 * sg), chest=(2 * d, 4 * S(t), 4 * sg), head=(2 * d, 6 * sg, -5 * sg + 4 * S(t))), .012 * S(t), -.014 * C(2 * t, -.25), 0)
        return f
    clip('strafe_l', .6, True, 1.3)(strafe(1)); clip('strafe_r', .6, True, 1.3)(strafe(-1))
    @clip('back', .7, True, 1.25)
    def back(t):
        p = move(t, st, 1.25, .58, .10, 26, 6, rev=True); d = C(2 * t, .12); return sway(p.add(loc=(.016 * S(t), -.03 - .02 * d, -.02), hips=(-6, 6 * C(t), 3 * S(t)), spine=(-4, 0, 0), chest=(-4 + 2 * d, -6 * C(t), 0), head=(2, 10 * S(t), 4 * S(t)), jaw=(8, 0, 0)), .012 * S(t), -.012 * C(2 * t, .2), 0)
    fk = dict(foot_l=(0, 10, 0), foot_r=(0, 12, 0), thigh_l=(6, 4), thigh_r=(-4, 4), shin_l=(8,), shin_r=(8,), root=(0, 0, 0), root_r=(0, 0, 0)); go = P(st, **fk)
    j0 = P(go, loc=(0, -.16, 0), hips=(14, -8, 0), chest=(14, -14, 0), thigh_l=(52, 6), thigh_r=(44, 6), shin_l=(66,), shin_r=(62,), foot_l=(-2, 10, 0), foot_r=(4, 12, 0)); j1 = P(go, loc=(0, .03, 0), hips=(-4, -8, 0), chest=(-6, -14, 0), head=(-14, 18, 0), jaw=(18, 0, 0), thigh_l=(60, 8), thigh_r=(-10, 6), shin_l=(74,), shin_r=(50,), foot_l=(30, 10, 0), foot_r=(44, 12, 0), **hold(y=1.16, ly=1.14)); j2 = P(j1, thigh_l=(38, 12), thigh_r=(20, 12), shin_l=(50,), shin_r=(56,), jaw=(24, 0, 0))
    clip('jump', .5, False)(keyed((0, go), (.16, j0, 'o'), (.42, j1, 'o'), (1, j2), lag={'head': .03}))
    @clip('fall', .7, True)
    def fall(t): return sway(P(j2, thigh_l=(30 + 22 * S(t), 14, 0), thigh_r=(30 - 22 * S(t), 14, 0), shin_l=(50 - 18 * C(t),), shin_r=(50 + 18 * C(t),), chest=(-6, -14 + 4 * S(t), 4 * S(t)), head=(-4 + 4 * S(2 * t), 18, 6 * S(t)), jaw=(26, 0, 0), **hold(y=1.20, ly=1.17)), .02 * S(t), .02 * S(2 * t), 0)
    @clip('slide', .6, True)
    def slide(t):                                                    # on the ring, naturally
        return sway(P(go, loc=(0, -.54, .0), hips=(-38, -8, 3 * S(2 * t)), spine=(8, 0, 0), chest=(16, -14, 2 * S(2 * t, .2)), neck=(12, 8, 0), head=(4, 18, 5 * S(2 * t)), jaw=(24 + 6 * S(4 * t), 0, 0), thigh_l=(52, 8, 0), thigh_r=(74, 14, 0), shin_l=(8,), shin_r=(52,), foot_l=(-24 + 6 * S(4 * t), 10, 0), foot_r=(-10, 16, 0), **hold(y=.72, ly=.70, z=.16, lz=.33)), 0, .008 * S(4 * t), 0)
    rc = P(ready, chest=(1, -16, 0), spine=(1, -8, 0), head=(-6, 22, 7), shoulder_r=(0, 0, 6), loc=(0, -.05, -.02), **hold(y=1.245, ly=1.20, z=.235, lz=.41, x=.085, pitch=101)); clip('fire', .24, False)(keyed((0, ready), (.16, rc, 'o'), (1, ready), lag={'head': .05}))
    # reload, 2 s: magazine out, wrong way round, right way round, slap
    til = hold(x=.13, y=1.08, z=.27, pitch=101, yaw=12, roll=24); rl = P(ready, head=(4, 8, 8), neck=(6, 4, 0), jaw=(3, 0, 0), **til); L = lambda *a, **q_: P(rl, hand_l=hd('l', *a), fingers_l=(40, 0), **q_)
    clip('reload', 2.0, False)(keyed((0, ready), (.12, L(.02, 1.02, .34, 80, 10, -30), 'o'), (.22, L(.07, .90, .28, 50, 0, 0), 'i'), (.34, L(.24, .86, .10, 10, 0, 0)), (.48, L(.10, 1.12, .32, 130, 0, 90), 'o'), (.56, L(.10, 1.13, .32, 130, 0, 90), 's'), (.64, L(.10, 1.12, .32, 100, 0, -90, head=(12, 6, -8)), 's'), (.74, L(.05, .96, .27, 100, 10, -20), 's'), (.80, L(.02, 1.06, .27, 90, 10, -20), 'i'), (.86, P(L(.02, 1.09, .28, 90, 10, -20), head=(4, 14, 4)), 'o'), (1, ready), lag={'head': .02}))
    one = {**ready, 'hand_l': hd('l', .16, 1.05, .30, 70, 0, 0), 'fingers_l': (40, 0)}
    fkr = lambda **q_: P({a: b_ for a, b_ in one.items() if a not in ('hand_r',)}, **q_); a0 = fkr(arm_r=(48, 6, 0), fore_r=(70, 14, 0), hand_r=(10, 0, 0))
    th0 = fkr(arm_r=(150, 40, 0), fore_r=(92, 0, 0), hand_r=(-20, 0, 0), fingers_r=(60, 0), chest=(-10, -44, 0), hips=(0, -22, 0), head=(-6, 50, 0), loc=(0, -.06, -.08), foot_l=F(.02, .16), foot_r=F(.03, -.14, yaw=40)); th1 = fkr(arm_r=(96, 0, 0), fore_r=(8, 0, 0), hand_r=(30, 0, 0), fingers_r=(-10, 0), chest=(16, 26, 0), hips=(8, 10, 0), head=(-12, -20, 0), jaw=(16, 0, 0), loc=(0, -.08, .10), foot_l=F(.02, .16), foot_r=F(.03, -.14, -30, yaw=20))
    clip('throw', .8, False)(keyed((0, a0), (.32, th0, 'o'), (.45, th1, 'i'), (.62, P(th1, arm_r=(40, -16, 0)), 'o'), (1, a0), lag={'fore': .025, 'hand': .05}))
    m0 = fkr(arm_r=(70, 80, 0), fore_r=(80, 0, 0), hand_r=(-10, 0, 0), chest=(-4, -46, 4), hips=(0, -20, 0), head=(-6, 52, 0), loc=(-.02, -.05, -.06), fingers_r=(64, 0), foot_l=F(.02, .14), foot_r=F(.03, -.12, yaw=30)); m1 = fkr(arm_r=(82, -30, 0), fore_r=(10, 20, 0), hand_r=(20, 0, 0), chest=(12, 40, -4), hips=(8, 18, 0), head=(-14, -34, -6), jaw=(20, 0, 0), loc=(.03, -.09, .14), fingers_r=(64, 0), foot_l=F(.02, .20), foot_r=F(.03, -.16, -30, yaw=20))
    clip('melee', .55, False)(keyed((0, a0), (.28, m0, 'o'), (.45, m1, 'i'), (.65, P(m1, arm_r=(56, -44, 0)), 'o'), (1, a0), lag={'fore': .02, 'hand': .05}))
    both = lambda base, **q_: P({a: b_ for a, b_ in base.items() if a not in ('hand_l', 'hand_r', 'fingers_l', 'fingers_r')}, **q_); nt = both(st, arm_l=(10, 8, 0), arm_r=(10, 8, 0), fore_l=(22, 8, 0), fore_r=(22, 8, 0), hand_l=(0, 0, 0), hand_r=(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(-2, 0, 0), foot_l=F(.03, .03), foot_r=F(.03, -.02, yaw=14)); ntg = P(nt, **fk)
    c0 = P(nt, arm_l=(60, 70, 0), arm_r=(60, 70, 0), fore_l=(100, 0, 0), fore_r=(100, 0, 0), hand_l=(-40, 0, 0), hand_r=(-40, 0, 0), fingers_l=(-14, 0), fingers_r=(-14, 0), chest=(-16, 0, 0), head=(-14, 0, 0), loc=(0, -.06, -.06)); c1 = P(nt, arm_l=(88, 6, 0), arm_r=(88, 6, 0), fore_l=(4, 0, 0), fore_r=(4, 0, 0), hand_l=(-70, 0, 0), hand_r=(-70, 0, 0), fingers_l=(-16, 0), fingers_r=(-16, 0), chest=(14, 0, 0), hips=(8, 0, 0), head=(-20, 0, 0), jaw=(26, 0, 0), loc=(0, -.09, .08), foot_l=F(.03, .16), foot_r=F(.03, -.14, -24, yaw=20))
    clip('cast', .9, False)(keyed((0, nt), (.34, c0, 'o'), (.45, c1, 'i'), (.70, c1), (1, nt), lag={'fore': .02, 'hand': .04}))
    # ---- on the floor: belly down, gun up, optimism intact
    pr = P(ntg, root=(0, .16, -.62), root_r=(84, 0, 0), loc=(0, 0, 0), hips=(-6, 0, 0), spine=(-14, 0, 0), chest=(-20, 0, 0), neck=(-22, 0, 0), head=(-34, 0, 0), jaw=(8, 0, 0), arm_l=(104, 24, 0), fore_l=(66, 40, 0), hand_l=(20, 0, 0), arm_r=(150, 6, 0), fore_r=(16, 0, 0), hand_r=(14, 0, 0), fingers_r=(50, 0), fingers_l=(30, 0), thigh_l=(-2, 10), thigh_r=(14, 18), shin_l=(6,), shin_r=(40,), foot_l=(56, 16, 0), foot_r=(50, 16, 0))
    clip('downed_idle', 2.0, True)(lambda t: Pose(pr).add(chest=(2.5 * S(2 * t), 0, 3 * S(t)), head=(3 * S(2 * t, -.1), 16 * S(t), 6 * S(t, .1)), jaw=(6 + 6 * S(2 * t), 0, 0), arm_r=(3 * S(2 * t, -.1), 3 * S(t), 0), shin_r=(12 * S(2 * t),)))
    clip('downed_crawl', 1.1, True, .75)(lambda t: Pose(pr).add(root=(.03 * S(t), .012 * C(2 * t), 0), hips=(0, 0, 10 * S(t)), chest=(0, 12 * S(t), -8 * S(t)), head=(0, -8 * S(t), 8 * S(t)), jaw=(8, 0, 0), arm_l=(34 * S(t), 0, 0), fore_l=(-30 * S(t) - 10, 0, 0), arm_r=(-14 + 26 * S(t, .5), 0, 0), fore_r=(24 - 24 * S(t, .5), 0, 0), thigh_l=(18 + 26 * S(t, .45), 8, 0), shin_l=(34 + 26 * S(t, .5),), thigh_r=(4 + 26 * S(t, -.05), 0, 0), shin_r=(26 * S(t, 0),)))
    kn = P(ntg, loc=(0, -.40, .0), hips=(20, 0, 0), spine=(14, 0, 0), chest=(16, 0, 0), neck=(10, 0, 0), head=(4, 0, 0), thigh_l=(98, 10), thigh_r=(18, 10), shin_l=(102,), shin_r=(108,), foot_l=(4, 10, 0), foot_r=(60, 10, 0), arm_l=(66, 4, 0), arm_r=(66, 4, 0), fore_l=(12, 14, 0), fore_r=(12, 14, 0), hand_l=(-50, 0, 0), hand_r=(-50, 0, 0))
    @clip('revive', .62, True)
    def revive(t): e = max(0., S(t)) ** .7; return Pose(kn).add(loc=(0, -.03 * e, .02 * e), chest=(12 * e, 0, 3 * S(t)), head=(-10 * e, 0, 8 * S(t)), jaw=(12 * (1 - e), 0, 0), arm_l=(-8 * e, 0, 0), arm_r=(-8 * e, 0, 0), shoulder_l=(0, 0, 8 * (1 - e)), shoulder_r=(0, 0, 8 * (1 - e)))
    @clip('sit', 2.4, True)
    def sit(t):                                                      # seat height .46 m, legs swing
        return P(ntg, loc=(0, -.265, -.04), hips=(-6, 0, 0), spine=(8, 0, 2 * S(t)), chest=(8 + 2 * S(2 * t), 0, 2 * S(t)), head=(-6 + 3 * S(2 * t), 14 * S(t), 9 * S(t, .1)), jaw=(4 + 4 * S(2 * t), 0, 0), thigh_l=(84, 9, 0), thigh_r=(84, 9, 0), shin_l=(62 + 24 * S(2 * t),), shin_r=(62 - 24 * S(2 * t),), foot_l=(10 * S(2 * t, -.1), 6, 0), foot_r=(-10 * S(2 * t, -.1), 6, 0), arm_l=(40, 8, 0), arm_r=(40, 8, 0), fore_l=(34, 16, 0), fore_r=(34, 16, 0), hand_l=(-10, 0, 0), hand_r=(-10, 0, 0), fingers_l=(10 + 10 * S(4 * t), 0), fingers_r=(10 + 10 * S(4 * t, .2), 0))
    @clip('dance1', 1.0, True)
    def dance1(t):                                                   # disco lawn sprinkler
        b_ = abs(C(2 * t)); p = Pose(P(nt, foot_l=(.05, 0, .02, -26 * max(0, S(t)), 20), foot_r=(.05, 0, -.02, -26 * max(0, -S(t)), 20))); r = ss(0, .5, t) - ss(.5, 1, t)
        return p.add(loc=(.075 * S(t), -.09 + .05 * b_, 0), hips=(0, 14 * S(t), 13 * S(t)), spine=(0, 0, -9 * S(t)), chest=(-4 + 7 * b_, 24 * S(t), -8 * S(t)), head=(8 * C(4 * t), -20 * S(t), 10 * S(t)), jaw=(16, 0, 0), arm_r=(80 - 40 * S(2 * t) * 0 + 78 * r, 12 + 36 * (1 - r) * 0 - 20 * (1 - r), 0), fore_r=(6 - 4 * r, 0, 0), fingers_r=(20, 0, 0), arm_l=(-26, 34, 0), fore_l=(100, 0, 0), hand_l=(40, 0, 0))
    @clip('dance2', 1.2, True)
    def dance2(t):                                                   # the angry chicken
        a = S(2 * t); hop = abs(S(2 * t)); p = Pose(P(nt, foot_l=(.10, .16 * max(0, S(t)), .03, 0, 40), foot_r=(.10, .16 * max(0, -S(t)), .03, 0, 40)))
        return p.add(loc=(-.05 * S(t), -.15 + .05 * hop, 0), hips=(24, 0, -9 * S(t)), spine=(-6, 0, 6 * S(t)), chest=(-8 + 6 * hop, 0, 6 * S(t)), neck=(-10 + 24 * C(4 * t), 0, 0), head=(-6 - 22 * C(4 * t), 18 * S(t), 0), jaw=(14 + 14 * C(4 * t), 0, 0), arm_l=(-10, 50 + 34 * C(4 * t), 0), arm_r=(-10, 50 + 34 * C(4 * t), 0), fore_l=(118, 0, 0), fore_r=(118, 0, 0), hand_l=(40, 0, 0), hand_r=(40, 0, 0))
    wv = P(nt, arm_r=(10, 150, 0), fore_r=(6, 0, 0), hand_r=(0, 0, 0), fingers_r=(-12, 0), chest=(-6, 0, 7), head=(-6, 0, -12), jaw=(18, 0, 0), foot_r=F(.03, -.02, -34, yaw=16), loc=(.03, 0, 0)); W_ = lambda s: P(wv, arm_r=(10, 146 + 22 * s, 0), hand_r=(0, 0, 26 * s), chest=(-6, 0, 7 + 3 * s))
    clip('wave', 1.5, False)(keyed((0, nt), (.15, W_(1), 'o'), (.28, W_(-1)), (.41, W_(1)), (.54, W_(-1)), (.67, W_(1)), (.80, W_(-1)), (1, nt), lag={'hand': .03}))
    pt = P(nt, arm_r=(92, 2, 0), fore_r=(2, 0, 0), hand_r=(0, 0, 0), fingers_r=(-6, 0), arm_l=(-6, 40, 0), fore_l=(92, 50, 0), chest=(4, 18, 0), hips=(4, 6, 0), head=(-10, -16, 0), jaw=(12, 0, 0), loc=(0, -.06, .06), foot_l=F(.03, .15), foot_r=F(.03, -.12, -14, yaw=24))
    clip('point', 1.3, False)(keyed((0, nt), (.10, P(nt, arm_r=(-20, 14, 0), fore_r=(80, 0, 0), chest=(-4, -16, 0)), 'o'), (.22, pt, 'b'), (.38, P(pt, arm_r=(84, 2, 0))), (.48, pt, 'o'), (.62, P(pt, arm_r=(84, 2, 0))), (.72, pt, 'o'), (1, nt), lag={'fore': .02}))
    hk = P(nt, arm_l=(24, 6, 0), arm_r=(24, 6, 0), fore_l=(66, 44, 0), fore_r=(66, 44, 0), hand_l=(10, 0, 0), hand_r=(10, 0, 0), fingers_l=(20, 0), fingers_r=(20, 0)); hk1 = P(hk, chest=(-18, 0, 0), spine=(-8, 0, 0), neck=(-14, 0, 0), head=(-24, 0, 0), jaw=(46, 0, 0), fore_l=(60, 60, 0), fore_r=(60, 60, 0), fingers_l=(60, 0), fingers_r=(60, 0), loc=(0, .0, .03), foot_l=F(.03, .03, -30), foot_r=F(.03, -.02, -30), tie=(0, 0, 0))
    clip('honk', 1.0, False)(keyed((0, nt), (.18, P(hk, loc=(0, -.10, 0), chest=(16, 0, 0), head=(10, 0, 0)), 'o'), (.30, hk1, 'i'), (.44, P(hk, loc=(0, -.05, 0), chest=(4, 0, 0))), (.56, hk1, 'i'), (.74, P(hk1, head=(-20, 0, 8))), (1, nt)))
    # ---- death: spins, salutes, falls on the ring and bounces
    d1 = P(ntg, root=(0, .06, 0), root_r=(-10, 60, 0), chest=(-20, 0, 0), head=(-26, 0, 20), jaw=(30, 0, 0), arm_l=(140, 40, 0), arm_r=(60, 90, 0), thigh_l=(40, 10), thigh_r=(-10, 10), shin_l=(60,), shin_r=(30,)); ly = P(ntg, root=(0, .22, .50), root_r=(-86, 0, 0), chest=(8, 0, 0), spine=(4, 0, 0), neck=(10, 0, 0), head=(-10, 26, 12), jaw=(26, 0, 0), arm_l=(10, 84, 0), arm_r=(-6, 70, 0), fore_l=(18, 0, 0), fore_r=(30, 0, 0), thigh_l=(10, 16), thigh_r=(26, 14), shin_l=(12,), shin_r=(48,), foot_l=(-20, 24, 0), foot_r=(-14, 24, 0))
    clip('death', 1.3, False)(keyed((0, ntg), (.20, d1, 'o'), (.42, P(ly, arm_l=(150, 40, 0), arm_r=(150, 40, 0), thigh_l=(60, 10), thigh_r=(70, 10)), 'i'), (.55, P(ly, root=(0, .40, .50), root_r=(-96, 0, 0), thigh_l=(40, 20), thigh_r=(60, 20)), 'o'), (.68, ly, 'i'), (.77, P(ly, root=(0, .28, .50), root_r=(-90, 0, 0)), 'o'), (.86, ly, 'i'), (1, ly), lag={'arm': .03, 'fore': .05, 'head': .03}))
    @clip('victory', .9, True)
    def victory(t):
        a = max(0., S(t)); q_ = 1 - a; return P(ntg, root=(0, .30 * a, 0), loc=(0, -.13 * q_ ** 3, 0), hips=(8 * q_, 0, 0), chest=(-12 * a + 6 * q_, 0, 6 * S(t, .25)), head=(-14, 12 * S(t), 8 * S(t)), jaw=(30, 0, 0), arm_l=(20, 120 + 40 * a, 0), arm_r=(20, 120 + 40 * a, 0), fore_l=(50 * q_, 0, 0), fore_r=(50 * q_, 0, 0), hand_l=(0, 0, 20 * S(2 * t)), hand_r=(0, 0, 20 * S(2 * t)), fingers_l=(50, 0), fingers_r=(50, 0), thigh_l=(38 * q_ ** 3 + 30 * a, 10 + 14 * a, 0), thigh_r=(38 * q_ ** 3 + 30 * a, 10 + 14 * a, 0), shin_l=(62 * q_ ** 3 + 74 * a,), shin_r=(62 * q_ ** 3 + 74 * a,), foot_l=(-24 * q_ ** 3 + 40 * a, 14, 0), foot_r=(-24 * q_ ** 3 + 40 * a, 14, 0))
    return D
def clips(b):
    r = Rig(b, {'tie': ((0, 1, 0), .12, 420, .72, 16), 'hat': ((0, 1, 0), .16, 520, .70, 6)}); return A.bake_all(r, player_clips(b))
