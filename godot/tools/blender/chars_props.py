"""Floats, hats and tools of the three maps. Rule: a prop belongs to one map only, see chars_cast.py. All sizes in metres of a normal zombie, times b.s.k."""
from chars_outfits import *

shine = lambda q, a=1.: mul(q, smooth(.70, 1, np.sin(q.N[..., 0] * 4 + q.N[..., 1] * 2 + .6)) * a, (1.35, 1.32, 1.28))
def wood(q): mul(q, clamp(np.sin(q.A * 260 + 5 * np.sin(q.L * 22))) * .7, (.70, .62, .54)); mul(q, clamp(wave(q, .8, 3) - .3), (1.2, 1.15, 1.05))
def rope(q): mul(q, clamp(np.sin(q.L * 190 + q.A * 90)), (.62, .55, .5))
rubber = shine

# ================================================================ RESORT: pool floats
def thin(m, names, tol=.0085):
    """Fewer rows on near parts that sit under fur or a coat anyway."""
    for p in m.parts:
        if m.q == 0 and p.name.startswith(names): p.P = simplify(p.P, tol)

def tube_ring(m, b, T, y, R, c, paint, n=18, bob=.012, name='tube', gap=.75):
    """Inflatable ring around the body at height y. Returns point(angle, up, out): 0 = in front, + = the character's left."""
    k = b.s.k; w, d, z = T.at(y); n = n if m.q == 0 else 12 if m.q == 1 else 8; on = lambda a, r=0.: V(sin(a) * (w + R * gap + r), y + bob * sin(a * 2 + 1) * k, z + cos(a) * (d + R * gap + r))
    m.tube([on(a) for a in np.linspace(0, 2 * pi, n + 1)], [R] * (n + 1), c, 9, 1, cap=(None, None), front=(0, 1, 0), name=name, shade=.5, paint=paint, bone=b.torso, keep=True, brush=.5, lo=6, lo2=4)
    return lambda a, up=0., out=0.: on(a, out) + V(0, up, 0)

def doughnut(m, b, T, y, R=.092, icing='ff8fc0'):
    """Somebody has already had a bite."""
    k = b.s.k; w, d, z = T.at(y); col = ('fff6e0', '4fd0e8', 'ffe04a', '8a5ae0')
    def p(q):
        a = np.arctan2(q.X / w, (q.Z - z) / d); top = (q.Y - y) / R + .20 * np.sin(a * 9) + .10 * np.sin(a * 5 + 1); mul(q, clamp(wave(q, k, 2)), (.86, .80, .74)); over(q, smooth(-.18, -.10, top), icing); shine(q, .6)
        x_, y_ = a * (w + R) / (.040 * k), q.U * 2 * pi * R / (.040 * k); r = cells(x_, y_, 4.); t = r * 6.28; u, v = x_ % 1 - .5, y_ % 1 - .5; s = (np.abs(u * np.cos(t) + v * np.sin(t)) < .34) & (np.abs(-u * np.sin(t) + v * np.cos(t)) < .12) & (top > .05)
        for i, c in enumerate(col): over(q, s & (r * 4 % 4 >= i) & (r * 4 % 4 < i + 1), c)
    with m.on(tag='nut_'): tube_ring(m, b, T, y, R, 'c98a4c', p)

def flamingo(m, b, T, y, R=.074, side=.62, c='ff7db4'):
    k = b.s.k
    with m.on(tag='flam_'):
        at = tube_ring(m, b, T, y, R, c, lambda q: (shine(q), over(q, smooth(.4, .9, np.sin(q.V * 2 * pi * 9)) * (q.N[..., 1] > .1) * .35, 'ffc0dc')))
        o = at(side, R * .5, .01 * k); f = V(sin(side), 0, cos(side)); P = lambda u, v: o + f * u * k + V(0, v * k, 0)
        m.tube([P(0, -.02), P(.030, .07), P(.012, .15), P(-.012, .22), P(.018, .285), P(.060, .285)], [.040 * k, .034 * k, .028 * k, .026 * k, .030 * k, .030 * k], c, 8, 1, front=norm(np.cross(f, V(0, 1, 0))), name='neck', bone='spine', paint=shine, keep=True)
        m.ball(P(.062, .290), (.044 * k, .042 * k, .044 * k), c, 9, 6, name='head', bone='spine', paint=shine, keep=True)
        m.tube([P(.090, .290), P(.140, .270), P(.158, .215)], [.026 * k, .024 * k, .006 * k], 'fff0dc', 7, 1, front=norm(np.cross(f, V(0, 1, 0))), name='beak', bone='spine', paint=lambda q: over(q, (q.V > .55) * 1., '1c1420'), keep=True)
        g = np.cross(f, V(0, 1, 0))
        for q in (1, -1): m.dot(P(.075, .305) + g * q * .040 * k, .013 * k, '1a1020', 'flam_head')
        t = at(side + pi, R * .7, .01 * k); m.tube([t, t - f * .06 * k + V(0, .06, 0) * k, t - f * .07 * k + V(0, .13, 0) * k], [(.05 * k, .03 * k), (.055 * k, .025 * k), .006 * k], 'ffa8cf', 6, 1, name='tail', bone='spine', lod=1)

def crab(m, b, T, y, R=.076, c='f2502c'):
    k = b.s.k
    with m.on(tag='crab_'):
        at = tube_ring(m, b, T, y, R, c, lambda q: (shine(q), over(q, (q.N[..., 1] < -.25) * .9, 'ffc07a'), over(q, smooth(.30, .22, np.hypot(q.A / k / .06 % 1 - .5, q.L / k / .09 % 1 - .5)) * (q.N[..., 1] > .3) * .5, 'ffd08a')))
        for q in (1, -1):
            e = at(q * .20, R * .75, .01 * k); m.tube([e, e + V(q * .006, .075, .02) * k], [.013 * k, .011 * k], c, 5, 1, name='stalk', bone='spine', lod=1); m.ball(e + V(q * .008, .095, .024) * k, .030 * k, 'fff8e6', 8, 6, name='eye', bone='spine', keep=True, paint=lambda p, o=e + V(q * .008 - q * .008, .095, .054) * k: over(p, (np.linalg.norm(p.P - o, axis=-1) < .015 * k) * 1., '1a1020'))
            a = q * .86; o = at(a, R * .55, .02 * k); u = norm(V(sin(a) * .5, 1, cos(a) * .7)); s = norm(np.cross(u, V(cos(a), 0, -sin(a)))); w = np.cross(u, s)
            m.ball(o + u * .085 * k, (.056 * k, .066 * k, .044 * k), c, 8, 5, name='fist', bone='spine', paint=shine, keep=True)
            for j, l in ((1, .115), (-1, .085)): m.tube([o + u * .110 * k + w * j * .030 * k, o + (u * .155 + w * j * .052) * k, o + (u * (.115 + l) + w * j * .014) * k], [.032 * k, .027 * k, .003 * k], c, 5, 1, name='claw', bone='spine', paint=lambda p: (shine(p), over(p, smooth(.7, .95, p.V), 'ffe0b0')), keep=j > 0)

def armbands(m, b, c='ff8a1f', c2='fff3dc', at=.50, R=.142, L=.150):
    """One fat cushion per arm, on top of the sleeve."""
    k = b.s.k
    with m.on(tag='wing_'):
        for q, t in SIDES:
            A, E = b.J['arm_' + t], b.J['fore_' + t]; d = norm(E - A); o = mix(A, E, at); h = L * k / 2
            m.tube([o - d * h, o - d * h * .80, o + d * h * .80, o + d * h], [R * k * x for x in (.74, .98, .98, .74)], c, 11, 1, cap=('flat', 'flat'), tol=.3, crease=75, name=f'float_{t}', bone='arm_' + t, keep=True, brush=.5, paint=lambda p: (over(p, (np.sin(p.U * 2 * pi * 4) > .30) * 1., c2), shine(p, .7), mul(p, smooth(.10, .02, np.abs(p.V - .5)) * .5, (.7, .62, .66))))

# ---- hotel staff
def frill_cap(m, b, c='fdf8f0'):
    """Housekeeping: a stiff lace crest from ear to ear."""
    h, k = H(b); n = 13 if m.q == 0 else 7 if m.q == 1 else 5; A = np.linspace(-1.18, 1.18, n)
    with m.on(tag='hat_', bone='hat'):
        m.tube([h(sin(a) * .185, .035 + cos(a) * .185, .035) for a in A], [((.046 if i % 2 else .062) * k * (.55 + .45 * cos(a)), .011 * k) for i, a in enumerate(A)], c, 6, 1, front=(0, 0, 1), sq=3., cap=('flat', 'flat'), name='lace', keep=True, tol=.2, paint=lambda q: (mul(q, lines(q.L / k, .032, .008), (.76, .72, .84)), over(q, (np.abs(np.abs(q.X) * 0 + np.hypot(q.X - b.s.hc[0], q.Y - b.s.hc[1] - .035 * k) - .176 * k) < .012 * k) * 1., '3a3350')))
        for q in (1, -1): m.tube([h(q * .15, .09, -.10), h(q * .11, .0, -.19), h(q * .13, -.14, -.20)], [(.022 * k, .006 * k), (.030 * k, .006 * k), (.024 * k, .004 * k)], c, 4, 1, front=(q * .4, 0, -1), name='ribbon', lod=1)

