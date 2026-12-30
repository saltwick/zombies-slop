"""Goose, duck and the helpers from the Deck of Bad Ideas. Small skeletons, short clips."""
from chars_human import *
from chars_outfits import hatring
from chars_quad import pom, fluff
from chars_boss import valve, pipe, degrees_
import chars_anim as A
from chars_anim import S, C, ss, lerp
from mathutils import Quaternion
WHITE, DARK = 'fffdf4', '1c1430'

def bones(**k):
    """name=(x, y, z, parent)"""
    class B_: pass
    b = B_(); b.B = {n: (tuple(map(float, v[:3])), v[3]) for n, v in k.items()}; b.J = {n: V(p) for n, (p, _) in b.B.items()}; return b
def mk(b, D):
    """name: (seconds, loop, metres, f(t) -> {bone: (pitch, yaw, roll[, x, y, z[, sx, sy, sz]])})"""
    out = {}
    for name, (secs, loop, metres, f) in D.items():
        n = round(secs * 30) + 1; tr = {bn: (np.zeros((n, 3)), np.zeros((n, 4)), np.ones((n, 3))) for bn in b.B}
        for i in range(n):
            t = (i / (n - 1)) % 1. if loop else i / (n - 1); d = f(t); assert set(d) <= set(b.B), set(d) - set(b.B)
            for bn, (p, par) in b.B.items():
                v = tuple(d.get(bn, (0, 0, 0))); v += (0,) * (6 - len(v)) if len(v) < 6 else (); T, R, Sc = tr[bn]; T[i] = V(p) - (V(b.B[par][0]) if par else 0) + V(*v[3:6]); x = Quaternion((0, 1, 0), radians(v[1])) @ Quaternion((1, 0, 0), radians(v[0])) @ Quaternion((0, 0, 1), radians(v[2])); R[i] = (x.x, x.y, x.z, x.w)
                if len(v) == 9: Sc[i] = v[6:]
        out[name] = tr; A.META[name] = dict(secs=round(secs, 4), loop=loop, metres=metres)
    return out
hump = lambda t, a, b, c, d: ss(a, b, t) * (1 - ss(c, d, t))
def look(d, th=34, col=DARK, iris=None, ti=52):
    d = norm(V(*d)); hi = norm(d + V(.18, .30, .1))
    def f(c):
        a = c.N @ d
        if iris: over(c, smooth(cos(radians(ti + 3)), cos(radians(ti - 3)), a), iris)
        over(c, smooth(cos(radians(th + 3)), cos(radians(th - 3)), a), col); over(c, smooth(cos(radians(12)), cos(radians(8)), c.N @ hi), 'ffffff')
    return f
def eyes(m, c, r, bone, dx=.1, th=34, lid=None, n=11, iris=None, white=WHITE, glow=0, lk=(0, 0, 1), ti=52):
    for s in (1, -1):
        e = V(s * c[0], c[1], c[2]); m.ball(e, r, white, n, 7, name='eye', bone=bone, paint=look((lk[0] + s * dx, lk[1], lk[2]), th, iris=iris, ti=ti), res=1.8, shade=.3, keep=True, glow=glow)
        if lid: R = rot('z', s * lid[0]); m.ball(e + V(0, 0, -.01 * r), r * 1.12, lid[1], 9, 4, R=R @ rot('x', lid[2] if len(lid) > 2 else 20), part=(12, 90), name='lid', bone=bone, lod=1)
def blend(axis, a, b, n0, n1):
    """weights that slide from bone n0 to n1 between a and b along an axis"""
    def f(p): k = float(smooth(a, b, p[axis])); return {n0: 1 - k, n1: k}
    return f
def feathers(k=1., c2='c9c4d8'):
    def f(c): r = np.floor(c.L / (.045 * k)); u = c.A / (.06 * k) + .5 * (r % 2); v = (c.L / (.045 * k)) % 1; d = np.hypot((u % 1 - .5) * 1.1, v); mul(c, smooth(.40, .56, d) * smooth(.75, .56, d) * .8, tuple(rgb(c2))); over(c, clamp(wave(c, k) - .45) * .4, 'a99bb0')
    return f

# ================================================================ goose: 1.2 m of bad mood
def goose(q):
    b = bones(root=(0, 0, 0, None), body=(0, .42, 0, 'root'), tail=(0, .50, -.26, 'body'), neck=(0, .56, .20, 'body'), neck2=(0, .80, .27, 'neck'), head=(0, 1.02, .28, 'neck2'), jaw=(0, 1.0, .33, 'head'), wing_l=(.15, .55, .10, 'body'), wing_r=(-.15, .55, .10, 'body'), leg_l=(.09, .30, 0, 'body'), leg_r=(-.09, .30, 0, 'body'), foot_l=(.10, .05, 0, 'leg_l'), foot_r=(-.10, .05, 0, 'leg_r')); m = Model(q); J = b.J; w = 'fbf6ec'; o = 'ff8a1f'; fe = feathers()
    m.tube([V(0, .52, -.40), V(0, .48, -.26), V(0, .43, -.08), V(0, .43, .10), V(0, .50, .24)], [(.035, .03), (.135, .115), (.185, .185), (.18, .19), (.10, .11)], w, 16, 3, front=(0, 1, 0), name='body', bone=lambda p: {'tail': float(smooth(-.18, -.34, p[2])), 'body': 1 - float(smooth(-.18, -.34, p[2]))}, paint=fe, keep=True, brushes=[(V(0, .30, .02), .18, (0, -.03, 0))])
    def nw(p): a = float(smooth(.50, .62, p[1])); c = float(smooth(.72, .86, p[1])); d = float(smooth(.94, 1.02, p[1])); return {'body': 1 - a, 'neck': a * (1 - c), 'neck2': c * (1 - d), 'head': d}
    m.tube([V(0, .44, .16), V(0, .56, .235), V(0, .70, .285), V(0, .84, .275), V(0, .97, .26), V(0, 1.02, .265)], [.125, .088, .058, .050, .050, .052], w, 11, 3, name='neck', bone=nw, paint=feathers(.8), keep=True, front=(0, 0, 1))
    m.ball(V(0, 1.045, .295), (.076, .080, .098), w, 12, 8, name='head', bone='head', paint=feathers(.7), keep=True, brushes=[(V(s * .05, 1.05, .36), .03, (-s * .008, 0, -.006)) for s in (1, -1)])
    bill = lambda c: (over(c, smooth(.42, .47, c.P[..., 2]) * .85, 'c23a1a'), mul(c, clamp(wave(c, .5)) * .3, (.85, .7, .6)))
    m.tube([V(0, 1.055, .35), V(0, 1.045, .41), V(0, 1.025, .465), V(0, 1.02, .49)], [(.046, .036), (.040, .024), (.036, .014), (.018, .008)], o, 10, 2, front=(0, 1, 0), name='bill', bone='head', paint=bill, keep=True); m.tube([V(0, 1.005, .345), V(0, 1.008, .41), V(0, 1.006, .475)], [(.034, .016), (.034, .012), (.020, .008)], 'e0641a', 9, 2, front=(0, 1, 0), name='jaw', bone='jaw', keep=True)
    for s in (1, -1):
        for i in range(4): m.box(V(s * (.030 - .003 * i), 1.018, .385 + .022 * i), (.006, .014, .010), 'fff6da', taper=.3, hide=1, name='tooth', bone='jaw', n=4, lod=0)
    eyes(m, (.052, 1.068, .335), .026, 'head', dx=.8, th=40, iris='ffb02a', ti=70)
    for s in (1, -1): m.tube([V(s * .014, 1.078, .378), V(s * .046, 1.098, .366), V(s * .080, 1.112, .325)], [.010, .013, .005], '3a2a33', 6, 1, name='brow', bone='head', lod=1, keep=True)
    # plaster, whistle and a lifeguard's visor
    m.patch('head', V(-.05, 1.10, .27), (-.6, 1, .2), .055, .022, 'f0c9a0', roll=30, lift=.004, nu=2, nv=1, name='plaster', bone='head', lod=0)
    m.tube([V(sin(a) * .083, 1.094 + .012 * cos(a), .283 + cos(a) * .098) for a in np.linspace(0, 2 * pi, 15 if q == 0 else 9)], [(.017, .006)] * (15 if q == 0 else 9), 'e8322e', 5, 1, front=(0, 1, 0), cap=(None, None), name='vband', bone='head', keep=True) if 0 else None
    m.tube([V(sin(a) * .076, .655 + .030 * -cos(a), .272 + cos(a) * .070) for a in np.linspace(0, 2 * pi, 15 if q == 0 else 9)], [(.010, .006)] * (15 if q == 0 else 9), 'e8322e', 5, 1, front=(0, 1, 0), cap=(None, None), name='cord', bone='neck', keep=True)
    m.tube([V(-.022, .585, .365), V(.022, .585, .365)], [.026, .026], 'ffd23a', 10, 1, name='whistle', bone='neck', paint=metal(.6), cap=('bevel', 'bevel'), lod=1); m.box(V(.0, .604, .395), (.030, .016, .055), 'ffd23a', bev=.2, name='wmouth', bone='neck', n=4, lod=0)
    for s, t in SIDES:
        W = 'wing_' + t; J0 = J[W]; m.tube([J0 + V(0, 0, .03), J0 + V(s * .045, -.03, -.06), J0 + V(s * .045, -.04, -.20), J0 + V(s * .015, -.01, -.36), J0 + V(-s * .02, .03, -.44)], [(.06, .02), (.125, .035), (.120, .032), (.07, .02), (.01, .006)], w, 10, 3, front=(s, .2, 0), name='wing_' + t, bone=W, paint=lambda c: (feathers(1.4)(c), over(c, smooth(-.22, -.30, c.P[..., 2]) * .7, '8a7f96')), keep=True)
        L, F = J['leg_' + t], J['foot_' + t]; m.tube([L + V(0, .06, 0), L + V(0, -.03, 0), L + V(0, -.07, .0)], [.062, .046, .026], w, 9, 2, name='thigh', bone='leg_' + t, paint=fe, lod=1); m.tube([L + V(0, -.05, 0), mix(L, F, .55), F + V(0, -.01, 0)], [.018, .022, .018], o, 7, 1, name='leg', bone=blend(1, .09, .05, 'leg_' + t, 'foot_' + t), keep=True)
        m.loft([(y, a, d, .045, F[0], 2) for y, a, d in ((0, .062, .085), (.012, .060, .083), (.026, .030, .05))], o, 10, 1, name='web', bone='foot_' + t, cap=('flat', 'soft'), keep=True, fold=None, paint=lambda c, x=F[0]: mul(c, smooth(.75, 1, np.cos((np.arctan2(c.X - x, c.Z + .05)) * 14)) * .5, (.75, .55, .5)))
        for i in (-1, 0, 1): m.tube([F + V(0, -.03, 0), F + V(i * .045, -.038, .085), F + V(i * .055, -.045, .135 - .015 * abs(i))], [.012, .012, .005], 'ff9a2f', 5, 1, name='toe', bone='foot_' + t, lod=0)
    for i in (-1, 0, 1): m.tube([V(i * .03, .50, -.34), V(i * .06, .56, -.44), V(i * .075, .62, -.50)], [(.035, .010), (.04, .008), (.008, .004)], w, 6, 2, front=(0, 1, .6), name='tailf', bone='tail', lod=1)
    return m, b
