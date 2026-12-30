"""Who works where. One outfit per class and map: same class = same skeleton, clips, face and silhouette, the clothes belong to the map.
SLOTS names the optional pieces of a body (accessory groups 1-12 and 15, 13 = left forearm, 14 = bone stump), VARIANTS picks from them."""
from chars_zombies import *
from chars_props import *

FREE = (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15)
SLOTS, OUTFIT, VARIANTS = {}, {}, {}
def slot(m, key, name): return m.on(group=FREE[SLOTS[key].index(name)])
def body(key, slots, rows):
    """rows: (label, slots that show, cloth a, cloth b[, skin]). '-' in the slots = the left forearm is gone."""
    SLOTS[key] = slots.split(); assert len(SLOTS[key]) <= len(FREE), key; used = {s for r in rows for s in r[1].split()} - {'-'}; assert used == set(SLOTS[key]), (key, used ^ set(SLOTS[key]))
    VARIANTS[key] = [(r[0], sum(1 << FREE[SLOTS[key].index(s)] for s in r[1].split() if s != '-') + (1 << (14 if '-' in r[1].split() else 13)), *r[2:]) for r in rows]
    def deco(f): OUTFIT[key] = f; return f
    return deco
OVAL = lambda u, v: (u * sqrt(1 - v * v / 2), v * sqrt(1 - u * u / 2))

# ================================================================ SOGGY BOTTOM RESORT: the staff
def shirt(m, b, T, c, y0, tint='a', paint=None, grow=.005):
    k = b.s.k; n = b.s.neck; pt = paint or (lambda q: (cloth(k=k)(q), over(q, (np.abs(q.X) < .003 * k) * (q.N[..., 2] > 0) * .7, '6a6480'), over(q, (np.hypot(q.X, (q.Y / k / .062) % 1 * .062 * k - .031 * k) < .007 * k) * (q.N[..., 2] > 0) * 1., 'f0b93e')))
    m.loft(T.rings(y0, n[0] - .012 * k, grow * k, 8), c, 16, 1, name='shirt', tint=tint, bone=b.coat, paint=pt, cap=([(0, .93), (-.03, .001)], 'soft'), keep=True)
    for q in (1, -1): m.tube([V(0, n[0] + .016 * k, n[1] - .072 * k), V(q * .075 * k, n[0] + .014 * k, n[1] - .02 * k), V(q * .070 * k, n[0] - .006 * k, n[1] + .058 * k), V(q * .026 * k, n[0] - .050 * k, n[1] + .092 * k)], [(.022 * k, .008 * k), (.026 * k, .009 * k), (.028 * k, .010 * k), (.012 * k, .006 * k)], c, 5, 1, front=(q, 0, .3), name='collar', tint=tint, paint=cloth(k=k, dirt=0), bone=b.torso, lod=1)

@body('walker_resort', 'bellhop chef maid desk waiter ring flamingo armbands doughnut tufts mop', [
    ('bellhop', 'bellhop tufts ring', 'c8323c', '3b3350'), ('chef', 'chef doughnut', 'f3ecdc', '4d5a78'), ('housekeeping', 'maid mop flamingo', '3f8f9a', '3a3f58'), ('receptionist', 'desk tufts doughnut', '2f4f9a', '2f3350'), ('waiter', 'waiter tufts armbands', 'f6f1e6', '2c2a3a'),
    ('bellhop', 'bellhop flamingo', '2f6f8f', '2e2a48', 'a8bf9a'), ('chef', 'chef tufts armbands', 'dfe8ee', '3b3350', 'c0b98e'), ('housekeeping', 'maid mop', '8a62a8', '3a3350', 'b9c98a'), ('receptionist', 'desk mop', '9a3a58', '3a3044', 'a4c480'), ('waiter', 'waiter flamingo', 'f6f1e6', '3a2c3c', 'b9b784'),
    ('bellhop', 'bellhop mop armbands', '7a3f98', '3b3350', '9ab88a'), ('chef', 'chef ring -', 'f3ecdc', '5a4a58', '93b6a0'), ('housekeeping', 'maid ring -', '3f8f9a', '4a4a68', '8fbfa6'), ('receptionist', 'desk ring', '2f7a68', '2a3444', 'c3c792'), ('waiter', 'waiter mop doughnut -', 'e8ecf2', '2c2a3a', '9ab88a'), ('bellhop', 'bellhop tufts -', 'c8323c', '2e2a48', 'c3c792')])
def walker_resort(m, b, R):
    T = Torso(R['torso']); k = b.s.k; sk, bl = R['skin'], R['blotch']; n = b.s.neck; h = b.s.hip[1]; S = lambda s: slot(m, 'walker_resort', s); c, tr = 'c8323c', '3b3350'
    neck(m, b, sk, bl); shirt(m, b, T, c, h - .02 * k); ribs(m, b, 'shirt', T.front(h + .22 * k, -.085 * k), (-.55, 0, 1), .125 * k, .14 * k, k=k); pelvis(m, b, T, tr, h - .11 * k, h + .04 * k, grow=.008)
    for q, t in SIDES:
        leg(m, b, t, tr, sk, to=.95 if t == 'l' else .64, r=(.096, .084, .078, .080), blotch=bl, ragged=t == 'r', skin_r=(.048, .036)); m.stroke([b.J['thigh_' + t] + V(q * .10, .02, 0) * k, b.J['shin_' + t] + V(q * .085, 0, 0) * k, b.J['foot_' + t] + V(q * .08, 0, 0) * k], .010 * k, 'f0b93e', 'leg_' + t, .9)
    feet(m, b, sk, bl, c='2a2434'); long_arms(m, b, R, c, cuff='f6f0e2', r=(.066, .070, .060, .052)); name_badge(m, b, 'shirt', T.front(h + .40 * k, .085 * k), (.4, 0, 1), k=k, bone=b.torso)
    with S('bellhop'): jacket(m, b, T, buttons=False); bellhop_hat(m, b)
    with S('chef'): apron(m, b, T, hem=.50 * k, top=1.245 * k); toque(m, b); m.tube([V(.09 * k, n[0] - .01 * k, .03 * k), V(0, n[0] - .035 * k, .095 * k), V(-.09 * k, n[0] - .01 * k, .03 * k), V(0, n[0] + .012 * k, -.075 * k), V(.09 * k, n[0] - .01 * k, .03 * k)], [(.026 * k, .020 * k)] * 5, 'd8402f', 5, 1, cap=(None, None), name='kerchief', paint=cloth(seam=False, dirt=0, k=k), bone=b.torso)
    with S('maid'): apron(m, b, T, 'fbf6ee', hem=.46 * k, top=1.20 * k, stain=None, trim='3a3350'); frill_cap(m, b); duster(m, b)
    with S('desk'): blazer(m, b, T, '2f4f9a', 'f0b93e'); necktie(m, b, T, 'f0b93e', 'c8323c', L=.22); bell_hat(m, b)
    with S('waiter'): waistcoat(m, b, T, '2a2636'); bowtie(m, b, T, 'c8323c'); napkin(m, b)
    floats(m, b, T, S, h + .10 * k, which='ring flamingo armbands doughnut'); hairs(m, b, R, S); thin(m, ('leg_', 'shin_', 'sleeve_', 'shirt', 'blazer_body', 'jacket_body', 'vest_body'), .0060)

