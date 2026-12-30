"""Zombie roles x outfits. blender -b --factory-startup -P chars_build.py -- zombie_walker ..."""
from chars_outfits import *

WALKER = Spec()
ROLE = {
    'walker': dict(spec=WALKER, skin='9fc487', blotch='6d5a9c', eye='ff7a12', hand=1.3, skull=(1, 1, 1), jaw=1.04, brow='2a1d33',
                   torso=[(.70, .120, .100, 0), (.80, .160, .128, .002), (.90, .176, .146, .014), (.99, .184, .160, .022), (1.09, .186, .146, .008), (1.19, .206, .132, -.004), (1.25, .200, .116, -.008), (1.305, .145, .092, -.004), (1.345, .078, .072, .008)]),
}

def scaled(T, w, d=None, dy=0., z=0.): return [(y + dy, a * w, c * (d or w), e + z) for y, a, c, e in T]
_W = ROLE['walker']['torso']
RUNNER = Spec(hip=(.092, .850), knee=(.100, .470, .02), ankle=(.106, .095, -.005), spine=.965, chest=1.115, neck=(1.335, .018), head=(1.425, .075), sh=(.198, 1.262), elbow=(.262, .985, -.012), wrist=(.292, .715, .03), knuckle=(.302, .610, .058), hc=(0, 1.555, .085), hs=.98, limb=.88)
ROLE['runner'] = dict(spec=RUNNER, skin='e08a86', blotch='6a2f78', skins=('', 'd9708c', 'e6806a', 'c8687e', 'e89080'), eye='ff2412', hand=1.22, skull=(.90, 1.10, 1.02), jaw=.96, brow='1f1830',
    torso=[(.75, .100, .084, 0), (.85, .128, .102, 0), (.93, .134, .106, .002), (1.02, .140, .112, .004), (1.12, .158, .122, .004), (1.20, .172, .118, -.002), (1.255, .166, .104, -.006), (1.305, .118, .084, -.002), (1.345, .066, .064, .012)],
    head=dict(gape=.022, tongue=1.05, nose='hole', teeth_up=(1.3, 1, 1, 0, 1.2), teeth_low=(1, 1.2, 0, .9, 1.3), eyes=(1.28, .84), brow_tilt=27, pupil=.36), hair='mohawk')
BRUTE = Spec(hip=(.20, 1.06), knee=(.235, .60, .03), ankle=(.250, .150, -.01), spine=1.30, chest=1.62, neck=(2.26, .16), head=(2.30, .22), sh=(.60, 2.06), elbow=(.80, 1.56, -.02), wrist=(.86, 1.08, .08), knuckle=(.87, .88, .13), hc=(0, 2.50, .27), hs=1.36, k=1.62, limb=1.38, tz=.62)
ROLE['brute'] = dict(spec=BRUTE, skin='8fa6bf', blotch='5a4a86', eye='ffa416', hand=1.75, skull=(1.0, .88, 1.0), jaw=1.22, brow='22192c',
    torso=[(.88, .22, .20, 0), (1.04, .33, .30, .02), (1.20, .42, .38, .06), (1.38, .47, .42, .07), (1.58, .51, .40, .04), (1.80, .57, .37, .0), (2.00, .56, .33, -.02), (2.14, .44, .27, .0), (2.25, .26, .22, .08), (2.32, .15, .17, .13)],
    head=dict(underbite=.045, teeth_up=(1, 0, 1, 1, .9), teeth_low=(2.1, 1, .8, 0, 1, 2.0), eyes=(1.0, .86), brow_tilt=24, brow_w=1.25, ears=True, lid=.6))
SPITTER = Spec(hip=(.112, .72), knee=(.140, .405, .02), ankle=(.150, .095, -.005), spine=.86, chest=1.02, neck=(1.205, .02), head=(1.50, .09), sh=(.190, 1.140), elbow=(.262, .905, -.012), wrist=(.292, .672, .03), knuckle=(.300, .578, .055), hc=(0, 1.605, .10), hs=.90, limb=.94, tz=.22)
ROLE['spitter'] = dict(spec=SPITTER, skin='b7d24a', blotch='4f7a2c', eye='c6ff20', hand=1.2, skull=(1.04, .92, 1.0), jaw=.92, brow='2c3a1e',
    torso=[(.62, .13, .11, 0), (.70, .20, .19, .02), (.80, .255, .260, .055), (.90, .262, .272, .065), (.99, .228, .220, .045), (1.07, .180, .150, .012), (1.14, .152, .108, 0), (1.185, .112, .086, .006), (1.215, .070, .068, .016)],
    head=dict(nose=None, teeth_up=(0, 0, 0, 0, 0), teeth_low=(1.3, 0, 0, 0, 1.2), eyes=(1.22, 1.10), brow_tilt=20, white='f4ffb0', pupil=.34))