def goose_clips(b):
    def legs(t, a, lift=0): return {'leg_l': (a * S(t), 0, 0), 'leg_r': (-a * S(t), 0, 0), 'foot_l': (-a * S(t) * .6 + 25 * max(0, C(t)), 0, 0), 'foot_r': (a * S(t) * .6 + 25 * max(0, -C(t)), 0, 0)}
    wing = lambda o, f=0: {'wing_l': (f, 0, o), 'wing_r': (f, 0, -o)}
    def idle(t): return dict(body=(1.5 * S(t), 0, 0, 0, .004 * S(t), 0), neck=(4 * S(t, .1), 12 * S(t), 0), neck2=(-4 * S(t), 0, 0), head=(3 * S(2 * t), 26 * S(t, .1), 8 * S(2 * t, .1)), tail=(6 * S(4 * t) * max(0, S(t)), 14 * S(4 * t) * max(0, S(t)), 0), **wing(2 * S(t)))
    def walk(t): return dict(body=(3, 7 * S(t), 9 * S(t, .25), .02 * S(t, .25), .012 * abs(S(t)), 0), neck=(8 * S(2 * t), -4 * S(t), -5 * S(t, .25)), neck2=(-10 * S(2 * t), 0, 0), head=(4 * S(2 * t, .2), -3 * S(t), -4 * S(t, .25)), tail=(0, 14 * S(t), 0), **legs(t, 34))
    def run(t): return dict(body=(10, 8 * S(t), 11 * S(t, .25), .02 * S(t, .25), .03 * abs(S(t)), 0), neck=(48, 0, -5 * S(t)), neck2=(16, 0, 0), head=(-52, 0, 8 * S(t)), jaw=(26 + 8 * S(4 * t), 0, 0), tail=(-20, 14 * S(2 * t), 0), wing_l=(-10, 20, 78 + 26 * S(2 * t)), wing_r=(-10, -20, -78 - 26 * S(2 * t)), **legs(t, 52))
    def attack(t):
        w = hump(t, 0, .30, .34, .46); h = hump(t, .34, .46, .60, 1); return dict(body=(-10 * w + 16 * h, 0, 0, 0, 0, -.04 * w + .08 * h), neck=(-34 * w + 62 * h, 0, 0), neck2=(-26 * w + 24 * h, 0, 0), head=(46 * w - 60 * h, 0, 30 * h * S(4 * t)), jaw=(34 * w - 20 * h, 0, 0), leg_l=(10 * w - 16 * h, 0, 0), leg_r=(10 * w - 16 * h, 0, 0), wing_l=(0, 0, 70 * (w + h)), wing_r=(0, 0, -70 * (w + h)))
    def honk(t): h = hump(t, .14, .24, .70, .95); a = hump(t, 0, .12, .14, .24); return dict(body=(6 * a - 8 * h, 0, 0), neck=(20 * a + 4 * h, 0, 0, 0, 0, 0, 1, 1 + .12 * h, 1), neck2=(10 * a - 8 * h, 0, 0), head=(-10 * a - 14 * h, 0, 5 * h * S(6 * t)), jaw=(44 * h, 0, 0), wing_l=(0, 0, 60 * h + 14 * h * S(5 * t)), wing_r=(0, 0, -60 * h - 14 * h * S(5 * t)), tail=(20 * h, 0, 0))
    def flap(t): return dict(body=(-14, 0, 0, 0, .10 + .05 * S(t), 0), neck=(20, 0, 0), head=(-8, 0, 0), jaw=(16, 0, 0), wing_l=(0, 0, 60 + 62 * S(t, .25)), wing_r=(0, 0, -60 - 62 * S(t, .25)), leg_l=(30 + 12 * S(2 * t), 0, 0), leg_r=(30 - 12 * S(2 * t), 0, 0), foot_l=(40, 0, 0), foot_r=(40, 0, 0))
    def death(t): k = ss(.2, .55, t); s = hump(t, 0, .1, .15, .3); return dict(root=(0, 0, 88 * k * (1 + .06 * sin(9 * t) * (1 - t)), 0, .13 * k + .10 * hump(t, .1, .3, .3, .55), 0), neck=(-20 * s + 10 * k, 0, 0), neck2=(-30 * k, 0, 0), head=(20 * k, 0, 20 * s * S(5 * t)), jaw=(26 * k, 0, 0), leg_l=(-40 * k + 14 * k * S(3 * t) * (1 - t), 0, 0), leg_r=(-30 * k, 0, 0), foot_l=(50 * k, 0, 0), foot_r=(40 * k, 0, 0), wing_l=(0, 0, 60 * s + 12 * k), wing_r=(0, 0, -60 * s))
    return mk(b, dict(idle=(2.4, True, 0, idle), walk=(.6, True, .42, walk), run=(.36, True, .75, run), attack=(.7, False, 0, attack), honk=(.9, False, 0, honk), flap=(.4, True, 0, flap), death=(1.2, False, 0, death)))

# ================================================================ duck: rubber, squeaks, knows something
def duck(q):
    b = bones(root=(0, 0, 0, None), body=(0, .10, 0, 'root'), head=(0, .24, .06, 'body'), jaw=(0, .275, .13, 'head'), wing_l=(.10, .15, .02, 'body'), wing_r=(-.10, .15, .02, 'body'), tail=(0, .17, -.13, 'body')); m = Model(q, .4); y = 'ffd21f'
    def rub(c): n = c.N[..., 1] * .6 + c.N[..., 2] * .5; mul(c, smooth(.70, .95, n) * .7, (1.3, 1.3, 1.5)); over(c, smooth(-.1, -.8, n) * .5, 'e8861a'); over(c, smooth(.05, .01, c.Y) * .4, '6a5a3c')
    m.ball(V(0, .10, 0), (.125, .105, .155), y, 16, 10, name='body', bone='body', paint=rub, keep=True, brushes=[(V(0, .16, -.14), .07, (0, .045, -.03)), (V(0, 0, 0), .10, (0, .012, 0))])
    m.ball(V(0, .275, .065), (.088, .085, .088), y, 14, 9, name='head', bone='head', paint=rub, keep=True); m.tube([V(0, .345, .06), V(.004, .375, .045), V(.012, .385, .02)], [.020, .014, .004], y, 6, 2, name='tuft', bone='head', lod=1)
    m.tube([V(0, .272, .13), V(0, .270, .175), V(0, .280, .205)], [(.042, .017), (.044, .012), (.020, .006)], 'ff6a1f', 10, 2, front=(0, 1, 0), name='bill', bone='head', keep=True); m.tube([V(0, .255, .125), V(0, .252, .165), V(0, .256, .185)], [(.034, .010), (.034, .008), (.014, .005)], 'd9481a', 9, 1, front=(0, 1, 0), name='jaw', bone='jaw', keep=True)
    eyes(m, (.040, .300, .128), .021, 'head', dx=.35, th=44)
    for s in (1, -1): m.tube([V(s * .014, .318, .148), V(s * .038, .332, .142), V(s * .064, .338, .122)], [.006, .008, .003], '7a3a14', 5, 1, name='brow', bone='head', lod=1)
    for s, t in SIDES: J0 = b.J['wing_' + t]; m.tube([J0 + V(0, .0, .04), J0 + V(s * .018, -.005, -.02), J0 + V(s * .015, .018, -.09), J0 + V(s * .004, .045, -.12)], [(.03, .010), (.052, .016), (.034, .012), (.006, .004)], 'ffc21a', 8, 2, front=(s, .2, 0), name='wing', bone='wing_' + t, paint=rub, keep=True)
    m.dot(V(.05, .06, .13), .018, 'e8861a', 'body', .5); hatring(m, lambda x, y_, z: V(x, y_, z), 1, [(.345, .046, .046), (.352, .050, .050), (.365, .040, .040), (.405, .034, .034)], '2a3f7a', 12, name='cap') if 0 else None
    # tiny sheriff of the pool: a bottle cap badge
    m.tube([V(.055, .13, .128), V(.060, .132, .142)], [.022, .020], 'e8322e', 11, 1, front=(0, 1, 0), name='badge', bone='body', cap=('flat', 'flat'), lod=1, paint=lambda c: over(c, (np.hypot(c.X - .06, c.Y - .132) < .010) * 1., 'fff6e0'))
    return m, b
