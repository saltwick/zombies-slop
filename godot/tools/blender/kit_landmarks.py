"""One big thing per room that you can shout in voice chat, and the solid cover of Soggy Bottom Resort. Sizes match the colliders in tools/maps/src/resort.map.
Wall pieces: back at z=0. Hanging pieces: origin where the rope starts. Everything else: origin on the floor, in the middle."""
from kit_common import *

AQUA, PINK, YEL, ORG, GRN = '#5fe0e0', '#ff8ad0', '#ffce43', '#e0843a', '#4f9a6a'
R2 = lambda n, r, a0=0.0: [(math.cos(a0 + i * 2 * PI / n) * r, math.sin(a0 + i * 2 * PI / n) * r) for i in range(n)]


def case(m, x, y, z, w, h, d, c, ry=0.0, rz=0.0):
    m.push(x, y + h / 2, z, 0, ry, rz); m.box(0, 0, 0, w, h, d, c, 'canvas', .06, .01); [m.box(s * w * .3, 0, 0, .07, h + .02, d + .02, BRASS, bev=.015) for s in (-1, 1)]; m.box(0, h / 2 + .03, 0, .26, .06, .07, '#4a3438', bev=.02); m.box(w * .06, -h * .1, d / 2 + .008, w * .22, h * .3, .012, CREAM, bev=.002, rz=.2); m.pop()


def deadleaf(m, a, l, drop, c):
    """One hanging, brown palm leaf from the crown."""
    m.push(0, 0, 0, 0, a); p = [(0, 0, 0), (0, .28, l * .35), (0, .1, l * .7), (0, -drop * .5, l * .95), (0, -drop, l)]
    m.tube(p, .035, c, seg=5)
    for i in range(1, 9):
        q = i / 8 * (len(p) - 1); j = min(int(q), len(p) - 2); y, z = [p[j][n] + (p[j + 1][n] - p[j][n]) * (q - j) for n in (1, 2)]; w = .5 - .3 * i / 8
        for s in (-1, 1): m.push(0, y, z, .3 + i * .16, 0, s * .55); m.slab([(0, -.09), (s * w, -.36), (s * (w + .06), -.2), (0, .1)][::s], -.008, .008, col(c, .88 + .12 * (i % 3)), 'canvas', .002, back=True); m.pop()
    m.pop()


def duckbody(m, c, c2=None, s=1.0, beak='#e8843a', brow=True):
    c2 = c2 or col(c, .92); m.push(0, 0, 0, sc=s)
    m.ball(0, .78, 0, 1.0, c, seg=16, rings=10, sy=.78, sz=1.2); m.ball(0, 1.85, .62, .64, c, seg=14, rings=9); m.ball(0, 1.76, 1.3, .3, beak, seg=10, rings=6, sy=.42, sx=1.2); m.lathe([(.3, 0), (.12, .42), (0, .55)], c, 'paint', 9, 0, 1.02, -1.08, rx=-.9)
    for q in (-1, 1):
        m.ball(q * .95, .95, -.1, .48, c2, seg=9, rings=6, sx=.35, sy=.7, sz=1.3); m.ball(q * .33, 2.0, 1.14, .13, '#f4efe0', seg=8, rings=6); m.ball(q * .33, 2.0, 1.24, .06, '#20202a', seg=6, rings=5)
        if brow: m.box(q * .3, 2.19, 1.2, .3, .07, .07, '#5a3a20', bev=.02, rz=q * .35)
    m.pop()


def beachball(m, r):
    """Six coloured slices round an axis, white caps. Stands where rubber ducks were: Sam does not like those."""
    m.ball(0, r, 0, r, '#f4efe0', seg=18, rings=12)
    for i in range(3): m.push(0, r, 0, 0, i * 2 * PI / 3); m.ball(0, 0, r * .06, r * .97, ['#e2557f', '#ffce43', '#3fa8b0'][i], seg=8, rings=9, sx=.5); m.pop()