def floats(m, b, T, S, y, R=1., which='ring flamingo armbands crab doughnut'):
    for f in which.split():
        with S(f):
            if f == 'ring': swim_ring(m, b, T, y, R=.074 * R, duck=False)
            if f == 'flamingo': flamingo(m, b, T, y, R=.074 * R)
            if f == 'crab': crab(m, b, T, y, R=.076 * R)
            if f == 'doughnut': doughnut(m, b, T, y, R=.092 * R)
            if f == 'armbands': armbands(m, b)

def hairs(m, b, R, S, second=None):
    with S('tufts'): hair_mohawk(m, b) if R.get('hair') == 'mohawk' else hair_tufts(m, b)
    with S('mop'): (second or hair_mop)(m, b)

@body('runner_resort', 'guard attendant roomservice shades ring flamingo armbands crab doughnut tufts mop', [
    ('lifeguard', 'guard shades mop', 'ffd23f', 'd8402f'), ('lifeguard', 'guard tufts armbands', 'ffd23f', 'd8402f'), ('lifeguard', 'guard shades tufts ring -', 'ffd23f', 'c43a30'), ('lifeguard', 'guard tufts flamingo', 'ffd23f', 'd8402f'), ('lifeguard', 'guard mop doughnut', 'ffb03a', 'd8402f'),
    ('attendant', 'attendant tufts crab', '35b0a8', 'f0ead8'), ('attendant', 'attendant shades mop', 'f4efe2', '2f8fa0'), ('attendant', 'attendant tufts doughnut', '35b0a8', '2f5f8a'), ('attendant', 'attendant flamingo -', 'f4efe2', '35a098'), ('attendant', 'attendant tufts armbands', '5a8fe0', 'f0ead8'),
    ('room service', 'roomservice armbands', 'fbf5ea', '2f2a42'), ('room service', 'roomservice ring', 'fbf5ea', '4a2a48'), ('room service', 'roomservice mop crab', 'e8eef4', '2f2a42'), ('room service', 'roomservice -', 'fbf5ea', '2f2a42')])
def runner_resort(m, b, R):
    T = Torso(R['torso']); k = b.s.k; sk, bl = R['skin'], R['blotch']; h = b.s.hip[1]; S = lambda s: slot(m, 'runner_resort', s); c, tr = '35b0a8', '2f5f8a'
    neck(m, b, sk, bl); shirt(m, b, T, c, h - .02 * k); ribs(m, b, 'shirt', T.front(h + .20 * k, -.065 * k), (-.5, 0, 1), .11 * k, .13 * k, k=k); pelvis(m, b, T, tr, h - .11 * k, h + .04 * k, grow=.010)
    for q, t in SIDES: leg(m, b, t, tr, sk, to=.42 if t == 'l' else .34, r=(.100, .100, .098, .07), blotch=bl, ragged=t == 'r', skin_r=(.052, .037)); m.stroke([b.J['thigh_' + t] + V(q * .105, .02, 0) * k, b.J['thigh_' + t] + V(q * .115, -.3, 0) * k], .010 * k, 'fff3d8', 'leg_' + t, .85)
    short_sleeves(m, b, c, sk, .33, .30, r=(.066, .076, .06, .05), cuff=('f6ecd6',)); bare_arms(m, b, sk, bl, size=R['hand']); sandal(m, b); barefoot(m, b, 'r', sk, bl, size=1.15); name_badge(m, b, 'shirt', T.front(h + .36 * k, .075 * k), (.4, 0, 1), k=k * .9, bone=b.torso)
    with S('guard'): tank_top(m, b, T); whistle(m, b, T); rescue_can(m, b, T)
    with S('attendant'): visor(m, b); towel(m, b, T); skimmer(m, b, T)
    with S('roomservice'): waistcoat(m, b, T, '8a2440', stripe=('c8505a', .028 * k, .006 * k)); bowtie(m, b, T, '2a2636'); cloche(m, b)
    with S('shades'): goggles(m, b, shades=True)
    floats(m, b, T, S, h + .09 * k); hairs(m, b, R, S)

def sandal(m, b, t='l'):
    """Holiday sock in a sandal, staff discount."""
    k = b.s.k; A = b.J['foot_' + t]; x, z = A[0], A[2]
    with m.on(tag='sock_', bone='foot_' + t):
        sock = lambda q: (cloth(seam=False, k=k, dirt=.5)(q), over(q, (np.abs(q.Y - .20 * k) < .010 * k) * 1., 'e8503a'), over(q, (np.abs(q.Y - .165 * k) < .010 * k) * 1., '3f7fb0'), mul(q, lines(q.A / k, .012, .004) * (q.Y > .12 * k), (.84, .82, .88)))
        m.loft([(y * k, w * k, d * k, z + dz * k, x, 2.3) for y, w, d, dz in ((.03, .042, .110, .040), (.055, .044, .108, .036), (.082, .040, .078, .014), (.11, .040, .046, -.002), (.17, .042, .046, 0), (.225, .049, .053, .003), (.24, .053, .057, .003))], 'f5efe0', 12, 2, cap=('flat', [(0, .85), (-.2, .001)]), name='sock', paint=sock, bone=b.leg[t], keep=True)
        m.loft([(0, .052 * k, .128 * k, z + .042 * k, x, 2.6), (.026 * k, .055 * k, .131 * k, z + .042 * k, x, 2.6), (.030 * k, .050 * k, .126 * k, z + .042 * k, x, 2.6)], '7a4a34', 12, 1, cap=(None, 'flat'), name='sole', crease=40)
        for dz, y in ((.105, .058), (.03, .092)): m.tube([V(x - .053 * k, .02 * k, z + dz * k), V(x - .040 * k, (y + .004) * k, z + dz * k), V(x, (y + .014) * k, z + (dz - .004) * k), V(x + .040 * k, (y + .004) * k, z + dz * k), V(x + .053 * k, .02 * k, z + dz * k)], [(.018 * k, .006 * k)] * 5, '5f382b', 5, 1, front=(1, 0, 0), name='strap', paint=leather(k), lod=1)