def duck_clips(b):
    sq = lambda s: (s ** -.5, s, s ** -.5)
    def idle(t): return dict(body=(2 * S(t), 0, 4 * S(t), 0, 0, 0, *sq(1 + .02 * S(2 * t))), head=(4 * S(2 * t), 22 * S(t, .1), 8 * S(t)), tail=(0, 10 * S(3 * t), 0))
    def walk(t): h = abs(S(t)); return dict(root=(0, 0, 0, 0, .035 * h, 0), body=(5, 8 * S(t, .25), 14 * S(t, .25), 0, 0, 0, *sq(.92 + .14 * h)), head=(-6 * h, -6 * S(t, .25), -10 * S(t, .25)), wing_l=(0, 0, 26 * h), wing_r=(0, 0, -26 * h))
    def squeak(t): k = hump(t, 0, .18, .25, .5); r = hump(t, .3, .5, .55, 1); s = 1 - .5 * k + .25 * r; return dict(body=(0, 0, 0, 0, -.05 * k, 0, *sq(s)), head=(-20 * r, 0, 10 * r * S(4 * t)), jaw=(34 * k + 10 * r, 0, 0), wing_l=(0, 0, 50 * r), wing_r=(0, 0, -50 * r))
    def hop(t): y = sin(pi * min(1, max(0, (t - .2) / .6))); a = hump(t, 0, .15, .16, .3) + hump(t, .78, .86, .88, 1); return dict(root=(-20 * sin(2 * pi * t) * y, 0, 0, 0, .28 * y, 0), body=(0, 0, 0, 0, -.03 * a, 0, *sq(1 - .3 * a + .15 * y)), wing_l=(0, 0, 80 * y + 20 * S(4 * t) * y), wing_r=(0, 0, -80 * y - 20 * S(4 * t) * y), jaw=(20 * y, 0, 0))
    def flat(t): return dict(root=(0, 0, 0, 0, .0, 0, 1.4, .12, 1.4), head=(0, 10 * S(t), 0))
    return mk(b, dict(idle=(2., True, 0, idle), walk=(.5, True, .3, walk), squeak=(.5, False, 0, squeak), hop=(.7, False, 0, hop), flat=(1., True, 0, flat)))

# ================================================================ decoy: a paper puppet of the player, badly coloured in
def decoy(q):
    b = bones(root=(0, 0, 0, None), body=(0, .82, 0, 'root'), head=(0, 1.34, .01, 'body'), arm_l=(.20, 1.24, .02, 'body'), arm_r=(-.20, 1.24, -.02, 'body'), fore_l=(.42, 1.12, .02, 'arm_l'), leg_l=(.09, .78, 0, 'body'), leg_r=(-.09, .78, 0, 'body')); m = Model(q)
    def pap(c): mul(c, clamp(wave(c, .25) - .1) * .35, (.90, .88, .92)); mul(c, lines(c.X * .9 + c.Y * .5, .021, .006) * .25, (.80, .80, .86))         # felt tip strokes
    def cut(kind, z, bone, col, a, r, tint=None, paint=None, edge=.016, n=14, name='cut', lod=2):
        """one paper shape with the white rim of somebody who cannot cut on the line"""
        for k_, (e, c, dz) in enumerate(((edge, 'fffaf0', -.0045), (0, col, .0045))):
            kw = dict(name=name, bone=bone, lod=lod, keep=True, paint=(paint or pap) if k_ else None, tint=(tint or 0) if k_ else 0, shade=.35)
            if kind == 'ball': m.ball(V(a[0], a[1], z + dz), (r[0] + e, r[1] + e, .006), c, n, 4, axis='z', sq=r[2] if len(r) > 2 else 2., **kw)
            else: P_ = [V(x, y, z + dz) for x, y in a]; d0, d1 = norm(P_[0] - P_[1]), norm(P_[-1] - P_[-2]); P_[0] = P_[0] + d0 * e; P_[-1] = P_[-1] + d1 * e; m.tube(P_, [(w + e, .006) for w in r], c, 6, 1, front=(0, 0, 1), cap=('flat', 'flat'), sq=4, crease=40, **kw)
    sk, bl = 'ffc79c', '4a5fc8'
    for s, t in SIDES:
        x = s * .10; cut('tube', -.006 * s, 'leg_' + t, sk, [(x, .56), (x, .28)], [.045, .045]); cut('tube', -.006 * s + .003, 'leg_' + t, bl, [(x * .9, .86), (x * 1.05, .50)], [.09, .105]); cut('tube', -.006 * s + .006, 'leg_' + t, 'ffd021', [(x, .34), (x, .10)], [.062, .058]); cut('ball', -.006 * s + .009, 'leg_' + t, 'ffd021', (x + s * .045, .065), (.10, .055, 2.6))
    cut('tube', .012, 'body', 'ffffff', [(0, 1.33), (0, 1.22), (0, 1.0), (0, .82)], [.10, .205, .19, .17], tint='a', paint=lambda c: (mul(c, 0 * c.X + 1, (.80, .80, .80)), over(c, (np.hypot((c.X / .1) % 1 - .5, (c.Y / .1) % 1 - .5) < .22) * .7, 'ffffff')))
    for s in (1, -1): cut('tube', .022, 'body', 'd9f21c', [(s * .10, 1.30), (s * .125, .90)], [.055, .065], edge=.008); cut('tube', .030, 'body', 'f4ffe0', [(s * .065, 1.0), (s * .185, 1.0)], [.018, .018], edge=0)
    cut('ball', .040, 'body', 'ffffff', (0, .87), (.29, .115, 2.2), tint='a'); [cut('tube', .048, 'body', 'fff8ea', [(x, .965 - abs(x) * .18), (x * 1.06, .775 + abs(x) * .18)], [.034, .034], edge=0) for x in (-.18, .0, .18)]
    cut('tube', .02, 'arm_l', 'ffffff', [(.18, 1.25), (.36, 1.16)], [.075, .07], tint='a'); cut('tube', .026, 'fore_l', sk, [(.38, 1.12), (.47, 1.36)], [.04, .04]); cut('ball', .034, 'fore_l', 'ff5fa2', (.50, 1.47), (.075, .085))
    for i, a in enumerate((-50, -14, 14, 40)): r = rot('z', -a); p = V(.50, 1.47, 0) + r @ V(0, .07, 0); p2 = V(.50, 1.47, 0) + r @ V(0, .145, 0); cut('tube', .036, 'fore_l', 'ff5fa2', [p[:2], p2[:2]], [.020, .022], edge=.009, lod=1)
    cut('tube', -.02, 'arm_r', 'ffffff', [(-.18, 1.25), (-.30, 1.08)], [.075, .07], tint='a'); cut('tube', -.024, 'arm_r', sk, [(-.29, 1.10), (-.36, .92)], [.04, .04]); cut('ball', -.016, 'arm_r', 'ff5fa2', (-.385, .84), (.075, .085))
    # head
    def face(c):
        pap(c); x, y = c.X, c.Y - 1.52
        for s in (1, -1): d = np.hypot(x - s * .075, (y - .005) * .92); over(c, smooth(.058, .054, d), '2a1c30'); over(c, smooth(.050, .046, d), 'ffffff'); over(c, smooth(.026, .022, np.hypot(x - s * .062, y + .005)), '2a1c30'); over(c, smooth(.030, .02, np.hypot(x - s * .13, y + .065)) * .7, 'ff8a7a')
        sm = np.abs(y + .075 + .035 * np.cos(x * 16)); over(c, smooth(.012, .008, sm) * (np.abs(x) < .095), '7a2030'); over(c, (np.abs(x + .01) < .018) * (np.abs(y + .097) < .012) * 1., 'ffffff'); over(c, smooth(.020, .015, np.hypot(x, y + .035)), 'e88a5a')
    cut('ball', .052, 'head', sk, (0, 1.51), (.165, .185), paint=face, n=18); cut('ball', .064, 'head', '46c8e0', (0, 1.665), (.20, .095, 2.4), n=16, paint=lambda c: (pap(c), over(c, (np.hypot((c.X / .07) % 1 - .5, (c.Y / .07) % 1 - .5) < .2) * 1., 'ffffff')))
    for s in (1, -1): cut('ball', .074, 'head', 'ff7a1a', (s * .075, 1.675), (.062, .052), edge=.006, lod=1); cut('ball', .080, 'head', '9feaff', (s * .075, 1.675), (.042, .034), edge=0, lod=1)
    cut('tube', .046, 'head', 'ffd21f', [(.10, 1.45), (.20, 1.46), (.225, 1.56), (.225, 1.86)], [.016, .017, .017, .018], edge=.009, lod=1)
    # brass split pins at the joints, sticky tape, and the stick that holds it up
    for x, y, bn in ((.19, 1.23, 'arm_l'), (.40, 1.13, 'fore_l'), (-.19, 1.235, 'arm_r'), (.09, .80, 'leg_l'), (-.09, .80, 'leg_r')): m.ball(V(x, y, .058 if bn[:3] == 'leg' else .036), (.017, .017, .010), BRASS, 8, 4, name='pin', bone=bn, paint=metal(.5), lod=1)
    m.box(V(.0, .70, -.045), (.036, 1.30, .020), 'c98f52', bev=.15, name='stick', bone='body', n=4, keep=True, paint=lambda c: mul(c, lines(c.X * 4 + .1 * wave(c, 2.), .05, .02) * .4, (.75, .65, .6))); m.box(V(0, .018, -.05), (.44, .036, .07), 'b87f45', bev=.12, name='base', bone='root', n=4, keep=True); m.box(V(0, .018, -.04), (.07, .034, .36), 'a87238', bev=.12, name='base', bone='root', n=4, keep=True)
    for y in (.95, 1.2): m.box(V(0, y, -.056), (.14, .045, .004), 'f0e2b0', rot('z', 8 if y > 1 else -10), .1, name='tape', bone='body', n=4, lod=1)
    return m, b
def decoy_clips(b):
    def idle(t): return dict(body=(3 * S(t), 6 * S(t, .2), 4 * S(t)), head=(0, 0, 9 * S(t, -.1)), arm_l=(0, 0, 8 * S(t)), fore_l=(0, 0, 30 * S(2 * t)), arm_r=(0, 0, -10 * S(t, .1)), leg_l=(0, 0, 8 * S(t, .1)), leg_r=(0, 0, 8 * S(t, .15)))
    def pop(t): k = min(1, A.EASE['b'](min(1, t * 1.6))); y = max(.02, A.EASE['b'](min(1, t * 1.6))); return dict(root=(0, 720 * (1 - ss(0, .7, t)), 0, 0, 0, 0, y, y, y), fore_l=(0, 0, 40 * sin(12 * t) * (1 - t)))
    def walk(t): return dict(root=(0, 0, 0, 0, .06 * abs(S(t)), 0), body=(0, 14 * S(t), 10 * S(t, .25)), head=(0, 0, -12 * S(t, .25)), arm_l=(0, 0, 14 * S(t)), fore_l=(0, 0, 24 * S(2 * t)), arm_r=(0, 0, 18 * S(t)), leg_l=(26 * S(t), 0, 0), leg_r=(-26 * S(t), 0, 0))
    def hit(t): e = (1 - t) ** 1.5; return dict(root=(-40 * e * abs(cos(9 * t)), 0, 10 * e * sin(14 * t)), head=(-30 * e, 0, 0), arm_l=(0, 0, 40 * e), leg_l=(40 * e, 0, 0), leg_r=(30 * e, 0, 0))
    def death(t): k = ss(0, .7, t); return dict(root=(-88 * k + 6 * sin(8 * t) * (1 - t), 20 * k, 0, 0, .06 * k, 0), body=(0, 0, 6 * sin(9 * t) * (1 - t)), fore_l=(0, 0, -60 * k), head=(0, 0, 20 * k))
    return mk(b, dict(idle=(1.6, True, 0, idle), pop=(.5, False, 0, pop), walk=(.7, True, .7, walk), hit=(.5, False, 0, hit), death=(.8, False, 0, death)))