def lobby(k):
    G, G2, W = '#2f7f74', '#235f5c', '#8c5a48'
    m = k('reception')                                              # 1.1: the desk, one cell of it
    m.box(0, .52, 0, 1.99, .96, 1.64, W, 'beam', .02, .002, grain='y', skip='d'); m.box(0, .07, 0, 2.0, .14, 1.8, '#4a3438', 'beam', .02, skip='d'); m.box(0, 1.045, 0, 2.02, .11, 2.0, '#e6d9c4', 'terrazzo', .035); m.box(0, .96, 0, 1.995, .07, 1.86, BRASS, 'paint', .02)
    for z in (-1, 1):
        for i in range(2): m.box(-.5 + i, .54, z * .83, .86, .66, .05, G, 'canvas', .03); m.push(-.5 + i, .54, z * .86, 0, 0 if z > 0 else PI); m.slab(R2(4, .2, 0), 0, .02, BRASS, 'paint', .01); [m.box(s * .41, 0, 0, .03, .66, .03, BRASS, bev=.008) for s in (-1, 1)]; m.pop()
    m = k('reception_top0'); m.lathe([(.26, 0), (.26, .05), (.22, .08), (.23, .1), (.2, .24), (.1, .32), (0, .34)], BRASS, 'paint', 16, 0, 0, .1, cols=[IRON, IRON, None, None, None, None]); m.cyl(0, .37, .1, .035, .08, CREAM, seg=8); m.box(-.55, .03, .2, .62, .06, .44, '#a34a48', bev=.01, ry=.2); m.box(-.55, .065, .2, .56, .02, .4, CREAM, bev=.002, ry=.2)          # the bell nobody answers
    m = k('reception_top1'); m.lathe([(.15, 0), (.15, .04), (.03, .07), (.03, .34), (0, .36)], BRASS, 'paint', 10, -.4, 0, 0); m.lathe([(.24, .32), (.12, .52), (0, .53)], G, 'paint', 12, -.4, 0, 0, smooth=False); m.ball(-.4, .34, 0, .07, '#ffe0a0', seg=7, rings=5, glow=LIT + .7); case(m, .45, 0, -.1, .7, .42, .36, '#b8443f', .3)
    m = k('reception_top2'); m.box(0, .02, 0, .9, .04, .6, G2, 'canvas', .01); [m.box(-.3 + i * .15, .05 + .012 * i, .02, .2, .02, .32, [CREAM, '#e8c96a', '#9ecbd0'][i % 3], bev=0, ry=i * .3) for i in range(5)]; m.push(.6, 0, -.2); beachball(m, 0.18); m.pop()
    m = k('reception_top3'); m.box(.1, .2, 0, .5, .36, .4, '#d9cfb8', 'paint', .06, taper=.8); m.box(.1, .3, .2, .34, .2, .02, '#2c4a5e', bev=.01, rx=-.2); m.box(-.55, .1, .1, .34, .16, .24, '#b8443f', bev=.05); m.tube([(-.72, .22, .1), (-.55, .28, .1), (-.38, .22, .1)], .04, '#b8443f', seg=6); [m.ball(x, .2, .1, .07, '#b8443f', seg=7, rings=5) for x in (-.74, -.36)]
    m = k('keyrack')                                                # 5.4 x 2.9: every room of the hotel, and who never gave the key back
    m.box(0, 1.45, .1, 5.4, 2.9, .2, W, 'beam', .03, grain='x', skip='b'); m.box(0, 2.98, .16, 5.7, .2, .36, '#4a3438', 'beam', .03, skip='b'); m.box(0, -.04, .16, 5.6, .14, .34, '#4a3438', 'beam', .03, skip='b'); [m.box(s * 2.72, 1.45, .14, .14, 2.9, .3, '#4a3438', 'beam', .03, grain='y', skip='b') for s in (-1, 1)]
    for i in range(10):
        for j in range(5):
            x, y = -2.34 + i * .52, .34 + j * .55; m.box(x, y, .205, .43, .44, .02, '#2c2030', bev=0, skip='b'); r = m.r.random()
            if r < .58: m.ring(x, y + .1, .26, .05, .012, BRASS, seg=8, ts=4); m.box(x, y - .06, .25, .035, .2, .02, BRASS, bev=.004); m.slab([(x - .07, y - .2), (x + .07, y - .2), (x + .09, y - .06), (x - .09, y - .06)], .26, .28, ['#c5463c', '#3fa89a', '#e0a24e'][i % 3], 'paint', .006)
            elif r < .72: m.box(x, y - .08, .24, .3, .24, .06, CREAM, bev=.004, rz=.1)
            elif r < .77: m.push(x, y - .2, .27); beachball(m, .12); m.pop()
    [m.box(0, .62 + j * .55, .23, 5.3, .035, .06, BRASS, bev=.01, skip='b') for j in range(4)]; [m.box(-2.6 + i * .52, 1.45, .23, .03, 2.7, .06, BRASS, bev=.01, skip='b') for i in range(11)]
    m = k('liftframe')                                              # 4 m wide opening, 3 m high
    for s in (-1, 1): m.box(s * 1.98, 1.55, .1, .34, 3.1, .26, G2, 'paint', .04, grain='y', skip='b'); m.box(s * 1.98, 1.55, .24, .1, 3.0, .04, BRASS, bev=.015, skip='b'); m.box(s * 1.98, .2, .14, .46, .4, .34, '#4a3438', 'paint', .04, skip='b')
    m.box(0, 3.18, .12, 4.5, .28, .32, BRASS, 'paint', .05, skip='b'); P = [(-1.5, 0)] + [(math.cos(a) * 1.5, math.sin(a) * 1.05) for a in [PI - i * PI / 12 for i in range(13)]][1:]; m.push(0, 3.3, .02); m.slab(P[::-1], 0, .16, G2, 'paint', .05); m.slab([(x * .86, y * .86 + .02) for x, y in P][::-1], .1, .2, '#ffe6b0', 'paint', .01, glow=LIT + .05)
    [m.box(math.cos(a) * 1.08, math.sin(a) * .74, .21, .06, .16, .02, IRON, bev=0, rz=a - PI / 2) for a in [PI * (i + .5) / 5 for i in range(5)]]; m.box(.33, .36, .24, .07, .86, .03, '#c5463c', bev=.01, rz=-.75); m.cyl(0, .06, .24, .12, .06, BRASS, seg=10, rx=PI / 2); m.pop()
    m = k('liftdoor')
    for s in (-1, 1):
        m.box(s * .92, 1.52, .06, 1.8, 3.02, .1, '#b98a4a', 'plate', .02, skip='b'); m.box(s * .92, 1.52, .12, 1.5, 2.7, .03, G, 'paint', .02, skip='b'); [m.box(s * .92 + x, 1.52, .15, .045, 2.7, .04, BRASS, bev=.012, skip='b') for x in (-.5, -.25, 0, .25, .5)]; m.push(s * .92, 1.62, .16); m.slab(R2(4, .44, 0), 0, .04, BRASS, 'paint', .02); m.slab(R2(4, .32, 0), .03, .06, '#2c2030', 'paint', .01); duck2d(m, 0, -.03, .075, .17, BRASS); m.pop()
    m.box(0, 1.52, .07, .05, 3.0, .12, '#2c2030', bev=0, skip='b'); m.box(-.15, 1.75, .19, .8, .56, .015, CREAM, bev=.003, rz=.09); [m.box(x, y, .2, .1, .03, .01, '#c5463c', bev=0, rz=r) for x, y, r in ((-.5, 2.0, .7), (.2, 2.02, -.6))]
    m = k('palmring')                                               # r 1.1, seat 0.62, middle 1.0
    m.lathe([(1.02, 0), (1.06, .04), (1.06, .22), (1.0, .26)], W, 'beam', 20); m.lathe([(1.0, .24), (1.1, .3), (1.12, .5), (1.04, .6), (.62, .62)], '#c5564e', 'canvas', 20); m.lathe([(.64, .5), (.6, .98), (.66, 1.02), (.66, 1.02), (.66, 1.08), (.5, 1.08), (.5, 1.0), (0, 1.0)], '#c5564e', 'canvas', 20, cols=[None, None, None, BRASS, BRASS, BRASS, '#4a3a34'])
    for i in range(10): a = i * PI / 5; m.ball(math.sin(a) * .63, .8, math.cos(a) * .63, .035, BRASS, seg=6, rings=4); m.box(math.sin(a) * 1.03, .4, math.cos(a) * 1.03, .02, .22, .2, '#9a3f44', bev=.005, ry=a + PI / 2)
    p = [(0, 1.0, 0), (.08, 1.8, .03), (.26, 2.7, .1), (.56, 3.5, .16)]; m.tube(p, .13, '#8a6a4a', 'beam', 8); [m.ring(p[0][0] + (.56 * (i / 8) ** 1.7), 1.05 + i * .3, .16 * i / 8, .135, .03, '#6d523c', seg=9, ts=4, rx=PI / 2) for i in range(8)]
    m.push(.56, 3.5, .16); m.ball(0, 0, 0, .2, '#6d523c', seg=8, rings=5); [deadleaf(m, i * 2 * PI / 7 + .3, 1.35 + .2 * (i % 3), 1.0 + .35 * (i % 2), ['#a88a48', '#8f7a3c', '#b89a5a'][i % 3]) for i in range(7)]; [m.ball(math.sin(i * 2.1) * .2, -.16, math.cos(i * 2.1) * .2, .11, '#5a3f34', seg=7, rings=5) for i in range(3)]; m.pop()
    m = k('luggage_sport')
    m.box(0, .12, 0, 1.9, .12, 1.7, '#367878', 'canvas', .04)
    for sx in (-1, 1):
        for sz in (-1, 1): m.cyl(sx * .75, .05, sz * .65, .06, .07, IRON, seg=8, rz=PI / 2)
    case(m, 0, .18, .03, 1.62, .61, 1.28, '#345c97', .06)
    case(m, -.24, .79, -.04, 1.13, .51, 1.04, '#cd638c', -.17)
    case(m, -.37, 1.3, .05, .75, .58, .73, '#62b3b4', .22)
    m.ring(.59, 1.27, .17, .39, .13, YEL, 'paint', 18, 7, ry=.45)
    m = k('luggage')                                                # one cell, 1.9 high: checkout 11 AM, 2016
    m.box(0, .12, 0, 1.9, .12, 1.7, '#9a3f44', 'canvas', .04); [m.cyl(sx * .75, .05, sz * .65, .06, .07, IRON, seg=8, rz=PI / 2) for sx in (-1, 1) for sz in (-1, 1)]
    for a in ((-.45, .18, -.3, .95, .55, .8, '#3f7a8e', .1), (.5, .18, .1, .8, .7, 1.2, '#c5563c', -.05), (-.4, .18, .5, 1.0, .42, .5, '#d9a24e', -.1), (-.3, .74, -.2, .9, .5, .9, '#7a4a78', .2), (.45, .88, -.1, .85, .46, .7, '#4f8f6a', -.25), (-.1, 1.24, -.1, .8, .38, .6, '#e0b45c', .35), (.1, 1.62, 0, .6, .26, .44, '#c5463c', -.3)): case(m, *a)
    m.push(.86, .2, .72, -.16, 0, -.1); m.lathe([(.14, 0), (.16, 1.1), (.15, 1.15), (0, 1.1)], '#3f5f7a', 'canvas', 9); [m.tube([(x, 1.0, z), (x * 1.6, 1.62, z * 1.6)], .02, '#c9d2d0', seg=4) for x, z in ((.05, .05), (-.06, .03), (0, -.07))]; m.pop(); m.push(-.55, 1.3, .3); beachball(m, 0.19); m.pop()


