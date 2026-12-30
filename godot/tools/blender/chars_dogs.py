"""One dog per map on the hound skeleton of chars_quad.py: the hotel's poodle, the court's bloodhound, the pier's sea dog. Same bones, clips and size."""
from chars_quad import *
from chars_props import shine, wood, rope, fish, thin

K_ = HOUND_K
g = lambda *a: V(*a) * K_
def joints():
    return QBody(1., dict(hips=(0, .62, -.34), spine=(0, .645, -.10), chest=(0, .63, .16), neck=(0, .74, .34), head=(0, .90, .47), jaw=(0, .875, .52), ear=(.095, .985, .45), tail=(0, .69, -.45), tail2=(0, .84, -.56),
        arm=(.115, .555, .24), fore=(.130, .345, .17), fpaw=(.130, .125, .225), thigh=(.105, .56, -.335), shin=(.130, .355, -.225), foot=(.130, .175, -.42), ball=(.075, .115)), K_)

SLOTS = dict(resort=['nut', 'bands', 'cap', 'bows'], town=['cans', 'scarf', 'cone', 'bandage'], pier=['cap', 'patch', 'catch', 'wrap'])
def _v(theme, name, slots, *t): return (name, sum(1 << (1 + SLOTS[theme].index(s)) for s in slots.split()), *t)
VARIANTS = dict(        # name, mask, coat, collar, bare skin
    resort=[_v('resort', 'pink', 'bands bows', 'ff8fc4', 'c8323c', 'e0a3a0'), _v('resort', 'mint', 'nut cap', '6fe0b0', '6a3fb0', 'c9a0b8'), _v('resort', 'lemon', 'bows nut', 'ffd84a', '2f6fd0', 'd99a86'), _v('resort', 'lilac', 'cap bands', 'b48aff', 'd23a4a', 'a8b0c8'), _v('resort', 'peach', 'bands cap', 'ffa66b', '1f9a8c', 'd9b0a0'), _v('resort', 'white', 'cap nut', 'e8dfd0', 'c8323c', 'b89ab0'), _v('resort', 'blue', 'bows bands', '6ab8ff', 'e8a02a', 'e0a3a0')],
    town=[_v('town', 'tan', '', 'b8743c', '5a3424', 'c98a7a'), _v('town', 'liver', 'cans', '8a4a34', '3f5f8a', 'b87a72'), _v('town', 'grey', 'scarf', '8a8494', 'a83238', 'a88a90'), _v('town', 'red', 'cone', 'c0582c', '5a3424', 'c98a7a'), _v('town', 'mud', 'scarf bandage', '6a5a48', '2f7a5a', 'a8867a'), _v('town', 'sand', 'cans bandage', 'd0a468', '7a2f3a', 'cf9a88'), _v('town', 'black', 'bandage', '76708a', '8a5a2c', '9a7f88')],
    pier=[_v('pier', 'white', 'cap', 'f0ead8', '3a62b8', 'd8a8a0'), _v('pier', 'black', 'cap patch', '8088a0', '3a62b8', 'a08a98'), _v('pier', 'brown', 'catch', '9a6a4a', 'c8323c', 'c89a8c'), _v('pier', 'salt', 'patch wrap', 'c8d0d8', '2f3f70', 'b8a0a8'), _v('pier', 'wet', 'cap catch', '6f8a98', '3a62b8', 'a8a0a8'), _v('pier', 'ginger', 'wrap', 'd88a4a', '2f7a78', 'd8a090'), _v('pier', 'cream', 'patch catch', 'e8d0a0', 'c8323c', 'd8a8a0')])
def slot(m, theme, s): return m.on(group=1 + SLOTS[theme].index(s))