# ---------------------------------------------------------------- the big one
def brute_body(m, b, R, vest, trousers, boots, vest_paint=None, waist='rope', leg_paint=None, flare=.05, tattoo=None, lace=None, boot_paint=None, patch='e8c04a'):
    """Belly like a boiler, a top two sizes too small. Everything that is the same on every map."""
    T = Torso(R['torso']); k = b.s.k; sk, bl = R['skin'], R['blotch']; n = b.s.neck; sp = skin(bl, k)
    def belly(q): sp(q); f = q.N[..., 2] > 0; r = np.hypot(q.X, q.Y - 1.36); over(q, f * smooth(.045, .02, r) * 1., '3a2444'); over(q, f * smooth(.10, .05, r) * .35, bl)
    m.loft(T.rings(1.02, n[0] + .03, 0, 11), sk, 22, 1, name='belly', tint='skin', bone=b.torso, paint=belly, keep=True, cap=('soft', 'soft')); neck(m, b, sk, bl, r=.092)
    m.loft(T.rings(1.46, n[0] - .06, .018, 7, flare=flare), vest, 22, 1, name='vest', tint='a', bone=b.torso, keep=True, cap=([(0, .95), (-.03, .001)], 'soft'), paint=vest_paint or cloth(hem=-1, k=k))
    m.stitch(V(-.30, 1.42, .36), V(.02, 1.22, .50), 8, 'belly', .04, '3a1f3c', .008); ribs(m, b, ['vest', 'belly'], T.front(1.66, -.27), (-.6, 0, 1), .27, .27, n=3, k=k)
    m.patch('vest', T.front(1.80, .26), (.5, 0, 1), .19, .17, patch, roll=12, lift=.013, nu=2, nv=2, name='patch', bone=b.torso, lod=0, paint=cloth(seam=False, dots=('c8432f', .04, .25), k=k))
    pelvis(m, b, T, trousers, .84, 1.16, grow=.022); w, d, z = T.at(1.15)
    if waist == 'rope':
        m.tube([V(sin(a) * (w + .03), 1.16 + .012 * sin(a * 2), z + cos(a) * (d + .03)) for a in np.linspace(0, 2 * pi, 17)], [.030] * 17, 'd9b46a', 6, 1, cap=(None, None), front=(0, 1, 0), name='rope', bone='hips', paint=rope, keep=m.q == 1)
        for q in (1, -1): m.tube([V(q * .02, 1.16, z + d + .05), V(q * .07, 1.05, z + d + .05), V(q * .06, .93, z + d + .02)], [.024, .022, .030], 'd9b46a', 5, 1, name='ropeend', bone='hips', lod=1)
    else: belt(m, 1.14, w + .020, d + .020, z, h=.10, n=18); buckle(m, V(0, 1.14, z + d + .040), .16, .13)
    for q, t in SIDES: leg(m, b, t, trousers, sk, to=.52 if t == 'r' else .72, r=(.115, .108, .100, .09), blotch=bl, ragged=True, skin_r=(.066, .050), paint=leg_paint or cloth(hem=1, k=k))
    for q, t in SIDES: boot(m, b, t, boots, 'e8dcc0' if boot_paint else '1d1822', size=1.38, shaft=.17, wide=1.2, lace=lace, paint=boot_paint)
    for q, t in SIDES:                              # arms like gym bags
        A, E, W = b.J['arm_' + t], b.J['fore_' + t], b.J['hand_' + t]; at = lambda x: mix(A, E, x * 2) if x < .5 else mix(E, W, x * 2 - 1); u = norm(W - E)
        def seg(ys, name, cap): m.tube([at(min(y, 1)) + u * max(0, y - 1) * .3 for y in ys], [np.interp(y, [0, .12, .28, .45, .52, .66, .80, 1.05], [.19, .215, .195, .135, .14, .168, .145, .105]) for y in ys], sk, 13, 2, name=name, tint='skin', paint=sp, bone=b.sleeve[t], cap=cap, front=(0, 0, 1), brushes=[(E + V(0, 0, -.13), .10, (0, 0, -.03))])
        if t == 'r': seg((.0, .1, .26, .42, .5, .58, .7, .86, 1.05), 'arm_r', ('round', 'soft')); hand(m, b, t, sk, size=R['hand'], blotch=bl); m.tube([at(.68), at(.71), at(.90), at(.94)], [.176, .182, .150, .135], 'e8dcc0', 12, 1, cap=('flat', 'flat'), name='wrap_r', bone=b.arm[t], paint=bandage(k * 1.3, 'a8476a'), front=(0, 0, 1))
        else:
            seg((.0, .1, .26, .42, .5, .545), 'arm_l', ('round', 'round'))
            with m.on(group=G['forearm']): seg((.47, .55, .66, .82, 1.05), 'arm_l2', ('soft', 'soft')); hand(m, b, t, sk, size=R['hand'], blotch=bl)
            with m.on(group=G['stump'], bone='fore_l'): m.tube([at(.50), at(.62), at(.67)], [.045, .042, .062], IVORY, 7, 1, name='stumpbone', paint=bone_paint, cap=(None, 'round'), keep=True)
        if tattoo: m.dot(at(.20) + V(q * .20, 0, .06), .055, tattoo, 'arm_' + t); m.stroke([at(.20) + V(q * .21, .07, .03), at(.20) + V(q * .21, -.08, .10)], .012, tattoo, 'arm_' + t)
    return T

@body('brute_resort', 'porter cook upkeep doughnut buoy armbands flamingo tufts mop', [
    ('porter', 'porter tufts', 'b82f3c', '33304c'), ('porter', 'porter armbands', '2f6f8f', '2a2c48', 'a3b38a'), ('porter', 'porter doughnut mop -', '7a3f98', '33304c', 'b8a0a8'), ('head cook', 'cook doughnut', 'f3ecdc', '4a4a60'), ('head cook', 'cook buoy', 'e6ecf0', '3a4a68', '9ab8a0'), ('head cook', 'cook armbands -', 'f3ecdc', '5a4450', '9aa8c8'),
    ('upkeep', 'upkeep flamingo', '3f7a8a', '3f4a68'), ('upkeep', 'upkeep buoy', 'e08a2a', '3f4a78', 'a3b38a')])
def brute_resort(m, b, R):
    """Too wide for the lift, the doors and the staff uniform."""
    k = b.s.k; n = b.s.neck; S = lambda s: slot(m, 'brute_resort', s); gold = 'f0b93e'
    uniform = lambda q: (cloth(hem=-1, k=k)(q), over(q, (np.abs(q.Y - 1.50) < .016) * 1., gold))
    front = lambda q: (over(q, (np.hypot(np.abs(q.X) - .052, (q.Y + .02) % .135 - .0675) < .027) * 1., gold), over(q, (np.abs(q.X) < .006) * 1., '120c18'), over(q, (np.abs(np.abs(q.X) - .096) < .007) * 1., gold))
    T = brute_body(m, b, R, 'b82f3c', '33304c', '2a2434', uniform, waist='belt', leg_paint=cloth(hem=1, k=k, stripe=None)); m.tube([V(.17, n[0] - .06, .10), V(.13, n[0] - .10, .28), V(-.13, n[0] - .10, .28), V(-.17, n[0] - .06, .10)], [(.035, .016)] * 4, gold, 5, 1, front=(0, 1, 0), name='braid', bone=b.torso, lod=1)
    m.tube([T.front(y, 0, g_) for y, g_ in ((1.47, .062), (1.60, .034), (1.80, .024), (1.98, .024), (2.12, .022))], [(.110, .010)] * 5, '2a1a2c', 4, 1, front=(0, 0, 1), sq=3.4, name='placket', bone=b.torso, keep=True, paint=front)
    for q, t in SIDES: m.stroke([b.J['thigh_' + t] + V(q * .24, .1, 0), b.J['shin_' + t] + V(q * .2, -.1, 0)], .022, gold, 'leg_' + t, .9)
    with S('porter'): luggage(m, b, T); bellhop_hat(m, b)
    with S('cook'): apron(m, b, T, 'f1ead8', hem=.80, top=2.10, lift=.056); toque(m, b); m.tube([V(.17, n[0] - .04, .05), V(0, n[0] - .09, .30), V(-.17, n[0] - .04, .05), V(0, n[0] + .06, -.12), V(.17, n[0] - .04, .05)], [(.046, .036)] * 5, 'd8402f', 6, 1, cap=(None, None), name='kerchief', paint=cloth(seam=False, dirt=0, k=k), bone=b.torso)
    with S('upkeep'): crate_shoulders(m, b); town_hat(m, b, 'hard', 'ffb01f')
    with S('buoy'): lifebuoy(m, b, T)
    floats(m, b, T, S, 1.24, 1.55, 'doughnut flamingo armbands'); hairs(m, b, R, S)