def pool_things(k):
    m = k('mushroom')                                               # splash fountain: stem r .5, cap overhead
    m.lathe([(.95, 0), (.95, .1), (.6, .2), (.46, .5), (.4, 1.6), (.46, 2.6), (.6, 2.9)], '#f0e4d0', 'paint', 16, cols=['#4aa0b8', '#4aa0b8', None, None, None, None]); m.lathe([(.5, 2.8), (1.7, 2.62), (1.95, 2.72), (1.95, 2.72), (1.7, 3.3), (1.0, 3.75), (0, 3.92)], '#d8505a', 'paint', 20, cols=['#f0e4d0', '#f0e4d0', None, None, None, None])
    for a, y, r, s in ((.3, 3.16, 1.74, .3), (1.5, 3.42, 1.42, .24), (2.6, 3.12, 1.77, .32), (3.8, 3.38, 1.48, .28), (5.0, 3.14, 1.75, .3), (5.9, 3.6, 1.12, .22), (2.1, 3.74, .8, .22)): m.ball(math.sin(a) * r, y, math.cos(a) * r, s, '#f7efe0', seg=9, rings=6, sy=.7)
    for i in range(12): a = i * PI / 6; m.lathe([(.02, 0), (.035, .5), (.02, 1.0)], '#8fe6ee', 'paint', 5, math.sin(a) * 1.8, 1.72 - (i % 3) * .2, math.cos(a) * 1.8, glow=LIT + .02)
    [(m.ball(s * .17, 1.75, .38, .1, '#f7efe0', seg=8, rings=6), m.ball(s * .17, 1.75, .46, .05, '#20202a', seg=6, rings=5), m.box(s * .17, 1.92, .42, .2, .05, .06, '#5a3a40', bev=.015, rz=s * .4)) for s in (-1, 1)]; m.ring(0, 1.42, .4, .13, .025, '#a03a44', seg=10, ts=5, a0=.5, a1=2.6)
    m = k('loungers')                                               # 2.4 x 1.3, 1.1 high: stacked for winter
    for i in range(5):
        y = .1 + i * .19; c = ['#f0e4d0', '#3fa8b0'][i % 2]; dx = m.r.uniform(-.06, .06); m.box(dx, y, 0, 2.3, .06, 1.16, '#e8e2d2', 'paint', .02); [m.box(dx - .95 + j * .32, y + .05, 0, .26, .05, 1.08, c, 'canvas', .015) for j in range(7)]; [m.box(dx + s * 1.02, y - .06, z * .5, .07, .14, .07, '#c9c2b2', bev=.015) for s in (-1, 1) for z in (-1, 1)]
    m.box(-.6, 1.08, .1, .8, .12, .56, '#ff9ac0', 'canvas', .04, .01, ry=.15); m.push(.55, 1.08, 0, 0, .5); beachball(m, .26); m.pop()
    m = k('towelcart')                                              # 1.2 x 2.0, 1.4 high
    m.box(0, .2, 0, 1.16, .08, 1.9, '#c9d2d0', 'plate', .02); m.box(0, .78, 0, 1.16, .06, 1.9, '#c9d2d0', 'plate', .02); [(m.cyl(sx * .54, .72, sz * .9, .035, 1.3, '#e8e2d2', seg=7), m.cyl(sx * .5, .08, sz * .8, .08, .06, IRON, seg=9, rz=PI / 2)) for sx in (-1, 1) for sz in (-1, 1)]; [m.cyl(0, 1.36, sz * .9, .03, 1.1, '#e8e2d2', seg=7, rz=PI / 2) for sz in (-1, 1)]
    for lv, y0 in ((0, .24), (1, .81)):
        for z in range(3):
            for i in range(4 - (z + lv) % 2): m.box(m.r.uniform(-.02, .02), y0 + .065 + i * .12, -.6 + z * .6, 1.0, .11, .52, ['#ff9ac0', '#f0e4d0', '#4ab0b8', '#ffce6a', '#f0e4d0'][(i + z * 2 + lv) % 5], 'canvas', .04)
    m = k('flamingo')                                               # inflatable, 5 m high, leans over a wall
    C, C2 = '#ff7ab0', '#e85a98'; m.ring(0, .7, 0, 1.55, .62, C, seg=22, ts=9, rx=PI / 2); m.tube([(0, .9, 1.7), (0, 1.9, 2.3), (0, 2.9, 2.25), (0, 3.7, 1.8), (0, 4.4, 1.7), (0, 4.9, 2.0), (0, 4.9, 2.5)], .38, C, seg=11); m.ball(0, 4.85, 2.45, .55, C, seg=12, rings=8, sz=1.15); m.tube([(0, 4.75, 2.9), (0, 4.6, 3.35), (0, 4.25, 3.55)], .2, '#f4efe0', seg=8); m.ball(0, 4.2, 3.56, .2, '#2b2a36', seg=8, rings=6)
    [(m.ball(s * .42, 5.0, 2.62, .16, '#f4efe0', seg=8, rings=6), m.ball(s * .5, 5.0, 2.68, .08, '#20202a', seg=6, rings=5), m.ball(s * 1.75, 1.2, -.4, .8, C2, seg=10, rings=7, sx=.35, sy=.8, sz=1.3)) for s in (-1, 1)]; m.lathe([(.7, 0), (.3, .9), (0, 1.1)], C2, 'paint', 10, 0, .9, -1.7, rx=-.7)
    m = k('slidearrow')                                             # 3 m bulb arrow on a post, points along +x and down
    m.cyl(0, 1.7, 0, .09, 3.4, IRON, 'plate', 8); m.push(0, 3.6, 0, 0, 0, -.32); P = [(-1.5, -.36), (.5, -.36), (.5, -.85), (1.6, 0), (.5, .85), (.5, .36), (-1.5, .36)]
    m.slab(P, -.12, .12, '#c0484a', 'paint', .05, back=True); m.push(0, 0, 0, 0, PI); m.slab([(-x, y) for x, y in P][::-1], .1, .13, '#c0484a', 'paint', .04); m.pop(); P2 = [(-1.36, -.24), (.62, -.24), (.62, -.58), (1.4, 0), (.62, .58), (.62, .24), (-1.36, .24)]; m.slab(P2, .1, .15, '#f0e4c8', 'paint', .02)
    for s in (.17, -.15):
        for i in range(len(P)): a, b = np.array(P[i]) * .93, np.array(P[(i + 1) % len(P)]) * .93; n = max(1, int(np.linalg.norm(b - a) / .3)); [m.ball(*(a + (b - a) * j / n), s, .06, '#ffd27a' if (i + j) % 2 else '#ff9a5a', seg=6, rings=4, glow=POWER + .75) for j in range(n)]
    m.pop()
    m = k('polelamp'); m.cyl(0, 1.5, 0, .05, 3.0, IRON, 'plate', 7); m.lathe([(.14, 0), (.12, .1), (.05, .2)], IRON, 'plate', 8); m.ball(0, 3.15, 0, .2, '#ffe0a0', seg=10, rings=7, glow=POWER + .8); m.lathe([(.12, 2.94), (.14, 2.98), (.05, 3.02)], BRASS, 'paint', 10)