# ================================================================ Gary, sky manatee, 7 m, on duty with a garden hose
def gary(q):
    b = bones(root=(0, 0, 0, None), body=(0, 0, 0, 'root'), head=(0, .25, 1.55, 'body'), jaw=(0, -.25, 2.1, 'head'), tail=(0, .05, -1.6, 'body'), fluke=(0, .10, -2.8, 'tail'), fin_l=(1.10, -.45, .85, 'body'), fin_r=(-1.10, -.45, .85, 'body'), hand_l=(1.95, -.85, 1.25, 'fin_l'), hose=(2.05, -.85, 1.7, 'hand_l')); m = Model(q, 4.); g = '8f9fb4'; J = b.J
    def hide(c): n = wave(c, 2.5); over(c, smooth(.1, -.9, c.N[..., 1] + .2 * n) * .75, 'd9c4b8'); over(c, clamp(n - .1) * .35, '6a7a9a'); mul(c, smooth(.90, 1., np.sin(c.P[..., 2] * 9 + .8 * np.sin(c.A * 2))) * .35, (.72, .68, .78)); over(c, smooth(.55, .75, wave(c, 1.2, 6.)) * (c.N[..., 1] > .2) * .6, '7fb07a')
    def bw(p): h = float(smooth(1.1, 1.9, p[2])); t = float(smooth(-.9, -2.0, p[2])); f = float(smooth(-2.4, -3.0, p[2])); return {'head': h, 'body': (1 - h) * (1 - t), 'tail': t * (1 - f), 'fluke': t * f}
    m.tube([V(0, .10, -3.0), V(0, .05, -2.2), V(0, .0, -1.2), V(0, -.02, -.1), V(0, .0, .9), V(0, .14, 1.7), V(0, .16, 2.3), V(0, .08, 2.62)], [(.40, .26), (.66, .54), (1.12, .98), (1.38, 1.22), (1.22, 1.10), (.86, .82), (.74, .66), (.42, .40)], g, 18, 3, front=(0, 1, 0), name='body', bone=bw, paint=hide, keep=True, brushes=[(V(0, -1.1, 0), 1.0, (0, -.12, 0))])
    m.tube([V(0, .10, -2.7), V(0, .12, -3.2), V(0, .14, -3.75), V(0, .16, -4.10)], [(.45, .16), (.98, .12), (.96, .09), (.42, .04)], g, 14, 3, front=(0, 1, 0), name='fluke', bone='fluke', paint=hide, keep=True, brushes=[(V(0, .16, -4.2), .35, (0, 0, .20))])
    # big soft muzzle with whiskers, two buck teeth
    for s in (1, -1):
        m.ball(V(s * .33, .02, 2.50), (.42, .36, .36), 'a9b2c0', 12, 8, name='jowl', bone='head', paint=lambda c: (hide(c), over(c, (np.hypot((c.A * 7) % 1 - .5, (c.L * 7) % 1 - .5) < .14) * .7, '4a4a66')), keep=True); m.ball(V(s * .13, .30, 2.78), (.075, .055, .05), '3a3550', 7, 4, name='nostril', bone='head', lod=1)
        for i in range(3): p = V(s * (.55 + .05 * i), .06 - .10 * i, 2.70 - .05 * i); m.tube([p, p + V(s * .24, .03 - .06 * i, .10), p + V(s * .42, -.10 - .06 * i, .10)], [.012, .010, .004], '4a4a66', 4, 1, name='whisker', bone='head', lod=0)
        m.box(V(s * .085, -.36, 2.74), (.15, .26, .07), 'fff6e0', rot('z', s * 4), .25, hide=1, name='tooth', bone='head', n=6, lod=1)
    m.ball(V(0, -.26, 2.36), (.44, .20, .40), 'b9a6b0', 12, 6, name='jaw', bone='jaw', keep=True, paint=hide); m.ball(V(0, -.20, 2.44), (.34, .10, .34), '8c2f4a', 10, 4, name='mouth', bone='jaw', lod=1)
    eyes(m, (.44, .52, 2.44), .17, 'head', dx=.18, th=46, lid=(-12, '8f9fb4', -18), lk=(0, -.05, 1))
    # aviator cap with goggles pushed up, scarf, swim ring with a red cross
    m.ball(V(0, .52, 1.62), (.80, .52, .72), '7a4326', 14, 6, part=(-12, 90), name='cap', bone='head', paint=leather(3.), keep=True); m.tube([V(sin(a) * .80, .44, 1.62 + cos(a) * .73) for a in np.linspace(0, 2 * pi, 17 if q == 0 else 9)], [.07] * (17 if q == 0 else 9), 'f2e6cc', 7, 1, cap=(None, None), front=(0, 1, 0), name='fur', bone='head', keep=True)
    for s in (1, -1):
        e = V(s * .27, .80, 2.12); R = rot('x', -34) @ rot('y', s * 14); z = R @ V(0, 0, 1); m.tube([e - z * .06, e + z * .10], [.24, .22], BRASS, 13, 1, front=R @ V(0, 1, 0), cap=(None, [(0, .8), (-.12, .78), (-.12, .001)]), name='gog', bone='head', paint=metal(3.), keep=True); m.ball(e + z * .06, (.19, .19, .05), '8fe8ff', 11, 4, R=R, name='glass', bone='head', glow=.15, paint=lambda c: over(c, lines(c.X * .7 + c.Y, .22, .05) * .9, 'ffffff'), keep=True)
        m.tube([V(s * .78, .42, 1.62), V(s * .86, .05, 1.66), V(s * .78, -.22, 1.74)], [(.20, .05), (.17, .05), (.05, .03)], '7a4326', 7, 2, front=(s, 0, 0), name='flap', bone='head', paint=leather(3.), lod=1)
    N_ = 21 if q == 0 else 11; rg = [V(sin(a) * 1.46, -.02 + cos(a) * 1.30, -.35) for a in np.linspace(0, 2 * pi, N_)]; m.tube(rg, [.24] * N_, 'ff5a3a', 10, 1, cap=(None, None), front=(0, 0, 1), name='ring', bone='body', keep=True, paint=lambda c: over(c, (np.abs((np.arctan2(c.X, c.Y) * 4 / pi) % 1 - .5) < .22) * 1., 'fff8ea'))
    m.tube([V(sin(a) * 1.0, .10 + cos(a) * .92, 1.18) for a in np.linspace(0, 2 * pi, N_)], [(.17, .09)] * N_, 'ffd23a', 7, 1, cap=(None, None), front=(0, 0, 1), name='scarf', bone='body', keep=True, paint=cloth(stripe=('e8453c', .30, .10), k=3.)); m.tube([V(-.7, .85, 1.12), V(-1.0, 1.15, .5), V(-1.1, 1.05, -.2), V(-1.25, 1.25, -.8)], [(.18, .04), (.24, .04), (.24, .04), (.26, .03)], 'ffd23a', 6, 2, front=(0, 1, 0), name='scarftail', bone='body', paint=cloth(stripe=('e8453c', .30, .10), k=3.), lod=1)
    for s, t in SIDES: J0 = J['fin_' + t]; H_ = V(s * 1.95, -.85, 1.25); m.tube([J0 - V(s * .25, -.05, .1), J0 + V(s * .25, -.10, .05), mix(J0, H_, .6), H_ + V(s * .05, 0, .12)], [(.26, .18), (.34, .16), (.30, .12), (.18, .09)], g, 10, 3, front=(0, 1, 0), name='fin_' + t, bone=(lambda p: (lambda k: {'fin_l': 1 - k, 'hand_l': k})(float(smooth(1.5, 1.95, p[0])))) if t == 'l' else 'fin_r', paint=hide, keep=True); [m.ball(H_ + V(s * .10 * i, -.02, .20 - .05 * abs(i)), (.05, .04, .06), 'e8dcd0', 6, 4, name='nail', bone='hand_l' if t == 'l' else 'fin_r', lod=0) for i in (-1, 0, 1)]
    # the hose: green, long, with a brass nozzle
    hz = J['hose']; m.tube([V(.55, .95, -1.5), V(1.15, .55, -1.1), V(1.65, -.15, -.35), V(1.80, -.70, .45), V(1.95, -.90, 1.15), hz], [.085] * 6, '4fbf4a', 8, 3, name='hose', bone=lambda p: {'hand_l': float(smooth(.2, 1.1, p[2])), 'body': 1 - float(smooth(.2, 1.1, p[2]))}, keep=True, paint=lambda c: over(c, (np.abs(c.U - .3) < .07) * .9, 'f4f0c0')); m.tube([hz - V(0, 0, .08), hz + V(0, 0, .10), hz + V(0, 0, .16), hz + V(0, 0, .50), hz + V(0, 0, .62)], [.12, .12, .085, .065, .11], BRASS, 10, 1, front=(0, 1, 0), name='nozzle', bone='hose', paint=metal(3.), cap=('bevel', [(0, .7), (-.2, .001)]), keep=True)
    for i in range(3): m.tube([V(.55 * sin(a), 1.02 + .09 * i + .05 * cos(a), -1.5 + .60 * cos(a)) for a in np.linspace(0, 2 * pi, 15 if q == 0 else 9)], [.085] * (15 if q == 0 else 9), '4fbf4a', 7, 1, cap=(None, None), front=(0, 1, 0), name='coil', bone='body', lod=1 if i else 2, keep=i == 0)
    return m, b