# ---------------------------------------------------------------- the one that spits
def spitter_body(m, b, R, c, shirt_c, boots, tank, sleeves=True):
    """Boiler belly that glows, hose for a neck, nozzle for a mouth. The tank on the back belongs to the map."""
    T = Torso(R['torso']); k = 1.; sk, bl = R['skin'], R['blotch']; n = b.s.neck; sp = skin(bl, k); hh, hk = H(b); glo = 'c8ff2a'
    def belly(q):
        sp(q); f = clamp(q.N[..., 2] * 1.4 - .35); r = np.hypot(q.X / .19, (q.Y - .86) / .15); w = wave(q, .9, 2); g = smooth(1.05, .72, r + .12 * w) * (f > 0); over(q, g, glo); over(q, g * smooth(.2, .9, w) * .8, 'f4ffb0'); over(q, smooth(.14, .06, np.abs(r + .12 * w - 1.05)) * (f > 0) * .8, bl); q.G = g * (.55 + .3 * w)
        for i in range(7): c_ = V(.12 * sin(i * 2.4), .86 + .09 * cos(i * 3.1)); d = np.hypot(q.X - c_[0], q.Y - c_[1]); over(q, (np.abs(d - .016 - .004 * (i % 3)) < .004) * f, 'f8ffd0')
    m.loft(T.rings(.63, n[0] - .005, 0, 11), sk, 20, 1, name='belly', tint='skin', bone=b.torso, paint=belly, keep=True, glow=.01, cap=('soft', 'soft'), res=1.2)
    N0, N1 = V(0, n[0] - .02, n[1]), V(b.J['head'][0], b.s.hc[1] - .02, b.s.hc[2] - .03); C1 = N0 + V(0, .13, -.055); C2 = N1 + V(0, -.12, -.035); bez = lambda t: N0 * (1 - t) ** 3 + 3 * C1 * t * (1 - t) ** 2 + 3 * C2 * t * t * (1 - t) + N1 * t ** 3
    rn = 13 if m.q == 0 else 5 if m.q == 1 else 3; pts = [bez(i / (rn - 1)) for i in range(rn)]
    m.tube(pts, [(.050 if i % 2 else .062) if m.q == 0 else .056 for i in range(rn)], '4a5560', 11, 1, cap=(None, None), name='neckhose', bone=b.neckw, keep=True, tol=.4, paint=lambda q: (leather(k)(q), mul(q, smooth(.052, .060, np.hypot(q.X, q.Z - np.interp(q.Y, [p[1] for p in pts], [p[2] for p in pts]))), (1.5, 1.45, 1.35))), crease=80)
    m.tube([N0 + V(0, -.012, 0), N0 + V(0, .022, -.006)], [.074, .070], BRASS, 11, 1, name='clamp', bone='chest', paint=metal(k), cap=('flat', 'flat'), crease=45)
    with m.on(bone='head', tag='head_'):
        for q in (1, -1): m.ball(hh(q * .145, -.030, .085), (.070 * hk, .062 * hk, .068 * hk), sk, 10, 6, name='cheek', tint='skin', glow=.01, paint=lambda p: (sp(p), over(p, clamp(p.N[..., 2] * .8 + .1) * .55, glo), setattr(p, 'G', clamp(p.N[..., 2]) * .3)), keep=True)
        m.tube([hh(0, -.050, .10), hh(0, -.054, .17), hh(0, -.058, .225), hh(0, -.058, .262)], [(.060 * hk, .050 * hk), (.046 * hk, .040 * hk), (.040 * hk, .036 * hk), (.056 * hk, .050 * hk)], 'c98a3a', 11, 1, name='nozzle', paint=metal(k), cap=('soft', [(0, .78), (-.6, .66), (-.62, .001)]), keep=True, crease=58)
        m.ball(hh(0, -.058, .240), (.040 * hk, .036 * hk, .014 * hk), glo, 8, 4, name='goo', glow=.9, keep=m.q == 1)
        for i, (x, L) in enumerate(((-.018, .10), (.016, .15), (.038, .06))): m.tube([hh(x, -.090, .252), hh(x, -.09 - L * .5, .256), hh(x, -.09 - L * .86, .254), hh(x, -.09 - L, .254)], [.010 * hk, .006 * hk, .012 * hk, .003 * hk], glo, 6, 1, name='drip', glow=.8, bone='head', keep=i == 1, lod=1 if i < 2 else 0)
    pelvis(m, b, T, c, .60, .80, grow=.012); m.loft([(y, *(x + g for x in T.at(y)[:2]), T.at(y)[2]) for y, g in ((.68, .016), (.74, .022), (.79, .026))], c, 18, 1, name='waist', tint='b', bone=b.torso, paint=cloth(k=k), cap=(None, 'flat'), keep=True)
    for q, t in SIDES: leg(m, b, t, c, sk, to=.95 if t == 'l' else .74, r=(.105, .094, .084, .090), blotch=bl, ragged=t == 'r', skin_r=(.05, .038))
    feet(m, b, sk, bl, c=boots)
    for q in (1, -1):
        F = [T.front(y, q * x, .010) for y, x in ((.78, .175), (.92, .175), (1.05, .125), (1.15, .098))]; m.tube(F + [V(q * .10, 1.20, -.02), V(q * .095, 1.10, -.13), V(q * .08, .95, -.17), V(q * .07, .80, -.185)], [(.021, .006)] * 8, c, 4, 1, front=(0, 0, 1), name='strap', tint='b', bone=b.torso, keep=True); button(m, F[0] + V(0, .012, .008), (0, 0, 1), .017, bone=b.torso)
    short_sleeves(m, b, shirt_c, sk, .30 if sleeves else .20, .27 if sleeves else .20, r=(.060, .066, .05, .05), tint='a'); bare_arms(m, b, sk, bl, size=R['hand'], r=(.044, .036))
    def pipe(x=.02, top=1.24):
        m.tube([V(x, top, -.25), V(.13, 1.33, -.21), V(.16, 1.45, -.06), hh(.165, -.03, .02)], [.017] * 4, '5b6470', 6, 2, name='pipe', bone=b.neckw, keep=m.q == 1, paint=leather(k)); m.box(V(0, 1.03, -.150), (.20, .05, .03), LEATHER, name='bracket', lod=0)
    tank(pipe); return T

def chlorine(m, pipe):
    """Pool chemicals. The label says do not drink."""
    def p(q): shine(q); lab = np.abs(q.Y - 1.03) < .075; a = np.abs(np.arctan2(q.X, -(q.Z + .25))) < 1.1; over(q, lab * a * 1., 'fff6e0'); over(q, lab * a * (np.abs(np.abs(q.X) + (q.Y - 1.03) * .62 - .022) < .009) * 1., '1c2438'); over(q, (np.abs(q.Y - .895) < .012) * 1., '1c4f8a')
    with m.on(tag='tank_', bone='chest'):
        m.tube([V(0, .86, -.245), V(0, .89, -.25), V(0, 1.15, -.25), V(0, 1.18, -.25), V(0, 1.21, -.25)], [.095, .116, .116, .090, .052], '2f7fd0', 12, 1, name='body', keep=True, cap=('soft', 'soft'), crease=60, paint=p); m.tube([V(-.0, 1.20, -.25), V(0, 1.255, -.25)], [.050, .046], 'ffd23f', 9, 1, name='lid', keep=True, cap=('flat', 'flat'), crease=45); m.tube([V(-.055, 1.17, -.25), V(-.075, 1.25, -.25), V(.075, 1.25, -.28), V(.055, 1.17, -.28)], [.012] * 4, '2f7fd0', 5, 1, name='grip', lod=1); pipe(.02, 1.24)