def bell_hat(m, b):
    """Reception: please ring. Nobody comes."""
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.150, .116, .116, -.015), (.176, .116, .116, -.015), (.180, .100, .100, -.015), (.205, .100, .100, -.015), (.250, .078, .078, -.015), (.278, .034, .034, -.015)], 'f0b53a', 16, tilt=7, sub=1, crease=48, paint=lambda q: (metal(k)(q), over(q, (q.V < .34) * 1., '2a2036')))
        m.tube([p(0, .272, -.015), p(0, .305, -.015)], [.010 * k, .010 * k], 'd8d3c8', 6, 1, name='pin', bone='hat', lod=1); m.ball(p(0, .312, -.015), (.024 * k, .014 * k, .024 * k), 'fff0c8', 8, 4, name='knob', bone='hat', keep=True)
        m.tube([p(.112, .16, -.01), h(.178, .03, .03), h(.10, -.13, .09), h(0, -.16, .12), h(-.10, -.13, .09), h(-.178, .03, .03), p(-.112, .16, -.01)], [(.008 * k, .003 * k)] * 7, '2a1f2c', 3, 1, name='strap', bone='head', lod=0)

def cloche(m, b):
    """Room service: silver dome with a plate for a brim. Nobody dares to lift it."""
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.150, .236, .232, -.012), (.158, .240, .236, -.012), (.168, .178, .176, -.012), (.215, .172, .170, -.012), (.275, .130, .128, -.012), (.308, .06, .06, -.012)], 'ccd4e4', 18, tilt=-8, sub=1, crease=50, cap=([(-.04, .72), (.04, .001)], 'soft'), paint=lambda q: (metal(k)(q), over(q, (np.abs(q.V - .30) < .02) * 1., 'e8b84a')))
        m.tube([p(0, .305, -.012), p(0, .328, -.012), p(0, .345, -.012), p(0, .366, -.012)], [.010 * k, .012 * k, .026 * k, .010 * k], 'e8b84a', 8, 1, name='knob', bone='hat', paint=metal(k), keep=True)

def visor(m, b, c='fff6e2', peak='22b8a8'):
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.108, .176, .170, -.015), (.150, .172, .166, -.016)], c, 14, tilt=-4, cap=('flat', 'flat'), crease=45, paint=cloth(seam=False, folds=.2, dirt=0, k=k))
        m.ball(p(0, .122, .180), (.158 * k, .014 * k, .125 * k), peak, 12, 4, name='peak', bone='hat', keep=True, paint=shine)

def turban(m, b, c='f6f0ea'):
    """Spa towel, wound twice, tucked in once."""
    h, k = H(b); t = lambda q: (cloth(seam=False, folds=1., dirt=0, k=k)(q), mul(q, (cells(q.A / k / .007, q.L / k / .007) > .6) * .35, (.86, .84, .92)))
    with m.on(tag='hat_', bone='hat'):
        m.ball(h(0, .150, -.025), (.186 * k, .115 * k, .182 * k), c, 14, 7, R=rot('x', -10), name='wrap', keep=True, paint=t)
        m.tube([h(-.165, .085, .03), h(-.10, .110, .135), h(.02, .175, .165), h(.07, .245, .085), h(.03, .290, -.02)], [(.032 * k, .024 * k), (.044 * k, .028 * k), (.050 * k, .032 * k), (.044 * k, .034 * k), (.012 * k, .012 * k)], c, 7, 2, front=(0, .4, 1), name='twist', keep=True, paint=t)

def blazer(m, b, T, c, lapel, tint='a', gap=None, hem=-.02):
    k = b.s.k; n = b.s.neck; h = b.s.hip[1]; ys = [(h + hem * k, .036), (h + .10 * k, .022), (h + .22 * k, .020), (n[0] - .15 * k, .024), (n[0] - .05 * k, .022), (n[0] - .005 * k, .012)]
    with m.on(tag='blazer_'):
        m.shell([(y, *(x + g * k for x in T.at(max(y, h - .02 * k))[:2]), T.at(max(y, h - .02 * k))[2], 0, 2.3) for y, g in ys], c, n=14, gap=gap or (lambda t: .50 - .38 * smooth(0, .35, t) + .36 * smooth(.55, 1, t)), thick=.014 * k, name='body', tint=tint, bone=b.coat, keep=True, paint=cloth(hem=-1, k=k))
        for q in (1, -1): m.tube([V(q * .070 * k, n[0] + .026 * k, n[1] + .01 * k)] + [T.front(n[0] + y * k, q * x * k, .032 * k) for y, x in ((-.03, .086), (-.13, .094), (-.26, .034))], [(.020 * k, .009 * k), (.036 * k, .009 * k), (.036 * k, .009 * k), (.007 * k, .005 * k)], lapel, 5, 1, front=(0, .1, 1), name='lapel', bone=b.torso, lod=1, keep=True, paint=cloth(seam=False, dirt=0, k=k))
        for i in range(2): button(m, T.front(h + (.10 + .09 * i) * k, .02 * k, .030 * k), (0, 0, 1), .015 * k, bone=b.torso)

def napkin(m, b, c='fffaf0'):
    """White cloth over the right forearm, folded with pride."""
    k = b.s.k; E, W = b.J['fore_r'], b.J['hand_r']; o = mix(E, W, .52); x = norm(np.cross(W - E, V(0, 0, 1)))
    with m.on(tag='nap_', bone='fore_r'):
        P = [o + V(-.078, -.17, .0) * k, o + V(-.082, -.02, .005) * k, o + V(-.052, .072, .02) * k, o + V(.030, .078, .03) * k, o + V(.066, .0, .03) * k, o + V(.070, -.12, .03) * k]
        m.tube(P, [(.010 * k, .062 * k), (.012 * k, .066 * k), (.013 * k, .064 * k), (.013 * k, .062 * k), (.012 * k, .066 * k), (.009 * k, .060 * k)], c, 6, 1, front=(0, 0, 1), sq=3.2, cap=('flat', 'flat'), name='cloth', keep=True, paint=lambda q: (cloth(seam=False, dirt=.2, k=k)(q), over(q, (np.abs(q.V - .06) < .018) | (np.abs(q.V - .94) < .018), 'c8323c')))

def duster(m, b, c='ff9a3a'):
    """Feather duster behind the apron strings."""
    k = b.s.k; y = b.s.hip[1] + .06 * k; o = V(-.20 * k, y, -.09 * k); d = norm(V(-.42, 1, -.30))
    with m.on(tag='duster_', bone='spine'):
        m.tube([o - d * .12 * k, o + d * .20 * k], [.012 * k, .011 * k], '8a4a2e', 6, 1, name='stick', paint=wood, keep=True); e = o + d * .30 * k
        p = m.ball(e, (.075 * k, .115 * k, .075 * k), c, 10, 6, R=rot('z', 22) @ rot('x', -16), name='fluff', keep=True, paint=hairpaint); p.P = e + (p.P - e) * (1 + .16 * np.sin(np.arange(p.P.shape[1]) * 2.6))[None, :, None] if m.q == 0 and p.P.shape[1] > 8 else p.P

def rescue_can(m, b, T, c='ff4a2a'):
    """The torpedo shaped buoy of a lifeguard, on its strap across the back."""
    k = b.s.k; y = b.s.hip[1] + .30 * k; d = norm(V(.75, 1, 0)); o = V(0, y, -T.at(y)[1] - .070 * k)
    with m.on(tag='can_', bone='chest'):
        m.tube([o - d * .30 * k, o - d * .22 * k, o + d * .22 * k, o + d * .30 * k], [(.040 * k, .036 * k), (.078 * k, .058 * k), (.078 * k, .058 * k), (.040 * k, .036 * k)], c, 10, 1, cap=('soft', 'soft'), front=(0, 0, 1), name='buoy', keep=True, paint=lambda q: (shine(q), over(q, (np.abs(q.V - .5) < .07) * 1., 'fff4e0')))
    sash(m, b, T, 'ffd23f', bag=False, side=-1)

