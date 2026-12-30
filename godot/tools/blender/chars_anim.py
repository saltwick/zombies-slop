"""Animation for the two legged cast. Poses are written by hand as numbers, feet are planted with IK, dangling bits are simulated.

Angles in degrees. arm_*: (forward, out, twist). fore_*: (bend, inwards). thigh when no foot target: (forward, out). Others: (pitch down, yaw left, roll).
y/z of right side bones are mirrored, so equal numbers are a symmetric pose.
"""
from math import *
import numpy as np
from mathutils import Vector, Quaternion, Matrix
FPS = 30
def Q(axis, d): return Quaternion(axis, radians(d))
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def S(t, p=0.): return sin(2 * pi * (t + p))
def C(t, p=0.): return cos(2 * pi * (t + p))
def ss(a, b, x): x = min(1, max(0, (x - a) / (b - a))) if a != b else float(x >= b); return x * x * (3 - 2 * x)
def lerp(a, b, k): return a + (b - a) * k
EASE = {'s': lambda x: x * x * (3 - 2 * x), 'l': lambda x: x, 'i': lambda x: x ** 2.6, 'o': lambda x: 1 - (1 - x) ** 2.6, 'h': lambda x: 0. if x < 1 else 1.,
        'b': lambda x: 1 + 2.7 * (x - 1) ** 3 + 1.7 * (x - 1) ** 2, 'e': lambda x: 1 - cos(x * pi * 4.5) * (1 - x) ** 2.2, 'B': lambda x: 1 - abs(cos(x * pi * 2.5)) * (1 - x) ** 1.6}
def K(t, *keys):
    """K(t, (time, value[, ease into it]), ...)"""
    if t <= keys[0][0]: return np.asarray(keys[0][1], float)
    for a, b in zip(keys, keys[1:]):
        if t <= b[0]: return np.asarray(a[1], float) + (np.asarray(b[1], float) - np.asarray(a[1], float)) * EASE[b[2] if len(b) > 2 else 's']((t - a[0]) / (b[0] - a[0]))
    return np.asarray(keys[-1][1], float)

def pad(v, n=3):
    v = tuple(v or ()); return np.array(v + (0,) * (n - len(v)), float)

class Pose(dict):
    """bone -> angles, plus 'loc' (hips offset, metres), 'feet': {side: (x, y, z, pitch, yaw)} offsets from the rest ankle or None, 'scale': {bone: (x, y, z)}, 'root': (x, y, z), 'root_r': angles."""
    def add(s, **k):
        for b, v in k.items(): s[b] = tuple(pad(s.get(b)) + pad(v))
        return s

def blend_poses(a, b, k):
    out = {}
    for key in set(a) | set(b):
        va, vb = a.get(key), b.get(key)
        if key[:5] in ('foot_', 'hand_', 'fpaw_') and (va is None and len(vb) >= 5 or vb is None and len(va) >= 5 or va is not None and vb is not None and (len(va) >= 5) != (len(vb) >= 5)): out[key] = va if k < .5 else vb; continue
        if key in ('foot_l', 'foot_r') and (va is None or vb is None or len(np.shape(va)) != len(np.shape(vb)) or len(va) != len(vb)): out[key] = va if k < .5 else vb; continue
        z = (1, 1, 1) if key.startswith('s:') else None
        va = va if va is not None else (z or tuple([0] * len(vb))); vb = vb if vb is not None else (z or tuple([0] * len(va)))
        out[key] = tuple(pad(va) * (1 - k) + pad(vb) * k)
    return out