def dog_body(m, b, sp, sk, deep=1., tint='skin', rib=True):
    """Deep ribcage, no waist, bony rump, four legs. deep: how barrel chested."""
    d = deep
    m.tube([g(0, .62, -.475), g(0, .625, -.37), g(0, .655, -.20), g(0, .655, -.06), g(0, .615, .10), g(0, .605, .22), g(0, .655, .30)], [(.060, .070), (.115, .120), (.092 * d, .096 * d), (.092 * d, .100 * d), (.130 * d, .165), (.128 * d, .165), (.075, .10)], sk, 14, 2, front=(0, 1, 0), name='body', tint=tint, paint=sp, bone=b.torso, keep=True, res=1.25,
           brushes=[(g(0, .80, z), (.03, .05, .035), (0, .018, 0)) for z in (-.36, -.27, -.18, -.09, 0)])
    m.tube([g(0, .66, .27), g(0, .76, .36), g(0, .87, .44), g(0, .94, .47)], [(.095 * d, .105 * d), (.080, .085), (.070, .075), (.06, .06)], sk, 10, 2, front=(0, 0, 1), name='neck', tint=tint, paint=sp, bone=b.neckw, keep=True)
    if rib: ribs(m, b, 'body', g(-.12, .62, .03), (-1, .1, 0), .17, .16, 3, bone=b.torso, k=.9)
    m.stitch(g(.118, .70, -.02), g(.125, .52, .04), 7, 'body', .02, '4a1f3c', .004); m.stitch(g(.06, .72, -.38), g(.12, .60, -.34), 5, 'body', .018, '4a1f3c', .004)
def dog_legs(m, b, sp, sk, tint='skin', fat=1., skip=''):
    """Returns the middle of every paw joint: {fl_l: (wrist, weights), hl_l: ...}."""
    out = {}
    for s, t in SIDES:
        X_ = lambda p: V(p[0] * s, p[1], p[2]); a, e, w = b.J['arm_' + t], b.J['fore_' + t], b.J['fpaw_' + t]; h, kn, hk = b.J['thigh_' + t], b.J['shin_' + t], b.J['foot_' + t]; toe = X_(g(.130, .05, -.335)); f = fat
        P = [a + V(-s * .02, .05, -.01), a, mix(a, e, .55), e, mix(e, w, .35), w, w - V(0, .05, -.01)]; R = [(.055, .085), (.056, .078), (.042, .055), (.034, .040), (.030, .034), (.026, .028), (.026, .028)]; cut = 5 if skip == 'fl_' + t else 7
        m.tube(P[:cut], [(x * f, y * f) for x, y in R[:cut]], sk, 9, 2, front=(0, 0, 1), name='fl_' + t, tint=tint, paint=sp, bone=b.fl[t], keep=True)
        m.tube([h + V(-s * .03, .06, -.02), h + V(0, -.02, .0), mix(h, kn, .6), kn, mix(kn, hk, .5), hk, mix(hk, toe, .5), toe], [(x * f, y * f) for x, y in ((.055, .095), (.066, .108), (.052, .070), (.040, .046), (.030, .034), (.027, .032), (.026, .028), (.028, .028))], sk, 9, 2, front=(0, 0, 1), name='hl_' + t, tint=tint, paint=sp, bone=b.hl[t], keep=True)
        for c, bn in ((V(w[0], .036, w[2] + .035), 'fpaw_' + t), (V(toe[0], .036, toe[2] + .02), 'foot_' + t)):
            if skip == 'fl_' + t and bn[0:2] == 'fp': continue
            m.ball(c, (.054 * min(f, 1.15), .038, .072), sk, 9, 5, name='paw_', tint=tint, paint=sp, bone=bn, keep=True, brushes=[(c + V(x, .01, .06), .02, (0, .006, .012)) for x in (-.028, 0, .028)])
            for x in (-.028, 0, .028): m.box(c + V(x, -.006, .076), (.016, .032, .016), '3a2a30', rot('x', 112), .3, taper=.35, name='claw', bone=bn, lod=1, n=4)
        out['fl_' + t] = (w, b.fl[t]); out['hl_' + t] = (hk, b.hl[t])
    return out