def gary_clips(b):
    def swim(t, k=1.): return dict(body=(4 * k * S(t), 3 * S(t), 4 * S(t, .3), 0, .16 * k * S(t, -.2), 0), head=(-5 * k * S(t, -.1), 6 * S(t, .2), 0), tail=(-15 * k * S(t, -.15), 0, 0), fluke=(-26 * k * S(t, -.32), 0, 0), fin_l=(8 * S(t), 0, 14 * k * S(t, .1)), fin_r=(8 * S(t), 0, -16 * k * S(t, .1)), jaw=(4 + 4 * S(t), 0, 0), hose=(3 * S(2 * t), 0, 0))
    def spray(t): d = swim(t, .5); d.update(body=(16 + 2 * S(t), 16 * S(t), 5 * S(t), 0, .05 * S(8 * t), 0), head=(-6, 10 * S(t), 5 * S(2 * t)), jaw=(18 + 5 * S(3 * t), 0, 0), hand_l=(0, 0, 0), fin_l=(-12 + 2 * S(8 * t), -14 + 10 * S(t), 6 * S(7 * t)), hose=(4 * S(8 * t), 5 * S(6 * t), 0), fin_r=(0, 0, -30 + 10 * S(2 * t))); return d
    def wave_(t): h = hump(t, 0, .2, .8, 1); d = swim(t, .7); d.update(fin_r=(0, 20 * h, -70 * h - 26 * h * S(4 * t)), head=(0, -24 * h, 12 * h * S(2 * t)), jaw=(18 * h, 0, 0)); return d
    return mk(b, dict(idle=(3., True, 0, lambda t: swim(t, .6)), swim=(1.8, True, 6., swim), spray=(1.6, True, 0, spray), wave=(2., False, 0, wave_)))

# ================================================================ Mothilda, a moth with a day job as a lamp inspector
def mothilda(q):
    b = bones(root=(0, 0, 0, None), body=(0, .95, 0, 'root'), abdo=(0, .72, -.03, 'body'), head=(0, 1.22, .02, 'body'), wing_l=(.10, 1.08, -.14, 'body'), wing_r=(-.10, 1.08, -.14, 'body'), wing2_l=(.09, .92, -.14, 'body'), wing2_r=(-.09, .92, -.14, 'body'), arm_l=(.20, 1.06, .06, 'body'), arm_r=(-.20, 1.06, .06, 'body')); m = Model(q); fur, ru = 'f4e3c4', 'd9682f'
    m.tube([V(0, .86, -.02), V(0, .70, -.04), V(0, .48, -.05), V(0, .30, -.02), V(0, .20, .03)], [.17, .20, .17, .11, .03], ru, 13, 3, name='abdo', bone=blend(1, .90, .76, 'body', 'abdo'), keep=True, paint=lambda c: (over(c, smooth(.60, .80, np.sin(c.Y * 58)) * .95, '4a2030'), fluff(.8)(c)))
    m.tube([V(0, .80, 0), V(0, .95, .01), V(0, 1.10, .01), V(0, 1.20, .01)], [.15, .20, .18, .10], '3f7f78', 13, 2, name='chest', bone='body', keep=True, paint=cloth(stripe=('ffd98a', .05, .012), dirt=0)); [pom(m, V(sin(a) * .15, 1.15 + .02 * cos(a), .01 + cos(a) * .14), (.085, .070, .085), 'fff6e4', 'body', 'ruff', 7, 5, seed=i, lod=1 if i % 2 else 2) for i, a in enumerate(np.linspace(0, 2 * pi, 10)[:-1])]
    pom(m, V(0, 1.36, .03), (.165, .155, .155), 'fff2da', 'head', 'head', 14, 9, amp=.05, shade=.4); eyes(m, (.078, 1.375, .145), (.066, .078, .050), 'head', dx=.10, th=50, white='7dffe0', glow=.35, iris='2fb6a8', ti=70)
    for s in (1, -1): m.tube([V(s * .03, 1.455, .17), V(s * .08, 1.482, .165), V(s * .135, 1.475, .13)], [.010, .013, .004], '5a2b1c', 5, 1, name='brow', bone='head', lod=1); m.ball(V(s * .115, 1.315, .135), (.026, .018, .016), 'ff9a8a', 7, 4, name='cheek', bone='head', lod=0)
    m.tube([V(-.035, 1.300, .180), V(0, 1.290, .186), V(.035, 1.300, .180)], [.004, .007, .004], '7a2230', 5, 1, name='smile', bone='head', lod=0)
    # lampshade hat, lit from inside, with a tassel fringe
    m.loft([(1.490, .220, .220, -.01, 0, 2), (1.510, .217, .217, -.01, 0, 2), (1.70, .120, .120, -.025, 0, 2), (1.715, .117, .117, -.025, 0, 2)], 'ffb84a', 16, 1, cap=(None, [(0, .8), (-.12, .001)]), name='shade', bone='head', glow=.5, keep=True, crease=60, paint=lambda c: (mul(c, clamp(np.sin(c.U * 2 * pi * 16)) * .4, (.80, .62, .5)), over(c, ((c.V < .10) | (c.V > .92)) * 1., 'b8452a')))
    for i in range(16 if q == 0 else 8): a = i * 2 * pi / (16 if q == 0 else 8); m.tube([V(sin(a) * .215, 1.495, cos(a) * .215 - .01), V(sin(a) * .221, 1.445, cos(a) * .221 - .01)], [.010, .014], 'b8452a', 4, 1, name='tassel', bone='head', lod=1)
    for s in (1, -1):
        m.tube([V(s * .05, 1.66, .06), V(s * .16, 1.80, .10), V(s * .30, 1.86, .12), V(s * .40, 1.80, .12)], [(.010, .010), (.040, .006), (.042, .006), (.006, .004)], '8a4a2c', 6, 3, front=(0, 0, 1), name='antenna', bone='head', keep=True, paint=lambda c: mul(c, lines(c.L, .022, .008) * .9, (.45, .4, .5)))
    # wings, leaf shaped, two sided
    for s, t in SIDES:
        def up(c, s=s):
            x, y = c.X * s, c.Y; over(c, smooth(.60, .85, np.hypot((x - .1) / 1.15, (y - 1.15) / .8) + .05 * np.sin(np.arctan2(y - 1.1, x) * 22)) * 1., '6a2438'); d = np.hypot(x - .72, (y - 1.42) * 1.1)
            for r_, cc in ((.20, 'ffe0a0'), (.16, '2fb6a8'), (.105, DARK), (.045, 'fff6e0')): over(c, smooth(r_ + .008, r_ - .008, d), cc)
            v = np.abs(np.sin(np.arctan2(y - 1.05, x - .05) * 11)); mul(c, smooth(.13, .04, v) * .55, (.62, .45, .45)); mul(c, clamp(-c.N[..., 2]) * .4, (.8, .7, .75))
        def lo(c, s=s):
            x, y = c.X * s, c.Y; over(c, smooth(.66, .52, y + .03 * np.sin(x * 40)) * 1., '6a2438'); d = np.hypot(x - .42, y - .62)
            for r_, cc in ((.10, 'ffe0a0'), (.07, 'e8453c')): over(c, smooth(r_ + .008, r_ - .008, d), cc)
        m.tube([V(s * .08, 1.08, -.14), V(s * .35, 1.24, -.16), V(s * .70, 1.42, -.18), V(s * 1.05, 1.56, -.17), V(s * 1.24, 1.62, -.15)], [(.07, .016), (.26, .014), (.37, .012), (.28, .010), (.03, .006)], ru, 10, 3, front=(0, 0, 1), name='wing_' + t, bone='wing_' + t, keep=True, paint=up, res=1.3)
        m.tube([V(s * .08, .94, -.15), V(s * .26, .80, -.17), V(s * .46, .60, -.18), V(s * .60, .36, -.16), V(s * .64, .22, -.14)], [(.06, .014), (.18, .012), (.21, .012), (.11, .010), (.02, .005)], 'e8813a', 9, 3, front=(0, 0, 1), name='wing2_' + t, bone='wing2_' + t, keep=True, paint=lo, res=1.2)
        m.tube([V(s * .17, 1.06, .06), V(s * .27, .94, .14), V(s * .30, .96, .30)], [.040, .034, .030], fur, 8, 2, name='arm', bone='arm_' + t, paint=fluff(.7), keep=True); m.ball(V(s * .30, .97, .335), .048, '4a2030', 8, 5, name='hand', bone='arm_' + t, lod=1)
    # lantern pole in the left hand
    m.tube([V(.30, .40, .34), V(.30, 1.52, .34), V(.30, 1.62, .42), V(.30, 1.58, .52)], [.016, .015, .013, .012], '6b4a2c', 6, 1, name='pole', bone='arm_l', keep=True); m.ball(V(.30, 1.42, .52), (.075, .095, .075), 'fff2b0', 10, 7, name='lamp', bone='arm_l', glow=1., keep=True); m.loft([(1.50, .085, .085, .52, .30, 2), (1.55, .03, .03, .52, .30, 2)], BRASS, 10, 1, name='lcap', bone='arm_l', paint=metal(), lod=1); m.loft([(1.32, .05, .05, .52, .30, 2), (1.35, .07, .07, .52, .30, 2)], BRASS, 10, 1, name='lbase', bone='arm_l', paint=metal(), lod=1)
    return m, b
def moth_clips(b):
    def fly(t, n=4, amp=34): f = S(n * t); return dict(body=(6, 4 * S(t), 3 * S(t, .2), .03 * S(t), .05 * S(t, .1) - .02 * f, 0), abdo=(10 + 8 * S(t) + 3 * f, 0, 0), head=(-4 - 3 * S(t), 10 * S(t, .3), 6 * S(t)), wing_l=(0, amp * f, 6 * f), wing_r=(0, -amp * f, -6 * f), wing2_l=(0, amp * .8 * S(n * t, -.12), 0), wing2_r=(0, -amp * .8 * S(n * t, -.12), 0), arm_l=(5 * S(t), 0, 0), arm_r=(10 * S(t, .3), 0, 0))
    def cast(t): h = hump(t, .1, .35, .7, 1); d = fly(t, 4, 40); d.update(arm_l=(-70 * h, 0, 0, 0, .10 * h, 0), arm_r=(-60 * h, 0, -30 * h), head=(-22 * h, 0, 8 * h * S(3 * t)), body=(-10 * h, 0, 0, 0, .12 * h, 0)); return d
    return mk(b, dict(idle=(1.6, True, 0, fly), fly=(.8, True, 3., lambda t: {**fly(t, 3, 46), 'body': (28, 0, 4 * S(t), 0, .05 * S(3 * t), 0)}), cast=(1.2, False, 0, cast)))