class Rig:
    def __init__(s, b, dangle=None, size=1.):
        s.B = {n: (np.array(p), par) for n, (p, par) in b.B.items()}; s.names = list(s.B); s.k = b.s.k; s.b = b
        s.rest = {n: Vector(p - (s.B[par][0] if par else 0)) for n, (p, par) in s.B.items()}; s.abs = {n: Vector(p) for n, (p, _) in s.B.items()}
        s.dangle = dangle or {}
        s.stretch = 0
        # limbs solved with IK: end bone -> (upper, lower, pole or None = where the foot points, ankle to ball, ankle to heel)
        f = getattr(b, 'footsize', 1.) * s.k
        s.limbs = getattr(b, 'limbs', None) or {**{'foot_' + t: ('thigh_' + t, 'shin_' + t, None, .125 * f, .07 * f) for t in 'lr'}, **{'hand_' + t: ('arm_' + t, 'fore_' + t, (.75, -1, -.55), 0, 0) for t in 'lr'}}
    def local(s, n, a):
        a = tuple(a) + (0,) * (3 - len(a)); m = -1 if n.endswith('_r') else 1
        if n[:4] == 'arm_': return Q(X, -a[0]) @ Q(Z, a[1] * m) @ Q(Y, a[2] * m)
        if n[:5] == 'fore_': return Q(Y, -a[1] * m) @ Q(X, -a[0]) @ Q(Y, a[2] * m)
        if n[:6] == 'thigh_': return Q(X, -a[0]) @ Q(Z, a[1] * m) @ Q(Y, a[2] * m)
        if n[:5] == 'shin_': return Q(X, a[0]) @ Q(Z, a[1] * m)
        if n[:8] == 'fingers_': return Q(Z, -a[0] * m) @ Q(X, a[1])            # curl towards the palm
        return Q(Y, a[1] * m) @ Q(X, a[0]) @ Q(Z, a[2] * m)
    def solve(s, P):
        """-> {bone: (T, Quaternion, S)} local, and world matrices"""
        L = {}; W = {}
        for n in s.names:
            t = s.rest[n].copy(); par = s.B[n][1]; r = s.local(n, P[n]) if P.get(n) is not None and n not in ('root', 'hips') and not (n in s.limbs and len(P[n]) >= 5) and n[:5] != 'foot_' else Quaternion()
            if n == 'root': t = t + Vector(P.get('root', (0, 0, 0))); r = s.local('x', P.get('root_r', (0, 0, 0)))
            if n == 'hips': t = t + Vector(P.get('loc', (0, 0, 0))); r = s.local('x', P.get('hips', (0, 0, 0)))
            sc = P.get('s:' + n, (1, 1, 1))
            if n[:5] == 'foot_' and P.get(n) is not None and len(P[n]) == 3: r = s.local('x_' + n[-1], P[n])
            L[n] = [t, r, sc]
            M = Matrix.Translation(t) @ r.to_matrix().to_4x4() @ Matrix.Diagonal((*sc, 1)); W[n] = (W[par] @ M) if par else M
            if n in s.limbs and P.get(n) is not None and len(P[n]) >= 5: s.leg(n, P[n], L, W)
        return L, W
    def leg(s, ft, f, L, W):
        """Two bone IK. Foot: f = ankle offset x, y, z from rest, foot pitch (+ toes up), yaw out. Hand: the same offset from the rest wrist, pitch 90 = points forward, yaw, roll. In root space."""
        m = -1 if ft[-1] == 'r' else 1; th, sh, pole0, kf, kb = s.limbs[ft]; R = W['root']; iR = R.inverted(); hand = pole0 is not None and not kf
        # the foot rolls over its toe or heel, so the contact point stays where it is
        a3 = radians(abs(f[3])); c, sn = cos(a3), sin(a3); h = s.abs[ft].y; kt = kf * (1 + .30 * min(1, abs(f[3]) / 50))
        if hand: pz = py = 0
        elif f[3] < 0: pz, py = kt - (kt * c - h * sn), h * c + kt * sn - h
        else: pz, py = kb * c - h * sn - kb, h * c + kb * sn - h
        H = iR @ W[th].to_translation(); T = s.abs[ft] + Vector((f[0] * m, f[1] + py, f[2] + pz)); d = T - H
        a, b = s.rest[sh].length, s.rest[ft].length; D = d.length
        if D > (a + b) * .999: s.stretch = max(s.stretch, D - (a + b)); d = d * ((a + b) * .999 / D); D = d.length; T = H + d
        yaw = radians(f[4] * m) + (radians(f[5] * m) if len(f) > 5 and not hand else 0); fw = Vector((sin(yaw * .8) + .06 * m, 0, cos(yaw * .8))).normalized() if pole0 is None else Vector((pole0[0] * m, *pole0[1:])).normalized()
        ax = d.normalized(); pole = (fw - ax * fw.dot(ax)); pole = pole.normalized() if pole.length > 1e-4 else Vector(Z)
        ca = max(-1, min(1, (a * a + D * D - b * b) / (2 * a * D))); knee = H + ax * a * ca + pole * a * sqrt(max(0, 1 - ca * ca))
        side = pole.cross(ax) * -1        # local x
        def frame(p, q, rest):            # rotation taking the rest direction to p -> q with the knee axis kept
            y = (p - q).normalized(); x = (side - y * side.dot(y)).normalized(); z = x.cross(y); M = Matrix((x, y, z)).transposed()
            y0 = -rest.normalized(); x0 = (Vector(X) - y0 * y0.x).normalized(); z0 = x0.cross(y0); M0 = Matrix((x0, y0, z0)).transposed(); return M @ M0.transposed()
        G1 = frame(H, knee, s.rest[sh]); G2 = frame(knee, T, s.rest[ft]); G3 = (Q(Y, degrees(yaw)) @ Q(X, -f[3]) @ Q(Y, f[5] * m if hand and len(f) > 5 else 0)).to_matrix()
        base = (iR @ W[s.B[th][1]]).to_3x3().normalized(); l1 = base.transposed() @ G1; l2 = G1.transposed() @ G2; l3 = G2.transposed() @ G3
        for n, l in ((th, l1), (sh, l2), (ft, l3)):
            L[n][1] = l.to_quaternion(); par = s.B[n][1]; W[n] = W[par] @ Matrix.Translation(L[n][0]) @ l.to_4x4()

    def bake(s, fn, secs, loop, sim=1.):
        """Sample a pose function (t 0..1) and add the dangling bones."""
        N = max(2, round(secs * FPS)) + 1; fr = []; s.stretch = 0
        for i in range(N): fr.append(s.solve(fn((i / (N - 1)) % 1. if loop else i / (N - 1))))
        for b, (d, L, stiff, damp, lim) in s.dangle.items():
            par = s.B[b][1]; d = Vector(d); tip = vel = None; seq = list(range(N - 1)) * 3 if loop else [0] * 12 + list(range(N)); res = {}
            for i in seq:
                Wp = fr[i][1][par]; base = Wp @ s.rest[b]; rq = Wp.to_quaternion(); aim = base + rq @ d * L
                if tip is None: tip = aim.copy(); vel = Vector((0, 0, 0))
                acc = (aim - tip) * stiff + Vector((0, -9.8 * L * 2., 0)) * sim; vel = (vel + acc / FPS) * damp; tip = tip + vel / FPS; dv = tip - base
                if dv.length < 1e-6: dv = rq @ d * L
                tip = base + dv.normalized() * L; loc = rq.inverted() @ dv.normalized(); q = d.rotation_difference(loc)
                if q.angle > radians(lim): q = Quaternion(q.axis, radians(lim)); tip = base + rq @ (q @ d) * L; vel *= .5
                res[i] = q
            if loop: res[N - 1] = res[0]
            for i in range(N): fr[i][0][b][1] = res[i] @ fr[i][0][b][1]
        out = {}
        for n in s.names:
            T = np.array([[*f[0][n][0]] for f in fr]); q = np.array([[f[0][n][1].x, f[0][n][1].y, f[0][n][1].z, f[0][n][1].w] for f in fr]); sc = np.array([f[0][n][2] for f in fr], float)
            if loop: T[-1], q[-1], sc[-1] = T[0], q[0], sc[0]
            out[n] = (T, q, sc)
        return out