def dog_head(m, b, sp, sk, bl, snout=1., tint='skin', nose='2a1626', eye='ff7a12', jowl=0., muzzle=None):
    """Long snout, underbite, eyes that disagree. The same face on every map."""
    def top(c): sp(c); muzzle and muzzle(c); over(c, smooth(.02, -.03, c.N[..., 1] + .75) * (c.Z > .55 * K_), '5a1730')
    w = snout
    with m.on(bone='head', tag='head_'):
        m.tube([g(0, .915, .385), g(0, .935, .47), g(0, .915, .575), g(0, .885, .67), g(0, .878, .775), g(0, .880, .835)], [(.055, .060), (.098, .092), (.080, .072), (.056 * w, .046 * w), (.052 * w, .042 * w), (.040 * w, .034 * w)], sk, 14, 2, front=(0, 1, 0), sq=2.3, name='skull', tint=tint, paint=top, res=1.6, keep=True, brushes=[(g(0, .95, .66), (.05, .03, .02), (0, .008, 0)), (g(0, .945, .72), (.05, .03, .02), (0, .008, 0))])
        m.ball(g(0, .905, .845), (.044, .036, .036), nose, 9, 5, name='nose', keep=True, res=1.4, paint=shine)
        for i, (s, t) in enumerate(SIDES):
            r = (.046, .036)[i]; e = g(s * .052, .965, .575); m.ball(e + V(0, 0, -.004), r * 1.28, '3a1530', 9, 5, name='socket', lod=1)
            m.ball(e + V(0, .004, .014), r * 1.06, 'ffb21a', 10, 7, name='eye', glow=1., paint=eye_paint(V(s * (.05 if i else -.25), .0 if i else .12, 1), eye, 'ffe9a0', r=.60, pupil=.45), res=2.2, brush=.3, shade=.25, keep=True)
            m.ball(e + V(0, .004, .013), r * 1.16, sk, 8, 3, R=rot('z', -s * 14) @ rot('x', -20), part=(8, 90), name='lid', tint=tint, paint=lambda c: over(c, smooth(.3, 0, c.V) * .7, bl), lod=0)
            m.tube([g(s * .008, .985, .640), g(s * .045, 1.010, .632), g(s * .100, 1.035, .575)], [(.012, .012), (.021, .017), (.006, .006)], '3a1f36', 6, 2, name='brow', paint=hairpaint, keep=True)
            for j, z in enumerate((.66, .72, .78)): m.box(g(s * .048 * w, .850 - .004 * j, z), (.016, .030 + .008 * (j == 1), .018), 'fbeec6', rot('x', 180), .3, taper=.4, name='tooth', n=4, paint=toothp, lod=1)
            if jowl: m.tube([g(s * .050, .895, .62), g(s * .066, .850, .70), g(s * .062, .845, .79)], [(.020, .040), (.024, .058 * (1 + jowl)), (.016, .040)], sk, 7, 1, front=(0, 1, 0), name='jowl', tint=tint, paint=lambda c: (sp(c), muzzle and muzzle(c), over(c, smooth(.86, .82, c.Y / K_ + .02) * .6, '6a2f49')), keep=True)
    with m.on(bone='jaw', tag='jaw_'):
        m.tube([g(0, .862, .50), g(0, .818, .60), g(0, .800, .71), g(0, .806, .82), g(0, .826, .875)], [(.060, .030), (.066, .032), (.058 * w, .030), (.052 * w, .028), (.036 * w, .020)], sk, 12, 2, front=(0, 1, 0), sq=2.4, name='bowl', tint=tint, paint=lambda c: (sp(c), over(c, smooth(.5, .8, c.N[..., 1]), '7a1c38')), res=1.4, keep=True)
        for s in (1, -1):
            m.box(g(s * .036 * w, .878, .868), (.028, .105 if s > 0 else .085, .026), 'fbeec6', rot('z', -s * 9), .3, taper=.30, hide=-1, name='fang', paint=toothp, keep=True, res=1.3)
            for j, z in enumerate((.66, .73, .80)): m.box(g(s * .047 * w, .835 + .006 * (j % 2), z), (.018, .036 + .012 * (j % 2), .018), 'fbeec6', rot('y', j * 9), .3, taper=.5, hide=-1, name='tooth', n=4, paint=toothp, lod=1)
        m.tube([g(0, .832, .62), g(.02, .845, .76), g(.052, .835, .845), g(.074, .765, .865), g(.078, .705, .85)], [(.034, .009), (.036, .010), (.034, .010), (.032, .010), (.018, .007)], 'f0627e', 7, 2, front=(0, 1, 0), name='tongue', keep=True)
def collar_at(): return g(0, .815, .395), norm(V(0, .11, .085))

