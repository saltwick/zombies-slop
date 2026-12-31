"""More wall styles: deco (lobbies, casino, ballroom, arcade), festive (tents and rides), pool, gothic (crypt, chapel)."""
from kit_styles import *


def deco(k, P):
    w, w2, tr, ac, g = P['wood'], P['wood2'], P['trim'], P['accent'], P.get('glow', '#ffd27a')
    m = k('base'); m.box(0, .1, .06, 2.0, .2, .12, w2, 'paint', .03, skip='lrb'); m.box(0, .66, .02, 2.0, .94, .04, w, 'beam', .006, skip='lrbdu', grain='y'); m.box(0, 1.2, .07, 2.0, .1, .14, w2, 'paint', .03, skip='lrb'); m.box(0, 1.275, .05, 2.0, .04, .1, tr, 'paint', .015, skip='lrb')
    for s in (-1, 1):                                               # raised panels with a gold bead
        m.box(s * .5, .68, .045, .78, .74, .03, tr, 'paint', .012, skip='b'); m.box(s * .5, .68, .055, .7, .66, .035, col(w, 1.12), 'beam', .025, .002, skip='b', grain='y')
        m.slab([(s * .5 - .1, .68), (s * .5, .5), (s * .5 + .1, .68), (s * .5, .86)], .06, .085, tr, 'paint', .01)
    m = k('crown'); m.box(0, -.06, .12, 2.0, .12, .26, w2, 'paint', .03, skip='lrb'); m.box(0, -.16, .08, 2.0, .08, .18, tr, 'paint', .02, skip='lrb'); m.box(0, -.26, .05, 2.0, .12, .1, w2, 'paint', .02, skip='lrb'); [m.box(-.875 + i * .25, -.26, .1, .12, .11, .07, tr, 'paint', .015, skip='b') for i in range(8)]
    def fl(m, y, h): m.box(0, y, .045, .5, h, .09, w2, 'paint', .015, skip='bdu'); [m.box(x, y, .1, .085, h, .05, tr if x == 0 else col(w2, 1.2), 'paint', .02, skip='bdu') for x in (-.15, 0, .15)]
    m = k('post_base'); m.box(0, .16, .08, .64, .32, .18, w2, 'paint', .03, skip='bd'); m.box(0, .36, .07, .56, .08, .15, tr, 'paint', .02, skip='b'); fl(m, .7, .6)
    m = k('post_mid'); fl(m, .5, 1.0)
    m = k('post_cap'); fl(m, -.8, .4)
    for i in range(5): m.slab([(-.05 + (i - 2) * .11, -.62), (.05 + (i - 2) * .11, -.62), (.07 + (i - 2) * .19, -.12 - abs(i - 2) * .07), (-.07 + (i - 2) * .19, -.12 - abs(i - 2) * .07)], .06, .2 - abs(i - 2) * .02, tr if i % 2 == 0 else ac, 'paint', .02)
    m.box(0, -.06, .12, .82, .12, .26, w2, 'paint', .03, skip='b'); m.box(0, -.64, .1, .56, .06, .2, tr, 'paint', .015, skip='b')
    m = k('panel_a')                                                # fan with glowing ribs
    for i in range(7): a = (i - 3) * .36; m.push(0, .5, .03, 0, 0, -a); m.slab([(-.05, .12), (.05, .12), (.13, .98), (0, 1.1), (-.13, .98)], 0, .05, ac if i % 2 else tr, 'paint', .015); m.box(0, .62, .055, .03, .7, .012, g, bev=.003, glow=NEON + .5, skip='b') if i % 2 == 0 else None; m.pop()
    m.cyl(0, .5, .06, .16, .1, tr, 'paint', 14, .03, rx=PI / 2); m.box(0, .42, .04, 1.5, .08, .08, tr, 'paint', .02, skip='b')
    m = k('panel_b')                                                # sconce
    m.slab([(-.16, .55), (.16, .55), (.2, 1.2), (0, 1.42), (-.2, 1.2)], 0, .07, tr, 'paint', .02); m.lathe([(.03, 0), (.16, .3), (.16, .3), (.13, .3), (0, .1)], g, 'paint', 10, 0, .8, .2, glow=LIT + .5); m.box(0, .8, .1, .05, .05, .2, tr, bev=.01)
    m = k('panel_c')                                                # crooked painting
    m.box(0, 1.0, .05, 1.16, .92, .08, tr, 'paint', .035, rz=-.05, skip='b'); m.box(0, 1.0, .095, .96, .72, .01, P.get('pic', '#4c6b6a'), 'paint', .002, rz=-.05, skip='b'); duck2d(m, .02, .95, .104, .27, '#efe3c0'); m.box(0, .56, .1, .34, .08, .02, tr, bev=.01, rz=-.05)
    m = k('doorframe')
    for s in (-1, 1): m.box(s * 1.93, 1.5, 0, .28, 3.0, .54, w2, 'paint', .03, .003, grain='y', skip='d'); m.box(s * 1.93, 1.55, .28, .1, 2.6, .04, tr, 'paint', .015, grain='y'); m.box(s * 1.93, 1.55, -.28, .1, 2.6, .04, tr, 'paint', .015, grain='y'); m.box(s * 1.93, .16, 0, .38, .32, .64, tr, 'paint', .03, skip='d')
    m.box(0, 3.08, 0, 4.5, .3, .6, w2, 'paint', .04, .003)
    for i in range(7): h = .95 - abs(i - 3) * .24; m.box((i - 3) * .3, 3.22 + h / 2, 0, .24, h, .5 - abs(i - 3) * .05, tr if i % 2 else ac, 'paint', .03)
    m.box(0, 2.96, .3, 3.6, .05, .03, g, bev=.01, glow=NEON + .5); m.box(0, 2.96, -.3, 3.6, .05, .03, g, bev=.01, glow=NEON + .5)
    m = k('leaf'); m.box(.97, 1.42, 0, 1.88, 2.74, .08, P.get('door', ac), 'paint', .02, .003)
    for y, h in ((.62, .84), (1.98, 1.36)): [m.box(.97 + s * .43, y, 0, .68, h, .115, col(P.get('door', ac), 1.15), 'paint', .035) for s in (-1, 1)]
    m.box(1.72, 1.2, 0, .05, .6, .3, tr, 'paint', .02); m.box(.97, .12, 0, 1.86, .2, .1, tr, 'plate', .01)
    for i in range(3): m.ring(.97, 1.98, .064, .2 + i * .1, .012, tr, seg=16, ts=4)
    m = k('window'); hole(m, w2, w2, tr, 'paint'); column_round(k, P['stone'], tr, 'terrazzo', P.get('colc', '#8d7f86'))
    m = k('beam'); m.box(0, -.18, 0, 2.02, .36, .46, w2, 'paint', .04, skip='lru'); m.box(0, -.37, 0, 2.02, .04, .3, tr, 'paint', .015, skip='lr')
    m = k('bracket'); [m.box(.1 + i * .16, -.1 - (4 - i) * .09, 0, .17, .2 + (4 - i) * .18, .22, tr if i % 2 else w2, 'paint', .02) for i in range(5)]
    m = k('rail'); chrome_rail(m, tr, w2); [m.ring(-.5 + i, .5, 0, .2, .02, ac, seg=12, ts=5) for i in range(2)]
    guard(k('guard'), tr, ac, 'paint')
    m = k('step'); m.box(0, -.05, 0, 2.0, .1, 1.0, w2, 'terrazzo', .03, .002); m.box(0, .004, 0, 1.3, .02, 1.02, ac, 'rug', .006)