# ================================================================ clip library
def keyed(*keys, lag=None, base=None):
    """Pose to pose. keys: (t, pose, ease). lag: {bone prefix: seconds as fraction} for overlap."""
    lag = lag or {}
    def f(t):
        out = {}; ks = set().union(*[k[1].keys() for k in keys])
        for ch in ks:
            d = next((v for p, v in lag.items() if ch.startswith(p)), 0.); tt = max(0., t - d) if t < 1 else t
            tt = lerp(tt, t, ss(.85, 1, t))
            if tt <= keys[0][0]: out[ch] = keys[0][1].get(ch); continue
            for a, b in zip(keys, keys[1:]):
                if tt <= b[0]: k = EASE[b[2] if len(b) > 2 else 's']((tt - a[0]) / (b[0] - a[0])); out[ch] = blend_poses({ch: a[1].get(ch)} if ch in a[1] else {}, {ch: b[1].get(ch)} if ch in b[1] else {}, k).get(ch); break
            else: out[ch] = keys[-1][1].get(ch)
        return {a: b for a, b in out.items() if b is not None}
    return f
def P(base=None, **k): d = dict(base or {}); d.update({a.replace('S_', 's:'): v for a, v in k.items()}); return d

def foot_cycle(t, step, lift, duty=.6, toe=32, heel=22, width=0., yaw=8, bounce=0.):
    """One planted foot: slides back at constant speed while down, swings forward while up. -> x, y, z, pitch, yaw"""
    t %= 1.
    if t < duty:
        u = t / duty; z = step * (.5 - u); pitch = heel * (1 - ss(0, .16, u)) - toe * ss(.66, 1, u); y = 0.
    else:
        u = (t - duty) / (1 - duty); e = u * u * (3 - 2 * u); z = step * (-.5 + e) ; y = lift * sin(pi * u) ** .9 * (1 - .25 * u); pitch = lerp(-toe, heel, ss(.08, .85, u))
    return (width, y + bounce, z, pitch, yaw)

# ---------------------------------------------------------------- zombies
class Style:
    """How a role moves. Numbers a designer may want to play with."""
    stride = 1.15; walk_t = .95; stride2 = 1.0; walk2_t = 1.1; run = 2.35; run_t = .60; run2 = 2.2; run2_t = .56; slouch = 1.; arms = 1.; sway = 1.; bounce = 1.; k = 1.; head = 1.; lift = 1.; width = .0; heavy = 0.; armout = 0.
    def __init__(s, **k): s.__dict__.update(k)
STYLE = {'walker': Style(), 'runner': Style(slouch=1.15, stride=1.3, walk_t=.8, stride2=1.15, walk2_t=.9, run=2.75, run_t=.58, run2=2.75, run2_t=.54, arms=1.1, lift=1.1),
         'brute': Style(k=1.62, slouch=.62, stride=1.75, walk_t=1.15, stride2=1.6, walk2_t=1.3, run=2.9, run_t=.80, run2=2.8, run2_t=.76, arms=.55, sway=1.25, bounce=1.5, heavy=1., armout=11, width=.03),
         'spitter': Style(slouch=.75, stride=1.05, walk_t=.9, stride2=.95, walk2_t=1.05, run=2.0, run2=1.9, armout=10, sway=1.3, width=.02), 'dummy': Style(slouch=.1, stride=1.2, walk_t=.92, stride2=1.05, arms=.5, bounce=1.6, sway=1.2, lift=1.5)}

def stand(v):
    q = v.slouch; k = v.k
    return dict(loc=(0, -.045 * k, 0), hips=(5 * q, 0, 0), spine=(10 * q, 0, 0), chest=(13 * q, 0, 0), neck=(12 * q, 0, 0), head=(-30 * q, 0, 0), jaw=(5, 0, 0), arm_l=(14, 8 + v.armout, 0), arm_r=(20, 9 + v.armout, 0), fore_l=(28, 10), fore_r=(38, 14), hand_l=(8, 0, 0), hand_r=(12, 0, 0),
                fingers_l=(12, 0), fingers_r=(18, 0), foot_l=(.015 * k + v.width, 0, .05 * k, 0, 14), foot_r=(.015 * k + v.width, 0, -.05 * k, 0, 18))