def spa(k):
    m = k('hottub')                                                 # one cell, 1.3
    m.lathe([(.96, 0), (.98, .1), (.98, 1.18), (1.0, 1.2), (1.0, 1.3), (.84, 1.3), (.84, 1.12), (0, 1.12)], '#b98358', 'beam', 20, grain=True, cols=[None, None, None, '#d8a878', '#d8a878', '#8f6038', AQUA], glow=0.0); m.lathe([(.83, 0), (0, .012)], '#48c8cc', 'paint', 20, 0, 1.125, 0, glow=LIT + .1)
    for y in (.3, .95): m.lathe([(.985, y - .05), (1.015, y - .04), (1.015, y + .04), (.985, y + .05)], BRASS, 'paint', 20)
    [m.ball(math.sin(i * 2.4) * .55 * (.4 + i / 9), 1.14, math.cos(i * 2.4) * .55 * (.4 + i / 9), .11 + .05 * (i % 3), '#f4fbf8', seg=7, rings=4, sy=.7) for i in range(9)]; m.box(0, .3, 1.0, .9, .1, .3, '#a5744a', 'beam', .02)
    m = k('zenduck')                                                # 2.6 x 1.5 body, 3.4 high: the Golden Duck
    m.box(0, .2, 0, 2.7, .4, 1.6, '#8f8078', 'ashlar', .05); m.box(0, .46, 0, 2.3, .16, 1.4, '#c5564e', 'canvas', .05)
    for i in range(9): a = -1.9 + i * 3.8 / 8; m.push(0, .56, -.05, 0, a); m.ball(0, .12, .86, .34, '#ff9ab8' if i % 2 else '#ffc0cc', seg=8, rings=6, sx=.8, sy=.75, sz=.55); m.pop()
    m.push(0, .62, -.1); m.ball(0, .72, 0, .92, '#f0b428', seg=16, rings=10, sy=.92, sz=.78); m.ball(0, 1.85, .1, .6, '#f0b428', seg=14, rings=9); m.ball(0, 1.72, .68, .26, '#e08038', seg=10, rings=6, sy=.42, sx=1.25); m.ball(0, 2.5, .05, .16, '#f0b428', seg=8, rings=6); m.ball(0, 2.06, .66, .05, '#c5463c', seg=6, rings=4)
    for s in (-1, 1): m.ring(s * .26, 1.94, .6, .1, .022, '#5a3a20', seg=8, ts=4, a0=PI, a1=2 * PI); m.ball(s * .78, .8, .34, .34, '#d99a1c', seg=9, rings=6, sx=.5, sy=.85, sz=1.2); m.ball(s * .62, .22, .5, .34, '#e08038', seg=9, rings=5, sy=.4, sz=.8)
    m.ring(0, .98, .12, .66, .05, '#8a4a34', seg=16, ts=5, rx=PI / 2 - .2); m.pop(); m.ring(0, 2.45, -.55, 1.15, .06, '#ffd27a', seg=28, ts=6, glow=LIT + .5)
    for s in (-1, 1): m.lathe([(.12, 0), (.16, .06), (.14, .22), (.1, .24), (0, .2)], BRASS, 'paint', 10, s * 1.12, .4, .5); [m.tube([(s * 1.12 + .03 * i, .6, .5), (s * 1.12 + .06 * i, 1.0, .5)], .012, '#a34a48', seg=4) for i in (-1, 0, 1)]
    m = k('bamboo')                                                 # 2 m of wall screen
    for i in range(9): x = -.9 + i * .225; h = 2.5 + m.r.uniform(-.2, .25); m.cyl(x, h / 2, .07, .07, h, col('#b8b06a', m.r.uniform(.85, 1.1)), 'paint', 7, 0); [m.lathe([(.07, -.02), (.085, 0), (.07, .02)], '#8f8a4a', 'paint', 7, x, y + (i % 3) * .14, .07) for y in (.4, 1.05, 1.7, 2.25)]
    [m.box(0, y, .15, 2.0, .06, .05, '#7a5a3c', 'beam', .015) for y in (.55, 1.95)]


def arcade(k):
    m = k('joystick')                                               # r .9, 2.9 high
    m.box(0, .28, 0, 1.8, .56, 1.8, '#2f2850', 'paint', .1); m.box(0, .58, 0, 1.6, .06, 1.6, '#e2557f', 'paint', .03); [m.box(0, .3, s * .91, 1.3, .26, .02, '#ffce43', bev=.0, glow=POWER + .35) for s in (-1, 1)]; [m.box(s * .91, .3, 0, .02, .26, 1.3, '#5ff3ff', bev=.0, glow=POWER + .35) for s in (-1, 1)]
    m.lathe([(.62, .6), (.55, .75), (.5, .72), (.42, .88), (.36, .85), (.28, 1.0), (.2, 1.02)], '#24203a', 'paint', 16); m.push(0, .9, 0, .12, 0, -.2); m.cyl(0, .55, 0, .13, 1.2, '#c9d2d0', 'plate', 12); m.ball(0, 1.5, 0, .56, '#f0404e', seg=18, rings=12); m.ball(-.18, 1.72, .4, .1, '#ffd8d0', seg=7, rings=5, glow=LIT + .1); m.pop()
    for x, z, c in ((.6, .6, '#5ff3ff'), (-.6, .6, '#ffce43'), (.6, -.6, '#ff8ad0'), (-.6, -.6, '#8affa0')): m.cyl(x, .64, z, .14, .12, c, seg=12, glow=POWER + .5)
    m = k('giantclaw')                                              # hangs from y=0, 3.4 m down, holds a beach ball
    m.cyl(0, -.2, 0, .5, .4, '#e2557f', 'paint', 14, .06); m.cyl(0, -.7, 0, .16, .7, '#c9d2d0', 'plate', 10); m.lathe([(.3, -1.0), (.62, -1.05), (.62, -1.3), (.3, -1.4), (0, -1.4)][::-1], '#ffce43', 'paint', 14)
    for i in range(3): a = i * 2 * PI / 3 + .5; m.push(0, 0, 0, 0, a); m.tube([(0, -1.2, .5), (0, -1.6, 1.25), (0, -2.4, 1.45), (0, -3.0, 1.1), (0, -3.3, .7)], .12, '#c9d2d0', 'plate', 8); m.ball(0, -1.6, 1.25, .19, '#e2557f', seg=9, rings=6); m.ball(0, -3.3, .68, .16, '#e2557f', seg=8, rings=5); m.pop()
    m.push(0, -3.4, 0, .5, .4, .3); beachball(m, .95); m.pop(); [m.ball(math.sin(i * PI / 4) * .63, -1.18, math.cos(i * PI / 4) * .63, .06, '#ffe0a0', seg=6, rings=4, glow=POWER + .7) for i in range(8)]