def skimmer(m, b, T, c='c8d0dc'):
    """Pool net on the back. Has caught hair, a plaster and something with a pulse."""
    k = b.s.k; y = b.s.hip[1] + .28 * k; d = norm(V(-.50, 1, -.06)); o = V(.03 * k, y, -T.at(y)[1] - .040 * k); e = o + d * .56 * k; s = norm(V(1, .50, 0)); N = 11 if m.q == 0 else 8 if m.q == 1 else 6
    with m.on(tag='net_', bone='chest'):
        m.tube([o - d * .34 * k, e], [.012 * k, .012 * k], c, 6, 1, name='pole', paint=metal(k), keep=True); f = np.cross(s, d); C = e + d * .115 * k; L = [C + (s * sin(a) * .13 + d * -cos(a) * .115) * k for a in np.linspace(0, 2 * pi, N)]
        m.tube(L, [.012 * k] * N, '2a6fd0', 5, 1, cap=(None, None), front=f, name='hoop', keep=True)
        m.add(np.array([[C + (p - C) * r + f * z * k for p in L] for r, z in ((.98, .004), (.6, -.05), (.01, -.06), (.6, -.045), (.98, .012))]), '7fd8ff', True, 'net', keep=True, paint=lambda q: over(q, np.maximum(lines(q.X / k * .8 + q.Y / k * .6, .022, .005), lines(q.X / k * .6 - q.Y / k * .8, .022, .005)), 'f4fbff'))

def robe(m, b, T, c='f4ece4', c2='8fd0c8'):
    """Spa bathrobe that gave up around the belly."""
    k = b.s.k; n = b.s.neck; h = b.s.hip[1]; ys = [(h - .24 * k, .080), (h - .12 * k, .058), (h, .040), (h + .14 * k, .020), (h + .28 * k, .018), (n[0] - .05 * k, .026), (n[0] - .005 * k, .016)]
    with m.on(tag='robe_'):
        m.shell([(y, *(x + g * k for x in T.at(max(y, h))[:2]), T.at(max(y, h))[2], 0, 2.3) for y, g in ys], c, n=15, gap=lambda t: .92 - .22 * smooth(.45, 1, t), thick=.018 * k, name='body', bone=b.coat, keep=True, paint=lambda q: (cloth(hem=-1, k=k, dirt=.5)(q), mul(q, (cells(q.A / k / .009, q.L / k / .009) > .6) * .3, (.88, .86, .93))))
        for q in (1, -1): m.tube([V(q * .06 * k, n[0] + .030 * k, -.02 * k), T.front(n[0] - .03 * k, q * .098 * k, .030 * k), T.front(n[0] - .13 * k, q * .135 * k, .026 * k)], [(.030 * k, .014 * k), (.040 * k, .015 * k), (.026 * k, .012 * k)], c2, 6, 1, front=(q * .3, .2, 1), name='collar', bone=b.torso, keep=True, paint=cloth(seam=False, dirt=0, k=k))
        for q in (1, -1): p = V(q * (T.at(h + .16 * k)[0] + .020 * k), h + .15 * k, .04 * k); m.tube([p, p + V(q * .025, -.10, .02) * k, p + V(q * .02, -.24, .0) * k], [(.010 * k, .020 * k), (.010 * k, .022 * k), (.012 * k, .026 * k)], c2, 5, 1, front=(0, 0, 1), name='belt', bone=b.coat, lod=1)

def luggage(m, b, T):
    """Porter: a trunk on the back, a suitcase on one shoulder, all lost."""
    n = b.s.neck; y = 2.06
    with m.on(tag='bags_', bone='chest'):
        z = -T.at(1.80)[1] - .22; m.box(V(-.05, y, z), (.94, .86, .36), '8a4f2e', rot('z', 5), .16, name='trunk', keep=True, paint=lambda q: (leather(1.6)(q), over(q, (np.abs(np.abs(q.X + .05) - .26) < .035) * 1., 'd8a24a'), over(q, (np.abs(q.Y - y - .02) < .012) * .8, '3a1f22')))
        for i, (x, yy, c) in enumerate(((-.40, .10, 'ffd23f'), (.32, -.12, '3fc0c8'), (.02, .16, 'f0502f'))): m.patch('bags_trunk', V(x, y + yy, z - .2), (0, 0, -1), .20, .13, c, roll=(-14, 9, 20)[i], lift=.008, nu=1, nv=1, name='sticker', lod=0, paint=lambda q: over(q, (np.abs(q.V - .5) < .16) * 1., 'fff6e2'))
        for q in (1, -1): m.tube([V(q * .26, y - .28, z + .12), T.front(1.62, q * .30, .03), T.front(1.88, q * .27, .03), V(q * .26, n[0] - .06, -.02), V(q * .26, y + .14, z + .16)], [(.040, .012)] * 5, '5a3424', 4, 2, front=(0, 0, 1), name='strap', bone=b.torso, keep=True, paint=leather(1.6))
    with m.on(tag='case_', bone='shoulder_l'):
        o = b.J['arm_l'] + V(-.03, .27, -.06); Q = rot('z', -14) @ rot('y', 12); m.box(o, (.46, .28, .20), '2f7f86', Q, .2, name='body', keep=True, paint=lambda q: (leather(1.6)(q), over(q, (np.abs(q.V - .5) < .05) * 1., 'f0d9a8'))); m.tube([o + Q @ V(-.09, .14, 0), o + Q @ V(-.06, .20, 0), o + Q @ V(.06, .20, 0), o + Q @ V(.09, .14, 0)], [.016] * 4, '3a2330', 5, 1, front=(0, 0, 1), name='grip', lod=1)

# ================================================================ TOWN
def pigeon(m, b, c='8b93ab'):
    """It lives there now."""
    h, k = H(b); o = h(.02, .225, -.01); Q = rot('y', 28); p = lambda *a: o + Q @ (V(*a) * k)
    with m.on(tag='bird_', bone='hat'):
        m.ball(p(0, 0, 0), (.062 * k, .058 * k, .098 * k), c, 10, 6, R=Q @ rot('x', -14), name='body', keep=True, paint=lambda q: over(q, (np.abs(q.V - .55) < .06) * (q.Z < o[2]) * 1., '3b3f55'))
        m.tube([p(0, .02, .055), p(0, .075, .085), p(0, .105, .092)], [.040 * k, .030 * k, .030 * k], '5a8f86', 7, 1, name='neck', keep=True, cap=(None, None)); m.ball(p(0, .118, .096), .038 * k, '5d6684', 8, 5, name='head', keep=True); m.tube([p(0, .112, .128), p(0, .100, .172)], [.014 * k, .003 * k], 'f0a03a', 4, 1, name='beak', lod=1)
        for q in (1, -1): m.dot(p(q * .034, .124, .110), .010 * k, 'ff9a2a', 'bird_head')
        m.tube([p(0, .005, -.07), p(0, -.012, -.15), p(0, -.018, -.175)], [(.040 * k, .016 * k), (.050 * k, .008 * k), (.046 * k, .005 * k)], '4a4f68', 5, 1, front=Q @ V(0, 1, 0), name='tail', keep=True)
        for i in range(4): a = i * 90 + 20; m.tube([h(sin(radians(a)) * .06, .165, cos(radians(a)) * .06 - .01), h(sin(radians(a)) * .12, .185, cos(radians(a)) * .115 - .01)], [.016 * k, .006 * k], 'c9a04a', 3, 1, name='nest', lod=0, paint=straw)

def cape(m, b, T, c, y0, grow=.05, gap=.55, rag=.05, tint=0, name='cape'):
    """Short shoulder cape. Follows the upper arms a little."""
    k = b.s.k; n = b.s.neck; sx = b.s.sh[0]
    def w(p):
        o = b.torso(p)
        for q, t in SIDES:
            a = float(smooth(.55, 1.05, p[0] * q / sx)) * .5
            if a > .01: o = {i: v * (1 - a) for i, v in o.items()}; o['shoulder_' + t] = a
        return o
    top = n[0] - .005 * k; rg = [(y0, sx + .10 * k, T.at(y0)[1] + (grow + .02) * k, T.at(y0)[2]), (mix(y0, top, .45), sx + .085 * k, T.at(mix(y0, top, .45))[1] + grow * k, 0), (mix(y0, top, .78), sx * .80, T.at(mix(y0, top, .75))[1] + .03 * k, 0), (top, .10 * k, .095 * k, n[1])]
    m.shell([(*r, 0, 2.2) for r in rg], c, n=15, gap=lambda t: gap * (1 - .5 * t), thick=.016 * k, name=name, tint=tint, bone=w, keep=True, paint=cloth(hem=-1, k=k), edge=lambda a, t: -rag * k * abs(sin(a * 4.3 + 1)) if t < .05 else 0)