def hound_resort(q):
    """The hotel's prize poodle, in the same clip as always, with pool safety."""
    m, b = hound(q); m.parts = [p for p in m.parts if p.name not in ('spike', 'head_bow', 'head_knot', 'patch', 'wrap')]; thin(m, ('fl_', 'hl_', 'body', 'ear', 'paw_', 'rump'))
    a, d = collar_at(); f_ = norm(np.cross(V(1, 0, 0), d)); m.ball(a - d * .045 + f_ * (-.100 if f_[2] < 0 else .100), .030, 'f5c23a', 8, 6, name='bell', bone='neck', keep=True, paint=metal())
    with slot(m, 'resort', 'nut'):
        def nut(q_): top = (np.hypot(q_.X, q_.Y - g(0, .652, 0)[1]) - .092 - .066 * .8) / .066 + .35 + .16 * np.sin(np.arctan2(q_.X, q_.Y - .6) * 8); mul(q_, clamp(wave(q_, 1, 2)), (.86, .80, .74)); over(q_, smooth(.0, .08, top), 'ff8fc0'); over(q_, (cells(q_.A / .022, q_.L / .022, 3.) > .80) * (top > .15) * 1., 'fff6e0'); over(q_, (cells(q_.A / .022, q_.L / .022, 7.) > .86) * (top > .15) * 1., '4fd0e8')
        ring_z(m, b, 'c98a4c', nut, R=.066)
    with slot(m, 'resort', 'bands'):
        for s, t in SIDES:
            o = mix(b.J['arm_' + t], b.J['fore_' + t], .42); D = norm(b.J['fore_' + t] - b.J['arm_' + t]); m.tube([o - D * .055, o - D * .035, o + D * .035, o + D * .055], [.074, .098, .098, .074], 'ff8a1f', 9, 1, name='float', bone='arm_' + t, keep=True, cap=('flat', 'flat'), paint=lambda q_: (over(q_, (np.sin(q_.U * 2 * pi * 4) > .3) * 1., 'fff3dc'), shine(q_)))
    with slot(m, 'resort', 'cap'):
        o = g(0, 1.150, .455); Q = rot('z', -10) @ rot('x', 8); m.tube([o + Q @ V(0, y, 0) for y in (-.012, .010, .016, .075, .085)], [(r, r) for r in (.074, .076, .070, .064, .056)], 'c8323c', 13, 1, front=(0, 0, 1), name='cap', bone='head', keep=True, crease=42, cap=('flat', 'soft'), tint='b', paint=cloth(seam=False, dirt=0, folds=.2)); m.tube([o + Q @ V(0, y, 0) for y in (-.006, .012)], [.079, .079], 'f0b93e', 13, 1, front=(0, 0, 1), cap=(None, None), name='braid', bone='head', keep=True, paint=metal()); m.ball(o + Q @ V(0, .092, 0), .014, 'f0b93e', 6, 4, name='knob', bone='head', lod=1)
    with slot(m, 'resort', 'bows'):
        for s in (1, -1): m.box(g(s * .042, 1.125, .555), (.070, .056, .028), 'c8323c', rot('z', s * 16) @ rot('y', s * 14), .3, name='bow', bone='head', tint='b', paint=cloth(seam=False, dirt=0), keep=True)
        m.ball(g(0, 1.12, .567), .020, 'ffd23e', 6, 4, name='knot', bone='head', lod=0)
    return fit(m, (6600, 1840, 620)), b
def ring_z(m, b, c, paint, z=-.10, R=.056):
    """Pool ring around the waist of something with four legs."""
    n = 15 if m.q == 0 else 11 if m.q == 1 else 9; o = g(0, .652, z); m.tube([o + V(sin(a) * (.092 + R * .8), cos(a) * (.092 + R * .8), .010 * sin(2 * a)) for a in np.linspace(0, 2 * pi, n)], [R] * n, c, 9, 1, cap=(None, None), front=(0, 0, 1), name='ring', shade=.5, paint=paint, bone=b.torso, keep=True, brush=.5, lo=6, lo2=4)

def tuft(m, o, d, L, w, c, bone, name='tuft', tint='a', keep=False, lod=1): d = norm(d); m.tube([o - d * .02, o + d * L * .5, o + d * L - V(0, L * .25, 0)], [(w, w * .8), (w * .7, w * .5), .003], c, 5, 1, name=name, bone=bone, tint=tint, cap=(None, 'point'), paint=hairpaint, keep=keep, lod=lod, lo=4, lo2=3)