def cellar(k):
    for name, C, D in (('boiler_red', '#b84a3c', '#7f2f30'), ('boiler_yellow', '#d9a02e', '#8f6a24')):
        m = k(name); H = 3.7                                        # 4 x 6 m, floor to ceiling: this IS the wall there
        m.box(0, .22, 0, 4.0, .44, 6.0, '#5a5660', 'concrete', .05, skip='d'); m.box(0, 1.95, 0, 3.3, 3.1, 5.4, D, 'plate', .06, skip='du'); m.box(0, H - .2, 0, 3.96, .4, 5.96, '#4a4650', 'plate', .05, skip='u')
        for s in (-1, 1):
            m.push(s * 1.62, 1.95, 0, 0, 0, 0); m.lathe([(0, -2.62), (.7, -2.62), (1.2, -2.4), (1.2, -2.4), (1.2, 2.4), (1.2, 2.4), (.7, 2.62), (0, 2.62)], C, 'plate', 18, rx=PI / 2, sq=1.0) if 0 else None; m.pop()
            m.lathe([(1.45, -2.6), (1.45, 2.6)], C, 'plate', 10, s * .5, 1.95, 0, rx=PI / 2, a0=(PI / 2 - .92) if s > 0 else (-PI / 2 - .92), a1=(PI / 2 + .92) if s > 0 else (-PI / 2 + .92), grain=True)
            for z in (-2.3, -.8, .8, 2.3): m.lathe([(1.46, -.07), (1.52, -.06), (1.52, .06), (1.46, .07)], '#3f3c48', 'plate', 10, s * .5, 1.95, z, rx=PI / 2, a0=(PI / 2 - .95) if s > 0 else (-PI / 2 - .95), a1=(PI / 2 + .95) if s > 0 else (-PI / 2 + .95)); [m.bolt(s * 2.03, 1.95 + y, z, .045, IRON2, s * PI / 2) for y in (-.5, 0, .5)]
            m.push(s * 1.98, 0, 0, 0, s * PI / 2); m.box(-1.55, 1.9, .04, 1.0, .7, .06, IRON, 'plate', .03); [gaugeface(m, -1.8 + i * .5, 1.95, .1, .19) for i in range(2)]; m.box(1.55, 1.75, .04, .9, .5, .05, '#d8cfb8', 'paint', .02); [m.box(1.55, 1.88 - i * .12, .07, .7 - i * .12, .05, .01, D, bev=0) for i in range(3)]; m.pop()
            m.push(0, 0, s * 2.72, 0, 0 if s > 0 else PI)           # the two fronts: a furnace door with a grin
            m.cyl(0, 1.75, .1, 1.35, .3, D, 'plate', 22, .06, rx=PI / 2); m.cyl(0, 1.75, .22, 1.12, .2, C, 'plate', 22, .05, rx=PI / 2); m.box(0, 1.42, .34, 1.3, .52, .05, '#ff9a3a', bev=.01, glow=LIT + .35); [m.box(-.52 + i * .26, 1.42, .38, .09, .56, .05, IRON, bev=.015) for i in range(5)]; [m.box(0, 1.42 + q * .3, .37, 1.44, .1, .1, IRON, 'plate', .02) for q in (-1, 1)]
            for x in (-.45, .45): m.cyl(x, 2.25, .34, .26, .1, BRASS, seg=16, rx=PI / 2); m.cyl(x, 2.25, .39, .21, .03, CREAM, seg=16, bev=0, rx=PI / 2); m.box(x + .03, 2.29, .42, .035, .2, .02, '#c5463c', bev=0, rz=-.6 if x < 0 else .7)
            m.box(0, .62, .2, 2.6, .3, .3, IRON, 'plate', .03); m.pop()
        for x, z in ((-1.2, -2.0), (1.2, 2.0), (-1.1, 1.6), (1.1, -1.6)): m.cyl(x, 3.35, z, .24, .8, '#b8764a', 'plate', 10)
        m.tube([(-1.99, .75, -2.9), (-1.99, .75, 2.9)], .1, '#b8764a', 'plate', 7); m.tube([(1.99, .75, -2.9), (1.99, .75, 2.9)], .1, '#b8764a', 'plate', 7)
    m = k('pumpset')                                                # 1.5 x 3.0, 1.3 high, wheel a bit higher
    m.box(0, .13, 0, 1.5, .26, 3.0, '#5a5660', 'concrete', .04, skip='d'); m.lathe([(0, -.75), (.4, -.75), (.5, -.65), (.5, -.65), (.5, .55), (.5, .55), (.4, .65), (0, .65)], '#3f8f86', 'plate', 14, 0, .78, -.62, rx=PI / 2); [m.box(math.sin(a) * .52, .78 + math.cos(a) * .52, -.62, .06, .08, 1.0, '#2f6f6a', 'plate', .01, rz=-a) for a in (-1.2, -.7, -.2, .3, .8, 1.3)]
    m.cyl(0, .78, .2, .09, .5, '#c9d2d0', 'plate', 8, rx=PI / 2); m.ring(0, .86, .42, .62, .09, '#c5463c', seg=22, ts=7); [m.box(0, .86, .42, 1.16, .08, .07, '#c5463c', bev=.02, rz=i * PI / 3) for i in range(3)]; m.lathe([(0, -.2), (.55, -.2), (.6, -.1), (.6, .1), (.55, .2), (0, .2)], '#d9a02e', 'plate', 16, 0, .78, .98, rx=PI / 2); m.tube([(0, .78, 1.1), (0, .78, 1.3), (0, 1.3, 1.3)], .2, '#b8764a', 'plate', 9); m.cyl(0, 1.28, 1.3, .3, .08, IRON2, 'plate', 10); m.box(.5, .62, -.62, .3, .7, .6, IRON, 'plate', .03); m.box(.66, .76, -.62, .01, .2, .3, '#82ffba', bev=0, glow=POWER + .3)
    m = k('bigwasher')                                              # on a wall, 3.2 m across, centre 1.75 over the floor
    m.box(0, 1.75, .06, 3.5, 3.4, .12, '#d6e0dc', 'paint', .05, skip='b'); m.box(0, 3.22, .13, 3.3, .36, .05, '#5a7f92', 'paint', .02); [m.cyl(-1.3 + i * .36, 3.22, .19, .1, .08, CREAM, seg=12, rx=PI / 2) for i in range(4)]; m.box(.9, 3.22, .17, 1.2, .22, .02, '#ff8a5a', bev=0, glow=POWER + .4)
    m.push(0, 1.6, .1); m.lathe([(1.4, 0), (1.4, .12), (1.2, .24), (1.08, .22), (1.05, .04)], '#aab8b6', 'plate', 30, rx=PI / 2); m.lathe([(1.06, 0), (0, .01)], '#2a5a78', 'paint', 30, 0, 0, .04, rx=PI / 2, glow=LIT + .02); m.lathe([(1.03, 0), (0, .01)][::1], '#5ab8d8', 'paint', 30, 0, 0, .05, rx=PI / 2, a0=-1.45, a1=1.45, glow=LIT + .06) if 0 else None
    # Laundry piled against the lower drum. Keep the sleeves tucked in.
    for x, y, z, roll, size, c in ((-.4, -.22, .075, .48, .96, '#dd4d58'), (.37, -.36, .09, -.32, .81, '#6ad5ac')):
        m.push(x, y, z, rz=roll, sc=size)
        m.slab([(-.26, -.31), (.24, -.35), (.23, .07), (.35, .03), (.42, .21), (.17, .34), (-.18, .34), (-.4, .19), (-.34, .01), (-.23, .05)], 0, .07, c, 'canvas', .025)
        m.ball(0, .3, .07, .115, CREAM, sy=.45, sz=.15)
        m.box(0, -.23, .071, .47, .04, .01, CREAM, bev=.004)
        m.pop()
    m.push(-.08, -.5, .17, rz=.19)
    m.box(0, 0, 0, .76, .61, .1, '#3984be', 'canvas', .045)
    for y in (-.22, .22): m.box(0, y, .05, .71, .032, .01, AQUA, bev=.004)
    duck2d(m, 0, -.04, .057, .24, YEL)
    m.pop()
    for x, y, r, c in ((-.78, .1, .14, PINK), (.16, .03, .19, CREAM), (.47, -.61, .15, '#ad7ed8')):
        m.ball(x, y, .122, r, c, 'canvas', sz=.6, lump=.11)
        m.ball(x + r * .17, y + r * .36, .122 + r * .46, r * .8, c, 'canvas', sy=.35, sz=.26, rz=-.36)
    for x, y, r in ((-.64, .37, .07), (-.55, .57, .12), (.52, .14, .06), (.61, .28, .04), (.79, -.26, .09)):
        m.ball(x, y, .12, r, '#eafaf8', seg=7, rings=4)
    m.box(1.22, 0, .22, .16, .5, .16, IRON2, bev=.04); m.pop()