DUMMY = Spec()
ROLE['dummy'] = dict(spec=DUMMY, skin='c3d98c', blotch='8a7fb0', eye='4a86c8', hand=1.25, skull=(1.03, 1.06, 1.0), jaw=.92, brow='5a3322',
    torso=[(y, w * .97, d * .92, z - .006) for y, w, d, z in _W],
    head=dict(underbite=-.012, tongue=.9, teeth_up=(0, 0, 1.7, 1.6, 0, 0), teeth_low=(0, 1, 0, 0, 0), eyes=(1.38, 1.02), brow_tilt=-16, white='fff6df', pupil=.72, glow=.0, lid=.2, brow_w=1.15, look=(0, 0, 1)))

def neck(m, b, skin_c, blotch, r=.060):
    s = b.s; k = s.k; n = V(0, *s.neck); hd = V(0, *s.head)
    m.tube([n - V(0, .05, .012) * k, n, mix(n, hd, .6), hd + V(0, .06, -.012) * k], [r * 1.35 * k, r * 1.08 * k, r * k, r * 1.02 * k], skin_c, 10, 1, cap=(None, None), name='neck', tint='skin', paint=skin(blotch, k), bone=b.neckw, front=(0, 0, 1), keep=True)

def pelvis(m, b, T, c, y0, y1, tint='b', paint=None, grow=.004, sq=2.3):
    m.loft(T.rings(y0, y1, grow * b.s.k, 5, sq=sq), c, 14, 1, name='pelvis', tint=tint, bone=b.pelvis, paint=paint or cloth(k=b.s.k), cap=('soft', 'flat'), keep=True)

def floral(k=1.):
    """Resort shirt print: big pale hibiscus and leaves, multiplied onto any cloth colour."""
    base = cloth(hem=-1, k=k)
    def f(c):
        s = .125 * k; x, y = c.A / s + .5 * (np.floor(c.L / s) % 2), c.L / s; u, v = x % 1 - .5, y % 1 - .5; q = cells(x, y); a = np.arctan2(v, u) + q * 6; r = np.hypot(u, v)
        fl = r < .30 + .10 * np.cos(a * 5); lf = (np.abs(np.hypot(((x + .5) % 1 - .5), ((y + .42) % 1 - .5) * 2.4)) < .30)
        c.C *= .84; over(c, lf * .85, '5d9a8c'); over(c, fl * 1., 'ffffff'); over(c, (r < .11) * 1., 'e8a04a'); base(c)
    return f

def feet(m, b, sk, bl, left='boot', right='bare', c='4a3340', size=1.):
    for t, w in (('l', left), ('r', right)):
        if w == 'boot': boot(m, b, t, c, size=1.12 * size)
        if w == 'bare': barefoot(m, b, t, sk, bl, size=1.15 * size)

def common(m, b, R):
    from chars_props import pigeon
    with m.on(group=G['joke']): pigeon(m, b)
    with m.on(group=G['hair1']): hair_mohawk(m, b) if R.get('hair') == 'mohawk' else hair_tufts(m, b)
    with m.on(group=G['hair2']): hair_mop(m, b)