def festive(k, P):
    a, b, tr, w, g = P['c1'], P['c2'], P['trim'], P['wood'], P.get('glow', '#ffcf6a')
    m = k('base')
    for i in range(8): h = 1.02 + (.1 if i % 2 else 0); m.box(-.875 + i * .25, h / 2, .03, .24, h, .05, a if i % 2 else b, 'paint', .015, .004, skip='b', grain='y'); m.box(-.875 + i * .25, h, .03, .17, .17, .05, a if i % 2 else b, 'paint', .015, rz=PI / 4)
    m.box(0, .09, .06, 2.0, .18, .09, w, 'beam', .02, skip='lrb'); m.box(0, .8, .065, 2.0, .09, .06, tr, 'paint', .015, skip='lrb')
    m = k('crown')                                                  # scalloped pelmet with bulbs
    m.box(0, -.08, .1, 2.0, .16, .22, tr, 'paint', .03, skip='lrb')
    for i in range(4): x = -.75 + i * .5; P2 = [(x - .25, -.14)] + [(x - .25 * math.cos(q * PI / 8), -.42 - .2 * math.sin(q * PI / 8)) for q in range(9)] + [(x + .25, -.14)]; m.slab(P2, .05, .11, a if i % 2 else b, 'canvas', .015); m.ball(x, -.63, .09, .035, tr)
    [m.ball(-.875 + i * .25, -.08, .23, .042, g, seg=6, rings=4, glow=POWER + (.3 if i % 2 else .5)) for i in range(8)]
    def pole(m, y0, h): n = max(1, round(h / .25)); m.lathe([(.075, y0 + i * h / n) for i in range(n + 1)], b, 'paint', 10, 0, 0, .09, cols=[a if i % 2 else b for i in range(n)], var=0)
    m = k('post_base'); m.lathe([(.17, 0), (.17, .1), (.12, .16), (.12, .22), (.075, .3)], tr, 'paint', 12, 0, 0, .1); pole(m, .3, .7)
    m = k('post_mid'); pole(m, 0, 1.0)
    m = k('post_cap'); pole(m, -1.0, .75); m.ball(0, -.15, .1, .13, tr, seg=12, rings=8); m.lathe([(.075, -.32), (.13, -.27), (.075, -.22)], tr, 'paint', 12, 0, 0, .09)
    m = k('panel_a'); st = 11                                                  # round poster of stripes
    m.cyl(0, 1.05, .04, .62, .06, tr, 'paint', 20, .02, rx=PI / 2)
    for i in range(12): q0, q1 = i * PI / 6, (i + 1) * PI / 6; m.face([(0, 1.05, .073), (math.sin(q1) * .56, 1.05 + math.cos(q1) * .56, .073), (math.sin(q0) * .56, 1.05 + math.cos(q0) * .56, .073)], col(a if i % 2 else b), 'paint')
    m.cyl(0, 1.05, .075, .26, .03, tr, 'paint', 16, .01, rx=PI / 2); duck2d(m, .02, 1.02, .096, .17, CREAM)
    m = k('panel_b')                                                # star with bulbs
    S = [(math.sin(i * PI / 5) * (.62 if i % 2 == 0 else .27), 1.05 + math.cos(i * PI / 5) * (.62 if i % 2 == 0 else .27)) for i in range(10)][::-1]; m.slab(S, .01, .08, tr, 'paint', .02); m.slab([((x) * .8, 1.05 + (y - 1.05) * .8) for x, y in S], .05, .1, a, 'paint', .015); [m.ball(x * .88, 1.05 + (y - 1.05) * .88, .1, .036, g, seg=6, rings=4, glow=POWER + .5) for x, y in S[::1]]
    m = k('panel_c')                                                # swag
    for s in (-1, 1): P2 = [(s * 1.0, 1.9)] + [(s * (1.0 - t / 6), 1.9 - .55 * math.sin(t / 6 * PI) - t * .02) for t in range(1, 7)] + [(0, 1.9)]; m.slab(P2 if s < 0 else P2[::-1], .02, .09, a, 'canvas', .02); m.lathe([(.02, 0), (.09, -.2), (.13, -.62), (.0, -.62)][::-1], b, 'canvas', 8, s * .98, 1.9, .06)
    m.ball(0, 1.86, .1, .08, tr)
    m = k('doorframe')
    for s in (-1, 1): m.push(s * 1.95, 0, -.09); m.lathe([(.24, 0), (.24, .14), (.16, .24), (.13, .34)], tr, 'paint', 12, 0, 0, .09); n = 10; m.lathe([(.13, .34 + i * .27) for i in range(n + 1)], a, 'paint', 12, 0, 0, .09, cols=[a if i % 2 else b for i in range(n)], var=0); m.ball(0, 3.2, .09, .2, tr, seg=12, rings=8); m.pop()
    m.slab([(-2.2, 2.96), (2.2, 2.96), (2.1, 3.4), (0, 3.95), (-2.1, 3.4)], -.12, .12, a, 'paint', .04, back=True); [m.ball(-2.0 + i * .4, 3.04, sz * .16, .05, g, seg=6, rings=4, glow=POWER + (.3 if i % 2 else .55)) for i in range(11) for sz in (-1, 1)]; duck2d(m, 0, 3.42, .125, .26, CREAM)
    m = k('leaf'); n = 6
    for i in range(n): m.box(.02 + (i + .5) * 1.9 / n, 1.42 + m.r.uniform(-.02, .02), 0, 1.9 / n - .012, 2.72, .07, a if i % 2 else b, 'paint', .015, .004, grain='y')
    for y in (.4, 1.42, 2.4): m.box(.97, y, .055, 1.86, .16, .05, tr, 'paint', .02); m.box(.97, y, -.055, 1.86, .16, .05, tr, 'paint', .02)
    m = k('window'); hole(m, b, w, tr, 'paint')
    m = k('col_base'); m.lathe([(1.0, 0), (1.0, .3), (.9, .38), (.9, 1.0)], tr, 'paint', 16, cols=[tr, tr, a]); m = k('col_mid'); m.lathe([(.9, 0), (.9, .5), (.9, 1.0)], a, 'paint', 16, cols=[b, a], var=0); m = k('col_cap'); m.lathe([(.9, -1.0), (.9, -.5), (1.0, -.4), (1.0, -.1), (.9, 0), (0, 0)], tr, 'paint', 16, cols=[b, tr, tr, tr, tr])
    m = k('beam'); m.cyl(0, -.12, 0, .07, 2.02, w, 'beam', 8, 0, rz=PI / 2, open=True, grain=True)
    m = k('bracket'); m.box(.4, -.4, 0, 1.1, .09, .09, tr, bev=.02, rz=.78); m = k('rail'); spindle_rail(m, a, w, tr); guard(k('guard'), a, tr, 'beam'); m = k('step'); m.box(0, -.05, 0, 2.0, .1, 1.0, w, 'planks', .02, .003); m.box(0, -.05, .5, 2.0, .1, .03, a, 'paint', .01)