@body('spitter_resort', 'chem spa cap ring doughnut armbands hard goggles tufts mop', [
    ('pool chemist', 'chem cap goggles', 'f2efe4', '2f7f9a'), ('pool chemist', 'chem hard ring', 'f2efe4', '3a4f7a', 'c8c84a'), ('pool chemist', 'chem goggles tufts -', 'cfe4e8', '2f6f7a'), ('spa therapist', 'spa', 'f4ece4', '7ab8b0', 'c0d070'), ('spa therapist', 'spa armbands', 'f4ece4', '8a7ab8'), ('spa therapist', 'spa doughnut', 'f4ece4', '5a9aa0', '9ac85a'), ('pool chemist', 'cap goggles armbands mop', 'ffd23f', '2f7f9a', 'a8c840')])
def spitter_resort(m, b, R):
    """Mixes the pool water. By mouth."""
    S = lambda s: slot(m, 'spitter_resort', s); T = spitter_body(m, b, R, '2f7f9a', 'f2efe4', 'f0c03a', lambda p: chlorine(m, p))
    with S('chem'): hivis(m, b, T)
    with S('spa'): robe(m, b, T); turban(m, b)
    with S('cap'): visor(m, b, 'fff6e2', '2f7fd0')
    with S('hard'): town_hat(m, b, 'hard', 'ffb01f')
    with S('goggles'): goggles(m, b, '2a2f3a', 'e8ff9a')
    floats(m, b, T, S, .72, .78, 'ring doughnut armbands'); hairs(m, b, R, S)

# ---------------------------------------------------------------- the idiot
def snorkel(m, b, c='ff7a2a'):
    h, k = H(b)
    with m.on(tag='snork_', bone='head'): m.tube([h(.05, -.075, .20), h(.13, -.085, .165), h(.205, -.02, .06), h(.215, .14, .02), h(.205, .30, -.02)], [.015 * k] * 5, c, 6, 2, name='pipe', keep=True, paint=shine); m.tube([h(.208, .25, -.01), h(.204, .33, -.026)], [.022 * k, .022 * k], 'fff6e2', 7, 1, name='tip', keep=True, cap=('flat', 'flat'))

def dummy_legs(m, b, R, T, tr, h, tl=.95):
    sk, bl = R['skin'], R['blotch']; pelvis(m, b, T, tr, h - .11, h + .08, grow=.008); leg(m, b, 'l', tr, sk, to=tl, r=(.092, .082, .078, .082), blotch=bl); leg(m, b, 'r', 'fbf3e0', sk, to=.30, r=(.094, .092, .09, .09), blotch=bl, tint=0, paint=cloth(hem=1, dots=('f0506a', .05, .22)), skin_r=(.048, .036))
def long_sock(m, b, R, t='r', c='e8432f'):
    A = b.J['foot_' + t]; x, z = A[0], A[2]
    with m.on(tag='sock_', bone='foot_' + t):
        m.loft([(y, w * 1.12, d * 1.1, z + dz, x, 2.3) for y, w, d, dz in ((.02, .042, .110, .040), (.05, .044, .108, .036), (.08, .040, .078, .014), (.11, .040, .046, -.002), (.17, .042, .046, 0), (.27, .049, .053, .003), (.29, .053, .057, .003))], 'fdf6e6', 12, 2, cap=('flat', [(0, .85), (-.2, .001)]), name='sock', bone=b.leg[t], keep=True, paint=lambda q: (cloth(seam=False)(q), over(q, ((np.abs(q.Y - .255) < .010) | (np.abs(q.Y - .225) < .010)) * 1., c), mul(q, lines(q.A, .012, .004) * (q.Y > .12), (.84, .82, .88)))); m.ball(V(x - .025, .045, z + .165), .021, R['skin'], 7, 5, name='toe', tint='skin', lod=1)
def dummy_arms(m, b, R, c, tints=('a', 'a'), cuff='fbf3e0', c2=None, paint=None):
    sk, bl = R['skin'], R['blotch']; cs = (c, c2 or c)
    arm(m, b, 'l', cs[0], None, sleeve_to=.50, r=(.066, .068, .060, .054), flare=1., tint=tints[0], paint=paint); arm(m, b, 'r', cs[1], None, sleeve_to=.92, r=(.066, .068, .060, .056), tint=tints[1], paint=paint); hand(m, b, 'r', sk, size=R['hand'], blotch=bl)
    for t in 'lr':
        E, W = b.J['fore_' + t], b.J['hand_' + t]
        with m.on(**({'group': G['forearm']} if t == 'l' else {'tag': ''})):
            if t == 'l': m.tube([mix(E, W, u) for u in (-.12, .05, .3, .6, .86)], [.056, .062, .058, .056, .060], cs[0], 10, 2, name='forearm_l', tint=tints[0], paint=paint or cloth(hem=1), bone=b.arm['l'], cap=('soft', [(0, .8), (-.3, .001)]), front=(0, 0, 1)); hand(m, b, 'l', sk, size=R['hand'], blotch=bl)
            m.tube([mix(E, W, .82), mix(E, W, .98)], [.058, .062], cuff, 10, 1, name='cuff_' + t, bone=b.arm[t], cap=('flat', [(0, .8), (-.3, .001)]), front=(0, 0, 1), crease=50)
    with m.on(group=G['stump'], bone='fore_l'): m.tube([b.J['fore_l'], mix(b.J['fore_l'], b.J['hand_l'], .3), mix(b.J['fore_l'], b.J['hand_l'], .42)], [.017, .016, .024], IVORY, 7, 1, name='stumpbone', paint=bone_paint, cap=(None, 'round'), keep=True)
def freckles(m, b): h, _ = H(b); [m.dot(h((-1) ** i * (.07 + .014 * (i % 4)), -.012 + .011 * (i % 3), .15), .0045, '8f7a3e', 'head_skull', .8) for i in range(10)]

@body('dummy_resort', 'propeller hat bucket ring armbands doughnut flamingo snorkel glasses tufts mop', [
    ('trainee', 'propeller mop armbands ring', 'c8323c', '33304c'), ('trainee', 'hat mop doughnut', '2f6f8f', '2a3048'), ('trainee', 'bucket tufts armbands', 'c8323c', '4a4058'), ('trainee', 'propeller mop snorkel flamingo', '7a3f98', '33304c'), ('trainee', 'hat tufts glasses armbands', '3f8f6a', '2f3a44'), ('trainee', 'tufts glasses snorkel ring', 'd8843a', '3a3350')])