def long_arms(m, b, R, c, tint='a', cuff=None, paint=None, r=(.068, .074, .062, .052), right=.66):
    """Left sleeve goes to the wrist and belongs to the detachable forearm below the elbow. Right sleeve is chewed off."""
    k = b.s.k; sk, bl = R['skin'], R['blotch']
    arm(m, b, 'l', c, None, sleeve_to=.50, r=r, tint=tint, paint=paint, flare=1.); arm(m, b, 'r', c, None, sleeve_to=right, r=r, tint=tint, paint=paint, ragged=True); bare = b.arm['r']
    A, E, W = b.J['arm_r'], b.J['fore_r'], b.J['hand_r']; at = lambda x: mix(E, W, x * 2 - 1); q = k * b.s.limb
    m.tube([at(.55), at(.70), at(.85), W + norm(W - E) * .012 * q], [.044 * q, .047 * q, .039 * q, .037 * q], sk, 9, 2, name='arm_r', tint='skin', paint=skin(bl, k), bone=b.arm['r'], cap=(None, 'soft'), front=(0, 0, 1)); hand(m, b, 'r', sk, size=R['hand'], blotch=bl)
    m.tube([at(.80), at(.83), at(.95), at(.98)], [.043 * q, .046 * q, .044 * q, .040 * q], 'e8dcc0', 9, 1, cap=('flat', 'flat'), name='wrap_r', bone=b.arm['r'], paint=bandage(k, 'a8476a'), front=(0, 0, 1))
    E, W = b.J['fore_l'], b.J['hand_l']
    with m.on(group=G['forearm']):
        m.tube([mix(E, W, t) for t in (-.12, .05, .3, .6, .9)], [x * q for x in (.062, .067, .061, .056, .058)], c, 10, 2, name='forearm_l', tint=tint, paint=paint or cloth(hem=1, k=k), bone=b.arm['l'], cap=('soft', [(0, .8), (-.3, .001)]), front=(0, 0, 1))
        if cuff: m.tube([mix(E, W, .80), mix(E, W, .82), mix(E, W, .97)], [.060 * q, .066 * q, .068 * q], cuff, 10, 1, name='cuff_l', bone=b.arm['l'], cap=('flat', [(0, .8), (-.3, .001)]), front=(0, 0, 1), paint=cloth(seam=False, dirt=0, k=k), crease=50)
        hand(m, b, 'l', sk, size=R['hand'], blotch=bl)
    with m.on(group=G['stump'], bone='fore_l'):
        d = norm(W - E); m.tube([E, E + d * .07 * q, E + d * .10 * q], [.017 * q, .016 * q, .024 * q], IVORY, 7, 1, name='stumpbone', paint=bone_paint, cap=(None, 'round'), keep=True)

def town(m, b, R):
    """Market town after closing time: postie, brass band, clerk, washerwoman. One coat, one waistcoat."""
    T = Torso(R['torso']); k = b.s.k; sk, bl = R['skin'], R['blotch']; n = b.s.neck; c, tr = '3a6ea8', '4a4458'; h = b.s.hip[1]
    neck(m, b, sk, bl)
    m.loft(T.rings(h, n[0] - .01 * k, .004 * k, 7), 'efe3c8', 16, 1, name='shirt', bone=b.torso, paint=cloth(k=k, stripe=('9fb0c8', .03 * k, .006 * k)), cap=('soft', 'soft'), keep=True)
    pelvis(m, b, T, tr, h - .11 * k, h + .12 * k, grow=.010)
    for q, t in SIDES: leg(m, b, t, tr, sk, to=.96 if t == 'l' else .72, r=(.092, .078, .072, .074), blotch=bl, paint=cloth(hem=1, k=k, stripe=('8f86a6', .034 * k, .005 * k)), ragged=t == 'r', skin_r=(.048, .036))
    m.patch(['leg_l'], b.J['shin_l'] + V(.0, .015, .09) * k, (0, 0, 1), .09 * k, .085 * k, 'c98a4a', roll=-8, lift=.006 * k, nu=2, nv=2, name='patch', paint=cloth(seam=False, plaid=('7a3a2e', .03 * k, 'f3d9a0'), k=k), bone=b.leg['l'], lod=0)
    feet(m, b, sk, bl); coat(m, b, T, c, hem=h - .30 * k); ribs(m, b, ['shirt'], T.front(h + .19 * k, -.045 * k), (-.3, 0, 1), .10 * k, .12 * k, k=k)
    belt(m, h + .105 * k, *[x + .028 * k for x in T.at(h + .1 * k)[:2]], T.at(h + .1 * k)[2], h=.044 * k, n=14); buckle(m, T.front(h + .105 * k, 0, .040 * k), .07 * k, .056 * k)
    long_arms(m, b, R, c, cuff='3a2a44')
    with m.on(group=G['kit1']): sash(m, b, T)
    with m.on(group=G['kit2']): crossbelts(m, b, T)
    with m.on(group=G['kit3']): waistcoat(m, b, T, '8a4a3a', stripe=('c98a5a', .028 * k, .006 * k))
    with m.on(group=G['kit4']): apron(m, b, T, 'efe2ea', hem=h - .27 * k, top=n[0] - .10 * k, lift=.062)
    with m.on(group=G['tie']): necktie(m, b, T)
    with m.on(group=G['face']): spectacles(m, b)
    with m.on(group=G['hat1']): town_hat(m, b, 'postie', c)
    with m.on(group=G['hat2']): town_hat(m, b, 'shako', c)
    with m.on(group=G['hat3']): town_hat(m, b, 'bowler', '3b2f3f', 'a8433a')
    with m.on(group=G['hat4']): town_hat(m, b, 'scarf', 'd8503f')
    common(m, b, R)