def gaugeface(m, x, y, z, r): m.cyl(x, y, z, r, .07, BRASS, 'paint', 14, .02, rx=PI / 2); m.cyl(x, y, z + .035, r * .82, .02, CREAM, 'paint', 14, 0, rx=PI / 2); m.box(x + .02, y + r * .25, z + .05, .03, r * .7, .01, '#c5463c', bev=0, rz=-.5)


def eating(k):
    m = k('stockpot')                                               # r .95, 2.1 high: today's soup
    m.box(0, .3, 0, 1.7, .6, 1.7, '#6a6f72', 'plate', .04); [m.box(0, .3, s * .86, 1.2, .3, .02, '#ff9a4a', bev=0, glow=LIT + .35) for s in (-1, 1)]; [m.box(s * .86, .3, 0, .02, .3, 1.2, '#ff9a4a', bev=0, glow=LIT + .35) for s in (-1, 1)]
    m.lathe([(.8, .6), (.94, .7), (.94, 1.9), (.94, 1.9), (1.0, 1.95), (1.0, 2.05), (.88, 2.05), (.88, 1.85), (0, 1.85)], '#c8683a', 'plate', 20, cols=[None, None, None, None, '#e09a5a', '#e09a5a', None, '#d8a040']); [m.ring(s * .98, 1.6, 0, .16, .04, IRON, seg=10, ts=5, ry=PI / 2) for s in (-1, 1)]
    m.tube([(.2, 1.7, .1), (.5, 2.5, .3), (.75, 3.1, .45)], .05, '#a5744a', 'beam', 6); [m.ball(math.sin(i * 2.4) * .5, 1.87, math.cos(i * 2.4) * .5, .09 + .04 * (i % 3), '#e0944a', seg=7, rings=4, sy=.6) for i in range(7)]; m.tube([(-.1, 1.85, .5), (-.1, 2.25, .55)], .05, CREAM, seg=6); [m.ball(-.1 + s * .06, 2.3, .55, .08, CREAM, seg=6, rings=5) for s in (-1, 1)]
    m = k('forkknife')                                              # crossed on the wall, 3.4 m
    m.cyl(0, 0, .04, 1.45, .08, '#e8e2cf', 'paint', 28, .03, rx=PI / 2); m.cyl(0, 0, .09, 1.05, .04, '#d6cfbc', 'paint', 28, .02, rx=PI / 2)
    m.push(0, 0, .16, 0, 0, .7); m.box(0, -.9, 0, .26, 1.6, .1, '#b9c4c6', 'plate', .04); m.box(0, .35, 0, .16, 1.0, .09, '#b9c4c6', 'plate', .03); m.box(0, .95, 0, .66, .24, .09, '#b9c4c6', 'plate', .05); [m.box(-.26 + i * .175, 1.4, 0, .1, .8, .08, '#b9c4c6', 'plate', .03) for i in range(4)]; m.pop()
    m.push(0, 0, .26, 0, 0, -.7); m.box(0, -.9, 0, .28, 1.6, .1, '#b9c4c6', 'plate', .04); m.slab([(-.16, -.1), (.16, -.1), (.24, 1.3), (.06, 1.85), (-.16, 1.7)], -.04, .04, '#cfd8d8', 'plate', .03, back=True); m.pop()


def staff_things(k):
    m = k('lockers')                                                # one cell, 1.8 high, doors on two sides
    m.box(0, .9, 0, 1.98, 1.8, 1.7, '#5f7f7a', 'plate', .03)
    for s in (0, PI):
        m.push(0, 0, 0, 0, s)
        for i in range(4):
            x = -.735 + i * .49; c = ['#6fa39a', '#d0a24e', '#6fa39a', '#b8604e'][(i + (s > 0)) % 4]; m.box(x, .93, .87, .45, 1.64, .06, c, 'plate', .015, .002); [m.box(x, 1.5 - j * .07, .905, .24, .025, .01, IRON, bev=0) for j in range(4)]; m.box(x + .15, .95, .92, .04, .16, .04, '#c9d2d0', bev=.01); m.box(x, 1.2, .905, .16, .08, .01, CREAM, bev=0)
        m.box(-.25, .7, .91, .2, .26, .008, '#ffce43', bev=0, rz=.15); m.box(.7, .6, .91, .2, .2, .008, PINK, bev=0, rz=-.2); m.pop()
    m.box(-.4, 1.86, .1, .7, .12, .5, '#d9cfb8', 'canvas', .03, .01, ry=.3); m.lathe([(.16, 0), (.18, .02), (.16, .24), (.12, .26), (0, .26)], '#c5463c', 'paint', 10, .1, 1.8, -.4)
    m = k('punchclock')                                             # on a wall, 2.4 across
    m.cyl(0, 0, .12, 1.25, .24, '#5f7f7a', 'plate', 28, .05, rx=PI / 2); m.cyl(0, 0, .25, 1.08, .04, '#f4ead0', 'paint', 28, 0, rx=PI / 2, glow=LIT + .06); [m.box(math.sin(a) * .9, math.cos(a) * .9, .28, .07 if i % 3 else .12, .2, .02, IRON, bev=0, rz=-a) for i, a in enumerate([j * PI / 6 for j in range(12)])]; m.box(0, .3, .3, .1, .75, .03, '#c5463c', bev=.01); m.box(.28, .16, .31, .1, .62, .03, IRON, bev=.01, rz=-1.05); m.cyl(0, 0, .31, .1, .06, BRASS, seg=10, rx=PI / 2)