def zombie_clips(v):
    st = stand(v); k = v.k; w = v.width; A = v.arms; ao = v.armout; D = {}
    def clip(name, secs, loop, metres=0., sim=1.):
        def deco(f): D[name] = (f, secs, loop, metres, sim); return f
        return deco

    @clip('idle', 2.4, True)
    def idle(t):
        p = Pose(st); b = S(t); tw = ss(.55, .6, t) * (1 - ss(.66, .74, t))              # breath, and one twitch per cycle
        return p.add(loc=(.018 * k * S(t), -.012 * k * (b + 1), 0), hips=(0, 4 * S(t), 3 * S(t) * v.sway), spine=(2.5 * b, 0, -2 * S(t)), chest=(3 * b, -5 * S(t, .1), -3 * S(t, .05)), head=(-3 * S(t, -.1) - 6 * tw, 10 * S(t, .08) + 16 * tw, 9 + 5 * S(t, .12) - 14 * tw), jaw=(5 + 4 * S(t, .2) + 10 * tw, 0, 0),
                     arm_l=(6 * S(t, -.12), 2 * b, 0), arm_r=(6 * S(t, .3), 2 * b, 0), fore_l=(7 * S(t, -.2), 0, 0), fore_r=(7 * S(t, .2) + 10 * tw, 0, 0), shoulder_l=(0, 0, 3 * b), shoulder_r=(0, 0, 3 * b), fingers_l=(14 * S(t, .3), 0, 0), fingers_r=(14 * S(t, .1), 0, 0))

    @clip('walk', v.walk_t, True, v.stride)
    def walk(t):
        # Lurching shamble: the left step is a big one, the right foot scrapes after it.
        du = .60; s = v.stride * du; fl = foot_cycle(t, s, .10 * k * v.lift, du, 30, 20, w, 9); fr = foot_cycle(t + .5, s, .055 * k * v.lift, du, 38, 8, w + .01, 22)
        dip = C(2 * t, -.10); p = Pose(st)
        p.update(foot_l=fl, foot_r=fr); sw = S(t, .10) * v.sway
        return p.add(loc=(.045 * k * sw, (-.040 - .024 * dip * v.bounce) * k, .02 * k * S(2 * t)), hips=(3, 11 * C(t), -5.5 * sw), spine=(2 + 3 * dip, -4 * C(t), 5 * sw), chest=(3 + 4 * C(2 * t, -.18), -13 * C(t, -.06), 6 * sw), neck=(4 * C(2 * t, -.22), 5 * C(t), 0), head=(-14 + 6 * C(2 * t, -.30), 8 * C(t, -.1), 9 * S(t, -.05)), jaw=(9 + 8 * C(2 * t, -.4), 0, 5 * S(t)),
                     arm_l=((38 + 22 * -C(t, -.08)) * A, 3 + 5 * S(2 * t, .1), 0), arm_r=((52 + 14 * C(t, -.08)) * A, 6 + 4 * S(2 * t), 0), fore_l=(18 + 16 * S(t, -.2), 6, 0), fore_r=(16 + 12 * S(t, .3), 0, 0), hand_l=(18 * C(2 * t, -.42) + 14, 0, 0), hand_r=(20 * C(2 * t, -.38) + 10, 0, 0), fingers_l=(14 * C(2 * t, -.5), 0, 0), fingers_r=(14 * C(2 * t, -.5), 0, 0),
                     shoulder_l=(0, 6 * C(t), 5 * dip), shoulder_r=(0, -6 * C(t), 5 * dip))

    @clip('walk2', v.walk2_t, True, v.stride2)
    def walk2(t):
        # Sleepwalker: wide sway, arms dangling like wet towels, head hanging to one side.
        du = .64; s = v.stride2 * du; p = Pose(st); p.update(foot_l=foot_cycle(t, s, .07 * k * v.lift, du, 22, 14, w + .035 * k, 24), foot_r=foot_cycle(t + .5, s, .085 * k * v.lift, du, 22, 14, w + .035 * k, 24)); sw = S(t, .12) * v.sway; dip = C(2 * t, -.1)
        return p.add(loc=(.085 * k * sw, (-.035 - .018 * dip) * k, 0), hips=(2, 8 * C(t), -10 * sw), spine=(4, 0, 9 * sw), chest=(6 + 3 * dip, -10 * C(t, -.1), 11 * sw), neck=(8, 0, -6 * sw), head=(-10 + 5 * C(2 * t, -.3), 6 * C(t), 22 - 16 * S(t, 0.)), jaw=(16 + 6 * dip, 0, 6),
                     arm_l=(-4 + 24 * -C(t, -.16), 6 + 9 * S(t, .05), 0), arm_r=(-8 + 24 * C(t, -.16), 6 - 9 * S(t, .05), 0), fore_l=(-10 + 12 * -C(t, -.28), 0, 0), fore_r=(-18 + 12 * C(t, -.28), 0, 0), hand_l=(16 * -C(t, -.4), 0, 0), hand_r=(16 * C(t, -.4), 0, 0))

    def runner(t, arms, stride, burn=0.):
        du = .36; s = stride * du; p = Pose(st); lift = .26 * k * v.lift
        fl, fr = foot_cycle(t, s, lift, du, 48, 14, w, 6), foot_cycle(t + .5, s, lift, du, 48, 14, w, 6)
        def kick(f, t): u = (t % 1. - du) / (1 - du); return f if u < 0 else (f[0], f[1] + .10 * k * sin(pi * min(1, u * 1.7)) ** 2, f[2] - .16 * k * sin(pi * min(1, u * 1.9)), f[3] - 34 * sin(pi * min(1, u * 1.7)), f[4])
        p.update(foot_l=kick(fl, t), foot_r=kick(fr, t + .5)); up = C(2 * t, -.18 - .25)                     # highest in the flight
        p.add(loc=(.03 * k * S(t, .1), (-.055 + .055 * up * v.bounce) * k, .02 * k), hips=(12, 20 * C(t), -5 * S(t, .1)), spine=(8, -8 * C(t), 3 * S(t)), chest=(4 - 5 * up, -26 * C(t, -.03), 6 * S(t, .1)), neck=(-4, 8 * C(t), 0), head=(-18 + 8 * C(2 * t, -.05), 12 * C(t), 14 * S(t, -.08)), jaw=(20 + 10 * C(2 * t, .2), 0, 8 * S(t)))
        return arms(t, p)
    @clip('run', v.run_t, True, v.run)
    def run(t):
        # Everything above the shoulders is a car dealership tube man.
        def arms(t, p): return p.add(arm_l=(128 + 42 * S(t, .1), 22 + 26 * C(t, .1), 0), arm_r=(120 + 42 * S(t, .6), 22 + 26 * C(t, .6), 0), fore_l=(8 + 44 * S(t, -.12), 0, 0), fore_r=(6 + 44 * S(t, .38), 0, 0), hand_l=(-10 + 40 * S(t, -.28), 0, 0), hand_r=(-10 + 40 * S(t, .22), 0, 0), fingers_l=(-10, 0, 0), fingers_r=(-10, 0, 0), shoulder_l=(0, 0, 12), shoulder_r=(0, 0, 12))
        return runner(t, arms, v.run)
    @clip('run2', v.run2_t, True, v.run2)
    def run2(t):
        # Sprinter who learned it from a picture: huge pumping elbows, chin first.
        def arms(t, p): return p.add(neck=(14, 0, 0), head=(-26, 0, 0), chest=(8, 0, 0), arm_l=(8 + 78 * -C(t, -.02), 12, 0), arm_r=(2 + 78 * C(t, -.02), 12, 0), fore_l=(58 + 22 * -C(t, -.1), 10, 0), fore_r=(48 + 22 * C(t, -.1), 10, 0), hand_l=(24 * -C(t, -.2), 0, 0), hand_r=(24 * C(t, -.2), 0, 0), fingers_l=(20, 0, 0), fingers_r=(20, 0, 0))
        return runner(t, arms, v.run2)
    @clip('burn_run', .52, True, v.run2 * .9)
    def burn(t):
        def arms(t, p): return p.add(chest=(-22 + 8 * S(2 * t), 18 * S(t), 10 * S(t)), head=(-28 + 16 * S(2 * t, .3), 30 * S(t, .1), 16 * S(2 * t)), jaw=(22, 0, 10 * S(3 * t)), arm_l=(150 + 30 * S(2 * t), 26 + 24 * S(2 * t, .3), 0), arm_r=(150 + 30 * S(2 * t, .5), 26 + 24 * S(2 * t, .8), 0), fore_l=(50 * S(2 * t, .2), 0, 0), fore_r=(50 * S(2 * t, .7), 0, 0), hand_l=(45 * S(2 * t, .4), 0, 0), hand_r=(45 * S(2 * t, .9), 0, 0))
        return runner(t, arms, v.run2 * .9)

    # ---- attacks: contact at 45 percent
    ft = dict(foot_l=(w + .02 * k, 0, .10 * k, 0, 12), foot_r=(w + .03 * k, 0, -.14 * k, 0, 26))
    lean = dict(foot_l=(w + .02 * k, 0, .20 * k, 0, 8), foot_r=(w + .03 * k, 0, -.18 * k, -28, 24))
    wind = P(st, loc=(0, -.03 * k, -.10 * k), hips=(-8, 0, 0), spine=(-10, 0, 0), chest=(-20, 0, 0), neck=(0, 0, 0), head=(-6, 0, 0), jaw=(8, 0, 0), arm_l=(158, 26, 0), arm_r=(168, 26, 0), fore_l=(52, 0), fore_r=(58, 0), hand_l=(-30, 0, 0), hand_r=(-30, 0, 0), fingers_l=(-20, 0), fingers_r=(-20, 0), shoulder_l=(0, 0, 16), shoulder_r=(0, 0, 16), **ft)
    chop = P(st, loc=(0, -.12 * k, .13 * k), hips=(16, 0, 0), spine=(22, 0, 0), chest=(26, 0, 0), neck=(16, 0, 0), head=(-40, 0, 0), jaw=(30, 0, 0), arm_l=(62, 4, 0), arm_r=(58, 4, 0), fore_l=(10, 4), fore_r=(10, 4), hand_l=(38, 0, 0), hand_r=(38, 0, 0), fingers_l=(40, 0), fingers_r=(40, 0), **lean)
    rec = P(chop, loc=(0, -.09 * k, .07 * k), arm_l=(26, 8, 0), arm_r=(30, 8, 0), fore_l=(20, 8), fore_r=(16, 8), jaw=(10, 0, 0), chest=(20, 0, 0), head=(-34, 0, 0), foot_r=(w + .03 * k, 0, -.14 * k, -10, 24))
    clip('attack', .80 + .3 * v.heavy, False)(keyed((0, st), (.30, wind, 'o'), (.45, chop, 'i'), (.62, rec, 'o'), (1, st), lag={'fore': .025, 'hand': .05, 'head': .03, 'fingers': .06}))
    w2 = P(st, loc=(-.05 * k, -.04 * k, -.06 * k), hips=(0, -26, 4), spine=(0, -20, 0), chest=(-6, -34, -6), head=(-16, 44, 8), arm_r=(64, 78, 0), fore_r=(46, 0), hand_r=(-30, 0, 0), arm_l=(20, 26, 0), fore_l=(60, 20), jaw=(4, 0, 0), fingers_r=(-20, 0), **ft)
    s2 = P(st, loc=(.05 * k, -.09 * k, .10 * k), hips=(10, 28, -5), spine=(12, 20, 0), chest=(14, 42, 8), head=(-26, -40, -10), arm_r=(84, -28, 0), fore_r=(14, 10), hand_r=(30, 0, 0), arm_l=(-34, 26, 0), fore_l=(26, 0), jaw=(26, 0, 0), fingers_r=(26, 0), **lean)
    clip('attack2', .85 + .3 * v.heavy, False)(keyed((0, st), (.32, w2, 'o'), (.45, s2, 'i'), (.64, P(s2, chest=(16, 50, 8), arm_r=(60, -34, 0), jaw=(12, 0, 0)), 'o'), (1, st), lag={'fore': .02, 'hand': .05, 'head': .04}))

    h1 = P(st, loc=(0, -.05 * k, -.09 * k), hips=(-10, 8, 0), spine=(-14, 8, 0), chest=(-20, 16, 6), neck=(-14, 0, 0), head=(-34, 20, 16), jaw=(26, 0, 0), arm_l=(52, 40, 0), arm_r=(38, 46, 0), fore_l=(50, 0), fore_r=(62, 0), hand_l=(-30, 0, 0), hand_r=(-30, 0, 0), **ft)
    clip('hit', .42, False)(keyed((0, st), (.20, h1, 'o'), (1, st, 'b'), lag={'head': .04, 'fore': .05, 'hand': .08}))

    # ---- deaths end lying down and stay there
    air = dict(foot_l=None, foot_r=None)
    lie = dict(root=(0, .125 * k, .42 * k), root_r=(-90, 0, 0), loc=(0, 0, 0), hips=(0, 0, 0), spine=(-3, 0, 0), chest=(-4, 0, 0), neck=(-6, 0, 0), head=(4, 24, 10), jaw=(24, 0, 6), arm_l=(6, 72, 0), arm_r=(-2, 98, 0), fore_l=(26, 0), fore_r=(16, 0), hand_l=(-14, 0, 0), hand_r=(-16, 0, 0), thigh_l=(4, 14), thigh_r=(20, 12), shin_l=(6,), shin_r=(42,), foot_l=(-26, 20, 0), foot_r=(-18, 24, 0))
    fall1 = P(lie, root=(0, .02 * k, 0), root_r=(-14, 0, 0), loc=(0, -.10 * k, 0), chest=(-26, 14, 0), spine=(-16, 0, 0), head=(-20, -20, 0), arm_l=(120, 40, 0), arm_r=(150, 46, 0), fore_l=(30, 0), fore_r=(20, 0), thigh_l=(14, 8), thigh_r=(24, 6), shin_l=(26,), shin_r=(38,), foot_l=(-10, 10, 0), foot_r=(-8, 10, 0))
    fall2 = P(lie, root=(0, .16 * k, .30 * k), root_r=(-66, 0, 0), arm_l=(150, 60, 0), arm_r=(160, 60, 0), head=(30, 0, 0), chest=(14, 0, 0), spine=(10, 0, 0), thigh_l=(52, 10), thigh_r=(66, 10), shin_l=(30,), shin_r=(50,))
    boing = P(lie, root=(0, .16 * k, .42 * k), root_r=(-93, 0, 0), thigh_l=(34, 16), thigh_r=(46, 14), shin_l=(20,), shin_r=(60,), arm_l=(20, 80, 0), arm_r=(16, 104, 0), chest=(8, 0, 0), head=(20, 20, 10))
    start = P(blend_poses(st, {}, 0), thigh_l=(4, 3), thigh_r=(-4, 3), shin_l=(8,), shin_r=(8,), foot_l=(0, 14, 0), foot_r=(0, 18, 0), root=(0, 0, 0), root_r=(0, 0, 0))
    clip('death', 1.15, False)(keyed((0, start), (.20, fall1, 'o'), (.46, fall2, 'i'), (.55, lie, 'l'), (.68, boing, 'o'), (.82, lie, 'i'), (1, lie), lag={'arm': .03, 'fore': .05, 'hand': .06, 'head': .03}))
    # death2: knees, a moment of doubt, then face first with the bottom in the air
    kn = P(start, loc=(0, -.40 * k, 0), root=(0, 0, 0), hips=(-4, 0, 0), spine=(-6, 0, 4), chest=(-8, 0, 6), neck=(0, 0, 0), head=(-26, 0, 14), jaw=(20, 0, 0), thigh_l=(2, 10), thigh_r=(-2, 10), shin_l=(88,), shin_r=(92,), foot_l=(60, 10, 0), foot_r=(60, 10, 0), arm_l=(-6, 14, 0), arm_r=(-6, 14, 0), fore_l=(10, 0), fore_r=(10, 0))
    kn2 = P(kn, chest=(-14, 0, -10), head=(-30, 10, -20), spine=(-8, 0, -6), arm_l=(40, 40, 0), arm_r=(50, 40, 0), fore_l=(70, 0), fore_r=(70, 0))
    face = P(kn, root=(0, .0, .10 * k), loc=(0, -.42 * k, -.02 * k), hips=(74, 0, 0), spine=(16, 0, 0), chest=(8, 0, 0), neck=(-18, 0, 0), head=(-34, 30, 0), jaw=(28, 0, 10), arm_l=(20, 20, 0), arm_r=(10, 34, 0), fore_l=(-6, 0), fore_r=(8, 0), hand_l=(-20, 0, 0), hand_r=(-20, 0, 0), thigh_l=(76, 12), thigh_r=(72, 14), shin_l=(88,), shin_r=(86,), foot_l=(56, 10, 0), foot_r=(56, 10, 0))
    clip('death2', 1.5, False)(keyed((0, start), (.18, kn, 'i'), (.25, P(kn, loc=(0, -.37 * k, 0)), 'o'), (.31, kn, 'i'), (.48, kn2), (.66, face, 'i'), (.74, P(face, loc=(0, -.38 * k, -.02 * k), hips=(70, 0, 0)), 'o'), (.83, face, 'i'), (1, face), lag={'arm': .02, 'fore': .05, 'hand': .06, 'head': .03}))

    @clip('climb', .9, True, .8)
    def climb(t):
        # Hand over hand, body close to the wall in front (z = +.35). 0.8 m up per cycle.
        a, b = S(t), S(t, .5); reach = lambda x: 118 + 48 * x
        p = P(st, loc=(.03 * k * a, .02 * k * abs(a), 0), hips=(6, 0, 8 * a), spine=(2, 0, -6 * a), chest=(0, 10 * a, -8 * a), neck=(-6, 0, 0), head=(-26, 14 * a, 6 * a), jaw=(12, 0, 0), arm_l=(reach(a), 10, 0), arm_r=(reach(b), 10, 0), fore_l=(34 - 26 * a, 4), fore_r=(34 - 26 * b, 4), hand_l=(-24 * a, 0, 0), hand_r=(-24 * b, 0, 0), fingers_l=(40, 0), fingers_r=(40, 0), foot_l=(.05 * k, (.24 + .18 * b) * k, .12 * k, -24, 26), foot_r=(.05 * k, (.24 + .18 * a) * k, .12 * k, -24, 26))
        return p
    v0 = P(start, chest=(24, 0, 0), arm_l=(70, 10, 0), arm_r=(70, 10, 0), loc=(0, -.14 * k, 0), thigh_l=(40, 6), thigh_r=(10, 6), shin_l=(60,), shin_r=(40,))
    v1 = P(start, loc=(0, .42 * k, .10 * k), hips=(34, 0, 22), spine=(16, 0, 0), chest=(10, 0, -10), head=(-46, 0, 0), jaw=(24, 0, 0), arm_l=(30, 10, 0), arm_r=(34, 16, 0), fore_l=(6, 0), fore_r=(6, 0), hand_l=(-50, 0, 0), hand_r=(-50, 0, 0), thigh_l=(76, 40), thigh_r=(-22, 16), shin_l=(48,), shin_r=(50,), foot_l=(-20, 0, 0), foot_r=(-40, 0, 0))
    v2 = P(v1, loc=(0, .30 * k, .28 * k), hips=(6, 0, -6), chest=(-4, 0, 6), arm_l=(110, 50, 0), arm_r=(-30, 60, 0), thigh_l=(34, 8), thigh_r=(66, 24), shin_l=(12,), shin_r=(70,), hand_l=(0, 0, 0), hand_r=(0, 0, 0))
    v3 = P(start, loc=(0, -.24 * k, .10 * k), hips=(26, 0, 0), chest=(26, 0, 0), head=(-44, 0, 0), arm_l=(60, 44, 0), arm_r=(50, 50, 0), thigh_l=(74, 8), thigh_r=(56, 8), shin_l=(84,), shin_r=(80,), foot_l=(-16, 12, 0), foot_r=(-10, 14, 0))
    clip('vault', .80, False)(keyed((0, start), (.14, v0, 'o'), (.42, v1, 'o'), (.66, v2, 'l'), (.80, v3, 'i'), (1, start), lag={'arm': .02, 'head': .03}))

    @clip('stun', 1.6, True)
    def stun(t):
        # Dizzy: the body draws circles, the feet hold on for dear life, the head lags behind.
        p = Pose(st); p.update(foot_l=(.09 * k + w, 0, .06 * k, 0, 24), foot_r=(.09 * k + w, 0, -.03 * k, 0, 28))
        return p.add(loc=(.085 * k * S(t), -.07 * k + .015 * k * C(2 * t), .06 * k * C(t)), hips=(4 * C(t), 0, -7 * S(t)), spine=(9 * C(t, -.05), 0, 9 * S(t, -.05)), chest=(11 * C(t, -.1), 14 * S(t, .1), 12 * S(t, -.1)), neck=(10 * C(t, -.2), 0, -10 * S(t, -.2)), head=(12 + 18 * C(t, -.28), 20 * S(t, -.1), 26 * S(t, -.3)), jaw=(18, 0, 10 * S(t)), arm_l=(2 + 24 * C(t, -.2), 14 + 18 * S(t, -.2), 0), arm_r=(-4 + 24 * C(t, -.3), 14 - 18 * S(t, -.2), 0), fore_l=(-8 + 18 * C(t, -.35), 0, 0), fore_r=(-16 + 18 * C(t, -.4), 0, 0))

    # trip: a proper banana skin, 2 s, gets up again at the end
    t1 = P(start, root=(0, .05 * k, -.05 * k), root_r=(26, 0, 0), loc=(0, -.02 * k, 0), spine=(-10, 0, 0), chest=(-18, 0, 0), head=(-30, 0, 0), jaw=(30, 0, 0), arm_l=(150, 40, 0), arm_r=(120, 60, 0), fore_l=(10, 0), fore_r=(20, 0), thigh_l=(-34, 6), thigh_r=(20, 6), shin_l=(60,), shin_r=(20,))
    t2 = P(start, root=(0, .17 * k, -.55 * k), root_r=(90, 0, 0), loc=(0, 0, 0), hips=(0, 0, 0), spine=(-4, 0, 0), chest=(-6, 0, 0), neck=(-14, 0, 0), head=(-30, 28, 0), jaw=(30, 0, 0), arm_l=(168, 34, 0), arm_r=(164, 40, 0), fore_l=(4, 0), fore_r=(8, 0), hand_l=(-10, 0, 0), hand_r=(-10, 0, 0), thigh_l=(-6, 12), thigh_r=(-4, 12), shin_l=(10,), shin_r=(12,), foot_l=(52, 20, 0), foot_r=(52, 20, 0))
    t3 = P(t2, shin_l=(76,), shin_r=(16,)); t4 = P(t2, shin_l=(14,), shin_r=(80,), head=(-26, -28, 0))
    t5 = P(start, root=(0, 0, -.18 * k), root_r=(0, 0, 0), loc=(0, -.34 * k, 0), hips=(66, 0, 0), spine=(14, 0, 0), chest=(8, 0, 0), head=(-50, 0, 0), arm_l=(66, 14, 0), arm_r=(66, 14, 0), fore_l=(10, 0), fore_r=(10, 0), hand_l=(-60, 0, 0), hand_r=(-60, 0, 0), thigh_l=(112, 10), thigh_r=(60, 10), shin_l=(76,), shin_r=(94,), foot_l=(28, 10, 0), foot_r=(58, 10, 0))
    clip('trip', 2.0, False)(keyed((0, start), (.09, t1, 'l'), (.19, t2, 'i'), (.25, P(t2, root=(0, .22 * k, -.55 * k), arm_l=(150, 40, 0), arm_r=(150, 40, 0)), 'o'), (.31, t2, 'i'), (.42, t3), (.54, t4), (.62, t2), (.78, t5), (1, start), lag={'head': .012, 'fore': .012}))

    @clip('fall', .8, True)
    def fall(t):
        c = lambda ph: (110 + 70 * S(t, ph), 60 + 24 * C(t, ph), 0)
        return P(st, loc=(0, 0, 0), root_r=(12 + 6 * S(t), 0, 8 * C(t)), hips=(6, 0, 0), spine=(-8, 0, 6 * S(t)), chest=(-16 + 6 * S(2 * t), 10 * S(t), 0), head=(-20 + 12 * S(2 * t), 16 * C(t), 10 * S(t)), jaw=(32, 0, 0), arm_l=c(0), arm_r=c(.42), fore_l=(20 + 24 * S(t, .2), 0), fore_r=(20 + 24 * S(t, .7), 0), hand_l=(30 * S(t, .3), 0, 0), hand_r=(30 * S(t, .8), 0, 0), thigh_l=(26 + 44 * S(t), 12), thigh_r=(26 - 44 * S(t), 12), shin_l=(48 - 30 * C(t),), shin_r=(48 + 30 * C(t),), foot_l=(20, 0, 0), foot_r=(20, 0, 0))

    @clip('flat', 1.6, True)
    def flat(t):
        # A sheet of paper with a face. Depth is squashed on the root, the body waves from the feet up.
        b = lambda ph, a: a * S(t, -ph); h = .10 + .05 * S(2 * t)
        return P({}, **{'s:root': (1.12, 1.03, .055)}, root=(.09 * k * S(t, .1), h * k, 0), root_r=(b(0, 6), b(.2, 16), 10 * S(t)), hips=(b(.05, 7), 0, b(0, 6)), spine=(b(.13, 10), 0, b(.1, 6)), chest=(b(.22, 13), 0, b(.18, 8)), neck=(b(.3, 12), 0, 0), head=(b(.38, 14), 0, 8 + b(.3, 12)), jaw=(4, 0, 0), arm_l=(b(.25, 14), 78 + b(.3, 16), 0), arm_r=(b(.25, 14), 78 + b(.45, 16), 0), fore_l=(b(.35, 10), 0), fore_r=(b(.35, 10), 0), thigh_l=(b(-.1, 12), 13), thigh_r=(b(-.05, 12), 13), shin_l=(8 + b(-.2, 10),), shin_r=(8 + b(-.15, 10),), foot_l=(50, 30, 0), foot_r=(50, 30, 0))

    tk = P(st, loc=(0, -.04 * k, -.02 * k), hips=(-2, 8, 0), spine=(2, 0, 0), chest=(4, 0, 4), neck=(4, 0, 0), head=(-20, 14, 14), jaw=(3, 0, 0), arm_r=(46, -16, 0), fore_r=(116, 26), hand_r=(24, 0, 0), fingers_r=(30, 0), arm_l=(28, -14, 0), fore_l=(82, 46), foot_l=(.03 * k + w, 0, .06 * k, 0, 24), foot_r=(.02 * k + w, 0, -.05 * k, 0, 18))
    idea = P(tk, chest=(-10, 0, 0), head=(-26, 0, 0), jaw=(28, 0, 0), arm_r=(150, 10, 0), fore_r=(16, 0), hand_r=(0, 0, 0), fingers_r=(0, 0), loc=(0, .0, 0))
    clip('think', 2.6, False)(keyed((0, st), (.14, tk), (.30, P(tk, head=(-22, -10, -12), fingers_r=(0, 0))), (.46, P(tk, head=(-14, 18, 12), fingers_r=(34, 0))), (.58, P(tk, head=(-26, -6, -8), fingers_r=(0, 0))), (.64, P(tk, loc=(0, -.09 * k, 0), chest=(14, 0, 0))), (.70, idea, 'o'), (.84, P(idea, head=(-22, 12, 8))), (.90, P(st, head=(10, 0, 0), chest=(24, 0, 0))), (1, st), lag={'head': .01}))
    wv = P(st, chest=(-8, 0, 6), spine=(0, 0, 4), head=(-24, 0, -10), jaw=(22, 0, 0), arm_r=(20, 150, 0), hand_r=(0, 0, 0), fingers_r=(-10, 0), loc=(0, -.02 * k, 0))
    clip('wave', 1.5, False)(keyed((0, st), (.16, P(wv, fore_r=(0, 0, 0), arm_r=(20, 128, 0)), 'o'), (.28, P(wv, arm_r=(20, 164, 0), hand_r=(0, 0, 24))), (.40, P(wv, arm_r=(20, 126, 0), hand_r=(0, 0, -24))), (.52, P(wv, arm_r=(20, 164, 0), hand_r=(0, 0, 24))), (.64, P(wv, arm_r=(20, 126, 0), hand_r=(0, 0, -24))), (.76, P(wv, arm_r=(20, 160, 0))), (1, st), lag={'hand': .04, 'fore': .02}))
    sp0 = P(st, loc=(0, -.05 * k, -.08 * k), hips=(-8, 0, 0), spine=(-14, 0, 0), chest=(-22, 0, 0), neck=(-24, 0, 0), head=(-20, 0, 0), jaw=(0, 0, 0), arm_l=(-10, 34, 0), arm_r=(-10, 34, 0), fore_l=(50, 0), fore_r=(50, 0), **{'s:chest': (1.12, 1., 1.14)}, **ft)
    sp1 = P(st, loc=(0, -.08 * k, .10 * k), hips=(14, 0, 0), spine=(16, 0, 0), chest=(18, 0, 0), neck=(26, 0, 0), head=(-44, 0, 0), jaw=(40, 0, 0), arm_l=(-40, 30, 0), arm_r=(-40, 30, 0), fore_l=(10, 0), fore_r=(10, 0), **{'s:chest': (.95, 1, .92)}, **lean)
    clip('spit', 1.0, False)(keyed((0, P(st, **{'s:chest': (1, 1, 1)})), (.38, sp0, 'o'), (.44, P(sp0, head=(-26, 0, 6))), (.52, sp1, 'i'), (.70, P(sp1, jaw=(26, 0, 0)), 'o'), (1, P(st, **{'s:chest': (1, 1, 1)})), lag={'head': .02, 'jaw': .01}))
    return D

META = {}
def dangles(k): return {'tail_l': ((0, -1, 0), .25 * k, 160, .80, 50), 'tail_r': ((0, -1, 0), .25 * k, 160, .80, 50), 'tie': ((0, -1, 0), .22 * k, 120, .86, 55), 'hat': ((0, 1, 0), .16 * k, 420, .72, 11)}
def bake_all(rig, D):
    out = {}
    for n, (f, secs, loop, metres, sim) in D.items():
        out[n] = rig.bake(f, secs, loop, sim); META[n] = dict(secs=round(max(2, round(secs * FPS)) / FPS, 4), loop=loop, metres=round(metres, 3))
        if rig.stretch > .02: print('  stretch', n, round(rig.stretch, 3))
    return out
def clips(b, role):
    v = STYLE.get(role, STYLE['walker']); r = Rig(b, dangles(b.s.k)); return bake_all(r, zombie_clips(v))