def pier(m, b, R):
    """End of the pier: sailor, entertainer, ticket seller, fishmonger. Striped jumper, braces, big boots."""
    T = Torso(R['torso']); k = b.s.k; sk, bl = R['skin'], R['blotch']; n = b.s.neck; c, tr = 'f3ead6', '3f5a9a'; h = b.s.hip[1]; st = lambda q: (over(q, (np.sin(q.L / k * 2 * pi / .062) > .1) * 1., '55607a'), cloth(hem=1, k=k)(q))
    neck(m, b, sk, bl)
    m.loft(T.rings(h - .015 * k, n[0] - .008 * k, .007 * k, 8, flare=.024 * k), c, 18, 1, name='shirt', tint='a', bone=b.coat, paint=st, cap=([(0, .93), (-.03, .001)], 'soft'), keep=True)
    m.loft([(n[0] - .022 * k, .082 * k, .078 * k, n[1] + .006 * k), (n[0] + .012 * k, .076 * k, .074 * k, n[1] + .010 * k)], c, 12, 1, cap=('flat', 'flat'), name='collar', tint='a', bone=b.torso, lod=1)
    ribs(m, b, 'shirt', T.front(h + .23 * k, -.085 * k), (-.55, 0, 1), .125 * k, .145 * k, k=k); m.stitch(T.front(h + .36 * k, .05 * k, .01 * k), T.front(h + .27 * k, .11 * k, .01 * k), 5, 'shirt', .014 * k)
    pelvis(m, b, T, tr, h - .11 * k, h + .05 * k, grow=.006)
    for q, t in SIDES: leg(m, b, t, tr, sk, to=.94 if t == 'l' else .60, r=(.098, .092, .088, .096), blotch=bl, ragged=t == 'r', skin_r=(.048, .036))
    m.patch(['leg_l'], b.J['thigh_l'] + V(.01, -.20, .09) * k, (.1, 0, 1), .085 * k, .08 * k, 'e8c04a', roll=10, lift=.007 * k, nu=2, nv=2, name='patch', paint=cloth(seam=False, dots=('c8432f', .02 * k, .25), k=k), bone=b.leg['l'], lod=0)
    feet(m, b, sk, bl, c='c8823a'); long_arms(m, b, R, c, paint=st, r=(.066, .070, .058, .050))
    with m.on(group=G['kit1']): sailor_collar(m, b, T)
    with m.on(group=G['kit2']): ruff(m, b); braces(m, b, T, 'ffcf3a')
    with m.on(group=G['kit3']): waistcoat(m, b, T, 'b8323c', stripe=('f0c04a', .034 * k, .008 * k)); bowtie(m, b, T, '3a62b8')
    with m.on(group=G['kit4']): apron(m, b, T, 'f2c02e', hem=h - .24 * k, top=n[0] - .09 * k)
    with m.on(group=G['tie']): ticket_roll(m, b, T, h + .18 * k)
    with m.on(group=G['face']): clown_face(m, b)
    with m.on(group=G['hat1']): town_hat(m, b, 'sailor', 'fbf5e6')
    with m.on(group=G['hat2']): town_hat(m, b, 'tiny', '5b3a9a')
    with m.on(group=G['hat3']): town_hat(m, b, 'boater', 'f2d68a')
    with m.on(group=G['hat4']): town_hat(m, b, 'souwester', 'f2c02e')
    from chars_props import ice_cone
    with m.on(group=G['joke']): ice_cone(m, b)
    with m.on(group=G['hair1']): hair_mohawk(m, b) if R.get('hair') == 'mohawk' else hair_tufts(m, b)
    with m.on(group=G['hair2']): hair_clown(m, b)