def pool(k, P):
    a, b, tr, t, g = P['tile'], P['band'], P['trim'], P['paint'], P.get('glow', '#5ff3ff')
    m = k('base'); m.box(0, .1, .05, 2.0, .2, .1, b, 'pooltile', .03, skip='lrb'); m.box(0, .72, .012, 2.0, 1.1, .03, a, 'pooltile', .004, skip='lrbdu'); m.box(0, 1.3, .05, 2.0, .1, .1, t, 'paint', .035, skip='lrb'); P2 = [(-1 + i / 8, .98 + .06 * math.sin(i * PI / 2)) for i in range(17)]; m.tube([(x, y, .03) for x, y in P2], .025, tr, caps=False)
    m = k('crown'); m.box(0, -.1, .07, 2.0, .2, .14, t, 'paint', .05, skip='lrb'); m.box(0, -.25, .04, 2.0, .07, .08, g, bev=.02, glow=NEON + .45, skip='lrb')
    m = k('post_base'); m.box(0, .2, .07, .6, .4, .16, b, 'pooltile', .04, skip='bd'); m.box(0, .7, .05, .46, .6, .1, a, 'pooltile', .03, skip='bdu'); m = k('post_mid'); m.box(0, .5, .05, .46, 1.0, .1, a, 'pooltile', .03, skip='bdu'); m = k('post_cap'); m.box(0, -.7, .05, .46, .6, .1, a, 'pooltile', .03, skip='bdu'); m.box(0, -.3, .08, .6, .14, .16, tr, 'paint', .05, skip='b')
    m = k('panel_a'); m.cyl(0, 1.0, .05, .5, .1, tr, 'plate', 20, .03, rx=PI / 2); m.cyl(0, 1.0, .06, .4, .1, '#143f52', 'paint', 20, .01, rx=PI / 2, glow=POWER + .02); [m.bolt(math.sin(i * PI / 4) * .45, 1 + math.cos(i * PI / 4) * .45, .1, .03) for i in range(8)]; [m.cyl(x, y, .112, r, .01, '#9fe8f0', seg=8, bev=0, rx=PI / 2) for x, y, r in ((-.1, .9, .05), (.05, 1.1, .035), (.12, .85, .025))]
    m = k('panel_b'); lifebuoy(m, 0, 1.05, .1)
    m = k('panel_c')                                                # towel hooks with a towel
    m.box(0, 1.5, .03, 1.5, .12, .05, t, 'paint', .02, skip='b'); [m.tube([(x, 1.5, .05), (x, 1.46, .12), (x, 1.52, .14)], .015, tr) for x in (-.6, -.2, .2, .6)]; m.box(-.4, 1.08, .08, .5, .86, .05, '#e08a5a', 'canvas', .02, .015); duck2d(m, -.4, 1.05, .108, .15, CREAM); m.box(.4, 1.16, .07, .44, .7, .05, tr, 'canvas', .02, .015)
    m = k('doorframe')
    for s in (-1, 1): m.box(s * 1.93, 1.5, 0, .3, 3.0, .56, a, 'pooltile', .06, grain='y', skip='d')
    m.box(0, 3.12, 0, 4.3, .4, .58, b, 'pooltile', .08); m.box(0, 2.9, .3, 3.6, .05, .04, g, bev=.015, glow=NEON + .45); m.box(0, 2.9, -.3, 3.6, .05, .04, g, bev=.015, glow=NEON + .45); [m.ball(-1.5 + i * .75, 3.4 + .06 * (i % 2), 0, .16, t, seg=8, rings=6) for i in range(5)]
    m = k('leaf'); m.box(.97, 1.42, 0, 1.88, 2.74, .07, P['door'], 'paint', .03, .003); m.cyl(.97, 1.9, 0, .42, .12, tr, 'paint', 18, .03, rx=PI / 2); m.cyl(.97, 1.9, 0, .33, .13, '#1d4a5c', 'paint', 18, 0, rx=PI / 2); [m.box(.97, y, 0, 1.7, .08, .1, tr, 'paint', .03) for y in (.25, .5, .75)]; m.box(1.72, 1.2, 0, .06, .5, .26, tr, bev=.025)
    m = k('window'); hole(m, t, b, tr, 'paint'); column_round(k, P['stone'], b, 'pooltile', a); m = k('beam'); m.box(0, -.15, 0, 2.02, .3, .3, t, 'paint', .05, skip='lru')
    m = k('bracket'); m.box(.4, -.4, 0, 1.1, .1, .1, t, bev=.03, rz=.78); m = k('rail'); chrome_rail(m, P.get('rail', '#dfe6e2'), b); guard(k('guard'), P.get('rail', '#dfe6e2'), b, 'paint'); m = k('step'); m.box(0, -.06, 0, 2.0, .12, 1.0, a, 'pooltile', .03); m.box(0, .0, .44, 2.0, .02, .1, tr, 'paint', .008)