def neon_things(k):
    N = lambda m, p, c, r=.05, s=.7: m.tube(p, r, c, seg=6, glow=NEON + s, caps=True)
    m = k('cocktail')                                               # neon, 3.4 high, 2.4 wide
    m.box(0, 1.7, .03, 2.9, 3.8, .06, '#1f2440', 'paint', .02, skip='b'); N(m, [(-1.0, 2.9, .15), (0, 1.6, .15), (1.0, 2.9, .15), (-1.0, 2.9, .15)], '#5ff3ff'); N(m, [(0, 1.6, .15), (0, .5, .15)], '#5ff3ff'); N(m, [(-.6, .4, .15), (.6, .4, .15)], '#5ff3ff'); N(m, [(-.72, 2.5, .15), (.72, 2.5, .15)], '#ff8ad0'); N(m, [(.2, 2.3, .15), (.9, 3.4, .15)], '#ffce43'); N(m, [(.5, 3.2, .15), (.75, 3.5, .15), (1.1, 3.55, .15), (1.3, 3.25, .15), (.5, 3.2, .15)], '#ff8ad0')
    N(m, [(-.45, 2.6, .18), (-.55, 2.8, .18), (-.35, 2.95, .18), (-.15, 2.8, .18), (.15, 2.75, .18), (.05, 2.58, .18)], '#ffce43', .04)
    m = k('heart')                                                  # neon heart with an arrow, 3 wide, centre at y 0
    P = [(16 * math.sin(t) ** 3 * .085, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * .085) for t in [i * 2 * PI / 28 for i in range(29)]]; m.slab([(x * 1.12, y * 1.1) for x, y in P[:-1]][::-1], 0, .08, '#5a2444', 'paint', .03); N(m, [(x, y, .16) for x, y in P], '#ff5a9a', .06, .8); N(m, [(x * .78, y * .78 + .06, .16) for x, y in P], '#ffd0e0', .035, .6); N(m, [(-1.9, -.7, .22), (1.9, .7, .22)], '#ffce43'); N(m, [(1.5, .85, .22), (1.95, .72, .22), (1.72, .3, .22)], '#ffce43')
    m = k('swag')                                                   # 2 m of stage curtain, hangs from y=0, 2.9 down
    m.box(0, -.12, .16, 2.0, .3, .3, BRASS, 'paint', .06, skip='b')
    for i in range(4): x = -.75 + i * .5; m.lathe([(.12, -2.9), (.17, -2.6), (.15, -1.6), (.14, -.2)], ['#a83248', '#8f2840'][i % 2], 'canvas', 8, x * .98, 0, .12, a0=-PI / 2, a1=PI / 2)
    m.lathe([(.7, 0), (.72, .1), (.6, .2)], '#c5485a', 'canvas', 12, 0, -.5, .1, rx=PI / 2, a0=-PI / 2 + PI, a1=PI / 2 + PI) if 0 else None; m.ring(0, -.2, .28, .8, .12, '#c5485a', 'canvas', 12, 6, a0=PI + .15, a1=2 * PI - .15); [m.ball(s * .8, -.3, .3, .1, BRASS, seg=7, rings=5) for s in (-1, 1)]
    m = k('discoball')                                              # hangs at the middle, r 1.1
    for i in range(9):
        a, b = -PI / 2 + PI * i / 9, -PI / 2 + PI * (i + 1) / 9; n = max(6, int(18 * math.cos((a + b) / 2)))
        for j in range(n): q, w = 2 * PI * j / n, 2 * PI * (j + 1) / n; c = [(math.cos(u) * math.sin(v) * 1.1, math.sin(u) * 1.1, math.cos(u) * math.cos(v) * 1.1) for u, v in ((a, q), (a, w), (b, w), (b, q))]; c = c[1:] if i == 0 else c[:3] if i == 8 else c; r = m.r.random(); m.face(c, col(['#dfe8f0', '#b8c4dc', '#ffd0e0', '#c0f0f4', '#fff0c0'][int(r * 5)]), 'paint', LIT + .12 if r > .72 else 0.0, 1.0)
    m.cyl(0, 1.2, 0, .2, .24, BRASS, seg=10)