def lifebuoy(m, b, T):
    """A life ring worn as a sash, because the belly did not fit through it."""
    n = 20 if m.q == 0 else 12 if m.q == 1 else 8; C = V(0, 1.78, .02); Q = rot('z', 38) @ rot('x', 4); P = []
    for a in np.linspace(0, 2 * pi, n + 1): p = Q @ V(sin(a) * .74, 0, cos(a) * .52); P.append(C + p)
    m.tube(P, [(.085, .085)] * (n + 1), 'fff4e0', 9, 1, cap=(None, None), front=Q @ V(0, 1, 0), name='buoy', bone=b.torso, keep=True, brush=.5, paint=lambda q: over(q, (np.sin(q.V * 2 * pi * 4) > .1) * 1., 'f0502f'))

def crate_shoulders(m, b):
    """Pool tiles and plumbing strapped on as armour."""
    for q, t in SIDES:
        s = b.J['arm_' + t]
        with m.on(bone='arm_' + t, tag='armour_'):
            m.ball(s + V(q * .045, .0, 0), (.24, .25, .25), '7d8798', 12, 6, R=rot('z', -q * 30), part=(-5, 90), name='plate', paint=metal(1.6), keep=True)
            for i in range(3): a = s + V(q * (.02 + .10 * i), .24 - .05 * i, 0); m.tube([a, a + V(q * .05, .13, -.02)], [.040, .034], 'c9783a', 7, 1, name='pipe', paint=metal(1.6), cap=('flat', [(0, 1.2), (.4, 1.2), (.4, .8), (-.2, .001)]), crease=45, lod=1, keep=i == 1)

def hivis(m, b, T):
    k = b.s.k; y0, y1 = b.s.hip[1] + .13 * k, b.s.neck[0] - .02 * k
    with m.on(tag='hivis_'):
        rg = [(y, *(x + .018 * k for x in T.at(y)[:2]), T.at(y)[2], 0, 2.3) for y in np.linspace(y0, y1, 6)]
        m.shell(rg, 'ff7a1a', n=14, gap=.42, thick=.012 * k, name='body', bone=b.torso, keep=True, glow=.01, paint=lambda q: (cloth(k=k, dirt=.2)(q), over(q, ((np.abs(q.Y - mix(y0, y1, .28)) < .016 * k) | (np.abs(np.abs(q.X) - .10 * k) < .014 * k)) * 1., 'f4ffd0'), setattr(q, 'G', ((np.abs(q.Y - mix(y0, y1, .28)) < .016 * k) | (np.abs(np.abs(q.X) - .10 * k) < .014 * k)) * .25)))

def bits(*names): return sum(1 << G[n] for n in names)
FULL = ('forearm',)
VARIANTS = {}
_c = lambda n, g, *t: (n, bits(*g.split()), *t)
VARIANTS['town'] = [_c('postie', 'kit1 hat1 hair1 forearm', '3a6ea8', '4a4458'), _c('postie', 'kit1 hat1 hair2 stump', '2f8a7a', '3d3a55', 'b9c98a'), _c('postie', 'kit1 hair1 tie forearm', '3a6ea8', '6a5a4a', '8fbfa6'), _c('bandsman', 'kit2 hat2 hair1 forearm', 'd23c3c', '2f3350'), _c('bandsman', 'kit2 hat2 stump', '3f8f5a', '2f3350', 'c3c792'), _c('bandsman', 'kit2 hair2 forearm', 'd23c3c', '2f3350', 'a4c480'), _c('bandsman', 'kit2 joke hair1 forearm', 'e0852c', '2f3350', '93b6a0'),
    _c('clerk', 'kit3 hat3 face tie hair1 forearm', '7a6048', '4a3f52'), _c('clerk', 'kit3 hat3 tie forearm', '5a5f78', '3a3548', 'b9b784'), _c('clerk', 'kit3 face tie hair1 stump', '8a4a6a', '4a3f52', '9ab88a'), _c('washer', 'kit4 hat4 forearm', '9a5ab0', '5a4a68', 'a8bf9a'), _c('washer', 'kit4 hat4 hair2 forearm', '3f9aa0', '5a4a68'), _c('washer', 'kit4 hat4 stump', 'c8803a', '4a4458', 'c0b98e')]