def cowl(m, b, T, c='2b2734'):
    """Headsman's hood, open at the face, with its cape."""
    h, k = H(b); sy = .9; rows = [(-.175, .200, .185, .0, 1.05), (-.10, .208, .200, .0, .98), (.0, .212, .208, -.005, .86), (.09, .206, .206, -.010, .80), (.150, .172, .185, -.015, .55), (.200, .105, .130, -.03, .3), (.232, .030, .050, -.05, .2)]
    with m.on(tag='hat_', bone='head'):
        m.shell([(h(0, y * sy, 0)[1], a * k, d * k, h(0, 0, z)[2], 0, 2.1) for y, a, d, z, _ in rows], c, n=14, gap=lambda t: float(np.interp(t * (len(rows) - 1), range(len(rows)), [r[4] for r in rows])), thick=.016 * k, name='hood', keep=True, paint=cloth(hem=0, k=k, dirt=0))
        m.tube([h(0, .195, -.06), h(.01, .235, -.13), h(.05, .16, -.24)], [(.075 * k, .06 * k), (.050 * k, .045 * k), .010 * k], c, 7, 1, name='tip', keep=True, paint=cloth(seam=False, k=k, dirt=0))
    with m.on(tag='cape_'): cape(m, b, T, c, b.s.neck[0] - .30 * k, name='body')

def big_axe(m, b, T):
    y = 1.86; o = V(-.06, y, -T.at(1.75)[1] - .14); d = norm(V(-.50, 1, 0)); s = norm(V(1, .50, 0))
    with m.on(tag='axe_', bone='chest'):
        m.tube([o - d * .78, o + d * .92], [.040, .036], '9a6236', 7, 1, name='haft', paint=wood, keep=True); e = o + d * .72
        for q in (1, -1):
            P = [e + s * q * .02, e + s * q * .16, e + s * q * .30, e + s * q * .335]; m.tube(P, [(.075, .040), (.12, .032), (.23, .020), (.25, .003)], 'aab4c6', 6, 1, front=(0, 0, 1), sq=2.6, name='blade', keep=True, cap=('flat', 'flat'), paint=lambda p: (metal(1.6)(p), over(p, smooth(.72, .9, p.V) * .8, 'eef2fa'), over(p, clamp(wave(p, 1.6, 7) - .2) * 1.2, '8c2f3a')))

def sausages(m, b, T, c='c8573f', y=1.72, k=1.6):
    """A string of them around the neck, long enough for a week."""
    n = b.s.neck; N = 11; P = []
    for i in range(N + 1): t = i / N * 2 - 1; yy = mix(y, n[0] - .02, abs(t) ** 1.7); P.append(T.front(yy, t * .36 * (1 - .30 * abs(t) ** 3), .055) if abs(t) < .92 else V(np.sign(t) * .24, n[0] + .02, .02))
    with m.on(tag='sausage_'):
        for i, (a, e) in enumerate(zip(P, P[1:])): m.tube([mix(a, e, .04), mix(a, e, .25), mix(a, e, .75), mix(a, e, .96)], [.022, .052, .052, .022], c, 6, 1, cap=('flat', 'flat'), name='link', bone=b.torso, keep=i % 2 == 0, paint=lambda q: (shine(q), mul(q, clamp(wave(q, 1.2)), (.84, .74, .72))), lo=5)

def flat_cap(m, b, c='6a5a4a', plaid='c9a86a', tint=0):
    h, k = H(b)
    with m.on(tag='hat_'):
        _, p, Q = hatring(m, h, k, [(.105, .178, .175, -.01), (.125, .200, .215, .0), (.155, .200, .220, .005), (.195, .150, .160, -.02), (.21, .05, .06, -.03)], c, 14, tilt=6, tint=tint, paint=cloth(seam=False, plaid=(plaid, .05 * k, 'f3e0b0'), dirt=0, folds=.4, k=k)); m.ball(p(0, .112, .175), (.135 * k, .013 * k, .070 * k), c, 10, 4, name='peak', bone='hat', keep=True, tint=tint)

def leather_cap(m, b, c='7a4a30'):
    """Blacksmith: skull cap with a spark burn, sweat band in brass."""
    h, k = H(b)
    with m.on(tag='hat_', bone='hat'):
        m.ball(h(0, .080, -.015), (.186 * k, .128 * k, .186 * k), c, 14, 6, R=rot('x', -8), part=(-4, 90), name='cap', keep=True, paint=lambda q: (leather(k)(q), over(q, (np.abs(q.X) < .010 * k) * .8, '3a2018'), over(q, smooth(.03 * k, .015 * k, np.hypot(q.X - .07 * k, q.Y - h(0, .175, 0)[1])) * 1., '2a1a18')))
        m.tube([h(sin(a) * .190, .092 - .014 * cos(a), -.015 + cos(a) * .190) for a in np.linspace(0, 2 * pi, 15)], [(.020 * k, .008 * k)] * 15, BRASS, 4, 1, cap=(None, None), front=(0, 1, 0), name='band', keep=True, paint=metal(k))

def smithy(m, b, T):
    """Hammer in the belt, horseshoes for good luck. They did not work."""
    with m.on(tag='smith_'):
        o = V(-.47, 1.10, .20); m.tube([o + V(.02, .20, 0), o + V(-.03, -.34, .03)], [.028, .032], '9a6236', 6, 1, name='haft', bone='hips', paint=wood, keep=True); m.box(o + V(.03, .26, 0), (.15, .15, .30), '6b7488', bev=.2, name='head', bone='hips', paint=metal(1.6), keep=True)
        for i, x in enumerate((.20,)):
            c = T.front(1.94, x, .055); L = [c + V(sin(a) * .085, -cos(a) * -.095, .006 * i) for a in np.linspace(.65, 2 * pi - .65, 9)]; m.tube(L, [(.026, .014)] * 9, 'b8c0d0', 5, 1, front=(0, 0, 1), name='shoe', bone=b.torso, paint=metal(1.6), keep=m.q < 2)
        m.ball(b.J['arm_l'] + V(.034, -.080, 0), (.262, .290, .270), '6b4028', 12, 5, R=rot('z', -28), part=(-5, 90), name='pad', bone='arm_l', paint=lambda q: (leather(1.6)(q), over(q, (np.abs(q.V - .22) < .05) * 1., 'c9903a')), keep=True)

def barrel_suit(m, b, T):
    """Lost his trousers at cards. Kept the barrel."""
    y0, y1 = 1.00, 1.66; rows = [(y0, .50, .455), (mix(y0, y1, .2), .535, .50), (mix(y0, y1, .5), .56, .525), (mix(y0, y1, .8), .56, .50), (y1, .54, .465)]; hoop = lambda q: (np.abs(q.Y - mix(y0, y1, .16)) < .030) | (np.abs(q.Y - mix(y0, y1, .84)) < .030)
    def p(q): a = np.arctan2(q.X, q.Z - .05); wood(q); mul(q, smooth(.06, .02, np.abs((a / (2 * pi) * 16) % 1 - .5) * .4), (.42, .36, .36)); over(q, hoop(q) * 1., '8d96aa'); mul(q, hoop(q) * (np.sin(a * 24) > .8) * 1., (.5, .5, .55))
    with m.on(tag='barrel_'):
        m.loft([(y, w, d, .05, 0, 2.) for y, w, d in rows], 'b87a42', 18, 1, name='body', bone=lambda q: {'hips': .5, 'spine': .5}, keep=True, crease=60, paint=p, cap=([(0, .88), (.05, .84), (.05, .001)], [(0, .88), (-.05, .84), (-.05, .001)]))
        for q in (1, -1): m.tube([V(q * .33, y1 - .06, .46), T.front(1.88, q * .30, .035), V(q * .27, b.s.neck[0] - .07, -.01), V(q * .30, 1.90, -T.at(1.9)[1] - .03), V(q * .33, y1 - .06, -.36)], [(.045, .012)] * 5, '6b4028', 4, 2, front=(0, 0, 1), name='strap', bone=b.torso, keep=True, paint=leather(1.6))
        o = V(.12, y0 + .20, .585); m.tube([o - V(0, 0, .04), o + V(0, 0, .13)], [.028, .024], BRASS, 7, 1, name='tap', bone='hips', paint=metal(1.6), keep=True); m.tube([o + V(0, .0, .09), o + V(0, -.09, .10)], [.020, .024], BRASS, 6, 1, name='spout', bone='hips', lod=1); m.tube([o + V(-.05, .05, .07), o + V(.05, .05, .07)], [.014, .014], BRASS, 5, 1, name='key', bone='hips', lod=1)