# ================================================================ kettle dragon: copper, boils over
def kettle(q):
    b = bones(root=(0, 0, 0, None), body=(0, 0, 0, 'root'), lid=(0, .52, -.05, 'body'), neck=(0, .12, .62, 'body'), head=(0, .60, 1.12, 'neck'), jaw=(0, .52, 1.22, 'head'), wing_l=(.45, .30, .15, 'body'), wing_r=(-.45, .30, .15, 'body'), tail=(0, .02, -.70, 'body'), tail2=(0, .12, -1.35, 'tail')); m = Model(q, 1.6); cu, cd = 'd9763a', '9c4a22'
    def cop(c): metal(1.6)(c); over(c, clamp(wave(c, 1.4) - .25) * .9, '4fa890'); mul(c, clamp(np.sin(c.A * 26) * np.sin(c.L * 26)) * .35, (1.25, 1.2, 1.1))
    m.loft([(-.60, .34, .36, 0, 0, 2), (-.52, .52, .56, 0, 0, 2), (-.15, .70, .76, 0, 0, 2), (.15, .66, .72, 0, 0, 2), (.40, .46, .50, 0, 0, 2), (.50, .36, .38, 0, 0, 2)], cu, 18, 2, name='pot', bone='body', paint=cop, keep=True, cap=('soft', 'flat')); N_ = 19 if q == 0 else 10
    m.tube([V(sin(a) * .70, .02, cos(a) * .76) for a in np.linspace(0, 2 * pi, N_)], [.05] * N_, BRASS, 6, 1, cap=(None, None), front=(0, 1, 0), name='band', bone='body', paint=metal(2.), keep=True); m.loft([(.49, .42, .44, 0, 0, 2), (.54, .42, .44, 0, 0, 2), (.64, .24, .25, 0, 0, 2), (.68, .08, .08, 0, 0, 2)], cd, 15, 1, name='lid', bone='lid', paint=metal(2.), keep=True); m.ball(V(0, .75, 0), .095, '2e2433', 9, 6, name='knob', bone='lid', lod=1)
    m.tube([V(0, .40, -.42), V(0, .95, -.46), V(0, 1.12, -.10), V(0, .98, .28), V(0, .46, .38)], [.045, .06, .065, .06, .045], '3b2a30', 7, 3, name='handle', bone='body', keep=True, paint=leather(2.))
    def nk(p): h = float(smooth(.98, 1.12, p[2])); n = float(smooth(.55, .72, p[2])); return {'head': h, 'neck': n * (1 - h), 'body': 1 - max(h, n)}
    m.tube([V(0, .0, .55), V(0, .10, .78), V(0, .36, .96), V(0, .58, 1.08), V(0, .62, 1.22)], [.24, .20, .155, .135, .15], cu, 12, 3, name='neck', bone=nk, paint=lambda c: (cop(c), mul(c, lines(c.L, .10, .02) * .6, (.6, .5, .5))), keep=True); m.ball(V(0, .66, 1.24), (.23, .19, .25), cu, 12, 8, name='head', bone='head', paint=cop, keep=True)
    m.tube([V(0, .63, 1.38), V(0, .61, 1.58), V(0, .64, 1.72)], [(.155, .10), (.13, .075), (.14, .07)], cd, 11, 1, front=(0, 1, 0), name='snout', bone='head', paint=metal(1.6), cap=(None, 'bevel'), keep=True); m.tube([V(0, .51, 1.30), V(0, .49, 1.50), V(0, .50, 1.68)], [(.13, .05), (.12, .045), (.09, .035)], cd, 10, 1, front=(0, 1, 0), name='jaw', bone='jaw', paint=metal(1.6), keep=True); m.ball(V(0, .56, 1.44), (.10, .035, .18), 'ffb03a', 8, 4, name='fire', bone='jaw', glow=1., lod=1)
    for i in range(6): m.box(V((-1) ** i * .10, .535, 1.44 + .05 * i), (.032, .06, .032), 'fff3dc', rot('x', 180), .15, taper=.2, hide=1, name='tooth', bone='head', n=4, lod=0)
    eyes(m, (.125, .775, 1.36), .078, 'head', dx=.25, th=40, white='fff3dc', iris='3affc8', ti=62)
    for s, t in SIDES:
        m.tube([V(s * .03, .815, 1.45), V(s * .12, .865, 1.42), V(s * .22, .91, 1.33)], [.022, .034, .014], cd, 6, 1, name='brow', bone='head', lod=1, keep=True); m.tube([V(s * .12, .80, 1.16), V(s * .20, .98, 1.02), V(s * .19, 1.14, .84)], [.052, .038, .008], 'fff3dc', 7, 2, name='horn', bone='head', paint=bone_paint, keep=True); m.ball(V(s * .065, .665, 1.71), .024, '3a1a14', 6, 4, name='nostril', bone='head', lod=0)
        for z in (.30, -.34): m.tube([V(s * .32, -.46, z), V(s * .36, -.66, z + .02), V(s * .36, -.74, z + .08)], [.10, .065, .05], cd, 7, 1, name='foot', bone='body', paint=metal(1.6), lod=1)
        # tablecloth wings on copper pipe
        J0 = b.J['wing_' + t]; chk = lambda c: (over(c, ((np.floor(c.X / .16) + np.floor(c.P[..., 2] / .16)) % 2 > .5) * .92, 'fff6e6'), mul(c, clamp(-np.sin(c.X * 14)) * .3, (.8, .72, .8)))
        m.tube([J0 + V(0, .0, .0), J0 + V(s * .35, .14, .02), J0 + V(s * .80, .20, -.02), J0 + V(s * 1.25, .12, -.12), J0 + V(s * 1.5, .02, -.24)], [(.24, .02), (.42, .022), (.50, .02), (.36, .016), (.05, .01)], 'd0342f', 10, 3, front=(0, 1, 0), name='wing_' + t, bone='wing_' + t, paint=chk, keep=True, brushes=[(J0 + V(s * x, .15, -.55), .20, (0, 0, .16)) for x in (.55, 1.05)]); m.tube([J0 + V(-s * .1, -.05, .20), J0 + V(s * .35, .16, .40), J0 + V(s * .85, .24, .42), J0 + V(s * 1.42, .06, -.02)], [.05, .045, .04, .025], BRASS, 7, 2, name='spar', bone='wing_' + t, paint=metal(1.6), keep=True)
    tw = lambda p: (lambda a, c: {'body': 1 - a, 'tail': a * (1 - c), 'tail2': a * c})(float(smooth(-.62, -.80, p[2])), float(smooth(-1.25, -1.45, p[2])))
    for i in range(7): z = -.62 - i * .24; r = .24 - i * .024; y = .02 + .10 * sin(i * .8); c = V(0, y, z); m.tube([c + V(0, 0, .16), c + V(0, 0, .10), c - V(0, 0, .13)], [r * .75, r, r * .68], ('fff3dc', '5fb6c8')[i % 2], 11, 1, front=(0, 1, 0), name='cup', bone=tw, paint=lambda c_: over(c_, (np.abs(c_.V - .32) < .07) * 1., 'd9a23e'), cap=(None, 'soft'), keep=True)
    m.box(V(0, .12, -2.36), (.05, .34, .30), 'e8453c', bev=.2, taper=.4, name='tailtip', bone='tail2', keep=True, lod=1); return m, b
def kettle_clips(b):
    def fly(t, n=2, a=34): f = S(n * t); return dict(body=(3 * S(t), 0, 3 * S(t), 0, -.09 * S(n * t, .1), 0), lid=(6 * abs(S(4 * t)), 0, 5 * S(4 * t), 0, .03 * abs(S(4 * t)), 0), neck=(-6 * S(t), 8 * S(t, .1), 0), head=(6 * S(t, -.1), 6 * S(t, .2), 5 * S(t)), jaw=(6 + 5 * S(2 * t), 0, 0), wing_l=(0, 0, a * f + 8), wing_r=(0, 0, -a * f - 8), tail=(9 * S(t, -.2), 10 * S(t), 0), tail2=(14 * S(t, -.4), 14 * S(t, -.2), 0))
    def spit(t): w = hump(t, 0, .28, .30, .42); h = hump(t, .32, .42, .8, 1); d = fly(t, 2, 24); d.update(neck=(-30 * w + 30 * h, 0, 0), head=(-14 * w - 20 * h, 0, 3 * h * S(8 * t)), jaw=(42 * h, 0, 0), body=(-10 * w + 6 * h, 0, 0, 0, .1 * w, -.10 * h), lid=(30 * h, 0, 0, 0, .22 * h + .04 * h * S(7 * t), -.05 * h)); return d
    return mk(b, dict(idle=(1.6, True, 0, fly), fly=(.7, True, 3.5, lambda t: {**fly(t, 1, 48), 'body': (8, 0, 0, 0, -.12 * S(t, .1), 0)}), spit=(1.2, False, 0, spit)))