def dummy_resort(m, b, R):
    """First day. Nobody told him where, so he is everywhere. Uniform two sizes up, badge upside down, L plate."""
    T = Torso(R['torso']); k = 1.; sk, bl = R['skin'], R['blotch']; h = b.s.hip[1]; n = b.s.neck; c = 'c8323c'; S = lambda s: slot(m, 'dummy_resort', s); gold = 'f0b93e'
    neck(m, b, sk, bl); m.loft(T.rings(h, n[0] - .008, .004, 7), 'fbf3e0', 16, 1, name='shirt', bone=b.torso, paint=lambda q: (cloth(k=k)(q), over(q, (np.abs(q.X) < .003) * (q.N[..., 2] > 0) * .7, '8a8298')), cap=('soft', 'soft'), keep=True)
    rg = [(y, *(x + g for x in T.at(max(y, h - .02))[:2]), T.at(max(y, h - .02))[2], 0, 2.3) for y, g in ((h - .13, .058), (h, .040), (h + .10, .030), (h + .20, .026), (h + .34, .026), (n[0] - .06, .024), (n[0] - .01, .012))]
    m.shell(rg, c, n=15, gap=lambda t: .50 - .36 * smooth(.0, .28, t) + .34 * smooth(.45, 1, t), thick=.014, name='suit', tint='a', bone=b.coat, keep=True, paint=lambda q: (cloth(hem=-1, k=k)(q), over(q, (np.abs(q.Y - h + .10) < .010) * 1., gold)))
    for i in range(4):                              # one hole too low, all the way
        y = h + .10 + .075 * i; m.tube([T.front(y - .018, -.060, .038), T.front(y, 0, .040), T.front(y + .020, .060, .038)], [(.009, .006)] * 3, gold, 4, 1, front=(0, 0, 1), name='frog', bone=b.torso, lod=1, keep=m.q == 1); button(m, T.front(y - .018, -.066, .040), (-.3, 0, 1), .014, bone=b.torso); button(m, T.front(y + .020, .066, .040), (.3, 0, 1), .014, bone=b.torso)
    for q, t in SIDES: s = b.J['arm_' + t]; m.ball(s + V(q * .016, .060 + .012 * q, 0), (.066, .018, .062), gold, 10, 5, R=rot('z', -q * 26 + 8), name='epaulette', bone='shoulder_' + t, paint=metal(k), keep=m.q == 1)
    name_badge(m, b, 'suit', T.front(h + .40, .115), (.5, 0, 1), k=1.15, bone=b.torso, roll=173); l_plate(m, b, T)
    dummy_legs(m, b, R, T, '33304c', h); boot(m, b, 'l', '2a2434', size=1.15); long_sock(m, b, R); dummy_arms(m, b, R, c); freckles(m, b); necktie(m, b, T, 'ff8f2a', 'fff0c0', L=.13)
    with S('propeller'): town_hat(m, b, 'beanie', 'ffd23f', 'e8432f')
    with S('hat'): bellhop_hat(m, b)
    with S('bucket'): town_hat(m, b, 'bucket', '')
    with S('snorkel'): snorkel(m, b)
    with S('glasses'): spectacles(m, b, 'ff5a8a')
    floats(m, b, T, S, h + .09, 1., 'ring armbands doughnut flamingo'); hairs(m, b, R, S)

def l_plate(m, b, T):
    """Learner plate, front and back."""
    h = b.s.hip[1]; el = lambda x, y: lambda q: over(q, (((np.abs(q.X - x + .024) < .012) & (np.abs(q.Y - y) < .048)) | ((np.abs(q.Y - y + .037) < .012) & (np.abs(q.X - x) < .036))) * 1., 'e0322a')
    m.box(V(0, h + .30, -T.at(h + .3)[1] - .040), (.17, .17, .012), 'fffaf0', n=4, name='lplate', bone='chest', keep=True, paint=lambda q: over(q, (((np.abs(q.X - .024) < .012) & (np.abs(q.Y - h - .30) < .048)) | ((np.abs(q.Y - h - .30 + .037) < .012) & (np.abs(q.X) < .036))) * 1., 'e0322a')); o = T.front(h + .06, .10, .052); m.box(o, (.125, .125, .010), 'fffaf0', rot('y', 24) @ rot('z', -8), n=4, name='lplate2', bone='spine', lod=1, paint=el(o[0], o[1]))

# ================================================================ GALLOWS COURT: the trades
@body('brute_town', 'smith butcher headsman cooper pigeon tufts mop', [
    ('blacksmith', 'smith', 'b8a88a', '4a4048'), ('blacksmith', 'smith -', '7a8a9a', '3f3a48', 'b8a0a8'), ('butcher', 'butcher tufts', 'efe4d0', '3f4a68', 'a3b38a'), ('butcher', 'butcher -', 'd8b0a0', '4a3a48'), ('headsman', 'headsman', '5a5468', '38344a', '9ab8a0'), ('headsman', 'headsman -', '6a4a4a', '33303f'), ('cooper', 'cooper pigeon', 'c8b48a', '5a4438'), ('cooper', 'cooper mop', '8a9a7a', '4a4058', '9aa8c8')])
def brute_town(m, b, R):
    """Everybody who swung something heavy for a living."""
    k = b.s.k; S = lambda s: slot(m, 'brute_town', s)
    T = brute_body(m, b, R, 'b8a88a', '4a4048', '6a4230', cloth(hem=-1, k=k, plaid=('6a5a5a', .10, 'f3e6c8')), waist='belt', leg_paint=cloth(hem=1, k=k, stripe=('8f86a6', .05, .008)), lace='d8c49a', patch='c98a4a')
    with S('smith'): apron(m, b, T, '7a4a30', hem=.80, top=2.02, lift=.056, stain='2a1a1c', trim='c9903a', paint=leather(k)); smithy(m, b, T); leather_cap(m, b)
    with S('butcher'): apron(m, b, T, 'f4eee2', hem=.80, top=2.06, lift=.056, stripe='4a6fb0'); sausages(m, b, T); flat_cap(m, b, '5a6478', 'a8b4c8')
    with S('headsman'): cowl(m, b, T); big_axe(m, b, T)
    with S('cooper'): barrel_suit(m, b, T)
    with S('pigeon'): pigeon(m, b)
    hairs(m, b, R, S)

@body('spitter_town', 'apothecary plague tinker glasses pigeon tufts mop', [
    ('apothecary', 'apothecary glasses', '4a3f6a', '3a3a4a'), ('apothecary', 'apothecary tufts -', '6a3f4a', '3f3a44', 'c8c84a'), ('apothecary', 'apothecary mop', '3f5f58', '3a3548', '9ac85a'), ('plague doctor', 'plague', '2f2c3a', '3a3444'), ('plague doctor', 'plague glasses', '3a3444', '4a3f38', 'c0d070'), ('tinker', 'tinker', 'c8a86a', '5a4a3a'), ('tinker', 'tinker mop glasses -', '9a7a8a', '4a4a58', 'a8c840'), ('tinker', 'pigeon tufts', 'd8c8a0', '5a4a58', 'c8c84a')])
def spitter_town(m, b, R):
    """Tested every bottle on himself. Most of them won."""
    S = lambda s: slot(m, 'spitter_town', s); T = spitter_body(m, b, R, '3a3a4a', 'c8a86a', '5a3a2c', lambda p: copper_still(m, b, lambda: p(.03, 1.25))); n = b.s.neck; h = b.s.hip[1]
    with S('apothecary'): coat(m, b, T, '4a3f6a', hem=h - .30, gap=lambda t: 1.18 - .32 * smooth(.55, 1, t)); tall_hat(m, b)
    with S('plague'): cape(m, b, T, '2f2c3a', .93, grow=.055, gap=.95, tint='a'); tall_hat(m, b, '2a2734', '8a4a3a', wide=True)
    with S('tinker'): bottles(m, b, T); flat_cap(m, b, '7a5a3a', 'c9a86a'); lantern(m, b, T)
    with S('glasses'): spectacles(m, b)
    with S('pigeon'): pigeon(m, b)
    hairs(m, b, R, S)