def tall_hat(m, b, c='2f2a3d', c2='7fae3a', wide=False):
    h, k = H(b)
    with m.on(tag='hat_'):
        if wide:                        # plague doctor: a pancake of felt
            _, p, Q = hatring(m, h, k, [(.112, .305, .290, -.01), (.124, .310, .295, -.01), (.138, .180, .178, -.012), (.150, .160, .158, -.014), (.225, .150, .148, -.02), (.240, .120, .118, -.02)], c, 18, tilt=7, crease=50, cap=([(-.03, .56), (.05, .001)], 'soft'), paint=lambda q: (cloth(seam=False, folds=.3, dirt=0)(q), over(q, (np.abs(q.V - .60) < .035) * 1., c2)))
        else:                           # apothecary: stove pipe with a prescription
            _, p, Q = hatring(m, h, k, [(.116, .225, .232, -.01), (.128, .228, .235, -.01), (.138, .165, .165, -.014), (.24, .150, .150, -.02), (.40, .165, .165, -.03), (.408, .155, .155, -.03)], c, 16, tilt=-8, crease=50, cap=([(-.03, .74), (.05, .001)], 'flat'), paint=lambda q: (cloth(seam=False, folds=.4, dirt=0)(q), over(q, (q.V > .33) * (q.V < .45) * 1., c2)))
            m.box(p(.075, .26, .135), (.090 * k, .115 * k, .008 * k), 'f3ead0', Q @ rot('y', 26) @ rot('z', -9), n=4, name='label', bone='hat', lod=1, paint=lambda q: over(q, lines(q.Y / k, .022, .005) * .8, '5a4a68'))

def bottles(m, b, T, c='7dff3a'):
    """Bandolier of samples. Shaken, all of them."""
    k = b.s.k; n = b.s.neck; sash(m, b, T, '6b4028', bag=False, side=-1)
    with m.on(tag='vial_'):
        for i, t in enumerate((.20, .42, .62)):
            o = T.front(mix(n[0] - .02 * k, b.s.hip[1] + .09 * k, t), -mix(-.10, .13, t) * k, .055 * k); m.tube([o + V(0, -.050, 0) * k, o + V(0, -.030, 0) * k, o + V(0, .020, 0) * k, o + V(0, .040, 0) * k, o + V(0, .066, 0) * k], [.022 * k, .029 * k, .028 * k, .012 * k, .012 * k], (c, 'ff5ad0', '4ad8ff')[i], 7, 1, cap=('flat', 'flat'), name='glass', bone=b.torso, glow=.5, keep=True, paint=lambda q: (over(q, (q.V > .82) * 1., '8a5a34'), shine(q)))

def lantern(m, b, T):
    k = b.s.k; o = V(-.255 * k, b.s.hip[1] - .02 * k, .05 * k)
    with m.on(tag='lamp_', bone='hips'):
        m.tube([o + V(0, .13, 0) * k, o + V(0, .085, 0) * k, o + V(0, .070, 0) * k], [.006 * k, .030 * k, .052 * k], '3a3144', 6, 1, name='roof', keep=True, crease=30); m.tube([o + V(0, .07, 0) * k, o + V(0, -.05, 0) * k], [.036 * k, .036 * k], 'ffb03a', 6, 1, name='light', glow=.8, keep=True); m.tube([o + V(0, -.05, 0) * k, o + V(0, -.07, 0) * k], [.052 * k, .052 * k], '3a3144', 6, 1, cap=('flat', 'flat'), name='foot', keep=True)

def jester_cap(m, b, c='c8323c', c2='ffc52e'):
    """Three horns, three bells, no jokes."""
    h, k = H(b); half = lambda q: over(q, (q.X > h(0, 0, 0)[0]) * 1., c2)
    with m.on(tag='hat_', bone='hat'):
        m.ball(h(0, .078, -.018), (.186 * k, .135 * k, .184 * k), c, 14, 6, R=rot('x', -12), part=(-8, 90), name='cap', keep=True, paint=lambda q: (half(q), cloth(seam=False, dirt=0, folds=.4, k=k)(q)))
        for i, (P, col) in enumerate((([(.10, .15, -.02), (.22, .27, -.02), (.33, .20, .0), (.35, .09, .01)], c2), ([(-.10, .15, -.02), (-.22, .28, -.02), (-.33, .22, .0), (-.36, .12, .01)], c), ([(0, .17, -.05), (0, .32, -.10), (.02, .34, -.24), (.03, .24, -.30)], '6a3fa8'))):
            P = [h(*p) for p in P]; m.tube(P, [(.080 * k, .075 * k), (.056 * k, .052 * k), (.034 * k, .032 * k), .012 * k], col, 8, 2, name=f'horn{i}', cap=(None, 'point'), keep=True, paint=cloth(seam=False, dirt=0, k=k)); m.ball(P[-1] - V(0, .018, 0) * k, .032 * k, 'ffe07a', 7, 5, name='bell', keep=True, paint=lambda q, y=P[-1][1] - .022 * k: (metal(k)(q), over(q, (np.abs(q.Y - y) < .004 * k) * 1., '4a3018')))

def jester_collar(m, b, T, c='6a3fa8', c2='ffc52e'):
    k = b.s.k; n = b.s.neck; N = 16; P = lambda r, dy: [V(sin(a) * r[i % 2] * k, n[0] + dy[i % 2] * k, n[1] + cos(a) * r[i % 2] * .86 * k) for i, a in enumerate(np.linspace(0, 2 * pi, N + 1))]
    with m.on(tag='jcol_'):
        m.add(np.array([P((.07, .07), (.02, .02)), P((.235, .150), (-.085, -.03)), P((.225, .145), (-.098, -.045)), P((.07, .07), (-.02, -.02))]), c, True, 'body', bone=b.torso, keep=True, crease=60, tol=.01, paint=lambda q: over(q, (np.sin(np.arctan2(q.X, q.Z - n[1]) * 4) > 0) * 1., c2))
        for i in range(0, N, 2): a = 2 * pi * i / N; m.ball(V(sin(a) * .235, 0, cos(a) * .235 * .86) * k + V(0, n[0] - .100 * k, n[1]), .017 * k, 'ffe07a', 6, 4, name='bell', bone=b.torso, lod=0, paint=metal(k))

def stocks(m, b, c='a8723c'):
    """The pillory came along. It is still locked."""
    k = b.s.k; n = b.s.neck; o = V(0, n[0] + .030 * k, n[1] + .02 * k); hole = .098 * k; N = 17 if m.q == 0 else 13 if m.q == 1 else 9; A = np.linspace(0, 2 * pi, N); W, D = .37 * k, .185 * k
    def sq(a): q = (abs(cos(a)) ** 9 + abs(sin(a)) ** 9) ** (-1 / 9); return V(sin(a) * q * W, 0, cos(a) * q * D)
    def p(q): wood(q); over(q, (np.abs(q.Z - o[2]) < .006 * k) * (np.hypot(q.X, q.Z - o[2]) > hole) * 1., '2a1a1c'); over(q, (np.abs(np.abs(q.X) - .335 * k) < .018 * k) * 1., '5b6478'); over(q, (np.hypot(np.abs(q.X) - .235 * k, q.Z - o[2]) < .042 * k) * 1., '1c1218')
    r = lambda f, y: [o + f(a) + V(0, y * k, 0) for a in A]; inn = lambda a: V(sin(a) * hole, 0, cos(a) * hole); Q = rot('z', -5) @ rot('x', 7)
    with m.on(tag='stocks_'):
        G_ = np.array([r(inn, -.022), r(sq, -.022), r(sq, .022), r(inn, .022), r(inn, -.022)]); G_ = o + (G_ - o) @ Q.T; m.add(G_, c, True, 'board', bone='chest', keep=True, crease=40, tol=.05, paint=p)
        m.box(o + Q @ (V(-.30, -.055, .15) * k), (.055 * k, .06 * k, .030 * k), 'e2a03e', Q, .2, name='lock', bone='chest', lod=1, paint=metal(k))

def cabbage(m, b, c='7fc04a'):
    """Thrown by the audience. A direct hit."""
    h, k = H(b); o = h(.03, .215, -.02)
    with m.on(tag='cabbage_', bone='hat'):
        m.ball(o, .088 * k, c, 10, 7, name='head', keep=True, paint=lambda q: (over(q, smooth(.05, .01, np.abs(np.sin(q.U * 2 * pi * 4 + 1.5 * np.sin(q.V * 7)))) * .8, 'd8f0a0'), mul(q, clamp(wave(q, .7)), (.8, .85, .75))))
        for i in range(5): a = i * 1.256 + .3; d = V(sin(a), 0, cos(a)); m.tube([o + (d * .03 + V(0, -.075, 0)) * k, o + (d * .115 + V(0, -.055, 0)) * k, o + (d * .165 + V(0, -.005 - .05 * (i % 2), 0)) * k], [(.040 * k, .010 * k), (.074 * k, .009 * k), (.034 * k, .006 * k)], '5fa03a', 5, 1, front=(0, 1, 0), name='leaf', lod=1, keep=True, paint=lambda q: over(q, smooth(.03, .01, np.abs(q.U - .5)), 'c8e890'))
    m.dot(h(.09, .10, .14), .035 * k, 'd8382a', 'head_skull', .95); m.dot(h(.065, .07, .165), .014 * k, 'd8382a', 'head_skull', .9)