def hound_town(q):
    """The court's bloodhound. Too much skin, ears to the floor, still wearing the lead he bit through."""
    b = joints(); m = Model(q, 1.); fur, sk, bl = 'b8743c', 'c98a7a', '4a2f4e'; sn = skin(bl, .8)
    def coat_(c): n = wave(c, .9, 3); mul(c, clamp(np.sin(c.L * 420 + 5 * np.sin(c.A * 90)) * .8), (.86, .82, .82)); mul(c, clamp(n - .2), (1.15, 1.10, 1.02)); mul(c, smooth(.60, .735, c.Y / K_ + .02 * n) * (c.Z < .32) * .9, (.36, .32, .40)); over(c, smooth(.10, .03, c.Y + .02 * n) * .8, '4b3a3c'); sag = lines(c.L + .01 * np.sin(c.A * 30), .062, .010) * smooth(.62, .5, c.Y / K_) * (c.Z > 0); mul(c, sag, (.55, .46, .52))
    dog_body(m, b, coat_, fur, 1.16, 'a'); L = dog_legs(m, b, coat_, fur, 'a', 1.22)
    # dewlap, loose folds on the neck, a spine that needs a brush
    m.tube([g(0, .78, .50), g(0, .67, .47), g(0, .55, .38), g(0, .49, .26)], [(.030, .040), (.044, .060), (.040, .062), (.020, .030)], fur, 8, 1, front=(0, 0, 1), name='dewlap', tint='a', paint=coat_, bone=b.torso, keep=True)
    a, d = collar_at()
    for i, (t, r) in enumerate(((-.075, .112), (.055, .098))): m.tube([a + d * t - d * .022, a + d * t, a + d * t + d * .022], [(r * .86, r * .88), (r, r * 1.02), (r * .84, r * .86)], fur, 11, 1, front=(0, 0, 1), cap=(None, None), name='fold', tint='a', paint=coat_, bone=b.neckw, keep=i == 0)
    for i in range(7): z = .24 - i * .105; tuft(m, g(0, .755 - .02 * abs(i - 2) * .3, z), V((-1) ** i * .35, 1, -.9), .10 + .02 * (i % 3), .036, fur, b.torso, keep=i % 2 == 0)
    for i, (x, y, z) in enumerate(((.10, .56, -.44), (-.10, .58, -.44), (.09, .46, .28), (-.09, .47, .28))): tuft(m, g(x, y, z), V(x * 4, -.6, -.7), .09, .032, fur, b.torso if z > 0 else 'hips')
    m.tube([g(0, .67, -.44), g(0, .74, -.55), g(0, .85, -.61), g(0, .95, -.57), g(0, 1.0, -.50)], [.038, .032, .026, .020, .006], fur, 8, 2, name='tail', tint='a', paint=coat_, bone=b.tail, front=(0, 0, 1), keep=True)
    dog_head(m, b, coat_, fur, bl, 1.22, 'a', jowl=.35)
    for i in range(3): m.stroke([g(-.05, 1.0 + .018 * i, .60 - .028 * i), g(0, 1.012 + .018 * i, .605 - .028 * i), g(.05, 1.0 + .018 * i, .60 - .028 * i)], .0045, '3a2230', 'head_skull', .8)
    for s, t in SIDES:
        e = b.J['ear_' + t]; bite = [(e + V(s * .125, -.235, .05), .035, (-s * .03, .05, 0))] if s < 0 else []
        m.tube([e + V(-s * .02, .010, 0), e + V(s * .045, -.005, .0), e + V(s * .085, -.10, .010), e + V(s * .105, -.21, .020), e + V(s * .100, -.29, .025)], [(.030, .014), (.048, .016), (.070, .015), (.074, .014), (.030, .010)], fur, 8, 2, front=(s, .3, 0), name='ear', tint='a', paint=lambda c: (coat_(c), mul(c, c.V * 0 + .8, (.62, .56, .62))), bone='ear_' + t, keep=True, brushes=bite)
    # collar and the bitten lead
    m.tube([a - d * .024, a + d * .024], [(.104, .108), (.102, .106)], '5a3424', 14, 1, front=(0, 0, 1), cap=('bevel', 'bevel'), name='collar', tint='b', paint=leather(), bone='neck', keep=True); f_ = norm(np.cross(V(1, 0, 0), d)); f_ = f_ if f_[2] > 0 else -f_; o = a + f_ * .110; m.tube([o + V(sin(x) * .026, cos(x) * .026 - .02, .004) for x in np.linspace(0, 2 * pi, 9)], [.007] * 9, 'd8dce8', 5, 1, cap=(None, None), front=(0, 0, 1), name='dring', paint=metal(), bone='neck', lod=1)
    m.tube([o + V(0, -.03, .005), o + V(.030, -.12, .025), o + V(.045, -.22, .005), o + V(.060, -.30, .030)], [.016, .016, .015, .017], 'd9b46a', 6, 2, name='lead', paint=rope, bone='neck', keep=True)
    for i in range(3): e = o + V(.060, -.30, .030); m.tube([e, e + V(.03 * (i - 1), -.055, .015 * (i % 2))], [.009, .002], 'e6cf9a', 4, 1, name='fray', bone='neck', lod=0)
    with slot(m, 'town', 'cans'):                   # somebody's children
        p = g(0, .97, -.56); m.tube([p, p + V(.05, -.08, -.07), p + V(.10, -.20, -.10)], [.005] * 3, 'f3ead0', 3, 1, name='string', bone='tail2', keep=True, lo=3, lo2=3)
        for i, (x, y, z, c) in enumerate(((.10, -.25, -.10, 'b8c0d0'), (.04, -.17, -.12, 'c86a4a'))): e = p + V(x, y, z); u = norm(V(.4 * (-1) ** i, 1, .2)); m.tube([e - u * .048, e + u * .048], [.040, .040], c, 9, 1, name='can', bone='tail2', keep=True, cap=('flat', [(0, .86), (-.5, .84), (-.5, .001)]), crease=45, paint=lambda q_, i=i: (metal()(q_), over(q_, (np.abs(q_.V - .5) < .16) * 1., ('d8432f', 'f3e2b8')[i])))
    with slot(m, 'town', 'scarf'):
        m.tube([a - d * .085 + V(sin(x) * .128, 0, 0) + f_ * cos(x) * .132 - V(0, .018 * (1 + cos(x)), 0) for x in np.linspace(0, 2 * pi, 13)], [(.036, .016)] * 13, 'c8323c', 6, 1, cap=(None, None), front=d, name='scarf', bone='chest', keep=True, paint=cloth(seam=False, dots=('fff3dc', .045, .24), dirt=0)); e = a - d * .10 + f_ * .135; m.tube([e, e + V(0, -.08, .012), e + V(0, -.17, .0)], [(.10, .012), (.065, .012), .004], 'c8323c', 6, 1, front=(0, 0, 1), name='tip', bone='chest', keep=True, paint=cloth(seam=False, dots=('fff3dc', .045, .24), dirt=0))
    with slot(m, 'town', 'cone'):                   # the vet's idea
        c0, dd = g(0, .845, .425), norm(V(0, .50, 1.)); m.tube([c0, c0 + dd * .10, c0 + dd * .245, c0 + dd * .25, c0 + dd * .235, c0 + dd * .02], [.100, .150, .225, .222, .212, .095], 'fbf4e0', 14, 1, front=(0, 1, 0), along=dd, cap=(None, None), name='cone', bone='head', keep=True, crease=50, paint=lambda q_: (over(q_, (((q_.X - c0[0]) * dd[0] + (q_.Y - c0[1]) * dd[1] + (q_.Z - c0[2]) * dd[2]) > .215) * 1., '3f7fd0'), mul(q_, clamp(wave(q_, 1.)), (.90, .88, .82))))
    with slot(m, 'town', 'bandage'):
        w, wt = L['hl_l']; e = b.J['shin_l']; m.tube([mix(e, w, x) for x in (.25, .30, .75, .82)], [.046, .052, .046, .040], 'e8dcc0', 9, 1, cap=('flat', 'flat'), name='wrap', paint=bandage(1., 'a33a4a'), bone=b.hl['l'], keep=True)
    return fit(m, (6600, 1840, 620)), b