def curly_shoe(m, b, t, c, tint):
    boot(m, b, t, c, 'e8c04a', size=1.12, lace=None, tint=tint, paint=cloth(seam=False, dirt=.5)); A = b.J['foot_' + t]; x, z = A[0], A[2] + .045
    m.tube([V(x, .055, z + .095), V(x, .060, z + .155), V(x, .105, z + .195), V(x, .145, z + .165)], [(.040, .034), (.030, .028), (.018, .018), .006], c, 7, 2, name='curl', bone='foot_' + t, tint=tint, keep=True); m.ball(V(x, .150, z + .160), .020, 'ffe07a', 6, 4, name='toebell', bone='foot_' + t, lod=1, paint=metal())

@body('dummy_town', 'jester stocks cabbage dunce collar glasses pigeon tufts mop', [
    ('jester', 'jester collar', 'd23c3c', '3f8f5a'), ('jester', 'jester collar glasses', '5a4ab0', 'e0a02c'), ('stocks', 'stocks cabbage tufts', '3f7f9a', 'c8503a'), ('stocks', 'stocks mop', 'b8703a', '4a5fa0'), ('dunce', 'dunce mop collar', '8a4a98', '4fa06a'), ('dunce', 'dunce stocks tufts', 'c8a03a', 'a83a4a'), ('jester', 'pigeon mop collar', '3f9a70', 'c83f5a')])
def dummy_town(m, b, R):
    """The court fool. Sentenced for his last joke, still laughing."""
    T = Torso(R['torso']); k = 1.; sk, bl = R['skin'], R['blotch']; h = b.s.hip[1]; n = b.s.neck; c, c2 = 'd23c3c', '3f8f5a'; S = lambda s: slot(m, 'dummy_town', s)
    def motley(q):
        a = np.arctan2(q.X, q.Z); u, v = a / (2 * pi) * 8, q.Y / .17; d = (np.floor(u + v) + np.floor(u - v)) % 2; mul(q, (d > .5) * 1., (.46, .42, .56)); e = np.minimum(np.abs((u + v + .5) % 1 - .5), np.abs((u - v + .5) % 1 - .5)); over(q, (e < .035) * .9, 'ffd86a'); cloth(seam=False, k=k)(q)
    neck(m, b, sk, bl); p = m.loft(T.rings(h - .19, n[0] - .008, .014, 9, flare=.055), c, 16, 1, name='tunic', tint='a', bone=b.coat, keep=True, paint=motley, cap=([(0, .93), (-.03, .001)], 'soft'), tol=.3)
    if m.q < 2:                                     # zigzag hem
        P = p.P; N = P.shape[1]; lowrows = [i for i in range(len(P)) if P[i, :, 1].mean() < h - .17]
        for i in lowrows: P[i, :, 1] += np.array([.060 * (j % 2) for j in range(N - 1)] + [0.])
    ribs(m, b, 'tunic', T.front(h + .24, -.085), (-.55, 0, 1), .12, .135, k=k); belt(m, h + .06, *[x + .024 for x in T.at(h + .06)[:2]], T.at(h + .06)[2], h=.036, n=14); buckle(m, T.front(h + .06, 0, .036), .06, .05)
    pelvis(m, b, T, c2, h - .11, h + .05, grow=.004); tights = lambda q: (cloth(hem=0, folds=.5)(q), mul(q, (np.sin(q.L * 2 * pi / .11) > 0) * 1., (.60, .56, .70)))
    leg(m, b, 'l', c2, sk, to=.95, r=(.086, .070, .064, .060), blotch=bl, paint=tights); leg(m, b, 'r', c, sk, to=.60, r=(.086, .072, .066, .068), blotch=bl, tint='a', ragged=True, skin_r=(.048, .036)); curly_shoe(m, b, 'l', c, 'a'); barefoot(m, b, 'r', sk, bl, size=1.15)
    dummy_arms(m, b, R, c2, ('b', 'a'), 'ffd86a', c); freckles(m, b)
    with S('jester'): jester_cap(m, b)
    with S('collar'): jester_collar(m, b, T)
    with S('stocks'): stocks(m, b)
    with S('cabbage'): cabbage(m, b)
    with S('dunce'): hh, hk = H(b); hatring(m, hh, hk, [(.115, .172, .168, -.015), (.130, .168, .164, -.015), (.30, .100, .098, -.03), (.50, .008, .008, -.05)], 'f6eed8', 14, tilt=9, cap=('flat', 'point'), name='hat_dunce', paint=lambda q, y=hh(0, .235, 0)[1], x=hh(0, 0, 0)[0]: (cloth(seam=False, folds=.3, dirt=0)(q), over(q, (q.N[..., 2] > 0) * ((np.abs(q.X - x + .010 + .022) < .008) | ((np.abs(np.hypot(q.X - x + .028, (q.Y - y) * .95) - .046) < .008) & (q.X > x - .032))) * (np.abs(q.Y - y) < .052) * 1., 'd23c3c')))
    with S('glasses'): spectacles(m, b)
    with S('pigeon'): pigeon(m, b)
    hairs(m, b, R, S)

# ================================================================ PIER PRESSURE: the end of the season
@body('brute_pier', 'strongman diver docker cone tufts mop', [
    ('strongman', 'strongman tufts', 'f0a63a', '8a2f3a'), ('strongman', 'strongman', 'e8b8c8', '3a4a8a', 'a3b38a'), ('strongman', 'strongman cone -', 'c8d0a0', '5a3a6a', 'b8a0a8'), ('diver', 'diver', 'e8e0cc', '3f5a78'), ('diver', 'diver -', 'c8d8e0', '4a4a58', '9ab8a0'), ('docker', 'docker tufts', 'f3ead6', '2f3f70', '9aa8c8'), ('docker', 'docker -', 'd8c0a0', '3f4a4a'), ('docker', 'docker mop', 'c8e0ee', '4a3a4a', 'a3b38a')])
def brute_pier(m, b, R):
    """Lifts, sinks or unloads. Never all three on one day."""
    k = b.s.k; S = lambda s: slot(m, 'brute_pier', s); sail = lambda q: (over(q, (np.sin(q.Y * 2 * pi / .135) > .15) * 1., '4a5a86'), cloth(hem=-1, k=k)(q))
    T = brute_body(m, b, R, 'f3ead6', '2f3f70', 'c8823a', sail, waist='rope', flare=.010, tattoo='35508a')
    with S('strongman'): leotard(m, b, T); champion_belt(m, b, T); barbell(m, b, T); moustache(m, b)
    with S('diver'): dive_helmet(m, b, T)
    with S('docker'): anchor(m, b, T); knit_cap(m, b)
    with S('cone'): ice_cone(m, b)
    hairs(m, b, R, S)

@body('spitter_pier', 'octopus lemonade fisher cone tufts mop paper', [
    ('fish stall', 'octopus', '6fa8c0', 'd8a42a'), ('fish stall', 'octopus fisher -', 'f3ead6', '3a6a78', 'c8c84a'), ('lemonade', 'lemonade paper tufts', 'fff3dc', '3f5a9a', '9ac85a'), ('lemonade', 'lemonade paper', 'ffd8e0', '8a3f58'), ('fish stall', 'fisher tufts', '9fc8d0', 'd8a42a', 'c0d070'), ('ice cream', 'cone lemonade mop -', 'e8f4e8', '4a8a80', 'a8c840'), ('fish stall', 'fisher cone', 'e8b0a0', '3a5a6a')])