# ================================================================ dust bunny: from under the bed, volunteers for everything
def bunny(q):
    b = bones(root=(0, 0, 0, None), body=(0, .20, 0, 'root'), ear_l=(.07, .40, -.01, 'body'), ear_r=(-.07, .40, -.01, 'body'), foot_l=(.09, .05, .06, 'root'), foot_r=(-.09, .05, .06, 'root'), wick=(0, .42, -.10, 'body')); m = Model(q, .5); f = 'a79bb5'
    pom(m, V(0, .235, 0), (.215, .200, .205), f, 'body', 'fluff', 18, 11, amp=.14)
    for i in range(9): a = i * 2.4; pom(m, V(sin(a) * .16, .12 + (i % 4) * .075, cos(a) * .13 - .06), .085, ('c4bad0', '8a7da0', 'd8d0dc')[i % 3], 'body', 'lump', 7, 5, seed=i, lod=1)
    eyes(m, (.080, .285, .185), (.058, .066, .040), 'body', dx=.05, th=50)
    for s, t in SIDES:
        m.tube([V(s * .07, .38, -.01), V(s * .10, .50, -.02), V(s * .15, .62, -.03), V(s * .20, .68, .01)], [(.034, .022), (.050, .026), (.044, .020), (.010, .008)], f, 8, 3, front=(0, 0, 1), name='ear', bone='ear_' + t, paint=lambda c: (fluff(.6)(c), over(c, smooth(.80, .93, c.N[..., 2]) * .9, 'ff9fb5')), keep=True)
        m.ball(V(s * .095, .045, .085), (.062, .045, .100), '8a7da0', 9, 6, name='foot', bone='foot_' + t, paint=fluff(.6), keep=True); m.box(V(s * .017, .196, .222), (.030, .050, .016), 'ffffff', bev=.2, hide=1, name='tooth', bone='body', n=4, lod=1)
        for i in (0, 1): m.tube([V(s * .05, .225 - .02 * i, .215), V(s * .15, .235 - .035 * i, .235)], [.004, .002], '5a4f6a', 4, 1, name='whisker', bone='body', lod=0)
    m.ball(V(0, .228, .222), (.024, .017, .014), 'ff7a9a', 7, 4, name='nose', bone='body', lod=1)
    # everything it ever collected: a coin, a sock end, a paperclip, a lit birthday candle
    m.tube([V(-.19, .20, .06), V(-.215, .205, .07)], [.045, .045], 'ffd23a', 11, 1, front=(0, 1, 0), name='coin', bone='body', paint=metal(.6), cap=('bevel', 'bevel'), lod=1); m.tube([V(.17, .14, -.06), V(.235, .12, -.08), V(.255, .05, -.05)], [.036, .034, .028], 'e8453c', 8, 2, name='sock', bone='body', paint=lambda c: over(c, lines(c.L, .045, .016) * 1., 'fff6e0'), lod=1)
    m.tube([V(0, .40, -.10), V(0, .56, -.12)], [.020, .018], '7fd8ff', 8, 1, name='candle', bone='wick', paint=lambda c: over(c, lines(c.L + c.U * .05, .05, .02) * 1., 'ffffff'), keep=True); m.tube([V(0, .565, -.12), V(0, .600, -.12), V(.006, .645, -.12)], [.012, .020, .002], 'ffd23a', 7, 2, name='flame', bone='wick', glow=1., keep=True)
    return m, b
def bunny_clips(b):
    sq = lambda s: (s ** -.5, s, s ** -.5)
    def idle(t): return dict(body=(3 * S(t), 5 * S(t), 0, 0, 0, 0, *sq(1 + .04 * S(2 * t))), ear_l=(8 * S(t), 0, 10 * max(0, S(3 * t)) * (t < .4)), ear_r=(8 * S(t, .1), 0, -6 * S(t)), wick=(0, 0, 4 * S(2 * t)))
    def hop(t, h=.22): y = sin(pi * min(1, max(0, (t - .12) / .76))); a = hump(t, 0, .06, .07, .16) + hump(t, .86, .93, .94, 1); return dict(root=(-14 * cos(pi * t) * (y > 0) * y, 0, 0, 0, h * y, 0), body=(0, 0, 0, 0, -.05 * a, 0, *sq(1 - .28 * a + .14 * y)), ear_l=(-46 * y + 20 * a, 0, 0), ear_r=(-46 * y + 20 * a, 0, 0), foot_l=(50 * y, 0, 0, 0, -.02 * y, -.05 * y), foot_r=(50 * y, 0, 0, 0, -.02 * y, -.05 * y))
    def boom(t): k = t * t; s = 1 + .75 * k + .10 * S(5 * t) * t; return dict(body=(0, 0, 8 * S(5 * t) * t, 0, .12 * k, 0, s, s, s), ear_l=(0, 0, -20 * k + 14 * S(6 * t)), ear_r=(0, 0, 20 * k - 14 * S(6 * t)))
    return mk(b, dict(idle=(1.6, True, 0, idle), hop=(.5, True, .8, hop), boom=(.9, False, 0, boom)))