def old_maps(k):
    m = k('bigtankard')                                             # hangs, y=0 top, 1.9 down
    m.lathe([(0, -1.9), (.78, -1.9), (.84, -1.8), (.84, -1.7), (.74, -1.65), (.7, -.35), (.78, -.3), (.78, -.18), (.66, -.16), (0, -.1)], '#a5744a', 'beam', 14, cols=[BRASS, BRASS, BRASS, BRASS, None, BRASS, BRASS, CREAM, CREAM], grain=True); [m.ball(math.sin(i * 1.3) * .5, -.12, math.cos(i * 1.3) * .5, .3, '#f4ead0', seg=8, rings=6) for i in range(6)]; m.ball(.72, -.5, .2, .16, '#f4ead0', seg=7, rings=5, sy=1.8); m.ring(1.02, -1.0, 0, .42, .1, BRASS, seg=14, ts=6); m.lathe([(.76, -1.1), (.78, -1.05), (.78, -.95), (.76, -.9)], BRASS, 'paint', 14)
    m = k('gravypipe')                                              # out of a wall: a pipe of 1.4 m and what comes out of it. y=0 is the pipe
    m.tube([(0, 0, -.2), (0, 0, .8), (0, -.25, 1.3), (0, -.8, 1.5)], .62, '#b5714a', 'plate', 14, caps=False); m.lathe([(.62, -.12), (.8, -.1), (.8, .1), (.62, .12)], '#5f6f72', 'plate', 14, 0, -.8, 1.5); m.lathe([(.62, -.12), (.85, -.1), (.85, .1), (.62, .12)], '#5f6f72', 'plate', 14, 0, 0, .1, rx=PI / 2); [m.lathe([(.03, -h), (r, -h + .4), (r * .7, -h * .5), (r, 0)], '#7d4a2a', 'paint', 7, x, -.75, 1.5 + z) for x, z, r, h in ((0, 0, .3, 2.6), (-.28, .1, .16, 1.6), (.3, -.05, .2, 2.0), (.1, .28, .12, 1.2))]; m.push(0, .45, .55); m.ring(0, .35, 0, .4, .06, '#c5463c', seg=16, ts=6, rx=PI / 2); m.cyl(0, .15, 0, .06, .4, IRON, seg=7); m.pop()
    m = k('bigbook')                                                # hangs open, 4 m wide, y=0 the ropes
    for s in (-1, 1): m.push(0, -1.1, 0, 0, 0, s * .22); m.box(s * 1.05, -.06, 0, 2.1, .1, 2.7, '#8f3f44', 'canvas', .03); [m.box(s * 1.0, .02 + i * .05, 0, 1.96 - i * .06, .05, 2.5, '#efe3c4', 'paint', .015) for i in range(3)]; [m.box(s * 1.0, .16, -.9 + i * .3, 1.5 - (i * 37 % 5) * .1, .008, .05, '#8a7a70', bev=0) for i in range(7)]; [m.tube([(s * 1.9, 0, z), (s * .3, 1.05 - s * 0, 0)], .02, '#cfb98a', seg=4) for z in (-1.2, 1.2)]; m.pop()
    m.slab([(-.16, -1.25), (0, -1.05), (.16, -1.25), (.16, -.2), (-.16, -.2)], 1.24, 1.27, '#c5463c', 'canvas', .004, back=True) if 0 else m.box(.1, -2.0, 1.32, .22, 1.6, .03, '#c5463c', 'canvas', .005)
    m = k('anchor')                                                 # against a wall, 3.8 high
    m.push(0, 0, .3, 0, 0, .16); m.box(0, 1.9, 0, .3, 3.0, .26, '#5f7a86', 'plate', .05, grain='y'); m.ring(0, 3.65, 0, .34, .09, '#5f7a86', 'plate', 14, 6); m.box(0, 3.0, 0, 1.7, .24, .24, '#8a6a4a', 'beam', .05); m.ring(0, 1.75, 0, 1.45, .17, '#5f7a86', 'plate', 18, 7, a0=PI + .1, a1=2 * PI - .1); [m.slab([(s * 1.05, 1.5), (s * 1.95, 1.4), (s * 1.5, 2.3)][::s], -.1, .1, '#5f7a86', 'plate', .03, back=True) for s in (-1, 1)]; m.tube([(.3, 3.6, .1), (.8, 3.0, .3), (.4, 2.2, .3), (-.4, 1.8, .3), (-.3, 1.0, .3), (.5, .5, .3)], .07, '#cfb98a', seg=6); m.pop()
    m = k('orgchart')                                               # 5 x 2.6 on a wall: who reports to whom, still
    m.box(0, 1.3, .04, 5.2, 2.7, .08, '#6a4a4a', 'beam', .03, skip='b'); m.box(0, 1.3, .09, 4.9, 2.4, .02, '#d9c9a4', 'canvas', .0, skip='b'); B2 = [(0, 2.05)] + [(-1.5 + i * 1.5, 1.25) for i in range(3)] + [(-2.0 + i * 1.0, .45) for i in range(5)]
    for i, (x, y) in enumerate(B2):
        m.box(x, y, .13, .62, .54, .06, BRASS, 'paint', .02); m.box(x, y, .165, .5, .42, .01, ['#3f5f6a', '#6a3f4a', '#4a5a3f'][i % 3], bev=0); m.ball(x, y + .04, .18, .13, '#e8e0cc', seg=9, rings=6, sz=.5); [m.ball(x + s * .05, y + .05, .235, .03, '#2a2430', seg=5, rings=4) for s in (-1, 1)]; m.box(x, y - .1, .19, .1, .08, .04, '#e8e0cc', bev=.01); m.box(x, y - .18, .19, .05, .1, .03, '#c5463c', bev=.005)
    for a, b in ((0, 1), (0, 2), (0, 3), (1, 4), (1, 5), (2, 6), (3, 7), (3, 8)): (x0, y0), (x1, y1) = B2[a], B2[b]; ym = (y0 + y1) / 2; [m.box((p + r) / 2, (q + s) / 2, .11, abs(r - p) + .04, abs(s - q) + .04, .02, '#5a3a3a', bev=0) for p, q, r, s in ((x0, y0, x0, ym), (x0, ym, x1, ym), (x1, ym, x1, y1))]
    m.slab([(-.4, 2.32), (0, 2.42), (.4, 2.32), (.3, 2.56), (.12, 2.44), (0, 2.6), (-.12, 2.44), (-.3, 2.56)], .14, .18, YEL, 'paint', .01)
    m = k('bigticket')                                              # hangs from y=0, 4.4 x 1.9, words come from rooms.json
    m.push(0, -1.6, 0)
    for q in (0, PI): m.push(0, 0, 0, 0, q); m.slab([(-2.2, -.95), (2.2, -.95), (2.2, -.3), (2.0, -.15), (2.0, .15), (2.2, .3), (2.2, .95), (-2.2, .95), (-2.2, .3), (-2.0, .15), (-2.0, -.15), (-2.2, -.3)], 0, .06, '#e8b84e', 'paint', .03); m.slab([(-1.85, -.75), (1.85, -.75), (1.85, .75), (-1.85, .75)], .05, .08, '#f4e6c0', 'paint', .02); m.pop()
    m.pop(); [m.tube([(s * 1.7, 0, 0), (s * 1.7, -.7, 0)], .025, '#cfb98a', seg=5) for s in (-1, 1)]
    m = k('unicycle')                                               # hangs from y=0: a beach ball on a unicycle on a wire, 3.4 down
    m.push(0, -3.0, 0); m.ring(0, 0, 0, .75, .07, '#c5463c', seg=22, ts=6, ry=PI / 2); [m.tube([(0, -math.cos(a) * .72, -math.sin(a) * .72), (0, math.cos(a) * .72, math.sin(a) * .72)], .018, '#d5dedb', seg=4) for a in [i * PI / 6 for i in range(6)]]; m.tube([(.14, 0, 0), (.14, .95, 0), (0, 1.1, 0)], .05, BRASS, seg=6); m.push(0, .95, 0); m.push(0, .15, 0); beachball(m, .6); m.pop(); m.pop(); m.pop()
    m = k('board')                                                  # 1 x 1 m panel for lettering, stretch it
    m.box(0, 0, .03, 1.0, 1.0, .06, '#24203a', 'paint', .02, skip='b')
    m = k('boardwood'); m.box(0, 0, .03, 1.0, 1.0, .06, '#a5846a', 'beam', .02, skip='b')
    m = k('boardcream'); m.box(0, 0, .02, 1.0, 1.0, .04, '#efe3c8', 'paint', .012, skip='b')


def landmarks(k):
    for f in (lobby, pool_things, spa, arcade, cellar, eating, staff_things, neon_things, old_maps): f(k)


def letters(path):
    """The alphabet as kit parts: s65 = the sides of a solid A, f65 = its face. 1 m = height of a capital. White, WorldText paints them."""
    import bpy
    font = bpy.data.fonts.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/fonts/LondrinaSolid-Black.ttf')); out = {}
    def poly(ch, solid):
        cu = bpy.data.curves.new('t', 'FONT'); cu.font = font; cu.body = ch; cu.resolution_u = 1; cu.size = 1.0
        if solid: cu.extrude = .098  # bevel mitres on this font can extend metres past the glyph
        ob = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(ob); me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); me.calc_loop_triangles()
        r = [[tuple(me.vertices[v].co) for v in t.vertices] for t in me.loop_triangles]; bpy.data.objects.remove(ob); return r
    capital = max(v[1] for t in poly('H', False) for v in t)
    for ch in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:!?\'&-+%$':
        for kind in 'sf':
            m = M(1); tris = [t for t in poly(ch, kind == 's')]
            for t in tris:
                q = [np.array(v) / capital for v in t]; n = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(n)
                if l < 1e-9: continue
                n = n / l
                if n[2] < -.9 or (kind == 's' and n[2] > .9): continue      # nobody sees the back; the front of a solid letter is its flat one
                z0 = .098 / capital; m.face([(v[0], v[1], v[2] + z0 if kind == 's' else 0.0) for v in q], col('#ffffff'), 'paint', 0.0, 1.0)
            out[f'{kind}{ord(ch)}'] = m
    write(path, out)