def copper_still(m, b, b_neck_pipe):
    """The apothecary's boiler: copper, riveted, with a chimney over the shoulder."""
    def p(q): metal(1.)(q); over(q, ((np.abs(q.Y - .93) < .014) | (np.abs(q.Y - 1.12) < .014)) * 1., 'f0c060'); mul(q, ((np.abs(q.Y - .93) < .012) | (np.abs(q.Y - 1.12) < .012)) * (np.sin(q.U * 2 * pi * 12) > .7), (.5, .4, .4)); over(q, clamp(wave(q, 1., 5) - .35) * .9, '3f9a86'); over(q, (np.hypot(q.X, q.Y - 1.02) < .034) * (q.N[..., 2] < -.3) * 1., 'ffb84a')
    with m.on(tag='tank_', bone='chest'):
        m.tube([V(0, .84, -.235), V(0, .88, -.25), V(0, 1.14, -.25), V(0, 1.21, -.25), V(0, 1.26, -.245)], [.085, .122, .122, .080, .040], 'c86a36', 12, 1, name='body', keep=True, cap=('soft', 'soft'), crease=60, paint=p)
        m.tube([V(-.06, 1.20, -.26), V(-.10, 1.36, -.27), V(-.10, 1.60, -.27)], [.040, .036, .034], '8a4a2c', 8, 1, name='chimney', keep=True, paint=metal(1.), cap=(None, 'flat')); m.tube([V(-.10, 1.66, -.27), V(-.10, 1.69, -.27), V(-.10, 1.73, -.27)], [.062, .056, .006], '5b3a30', 8, 1, name='cowl', keep=True, crease=40, paint=metal(1.)); m.tube([V(-.10, 1.59, -.27), V(-.10, 1.67, -.27)], [.012, .012], '5b3a30', 4, 1, name='stay', lod=1)
        b_neck_pipe()

# ================================================================ PIER
def ice_cone(m, b, c='ffb0cc'):
    """Dropped from the big wheel. Landed well."""
    h, k = H(b); o = h(.02, .165, .0); Q = rot('z', -13) @ rot('x', -8); p = lambda *a: o + Q @ (V(*a) * k)
    with m.on(tag='cone_', bone='hat'):
        m.ball(o, (.125 * k, .070 * k, .125 * k), c, 12, 6, name='scoop', keep=True, paint=lambda q: mul(q, clamp(wave(q, .8)), (.86, .8, .86)), R=Q)
        for i, (a, l) in enumerate(((20, .10), (75, .14), (150, .09), (-60, .12), (-120, .10))): a = radians(a); d = V(sin(a), 0, cos(a)); m.tube([o + d * .09 * k, h(d[0] * .165, .10, d[2] * .155 - .01), h(d[0] * .180, .10 - l * .6, d[2] * .168 - .01), h(d[0] * .180, .10 - l, d[2] * .168 - .01)], [.026 * k, .024 * k, .018 * k, .016 * k], c, 6, 1, name='drip', keep=i < 2, lod=1, cap=(None, 'round'))
        m.tube([p(0, .035, 0), p(0, .30, 0)], [.098 * k, .006 * k], 'e0a052', 9, 1, name='wafer', keep=True, cap=('flat', 'point'), paint=lambda q: mul(q, np.maximum(lines(q.L / k + q.U * .30, .040, .008), lines(q.L / k - q.U * .30, .040, .008)), (.62, .5, .42)))

def leotard(m, b, T, c='f0a63a', y0=1.02):
    """One shoulder, leopard, his mother's."""
    N = 22 if m.q == 0 else 12 if m.q == 1 else 8; R = 8 if m.q == 0 else 5 if m.q == 1 else 4; rows = []
    for i in range(R + 1):
        row = []
        for a in np.linspace(0, 2 * pi, N + 1):
            t = i / R; y = mix(y0, mix(2.165, 1.66, float(smooth(.30, -.62, sin(a)))), t); w, d, z = T.at(y); q = (abs(cos(a)) ** 2.3 + abs(sin(a)) ** 2.3) ** (-1 / 2.3); g = .040 if 0 < i < R else .022; row.append(V(sin(a) * q * (w + g), y, z + cos(a) * q * (d + g)))
        rows.append(row)
    def p(q):
        s = .115; x, y = q.X / s + .5 * (np.floor(q.Y / s) % 2) + (q.N[..., 2] < 0) * .37, q.Y / s; r = cells(x, y, 2.); u, v = x % 1 - .5 + (r - .5) * .2, y % 1 - .5; e = np.hypot(u, v * (1 + .3 * r)); a = np.arctan2(v, u) + r * 6; over(q, (e < .36) * (e > .19) * (np.sin(a * 2) > -.75) * 1., '3a2020'); over(q, (e <= .19) * .5, '9a5a2a'); cloth(seam=False, k=1.62, dirt=0)(q)
    m.add(np.array(rows), c, True, 'vest', bone=b.torso, tint='a', keep=True, paint=p)

def barbell(m, b, T):
    """Two cannon balls that say 100. Painted by himself."""
    y = 2.10; o = V(0, y, -T.at(y)[1] - .16)
    with m.on(tag='bar_', bone='chest'):
        m.tube([o - V(.80, 0, 0), o + V(.80, 0, 0)], [.034, .034], 'b8c0d0', 7, 1, front=(0, 0, 1), name='rod', paint=metal(1.6), keep=True)
        for q in (1, -1): m.ball(o + V(q * .90, 0, 0), .215, '2f2c3e', 12, 8, name='ball', keep=True, paint=lambda p, x=q * .90: (metal(1.6)(p), [over(p, (np.abs(p.X - x - dx) < .012 if i == 0 else np.abs(np.hypot((p.X - x - dx) * 1.5, p.Y - y) - .055) < .014) * (np.abs(p.Y - y) < .068) * 1., 'fff3dc') for i, dx in enumerate((-.120, -.025, .070))]))

def moustache(m, b, c='2a1a22'):
    h, k = H(b)
    with m.on(tag='face_', bone='head'):
        for q in (1, -1): m.tube([h(q * .004, -.018, .212), h(q * .055, -.030, .205), h(q * .115, -.022, .172), h(q * .165, .020, .150), h(q * .172, .062, .150), h(q * .145, .070, .156)], [.014 * k, .024 * k, .018 * k, .012 * k, .009 * k, .003 * k], c, 6, 2, name='curl', paint=hairpaint, keep=True, lo=4)

def champion_belt(m, b, T, y=1.22, c='b8323c'):
    w, d, z = T.at(y)
    with m.on(tag='champ_'):
        m.loft([(y - .10, w + .030, d + .030, z), (y - .08, w + .045, d + .045, z), (y + .08, w + .045, d + .045, z), (y + .10, w + .030, d + .030, z)], c, 16, 1, cap=(None, None), name='band', bone='spine', keep=True, paint=lambda q: (leather(1.6)(q), over(q, (np.abs(np.abs(q.Y - y) - .066) < .010) * 1., 'f0c04a'))); m.ball(V(0, y, z + d + .055), (.17, .135, .030), 'f5c23a', 12, 5, name='plate', bone='spine', keep=True, paint=lambda q: (metal(1.6)(q), over(q, (np.abs(np.hypot(q.X / .17, (q.Y - y) / .135) - .72) < .05) * 1., '8a4a26')))