# ================================================================ the Landlord: four floors, no hot water, wants the rent
def landlord(q):
    b = bones(root=(0, 0, 0, None), body=(0, 1.0, 0, 'root'), head=(0, 5.45, .1, 'body'), jaw=(0, 6.0, .9, 'head'), arm_l=(2.35, 4.75, .1, 'body'), arm_r=(-2.35, 4.75, .1, 'body'), fore_l=(2.85, 3.05, .15, 'arm_l'), fore_r=(-2.85, 3.05, .15, 'arm_r'), leg_l=(1.15, 1.15, 0, 'body'), leg_r=(-1.15, 1.15, 0, 'body'), door=(-.45, 1.75, 1.38, 'body')); m = Model(q, 5.); pl, br, lit = 'ffc592', 'c4603f', 'ffc95a'
    def brick(c): x = np.where(np.abs(c.N[..., 0]) > .7, c.P[..., 2], c.X); r = np.floor(c.Y / .16); u = (x / .36 + .5 * (r % 2)) % 1; v = (c.Y / .16) % 1; mul(c, ((u < .06) | (v < .12)) * .7, (1.35, 1.3, 1.25)); mul(c, (cells(np.floor(x / .36 + .5 * (r % 2)), r) > .6) * .4, (.75, .68, .72)); over(c, clamp(wave(c, 3.) - .3) * .4, '5a3a4a')
    def stucco(c): n = wave(c, 3., 3.); over(c, clamp(n - .25) * .35, 'd8906c'); over(c, smooth(.030, .010, np.abs(wave(c, 2.2, 9.))) * (n > 0) * .6, '7a4a44'); over(c, smooth(2.0, 1.0, c.Y + .3 * n) * .5, '6a6a5a'); e = smooth(.52, .56, wave(c, 5.5, 5.) + .25 * wave(c, 2., 8.)); m_ = c.C.copy(); brick(c); c.C[:] = np.where(e[..., None] > .5, rgb(br) * .9 * (c.C / np.maximum(m_, .01)), m_)
    m.box(V(0, 3.2, 0), (4.1, 4.4, 2.5), pl, bev=.07, taper=.94, name='block', bone='body', n=12, keep=True, paint=stucco, crease=40, res=.8, shade=.6); m.box(V(0, 1.15, 0), (4.4, .5, 2.8), '8a7c8b', bev=.12, name='plinth', bone='body', n=8, keep=True); m.box(V(0, 5.42, 0), (4.4, .30, 2.8), br, bev=.2, name='cornice', bone='body', n=8, keep=True)
    for r in range(3):
        y = 2.15 + r * 1.15; m.box(V(0, y - .56, 0), (4.24, .12, 2.66), 'fff0d8', bev=.2, name='ledge', bone='body', n=4, lod=1)
        for c_ in range(4):
            x = -1.5 + c_; on = (r * 3 + c_ * 5) % 4
            if r == 0 and c_ in (1, 2): continue
            m.box(V(x, y, 1.22), (.72, .86, .10), '5a3a44', bev=.15, name='frame', bone='body', n=4, lod=2, keep=True); m.box(V(x, y, 1.265), (.56, .70, .06), lit if on else '33405e', bev=.05, name='pane', bone='body', n=4, glow=1. if on else 0, keep=True, lod=1, paint=lambda c, x=x, y=y, on=on: (over(c, ((np.abs(c.X - x) < .025) | (np.abs(c.Y - y) < .025)) * 1., '5a3a44'), over(c, (np.hypot(c.X - x - .1, c.Y - y + .22) < .13) * (on == 2) * 1., '3a2030'), over(c, (np.abs(c.X - x - .1) < .10) * (c.Y < y - .22) * (on == 2) * 1., '3a2030'), setattr(c, 'G', .7 * (c.C[..., 0] > .5))))
            if (r + c_) % 3 == 0: m.box(V(x, y - .50, 1.42), (.74, .20, .34), 'd8703a', bev=.15, name='flowerbox', bone='body', n=4, lod=1); [m.ball(V(x - .22 + .22 * i, y - .36, 1.42), (.14, .13, .13), ('4f9a4a', 'ff7ab0', '6ab84a')[i], 6, 4, name='flower', bone='body', lod=0) for i in range(3)]
            if (r + c_) % 5 == 1: m.box(V(x, y - .28, 1.45), (.60, .40, .42), 'cfd6da', bev=.12, name='aircon', bone='body', n=4, lod=1, paint=lambda c: mul(c, lines(c.Y, .07, .025) * .7, (.55, .55, .62)))
    # front door that opens like a mouth for the rent, awning, washing line, drainpipe, fire escape sign
    m.box(V(0, 1.90, 1.24), (1.10, 1.30, .10), '2a1420', bev=.1, name='hall', bone='body', n=4, keep=True); m.box(V(0, 1.88, 1.34), (.90, 1.16, .08), '2f8f8a', bev=.06, name='door', bone='door', n=4, keep=True, paint=lambda c: (mul(c, ((np.abs(np.abs(c.X) - .22) < .15) & (np.abs((c.Y - 1.88) % .5 - .25) < .19)) * .5, (.72, .72, .8)), over(c, (np.hypot(c.X - .32, c.Y - 1.85) < .05) * 1., 'ffd23a')), lod=1)
    m.tube([V(-.78, 2.78, 1.28), V(-.78, 2.62, 1.78)], [.01, .01], BRASS, 4, 1, name='x', bone='body', lod=-1) if 0 else None; m.box(V(0, 2.72, 1.60), (1.5, .08, .80), 'e8453c', rot('x', 22), .2, name='awning', bone='body', n=4, keep=True, paint=lambda c: over(c, (np.sin(c.X * 17) > 0) * 1., 'fff6e6'))
    m.tube([V(1.95, 5.3, 1.33), V(1.95, 3.4, 1.36), V(1.80, 3.1, 1.40), V(1.80, 1.3, 1.44)], [.09] * 4, 'b9853e', 7, 1, name='drainpipe', bone='body', paint=metal(4.), lod=1, keep=True)
    # head: a brick penthouse with awning brows, a balcony for a jaw, chimney hat
    m.box(V(0, 6.75, 0), (2.7, 2.3, 2.1), br, bev=.10, taper=.92, name='head', bone='head', n=12, keep=True, paint=brick, crease=40); m.box(V(0, 7.94, 0), (2.9, .22, 2.3), 'fff0d8', bev=.2, name='roof', bone='head', n=8, keep=True)
    for s, t in SIDES:
        x = s * .62; m.box(V(x, 7.05, 1.02), (.92, .76, .12), 'fff0d8', bev=.15, name='eframe', bone='head', n=4, keep=True)
        m.box(V(x, 7.05, 1.09), (.74, .58, .07), 'ffe27a', bev=.05, name='eye', bone='head', n=4, glow=1., keep=True, res=1.5, paint=lambda c, x=x, s=s: (over(c, smooth(.19, .17, np.hypot(c.X - x + s * .10, c.Y - 7.0)) * 1., '3a1020'), setattr(c, 'G', .8 * smooth(.17, .20, np.hypot(c.X - x + s * .10, c.Y - 7.0))), over(c, ((np.abs(c.X - x) < .02) | (np.abs(c.Y - 7.05) < .02)) * 1., 'fff0d8'))); m.box(V(x * 1.04, 7.48, 1.26), (1.10, .10, .62), '2f8f6a', rot('z', s * 17) @ rot('x', 18), .2, name='brow', bone='head', n=4, keep=True, paint=lambda c: over(c, (np.sin(c.X * 24) > 0) * 1., 'f4f0d8'))
        m.box(V(s * 1.42, 6.9, .1), (.16, .55, .45), '7a4a3c', bev=.3, name='ear', bone='head', n=4, lod=1)
    m.box(V(0, 6.72, 1.16), (.36, .46, .42), 'd8703a', bev=.25, name='nose', bone='head', n=6, lod=1, keep=True); m.box(V(0, 6.15, .98), (1.86, .66, .20), '2a1018', bev=.1, name='mouth', bone='head', n=4, keep=True)
    for i in range(6): m.box(V(-.70 + .28 * i, 6.36 - .02 * (i % 2), 1.10), (.22, .30 + .08 * (i % 3), .12), 'fff3da', bev=.2, hide=1, name='tooth', bone='head', n=4, lod=1)
    m.box(V(0, 5.82, 1.12), (2.06, .16, .70), 'fff0d8', bev=.2, name='jawfloor', bone='jaw', n=4, keep=True)
    for i in range(9): m.tube([V(-.94 + .235 * i, 5.86, 1.40), V(-.94 + .235 * i, 6.18, 1.40)], [.05, .05], 'fff6e0', 6, 1, name='bar', bone='jaw', lod=1)
    m.tube([V(-1.02, 6.20, 1.40), V(1.02, 6.20, 1.40)], [.065, .065], '5a3a44', 7, 1, name='rail', bone='jaw', keep=True)
    m.box(V(-.80, 8.45, .1), (.52, .95, .52), br, bev=.08, name='chimney', bone='head', n=4, keep=True, paint=brick); m.box(V(-.80, 8.92, .1), (.66, .14, .66), 'fff0d8', bev=.2, name='chimcap', bone='head', n=4, lod=1); m.loft([(8.05, .42, .42, -.2, .70, 2), (8.10, .52, .52, -.2, .70, 2), (8.80, .52, .52, -.2, .70, 2), (9.18, .06, .06, -.2, .70, 2)], 'a86a3a', 13, 1, name='tank', bone='head', keep=True, crease=50, paint=lambda c: (mul(c, lines(c.A, .22, .03) * .7, (.6, .5, .5)), over(c, (np.abs((c.Y * 3) % 1 - .5) < .07) * 1., '5a5a6a')))
    # arms of brick with bay windows, bucket hands in work gloves; bathtub claw feet
    for s, t in SIDES:
        A0, E = b.J['arm_' + t], b.J['fore_' + t]; m.ball(A0, (.78, .74, .78), 'fff0d8', 11, 7, name='shoulder', bone='arm_' + t, keep=True, paint=lambda c: mul(c, lines(c.L, .3, .04) * .5, (.7, .6, .65))); m.tube([A0, mix(A0, E, .5), E], [(.46, .46), (.50, .50), (.44, .44)], br, 10, 1, name='upper', bone='arm_' + t, paint=brick, keep=True, sq=4, front=(0, 0, 1))
        W_ = E + V(s * .10, -1.55, .35); m.tube([E + V(0, .15, 0), mix(E, W_, .5), W_], [(.50, .50), (.58, .56), (.52, .50)], pl, 10, 1, name='fore', bone='fore_' + t, paint=stucco, keep=True, sq=4, front=(0, 0, 1)); m.box(mix(E, W_, .5) + V(s * .56, 0, 0), (.10, .60, .46), lit, bev=.05, name='awin', bone='fore_' + t, n=4, glow=1., lod=1); m.tube([W_ + V(0, .12, -.02), W_ + V(0, -.12, .02)], [(.62, .60)] * 2, 'fff0d8', 10, 1, name='cuff', bone='fore_' + t, sq=4, front=(0, 0, 1), cap=('bevel', 'bevel'), lod=1)
        H_ = W_ + V(0, -.50, .10); m.ball(H_, (.52, .50, .40), 'ffb52a', 11, 7, name='palm', bone='fore_' + t, paint=leather(4.), keep=True, sq=2.5)
        for i in range(4): o = H_ + V((-.36 + .24 * i), -.36, .10); m.tube([o, o + V(0, -.30, .06), o + V(0, -.46, .26)], [.13, .135, .11], 'ffb52a', 7, 2, name='finger', bone='fore_' + t, paint=leather(4.), lod=1, keep=i % 3 == 0)
        m.tube([H_ + V(-s * .42, .0, .15), H_ + V(-s * .66, -.16, .30), H_ + V(-s * .62, -.36, .42)], [.15, .14, .11], 'ffb52a', 7, 2, name='thumb', bone='fore_' + t, paint=leather(4.), lod=1)
        L = b.J['leg_' + t]; m.tube([L + V(0, .1, 0), L + V(s * .10, -.45, .08), L + V(s * .08, -.85, .12)], [.55, .42, .36], 'e2a03e', 10, 2, name='leg', bone='leg_' + t, paint=metal(5.), keep=True); m.ball(V(L[0] + s * .08, .28, .22), (.50, .30, .62), 'e2a03e', 11, 6, name='foot', bone='leg_' + t, paint=metal(5.), keep=True)
        for i in (-1, 0, 1): m.ball(V(L[0] + s * .08 + i * .28, .20, .74 - .06 * abs(i)), (.15, .19, .22), 'f0b85a', 7, 5, name='toe', bone='leg_' + t, paint=metal(5.), lod=1)
    return m, b
def landlord_clips(b):
    def idle(t): return dict(body=(1.5 * S(t), 2 * S(t), 1.5 * S(t), 0, 0, 0, 1 - .01 * S(2 * t), 1 + .02 * S(2 * t), 1), head=(3 * S(t, .1), 10 * S(t), 3 * S(t)), jaw=(6 + 5 * S(2 * t), 0, 0), arm_l=(-8 + 5 * S(t), 0, 5 + 3 * S(t)), arm_r=(-8 + 5 * S(t, .4), 0, -5 - 3 * S(t)), fore_l=(-22 + 6 * S(t, .1), 0, 0), fore_r=(-22 + 6 * S(t, .5), 0, 0), door=(0, -12 * max(0, S(t)), 0))
    def walk(t): s = S(t); return dict(root=(0, 0, 0, 0, .16 * abs(C(t)) - .02, 0), body=(5 + 2 * S(2 * t), 7 * s, 7 * C(t), .25 * C(t), 0, 0), head=(-4 + 4 * S(2 * t, .15), -7 * s, -5 * C(t, -.1)), jaw=(8 + 8 * S(2 * t, .2), 0, 0), leg_l=(-26 * s, 0, 0, 0, .35 * max(0, C(t)), 0), leg_r=(26 * s, 0, 0, 0, .35 * max(0, -C(t)), 0), arm_l=(24 * s - 8, 0, 6), arm_r=(-24 * s - 8, 0, -6), fore_l=(-30 + 12 * s, 0, 0), fore_r=(-30 - 12 * s, 0, 0), door=(0, -20 * abs(s), 0))
    def slam(t): w = hump(t, 0, .36, .42, .52); h = hump(t, .42, .52, .66, 1); return dict(body=(-14 * w + 24 * h, 0, 0, 0, -.25 * h, 0), head=(-10 * w - 14 * h, 0, 0), jaw=(30 * w + 14 * h, 0, 0), arm_l=(-150 * w - 62 * h, 0, 8 * w - 10 * h), arm_r=(-150 * w - 62 * h, 0, -8 * w + 10 * h), fore_l=(-40 * w - 6 * h, 0, 0), fore_r=(-40 * w - 6 * h, 0, 0), leg_l=(14 * w - 24 * h, 0, 0), leg_r=(14 * w - 24 * h, 0, 0), door=(0, -70 * h, 0))
    def rise(t): k = A.EASE['b'](min(1, t * 1.25)); return dict(root=(0, 0, 3 * S(6 * t) * (1 - t), 0, -9.6 * (1 - k), 0), arm_l=(-120 * (1 - ss(.5, 1, t)), 0, 10), arm_r=(-120 * (1 - ss(.5, 1, t)), 0, -10), jaw=(20 * hump(t, .5, .7, .8, 1), 0, 0))
    return mk(b, dict(idle=(2.4, True, 0, idle), walk=(1.4, True, 3.2, walk), slam=(1.6, False, 0, slam), rise=(2., False, 0, rise)))

PALS = dict(goose=(goose, goose_clips, 512), duck=(duck, duck_clips, 256), decoy=(decoy, decoy_clips, 1024), gary=(gary, gary_clips, 1024), mothilda=(mothilda, moth_clips, 1024), kettle=(kettle, kettle_clips, 512), bunny=(bunny, bunny_clips, 512), landlord=(landlord, landlord_clips, 1024))