def lifebuoy(m, x, y, z, R=.42, a='#e8683c', b='#f0e6cf'):
    for i in range(8): m.ring(x, y, z, R, .115, a if i % 2 else b, 'paint', 4, 8, a0=i * PI / 4 + .39, a1=(i + 1) * PI / 4 + .39)
    m.tube([(x + math.cos(q) * (R + .14), y + math.sin(q) * (R + .14) - .04 * abs(math.sin(2 * q)), z + .06) for q in [i * PI / 8 for i in range(17)]], .014, '#d8c79a', seg=5, caps=False)


def gothic(k, P):
    s1, s2, tr, lay, w = P['stone'], P['stone2'], P['trim'], P.get('lay', 'ashlar'), P['wood']
    masonry(k, {**P, 'wl': lay, 'wall': s1})
    m = k('base'); x = -1.0
    for ww in (.7, .56, .74): m.box(x + ww / 2, .2, .06, ww - .02, .4, .13, col(s1, m.r.uniform(.88, 1.06)), lay, .04, .01, skip='bd'); x += ww
    m.box(0, .46, .05, 2.0, .12, .12, s2, lay, .05, .004, skip='lrb'); m.box(0, 1.2, .03, 2.0, .1, .08, s2, lay, .035, .004, skip='lrb')
    def shaft(m, y, h): m.lathe([(.1, 0), (.1, h)], s2, lay, 8, 0, y, .1); [m.lathe([(.055, 0), (.055, h)], s1, lay, 6, s * .13, y, .06) for s in (-1, 1)]
    m = k('post_base'); m.box(0, .17, .1, .56, .34, .24, s1, lay, .05, .008, skip='bd'); m.lathe([(.19, .34), (.19, .42), (.14, .5), (.1, .56), (.1, 1.0)], s2, lay, 8, 0, 0, .1)
    m = k('post_mid'); shaft(m, 0, 1.0); m.lathe([(.1, .45), (.13, .5), (.1, .55)], s2, lay, 8, 0, 0, .1)
    m = k('post_cap'); shaft(m, -1.0, .45); m.lathe([(.1, -.55), (.12, -.5), (.1, -.45), (.24, -.12), (.24, 0)], s2, lay, 8, 0, 0, .1); m.box(0, -.08, .12, .62, .16, .26, s1, lay, .04, skip='b')
    m = k('panel_a')                                                # pointed niche
    for s in (-1, 1):
        for i in range(4): m.box(s * .56, .16 + i * .3, .05, .2, .28, .13, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.06)), lay, .035, .006, skip='b')
        for i in range(4): q = (i + .5) / 4 * 1.05; m.box(s * (.56 - 1.12 * (1 - math.cos(q))), 1.3 + math.sin(q) * 1.12 * .82, .05, .2, .3, .14, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.06)), lay, .035, .006, rz=s * q * .9, skip='b')
    m.slab([(-.44, .06), (.44, .06), (.44, 1.3), (.24, 1.85), (0, 2.1), (-.24, 1.85), (-.44, 1.3)], 0, .015, '#3a3644', lay, .003); m.box(0, .1, .09, 1.0, .1, .24, s2, lay, .03, skip='b'); [m.lathe([(.045, 0), (.05, .02), (.04, .2 + .06 * i), (.02, .22 + .06 * i), (0, .22 + .06 * i)], CREAM, 'paint', 7, -.2 + i * .2, .15, .1) for i in range(3)]; [m.ball(-.2 + i * .2, .43 + .06 * i, .1, .028, '#ffc860', seg=6, rings=4, sy=1.8, glow=LIT + .6) for i in range(3)]
    m = k('panel_b')                                                # filing cabinet drawers for the departed
    for i in range(3):
        for j in range(3): x, y = -.52 + i * .52, .35 + j * .56; o = m.r.random() < .3; m.box(x, y, .03 + .05 * o, .49, .52, .08 + .1 * o, col(P.get('file', '#7c8a78'), m.r.uniform(.9, 1.1)), 'paint', .02, skip='b'); m.box(x, y + .1, .08 + .1 * o, .2, .1, .012, CREAM, bev=.004); m.box(x, y - .06, .09 + .1 * o, .2, .03, .04, BRASS, bev=.01)
    m = k('panel_c')                                                # plaque with a tie on it
    m.slab([(-.42, .4), (.42, .4), (.42, 1.3), (.2, 1.55), (-.2, 1.55), (-.42, 1.3)], 0, .09, s2, lay, .04); m.slab([(0, .55), (.13, .7), (.06, 1.2), (-.06, 1.2), (-.13, .7)], .08, .11, '#a5453f', 'paint', .01); m.slab([(-.06, 1.19), (.06, 1.19), (.09, 1.32), (-.09, 1.32)], .08, .125, '#a5453f', 'paint', .012); [m.box(0, .72 + i * .14, .112, .2 - i * .03, .025, .004, '#e6c25a', bev=0, rz=.5) for i in range(3)]
    m = k('leaf'); x = .02
    for i in range(5): m.box(x + .19, 1.42 + m.r.uniform(-.02, .02), 0, .365, 2.72, .1, col(w, m.r.uniform(.85, 1.1)), 'beam', .02, .006, grain='y'); x += .38
    for y in (.5, 1.42, 2.3): strap(m, .85, y, .065, 1.5); strap(m, .85, y, -.065, 1.5)
    m.ring(1.66, 1.2, .12, .12, .024, IRON2)