def dive_helmet(m, b, T, c='d99a3a'):
    """Brass diving helmet without its window, on a brass collar."""
    h, k = H(b); sy = .94; n = b.s.neck; o = h(0, -.012, -.012); r = V(.262, .262 * sy, .262) * k; e = 44.
    with m.on(tag='helm_', bone='head'):
        m.ball(o, r, c, 16, 9, axis='z', part=(-90, e), name='shell', keep=True, crease=70, paint=lambda q: (metal(k)(q), over(q, clamp(wave(q, k, 3) - .45) * .9, '4a9a8a'), mul(q, (np.abs(q.X) < .008 * k) * (q.N[..., 1] > 0) * 1., (.6, .5, .45)))); R = cos(radians(e)); zf = o[2] + sin(radians(e)) * r[2]
        m.tube([V(o[0] + sin(a) * R * r[0], o[1] + cos(a) * R * r[1], zf) for a in np.linspace(0, 2 * pi, 17 if m.q == 0 else 9)], [.022 * k] * (17 if m.q == 0 else 9), 'f0c060', 6, 1, cap=(None, None), front=(0, 0, 1), name='rim', keep=True, paint=lambda q: (metal(k)(q), mul(q, (np.sin(q.V * 2 * pi * 12) > .75) * 1., (.5, .4, .4))))
        for q in (1, -1):
            a = o + V(q * r[0] * .94, .03 * k, -.02 * k); m.tube([a, a + V(q * .045, 0, 0) * k], [.072 * k, .066 * k], 'f0c060', 10, 1, front=(0, 0, 1), cap=(None, [(0, .74), (-.2, .70), (-.2, .001)]), name='port', keep=True, crease=45, paint=lambda p: (metal(k)(p), over(p, (p.V > .72) * 1., '1f3a48'), over(p, (p.V > .72) * np.maximum(lines(p.Y / k, .030, .007), lines(p.Z / k, .030, .007)), 'f0c060')))
        m.tube([o + V(0, r[1] * .97, 0), o + V(0, r[1] + .05 * k, 0)], [.030 * k, .024 * k], 'f0c060', 7, 1, name='valve', paint=metal(k), lod=1); m.tube([o + V(-.06, .11, -.20) * k, o + V(-.12, .06, -.33) * k, o + V(-.16, -.25, -.36) * k, V(-.26, 1.70, -.42), V(-.30, 1.35, -.44)], [.030 * k] * 5, '4a5260', 7, 2, name='hose', bone=lambda p: {'head': 1.} if p[1] > 2.42 else {'chest': 1.} if p[1] < 2.2 else {'head': (p[1] - 2.2) / .22, 'chest': (2.42 - p[1]) / .22}, keep=True, paint=lambda q: mul(q, lines(q.L, .055, .016), (.55, .55, .6)))
    with m.on(tag='corselet_'):
        m.loft([(1.90, .50, .345, -.01, 0, 2.4), (1.98, .505, .355, 0, 0, 2.4), (2.12, .43, .315, .03, 0, 2.3), (2.23, .29, .27, .09, 0, 2.1), (2.29, .262, .262, .13, 0, 2.)], c, 18, 1, cap=('soft', None), name='body', bone=b.torso, keep=True, paint=lambda q: (metal(1.6)(q), mul(q, (np.abs(q.Y - 1.955) < .022) * (np.sin(np.arctan2(q.X, q.Z) * 14) > .6), (.45, .4, .4)), over(q, clamp(wave(q, 1.6, 3) - .45) * .9, '4a9a8a')))

def anchor(m, b, T, c='5f6a80'):
    """Docker: the anchor he forgot to let go of, on a rope over the shoulder."""
    y = 1.98; o = V(-.02, y, -T.at(1.8)[1] - .14); Q = rot('z', 168); p = lambda x, yy, z=0: o + Q @ V(x, yy, z)
    with m.on(tag='anchor_', bone='chest'):
        m.tube([p(0, -.52), p(0, .50)], [.052, .044], c, 7, 1, name='shank', paint=metal(1.6), keep=True); m.tube([p(-.24, .36), p(.24, .36)], [.038, .038], c, 6, 1, name='stock', paint=metal(1.6), keep=True)
        m.tube([p(sin(a) * .56, -.10 - cos(a) * .46) for a in np.linspace(-1.35, 1.35, 9)], [(.052, .046)] * 9, c, 6, 1, front=(0, 0, 1), name='arm', paint=metal(1.6), keep=True)
        for q in (1, -1): m.tube([p(q * .43, -.24), p(q * .56, -.16), p(q * .58, .10)], [(.03, .03), (.13, .035), .006], c, 5, 1, front=(0, 0, 1), name='fluke', paint=metal(1.6), keep=True)
        m.tube([p(sin(a) * .085, .57 + cos(a) * .085) for a in np.linspace(0, 2 * pi, 9)], [.024] * 9, c, 5, 1, cap=(None, None), front=(0, 0, 1), name='eye', paint=metal(1.6), keep=m.q < 2)
        F = [T.front(yy, x, .045) for yy, x in ((1.40, .43), (1.58, .30), (1.78, .06), (1.95, -.17))]; m.tube([p(0, -.12)] + [V(-.27, b.s.neck[0] - .05, -.02)] + F[::-1] + [V(.50, 1.34, -.05), p(-.06, .36)], [.045] * 8, 'd9b46a', 6, 2, cap=(None, None), name='rope', bone=b.torso, keep=True, paint=rope)

def knit_cap(m, b, c='c8323c', c2=None):
    h, k = H(b)
    with m.on(tag='hat_'): hatring(m, h, k, [(.082, .190, .184, -.015), (.092, .198, .192, -.015), (.135, .196, .190, -.018), (.145, .180, .174, -.018), (.215, .140, .136, -.025), (.262, .06, .06, -.04)], c, 16, tilt=6, crease=60, paint=lambda q: (mul(q, clamp(np.sin(q.U * 2 * pi * 26)) * .7, (.68, .62, .7)), over(q, (np.abs(q.V - .30) < .05) * (c2 is not None), c2 or c)))

def octopus(m, b, c='d8487a'):
    """The catch of the day has caught him."""
    h, k = H(b); o = h(0, .245, -.045); sp = lambda q: (over(q, smooth(.32, .22, np.hypot(q.A / k / .055 % 1 - .5, q.L / k / .055 % 1 - .5)) * .35, 'ff9ac0'), shine(q, .6))
    with m.on(tag='octo_', bone='hat'):
        m.ball(o, (.150 * k, .165 * k, .165 * k), c, 13, 8, R=rot('x', -24), name='head', keep=True, paint=sp, brushes=[(o + V(0, -.10, .13) * k, .09 * k, (0, 0, .02 * k))])
        for q in (1, -1): m.ball(h(q * .070, .205, .115), (.040 * k, .034 * k, .032 * k), 'ffe9a0', 8, 6, name='eye', keep=True, paint=lambda p, y=h(0, .207, 0)[1]: over(p, (np.abs(p.Y - y) < .009 * k) * (p.N[..., 2] > .2) * 1., '1a1020'))
        for i, (a, l, cu) in enumerate(((28, .13, .05), (-32, .17, -.05), (75, .26, .05), (-78, .24, -.06), (118, .28, .05), (-122, .26, -.05), (165, .30, .05), (-165, .27, -.05))):
            a = radians(a); d = V(sin(a), 0, cos(a)); e = lambda r, y, s=0.: h(d[0] * r + cos(a) * s, y, d[2] * (r - .010) - sin(a) * s - .012); m.tube([e(.10, .165), e(.188, .110), e(.200, .100 - l * .5, cu * .3), e(.196, .100 - l, cu), e(.235, .085 - l, cu * 1.7)], [.048 * k, .036 * k, .027 * k, .018 * k, .006 * k], c, 6, 1, name='arm', keep=i % 2 == 0 or m.q < 2, paint=lambda p: (sp(p), over(p, (np.sin(p.L / k * 190) > .3) * (np.abs(p.U - .5) > .38) * .8, 'ffc0d4')), cap=(None, 'point'), lo=4, lo2=3)

def paper_hat(m, b, c='fff8ea', c2='e8433c'):
    """Lemonade stand: folded paper boat."""
    h, k = H(b); n = 13 if m.q == 0 else 9 if m.q == 1 else 7; A = np.linspace(0, 2 * pi, n); r = lambda x, z, y, pk=0.: [h(sin(a) * x, y + pk * abs(sin(a)) ** 3, cos(a) * z - .015) for a in A]
    with m.on(tag='hat_', bone='hat'): m.add(np.array([r(.14, .12, .13), r(.182, .165, .108), r(.196, .150, .235, .05), r(.180, .125, .220, .05), r(.05, .04, .205)]), c, True, 'boat', keep=True, crease=40, tol=.2, paint=lambda q: over(q, (np.sin(np.arctan2(q.X - h(0, 0, 0)[0], q.Z - h(0, 0, -.015)[2]) * 9) > 0) * (q.V > .10) * (q.V < .50) * 1., c2))