VARIANTS['pier'] = [_c('sailor', 'kit1 hat1 hair1 forearm', 'fbf5e6', '3f5a9a'), _c('sailor', 'kit1 hat1 stump', 'c8e0ee', '2f3f70', 'b9c98a'), _c('sailor', 'kit1 hat1 forearm', 'fbf5e6', 'e8e0cc', '8fbfa6'), _c('entertainer', 'kit2 hat2 hair2 face forearm', 'ff9ac0', '3fb0a8'), _c('entertainer', 'kit2 hair2 face forearm', '9ae06a', '8a4ac0', 'e6d8c0'), _c('entertainer', 'kit2 hat2 hair2 face stump', '7fd0ff', 'e8642c', 'c3c792'), _c('entertainer', 'kit2 joke hair2 face forearm', 'ffd23f', 'd23c5a', 'a4c480'),
    _c('tickets', 'kit3 hat3 tie hair1 forearm', 'fbf0dc', '4a3a4a'), _c('tickets', 'kit3 hat3 tie forearm', 'd8e8d0', '3a3f58', '9ab88a'), _c('tickets', 'kit3 tie hair1 stump', 'fbf0dc', '5a4a38', 'c0b98e'), _c('fishmonger', 'kit4 hat4 forearm', '8fc0d8', '3a5a5a', 'a8bf9a'), _c('fishmonger', 'kit4 hat4 stump', 'e8b0a0', '4a4a58'), _c('fishmonger', 'kit4 hair1 forearm', '8fc0d8', '3a5a5a', '93b6a0')]
OUTFIT = {'town': town, 'pier': pier}
def variants(role, theme):
    v = VARIANTS.get(f'{role}_{theme}') or VARIANTS[theme]
    if role == 'runner' and theme in ('town', 'pier'):          # the runner's spikes would come through every hat
        v = [(r[0], r[1] & ~bits('hair1') if r[1] & bits('hat1', 'hat2', 'hat3', 'hat4') else r[1], *r[2:]) for r in v]
    sk = ROLE[role].get('skins')
    return [(*x[:4], sk[i * 3 % len(sk)]) for i, x in enumerate(v)] if sk else v

LIMIT = dict(walker=(12900, 3750, 1340), runner=(12850, 3780, 1330), brute=(12750, 3840, 1340), spitter=(12000, 3600, 1345), dummy=(11300, 3420, 1400))     # cells near, mid, far; about 5 % are gone in the file
def build(role, theme, q):
    R = ROLE[role]; b = Body(R['spec']); b.footsize = 1.38 if role == 'brute' else 1.; m = Model(q, R['spec'].k)
    head(m, b, R['skin'], R['eye'], jaw_w=R['jaw'], brow=R['brow'], blotch=R['blotch'], skull=R['skull'], **R.get('head', {}))
    (OUTFIT.get(f'{role}_{theme}') or OUTFIT[theme])(m, b, R)
    face_marks(m, b, R)
    return fit(m, LIMIT[role]), b

def face_marks(m, b, R):
    h, k = H(b)
    if m.q: return
    m.stitch(h(-.10, .145, .13), h(-.015, .108, .165), 5, 'head_skull', .014 * k, '4a1f3c', .0032 * k)
    m.stitch(h(.115, -.062, .13), h(.06, -.075, .165), 4, 'jaw_bowl', .012 * k, '4a1f3c', .003 * k)
    for q in (1, -1): m.stroke([h(q * .035, .005, .165), h(q * .078, -.004, .165), h(q * .125, .018, .13)], .004 * k, '5d3a6b', 'head_skull', .55, .8)

import chars_cast as CAST          # last: it builds on everything above
OUTFIT.update(CAST.OUTFIT); VARIANTS.update(CAST.VARIANTS)