def shag(m, c, r, col, bone, name, n=12, h=6, drop=.45, seed=0., tint='a', paint=None):
    """Wet fur in hanging locks: a ball whose lower rows are pulled into points."""
    r = V(r); p = m.ball(c, r, col, n, h, name=name, tint=tint, paint=paint, bone=bone, crease=70, keep=True); u = (p.P - V(c)) / r; N = p.P.shape[1]; z = np.array([j % 2 for j in range(N - 1)] + [0.]); f = clamp(-u[..., 1] + .15) * np.linalg.norm(u[..., [0, 2]], axis=-1)
    p.P[..., 1] -= f * z[None] * r[1] * drop * (1 if m.q < 2 else .5); return p

def hound_pier(q):
    """Ship's dog. The ship left without him. Sailor collar, one wooden leg, smells of herring."""
    b = joints(); m = Model(q, 1.); fur, sk, bl = 'f0ead8', 'd8a8a0', '6a4a86'; sn = skin(bl, .8)
    def coat_(c): s = np.sin(c.A * 170 + 4 * np.sin(c.L * 26)); mul(c, clamp(-s) * .8, (.70, .68, .78)); mul(c, clamp(s - .3), (1.12, 1.10, 1.04)); n = np.sin(c.X * 13 + 1) * np.sin(c.Z * 11 + .6) + .4 * np.sin(c.Y * 17); mul(c, smooth(.30, .40, n) * (c.Y > .25), (.44, .45, .56)); over(c, smooth(.14, .03, c.Y) * .6, '4a5a58')
    dog_body(m, b, coat_, fur, 1.10, 'a', True); L = dog_legs(m, b, coat_, fur, 'a', 1.20, skip='fl_r')
    # wet locks: chest, flanks, rump, trousers
    shag(m, g(0, .615, .27), (.168, .205, .150), fur, b.torso, 'mane', 14, 7, .55, paint=coat_); shag(m, g(0, .565, .0), (.150, .135, .20), fur, b.torso, 'flank', 14, 5, .75, paint=coat_); shag(m, g(0, .640, -.35), (.152, .145, .150), fur, 'hips', 'rump', 12, 6, .6, paint=coat_)
    for s, t in SIDES: w, wt = L['hl_' + t]; shag(m, mix(w, b.J['shin_' + t], .45), (.066, .085, .070), fur, wt, 'cuff', 9, 5, .5, paint=coat_)
    w, wt = L['fl_l']; shag(m, w + V(0, .07, 0), (.066, .085, .068), fur, wt, 'cuff', 9, 5, .5, paint=coat_)
    # the wooden leg
    e, w = b.J['fore_r'], b.J['fpaw_r']; f_ = V(w[0], 0, w[2] + .02); m.tube([mix(e, w, .22), mix(e, w, .36), mix(e, w, .48)], [.050, .054, .046], '6b4028', 9, 1, name='cup', bone=b.fl['r'], keep=True, cap=('flat', 'flat'), paint=leather()); m.tube([mix(e, w, .42), w, V(f_[0], .020, f_[2])], [.032, .024, .021], 'c08a4c', 7, 1, name='peg', bone=lambda p: {'fpaw_r': 1.} if p[1] < w[1] + .01 else {'fore_r': 1.}, keep=True, paint=wood); m.tube([V(f_[0], .034, f_[2]), V(f_[0], .002, f_[2])], [.028, .030], '4a5060', 8, 1, cap=('flat', 'flat'), name='ferrule', bone='fpaw_r', keep=True, paint=metal())
    m.tube([g(0, .67, -.44), g(0, .77, -.53), g(0, .88, -.57), g(0, .97, -.54)], [.034, .028, .024, .020], fur, 7, 2, name='tail', tint='a', paint=coat_, bone=b.tail, front=(0, 0, 1), keep=True)
    for i, (y, z, L_) in enumerate(((.80, -.56, .12), (.90, -.575, .13), (.98, -.545, .14), (.86, -.55, .10))): tuft(m, g(0, y, z), V((-1) ** i * .3, -.25 if i < 3 else -.6, -1), L_, .042, fur, 'tail2' if i else 'tail', 'plume', keep=True)
    dog_head(m, b, coat_, fur, bl, 1.12, 'a', nose='1c1a2a', jowl=.10)
    shag(m, g(0, 1.020, .455), (.112, .062, .105), fur, 'head', 'mop', 12, 5, .8, paint=coat_)
    for s in (1, -1): tuft(m, g(s * .05, .835, .66), V(s * .5, -1, .1), .085, .030, fur, 'jaw', 'beard')
    for s, t in SIDES: e = b.J['ear_' + t]; m.tube([e + V(-s * .015, .01, 0), e + V(s * .050, -.005, 0), e + V(s * .085, -.085, .005), e + V(s * .090, -.165, .010)], [(.032, .018), (.048, .020), (.056, .022), (.016, .010)], fur, 8, 2, front=(s, .3, 0), name='ear', tint='a', paint=lambda c: (coat_(c), mul(c, c.V * 0 + 1, (.62, .62, .72))), bone='ear_' + t, keep=True)
    # sailor collar: a square flap on the back, stripes, a knot in front
    thin(m, ('fl_', 'hl_', 'body', 'paw_')); a, d = collar_at()
    m.tube([a - d * .024, a + d * .020], [(.100, .104), (.096, .100)], '3a62b8', 14, 1, front=(0, 0, 1), cap=('bevel', 'bevel'), name='collar', tint='b', paint=lambda c: over(c, (np.abs(c.V - .5) < .10) * 1., 'fdf6e6'), bone='neck', keep=True)
    us, vs = np.linspace(-1, 1, 7 if m.q == 0 else 5 if m.q == 1 else 3), np.linspace(0, 1, 5 if m.q == 0 else 3); hw = .185
    G_ = np.array([[V(u * mix(.105, hw, v), mix(.845, .815, v) * K_ - (abs(u) ** 2.2) * mix(.05, .115, v), mix(.345, .055, v) * K_) for u in us] for v in vs]); Lw = G_ - V(0, .014, 0); g2 = np.concatenate([G_, Lw[:, ::-1], G_[:, :1]], 1); g2 = np.concatenate([g2[:1], g2, g2[-1:]], 0); mid = np.concatenate([(G_ + Lw) / 2, ((G_ + Lw) / 2)[:, ::-1], ((G_ + Lw) / 2)[:, :1]], 1); g2[0], g2[-1] = mid[0], mid[-1]
    p = m.add(g2, '3a62b8', True, 'flap', bone=b.torso, tint='b', keep=True, crease=60, paint=lambda c: over(c, (c.N[..., 1] > 0) * ((np.abs(c.Z - (.055 * K_ + .030)) < .007) | (np.abs(c.Z - (.055 * K_ + .052)) < .005) | (np.abs(np.abs(c.X) - (hw - .034)) < .007) & (c.Z < .24)) * 1., 'fdf6e6'))
    f2 = norm(np.cross(V(1, 0, 0), d)); f2 = f2 if f2[2] > 0 else -f2; o = a - d * .05 + f2 * .125
    for s in (1, -1): m.tube([a + V(s * .085, .0, .02), a - d * .03 + f2 * .085 + V(s * .055, 0, 0), o], [(.034, .010), (.036, .012), (.016, .012)], '3a62b8', 5, 1, front=f2, name='wing', bone='neck', tint='b', keep=m.q < 2); m.tube([o, o + V(s * .045, -.07, .020), o + V(s * .055, -.135, .010)], [(.014, .010), (.030, .009), (.006, .005)], 'd23c3c', 5, 1, front=(0, 0, 1), name='ribbon', bone='neck', keep=True)
    m.ball(o, .024, 'd23c3c', 7, 5, name='knot', bone='neck', lod=1)
    with slot(m, 'pier', 'cap'):
        o = g(0, 1.085, .455); Q = rot('z', 13) @ rot('x', 6); m.tube([o + Q @ V(0, y, 0) for y in (-.020, .012, .020, .050, .060)], [.086, .088, .112, .108, .080], 'fbf5e6', 14, 1, front=(0, 0, 1), name='cap', bone='head', keep=True, crease=50, cap=('flat', 'soft'), paint=lambda c: (cloth(seam=False, dirt=0, folds=.4)(c), over(c, (c.V < .42) * (c.V > .2) * 1., '3a62b8'))); m.ball(o + Q @ V(0, .072, 0), .020, 'd23c3c', 7, 5, name='bobble', bone='head', keep=m.q == 1)
    with slot(m, 'pier', 'patch'):
        e = g(-.052, .965, .575); m.ball(e + V(-.004, .004, .034), (.046, .042, .026), '1c1826', 10, 5, name='patch', bone='head', keep=True, paint=leather()); m.tube([e + V(.03, .03, .035), g(.03, 1.045, .56), g(.10, 1.03, .45)], [(.010, .004)] * 3, '1c1826', 4, 1, front=(0, 1, 0), name='strap', bone='head', lod=1); m.tube([e + V(-.03, -.01, .02), g(-.105, .95, .50), g(-.09, .92, .42)], [(.010, .004)] * 3, '1c1826', 4, 1, front=(0, 1, 0), name='strap', bone='head', lod=1)
    with slot(m, 'pier', 'catch'):
        for s, z, c in ((1, .02, '8fb0c8'), (-1, -.04, 'e8a07a'), (1, -.12, '9fc0a8')): fish(m, g(s * .150, .72, z), V(s * .18, -1, .10), V(0, .1, 1), .24, c, name='herring', bone='spine')
        m.tube([g(.150, .72, .03), g(.10, .80, .0), g(0, .825, -.03), g(-.10, .80, -.05), g(-.150, .72, -.04)], [.013] * 5, 'd9b46a', 5, 1, front=(0, 0, 1), name='line', bone='spine', paint=rope, keep=True)
    with slot(m, 'pier', 'wrap'): e, w = b.J['shin_l'], b.J['foot_l']; m.tube([mix(e, w, x) for x in (.02, .08, .30, .36)], [.050, .056, .052, .044], 'e8dcc0', 9, 1, cap=('flat', 'flat'), name='wrap', paint=bandage(1., '8a4a6a'), bone=b.hl['l'], keep=True)
    return fit(m, (6600, 1840, 620)), b