def spitter_pier(m, b, R):
    """All day in the brine with the stock. Something hatched."""
    S = lambda s: slot(m, 'spitter_pier', s); T = spitter_body(m, b, R, 'd8a42a', '6fa8c0', 'e0b02a', lambda p: fish_barrel(m, b, lambda: p(.06, 1.17)))
    with S('octopus'): octopus(m, b)
    with S('lemonade'): stripes_shirtfront(m, b, T); bowtie(m, b, T, '3a62b8')
    with S('paper'): paper_hat(m, b)
    with S('fisher'): fish_net(m, b, T)
    with S('cone'): ice_cone(m, b, 'ffb0cc')
    hairs(m, b, R, S)

@body('dummy_pier', 'shark swirl tail balloon bow tufts mop', [
    ('sharky', 'shark tail balloon', '5f8fb4', '5f8fb4'), ('sharky', 'shark tail bow', '8a93a8', '8a93a8'), ('soft ice', 'swirl bow', 'e8b26a', 'e8b26a'), ('soft ice', 'swirl balloon -', 'd99a58', 'd99a58'), ('off duty', 'tail balloon mop', '5f8fb4', '5f8fb4'), ('off duty', 'tail tufts bow', '6fae9a', '6fae9a')])
def dummy_pier(m, b, R):
    """Pier mascot. Got as far as one leg into the costume and was told to start."""
    T = Torso(R['torso']); k = 1.; sk, bl = R['skin'], R['blotch']; h = b.s.hip[1]; n = b.s.neck; c = '5f8fb4'; S = lambda s: slot(m, 'dummy_pier', s); foam = lambda q: (mul(q, clamp(wave(q, .5, 2) - .1) * .5, (.86, .84, .9)), cloth(folds=.7, wear=.2, k=k)(q))
    neck(m, b, sk, bl); m.loft([(y, w + g, d + g, z) for (y, g) in ((h - .10, .050), (h - .02, .072), (h + .12, .080), (h + .26, .070), (h + .38, .052), (n[0] - .07, .036), (n[0] - .015, .020)) for (w, d, z) in [T.at(max(y, h - .06))]], c, 18, 1, name='suit', tint='a', bone=b.coat, keep=True, paint=foam, cap=([(0, .90), (-.05, .001)], 'soft'))
    m.patch('suit', T.front(h + .16, 0), (0, 0, 1), .26, .46, 'eef4f2', lift=.010, nu=6, nv=6, shape=OVAL, name='tummy', bone=b.coat, keep=True, paint=lambda q: (cloth(seam=False, k=k)(q), mul(q, lines(q.Y, .062, .006) * 1., (.76, .78, .86)))); m.stroke([T.front(h + .42, .10, .07), T.front(h + .25, .165, .08), T.front(h + .02, .175, .08)], .006, '3a3350', 'suit', .9)
    pelvis(m, b, T, c, h - .11, h + .04, grow=.012); leg(m, b, 'l', c, sk, to=.95, r=(.112, .112, .110, .108), blotch=bl, paint=foam, puff=.03); leg(m, b, 'r', 'fbf3e0', sk, to=.30, r=(.094, .092, .09, .09), blotch=bl, tint=0, paint=cloth(hem=1, dots=('3a8fd0', .05, .22)), skin_r=(.048, .036)); long_sock(m, b, R, c='3a62b8')
    A = b.J['foot_l']; x, z = A[0], A[2]
    with m.on(tag='flipper_', bone='foot_l'):
        m.loft([(.0, .088, .150, z + .055, x, 2.4), (.03, .094, .156, z + .055, x, 2.4), (.075, .082, .130, z + .038, x, 2.3), (.125, .072, .080, z + .004, x, 2.2)], c, 14, 1, name='foot', tint='b', keep=True, paint=foam, cap=('flat', 'soft')); [m.box(V(x + q * .045, .030, z + .205), (.044, .040, .045), 'eef4f2', rot('x', 90), n=4, taper=.4, name='toe', lod=1) for q in (-1, 0, 1)]
    arm(m, b, 'l', c, None, sleeve_to=.50, r=(.082, .084, .080, .076), flare=1., paint=foam); arm(m, b, 'r', c, None, sleeve_to=.60, r=(.082, .084, .080, .080), paint=foam, ragged=True); q_ = k * b.s.limb; E, W = b.J['fore_r'], b.J['hand_r']
    m.tube([mix(E, W, x) for x in (.05, .35, .7)] + [W + norm(W - E) * .012], [.044, .047, .039, .037], sk, 9, 2, name='arm_r', tint='skin', paint=skin(bl, k), bone=b.arm['r'], cap=(None, 'soft'), front=(0, 0, 1)); hand(m, b, 'r', sk, size=R['hand'], blotch=bl)
    E, W, K = b.J['fore_l'], b.J['hand_l'], b.J['fingers_l']; d = norm(W - E)
    with m.on(group=G['forearm']): m.tube([mix(E, W, x) for x in (-.12, .1, .5, .85)] + [W + d * .02, K + d * .02, K + d * .10, K + d * .17 - V(0, 0, .05)], [(.076, .076), (.080, .080), (.074, .078), (.062, .072), (.052, .076), (.044, .100), (.034, .082), (.010, .020)], c, 10, 1, name='mitt', tint='a', paint=foam, bone=b.arm['l'], front=(0, 0, 1), cap=('soft', 'round'), keep=True)
    with m.on(group=G['stump'], bone='fore_l'): m.tube([E, mix(E, W, .3), mix(E, W, .42)], [.017, .016, .024], IVORY, 7, 1, name='stumpbone', paint=bone_paint, cap=(None, 'round'), keep=True)
    freckles(m, b)
    with S('shark'): shark_hood(m, b)
    with S('tail'):
        o = V(0, h + .02, -T.at(h)[1] - .05)
        m.tube([o + V(0, .02, .05), o + V(0, -.07, -.12), o + V(0, -.10, -.26)], [(.085, .085), (.052, .056), (.024, .036)], c, 8, 1, name='stalk', bone='hips', tint='a', keep=True, paint=foam); m.tube([o + V(0, -.26, -.36), o + V(0, -.12, -.27), o + V(0, .04, -.32), o + V(0, .15, -.42)], [(.010, .020), (.024, .060), (.022, .060), (.005, .012)], c, 6, 1, front=(0, 0, 1), name='fluke', bone='hips', tint='a', keep=True, paint=foam); m.tube([V(0, h + .30, -.19), V(0, h + .39, -.28), V(0, h + .42, -.36)], [(.022, .11), (.018, .070), (.006, .015)], c, 6, 1, front=(0, 1, .6), name='dorsal', bone='chest', tint='a', keep=True, paint=foam)
    with S('swirl'):
        ice_hood(m, b); w0 = T.at(h + .2); m.loft([(h - .05, .150, .140, .01), (h + .10, .235, .225, .015), (h + .30, .290, .270, .015), (h + .32, .300, .280, .015), (h + .35, .296, .276, .015)], 'd9964e', 16, 1, name='waffle', bone=b.torso, keep=True, crease=50, cap=('soft', [(0, .86), (-.1, .001)]), paint=lambda q: mul(q, np.maximum(lines(q.A + q.L, .075, .012), lines(q.A - q.L, .075, .012)), (.62, .5, .42)))
    with S('balloon'): balloon(m, b)
    with S('bow'): bowtie(m, b, T, 'e8433c')
    hairs(m, b, R, S, hair_clown)