def fish(m, c0, d, up, L=.30, c='8fb0c8', name='fish', bone=None, eye=True):
    """A herring from nose c0 along d."""
    bone = bone or m.bone; d = norm(d); up = norm(np.asarray(up, float) - d * d.dot(up)); s = np.cross(d, up); m.tube([V(c0), c0 + d * .12 * L, c0 + d * .36 * L, c0 + d * .66 * L, c0 + d * .84 * L], [(.02 * L, .02 * L), (.075 * L, .11 * L), (.10 * L, .155 * L), (.06 * L, .10 * L), (.02 * L, .035 * L)], c, 7, 1, front=up, name=name, bone=bone, keep=True, paint=lambda q: (over(q, smooth(-.1, .5, (q.N @ up)) * .8, '3f5f80'), over(q, smooth(0, -.6, (q.N @ up)), 'eef4f8'), mul(q, (cells(q.A / .012, q.L / .012) > .7) * .5, (1.25, 1.25, 1.2)), over(q, (np.linalg.norm(q.P - (c0 + d * .13 * L + up * .03 * L), axis=-1) < .085 * L) * (np.abs(q.N @ s) > .6) * 1., 'ffe08a'), over(q, (np.linalg.norm(q.P - (c0 + d * .13 * L + up * .03 * L), axis=-1) < .07 * L) * (np.abs(q.N @ s) > .8) * 1., '1a1020')))
    m.tube([c0 + d * .80 * L, c0 + d * .90 * L, c0 + d * L], [(.012 * L, .03 * L), (.012 * L, .10 * L), (.006 * L, .17 * L)], c, 5, 1, front=up, sq=3., cap=('flat', 'flat'), name=name + 'tail', bone=bone, keep=True)

def fish_barrel(m, b, b_neck_pipe):
    """Brine tank with the stock looking out."""
    def p(q): shine(q); over(q, (np.abs(q.Y - 1.02) < .060) * 1., 'fff3dc'); over(q, (np.abs(q.Y - 1.02) < .018) * (np.sin(q.U * 2 * pi * 9) > 0) * 1., 'e8433c'); over(q, ((np.abs(q.Y - .90) < .010) | (np.abs(q.Y - 1.14) < .010)) * 1., '8d96aa')
    with m.on(tag='tank_', bone='chest'):
        m.tube([V(0, .84, -.24), V(0, .86, -.245), V(0, 1.02, -.25), V(0, 1.19, -.25), V(0, 1.20, -.25)], [.098, .110, .124, .116, .108], '2f86b8', 12, 1, name='body', keep=True, cap=('flat', [(0, .85), (-.3, .82), (-.3, .001)]), crease=50, paint=p)
        for i, (x, z, a, l) in enumerate(((-.05, -.27, 16, .30), (.045, -.23, -14, .27), (.01, -.30, -2, .34))): d = -(rot('z', a) @ V(0, 1, .0)); fish(m, V(x, 1.10 + l, z) if 0 else V(x, 1.06, z), -d, V(0, 0, -1) if i % 2 else V(1, 0, -.6), l, ('9fc0d0', 'e8a07a', '8fb0c8')[i], name=f'fish{i}')
        b_neck_pipe()

def fish_net(m, b, T):
    """Net over one shoulder, dinner included."""
    k = b.s.k; n = b.s.neck; sash(m, b, T, 'd9b46a', bag=False, side=1)
    with m.on(tag='catch_', bone='hips'):
        o = V(.27 * k, b.s.hip[1] + .02 * k, .0); m.ball(o, (.080 * k, .135 * k, .10 * k), '3f7a86', 9, 6, name='net', keep=True, paint=lambda q: over(q, np.maximum(lines(q.A / k + q.L / k, .036, .007), lines(q.A / k - q.L / k, .036, .007)), 'e6d7a8')); fish(m, o + V(.03, .24, .08) * k, V(-.1, -1, -.25), V(1, 0, 0), .30 * k, 'e8a07a')

def stripes_shirtfront(m, b, T, c='e8433c'):
    """Lemonade seller: a short open waistcoat in fairground stripes, the belly stays on show."""
    k = b.s.k; n = b.s.neck; h = b.s.hip[1]; ys = [(h + .14 * k, .020), (h + .26 * k, .018), (n[0] - .06 * k, .020), (n[0] - .015 * k, .012)]
    with m.on(tag='vest_'): m.shell([(y, *(x + g * k for x in T.at(y)[:2]), T.at(y)[2], 0, 2.3) for y, g in ys], c, n=14, gap=lambda t: 1.0 - .28 * t, thick=.014 * k, name='body', bone=b.torso, keep=True, paint=lambda q: (over(q, (np.sin(np.arctan2(q.X, q.Z) * 11) > 0) * 1., 'fff3dc'), cloth(seam=False, k=k)(q)))

def shark_hood(m, b, c='5f8fb4', c2='eef4f2'):
    """Sharky, the pier's favourite (discontinued). The upper jaw is the peak of the hood."""
    h, k = H(b); half = lambda q: (over(q, (q.Z > h(0, 0, .09)[2]) * (q.N[..., 1] < -.2) * 1., 'b8405a'), cloth(seam=False, dirt=0, folds=.4, k=k)(q))
    with m.on(tag='hood_', bone='head'):
        rows = [(-.19, .200, .190, 1.10), (-.08, .214, .206, .98), (.03, .216, .212, .90), (.11, .210, .212, .72), (.165, .190, .200, .40), (.215, .140, .150, .24), (.245, .05, .06, .2)]; m.shell([(h(0, y, 0)[1], a * k, d * k, h(0, 0, -.015)[2], 0, 2.1) for y, a, d, _ in rows], c, n=14, gap=lambda t: float(np.interp(t * (len(rows) - 1), range(len(rows)), [r[3] for r in rows])), thick=.022 * k, name='back', keep=True, paint=cloth(seam=False, dirt=0, k=k))
        m.tube([h(0, .180, .06), h(0, .190, .17), h(0, .180, .255), h(0, .172, .305)], [(.175 * k, .055 * k), (.150 * k, .046 * k), (.092 * k, .034 * k), (.030 * k, .016 * k)], c, 10, 1, front=(0, 1, 0), name='snout', keep=True, paint=half)
        for q in (1, -1): m.ball(h(q * .150, .205, .125), .034 * k, 'fff8e6', 8, 6, name='eye', keep=True, paint=lambda p, e=h(q * .165, .210, .155): over(p, (np.linalg.norm(p.P - e, axis=-1) < .020 * k) * 1., '1a1020'))
        for i in range(7): x = (i - 3) / 3.; m.box(h(x * .118, .128, .235 - .10 * x * x), (.030 * k, .046 * k, .014 * k), 'fffaf0', rot('x', 180) @ rot('y', x * 40), n=4, taper=.12, name='tooth', keep=i % 2 == 0, lod=1)
        m.tube([h(0, .20, -.07), h(0, .33, -.16), h(0, .40, -.24)], [(.018 * k, .095 * k), (.015 * k, .062 * k), (.006 * k, .012 * k)], c, 6, 1, front=(0, .5, 1), name='fin', keep=True, paint=cloth(seam=False, dirt=0, k=k))

def ice_hood(m, b, c='ffd3e2', c2='f0567a'):
    """Mister Whippy's cousin: soft ice with a cherry."""
    h, k = H(b)
    with m.on(tag='swirl_'):
        _, p, Q = hatring(m, h, k, [(.085, .180, .176, -.015), (.105, .222, .215, -.015), (.160, .215, .208, -.018), (.180, .170, .166, -.018), (.200, .176, .170, -.02), (.245, .160, .156, -.02), (.262, .112, .110, -.02), (.280, .114, .112, -.02), (.320, .092, .090, -.02), (.375, .010, .010, -.01)], c, 15, tilt=-6, sub=1, crease=85, cap=([(-.03, .84), (.04, .001)], 'point'), paint=lambda q: (over(q, (np.sin(q.U * 2 * pi * 2 + q.V * 16) > .55) * 1., c2), over(q, (cells(q.A / k / .020, q.L / k / .020, 3.) > .94) * 1., '6a3fa8')))
        m.ball(p(.0, .385, -.01), .036 * k, 'd8243a', 8, 6, name='cherry', bone='hat', keep=True, paint=shine); m.tube([p(.10, .23, .05), p(.17, .42, .09)], [.020 * k, .018 * k], '8a4f2e', 6, 1, name='flake', bone='hat', paint=wood, keep=True)

def balloon(m, b, c='f0342c'):
    """Tied on by his mother so he would not get lost."""
    h, k = H(b); o = h(-.12, .58, -.10)
    with m.on(tag='balloon_', bone='hat'):
        m.tube([h(-.10, .14, -.06), h(-.16, .28, -.10), mix(h(-.16, .28, -.10), o, .6)], [.0045 * k] * 3, 'fff3dc', 3, 1, name='string', keep=True, lo=3, lo2=3); m.ball(o, (.125 * k, .155 * k, .125 * k), c, 12, 8, name='skin', keep=True, brush=.4, paint=lambda q: shine(q)); m.tube([o - V(0, .150, 0) * k, o - V(0, .178, 0) * k], [.010 * k, .024 * k], c, 5, 1, name='knot', lod=1)
