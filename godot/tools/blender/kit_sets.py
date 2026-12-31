"""Big set pieces: one per room that needs a reason to look up, and the plumbing of The Overflow."""
from kit_common import *


def sets(k):
    m = k('gallows'); m.box(0, 2.6, 0, .42, 5.2, .42, WOOD2, 'beam', .05, .02, grain='y'); m.box(1.5, 5.0, 0, 3.7, .36, .38, WOOD2, 'beam', .05, .02); m.box(.75, 4.2, 0, .24, 1.9, .24, WOOD2, 'beam', .04, .01, rz=-.78, grain='y'); m.box(0, .3, 0, 1.3, .3, .5, WOOD2, 'beam', .04, .01); m.box(0, .3, 0, .5, .3, 1.3, WOOD2, 'beam', .04, .01)
    m.tube([(2.9, 4.85, 0), (2.9, 3.5, 0)], .035, '#cfb98a'); lifebuoy(m, 2.9, 3.0, 0, .38)       # it hangs a swimming aid these days

    # ---- The Overflow
    m = k('standpipe')                                              # a pillar of 2 m: a pipe that comes up and goes on for ever
    m.lathe([(1.15, 0), (1.2, .1), (1.2, .1), (1.2, .5), (1.2, .5), (.98, .62), (.98, 14)], '#7f9aa0', 'plate', 18, grain=True)
    for y in (4.2, 8.6, 12.6): m.lathe([(.98, y - .2), (1.18, y - .18), (1.18, y - .18), (1.18, y + .18), (1.18, y + .18), (.98, y + .2)], '#5f7a86', 'plate', 18); [m.bolt(math.sin(q) * 1.18, y, math.cos(q) * 1.18, .06, ry=q) for q in [i * PI / 4 for i in range(8)]]
    m.push(0, 1.7, .98); m.ring(0, 0, .22, .34, .05, RED, seg=16, ts=6); [m.box(0, 0, .22, .64, .05, .05, RED, bev=.01, rz=q) for q in (0, PI / 2)]; m.cyl(0, 0, .1, .08, .24, IRON, seg=8, rx=PI / 2); m.pop()
    m = k('elbow'); R = 3.2                                         # a pipe out of the wall, bending down, 3 m wide
    n = 9; pts = [(0, 0, -1.0)] + [(0, -R + math.cos(a) * R, math.sin(a) * R) for a in [i / (n - 1) * PI / 2 for i in range(n)]] + [(0, -R - 1.2, R)]
    m.tube(pts, 1.5, '#7f9aa0', 'plate', 18, caps=False); m.lathe([(1.5, -.25), (1.85, -.22), (1.85, -.22), (1.85, .22), (1.85, .22), (1.5, .25)], '#5f7a86', 'plate', 18, 0, -R - 1.1, R); m.lathe([(1.5, -.25), (1.85, -.22), (1.85, -.22), (1.85, .22), (1.85, .22), (1.5, .25)], '#5f7a86', 'plate', 18, 0, 0, -.3, rx=PI / 2)
    # Return the flange around the bore. The underside of the bend is in shadow.
    m.lathe([(1.23, 1.25), (1.32, .6), (1.32, 0), (1.53, 0)], '#314652', 'plate', 18, 0, -R - 1.35, R, cols=[None, None, '#657985'])
    m.lathe([(0, 2.6), (1.24, 1.24)], '#050c13', 'paint', 18, 0, -R - 1.35, R, glow=LIT)
    m = k('overflow_rim')                                          # cover the square ends of the arena walls
    m.lathe([(16.6, .1), (16.6, -.5), (17, -.8), (17.6, -.8), (18, -.48), (25, -.48)], IRON2, 'plate', 72, sq=.73, cols=[None, '#59818a', '#82a3ab', None, '#374459'])
    m.lathe([(16.62, -.54), (16.73, -.63)], '#6ce0e3', 'paint', 72, sq=.73, glow=LIT + .12)
    m = k('grate'); m.ring(0, 0, 0, 1.7, .16, '#5f7a86', 'plate', 24, 8); [m.cyl(x, 0, 0, .07, 2 * math.sqrt(max(.01, 1.62 ** 2 - x * x)), '#4d626e', 'plate', 8, 0) for x in [-1.2 + i * .4 for i in range(7)]]; m.lathe([(1.6, 0), (0, .01)], '#0a151b', 'paint', 20, 0, 0, -.2, rx=PI / 2)
    m = k('plug'); m.lathe([(0, -.5), (1.9, -.5), (2.1, .1), (2.4, .2), (2.4, .2), (2.4, .5), (2.4, .5), (2.2, .62), (.5, .7), (.5, .7), (.4, 1.0), (0, 1.05)], '#3a3f4c', 'paint', 24); m.ring(0, 1.25, 0, .4, .09, '#c9ced2', seg=16, ts=8)       # the bath plug, thrown aside
    # Tilted chain meets a wall-mounted eye and its backing plate.
    m.push(0, 9.38, 0, rx=.768)
    m.box(0, 0, -.11, 1.8, 1.45, .42, '#708792', 'plate', .08)
    m.ring(0, -.12, .19, .4, .095, GOLD, seg=14, ry=PI / 2)
    for x in (-.65, .65):
        for y in (-.5, .5): m.bolt(x, y, .1, .085)
    m.pop()
    for i in range(17):
        m.ring(0, 1.85 + i * .48, 0, .31, .07, '#c9ced2', seg=12, ts=6, ry=((i + 1) % 2) * PI / 2)
    m = k('bigduck'); m.ball(0, 1.3, 0, 1.7, '#f2c230', seg=18, rings=11, sy=.78, sz=1.25); m.ball(0, 3.1, 1.1, 1.05, '#f2c230', seg=16, rings=10); m.ball(0, 2.95, 2.2, .5, '#e8843a', seg=12, rings=6, sy=.42, sx=1.2); m.lathe([(.5, 0), (.2, .7), (0, .9)], '#f2c230', 'paint', 10, 0, 1.7, -1.9, rx=-.9)
    [(m.ball(s * .55, 3.35, 1.95, .22, '#f4efe0', seg=9, rings=6), m.ball(s * .55, 3.35, 2.12, .1, '#20202a', seg=7, rings=5), m.box(s * .5, 3.66, 2.05, .5, .12, .12, '#5a3a20', bev=.03, rz=s * .35), m.ball(s * 1.6, 1.6, -.2, .8, '#e0ad28', seg=10, rings=7, sx=.35, sy=.7, sz=1.3)) for s in (-1, 1)]
    # ---- one reason to look up per room
    m = k('carousel')
    m.lathe([(4.5, -.02), (4.5, .18), (4.44, .24), (0, .24)], '#ab7953', 'planks', 64, cols=['#b23848', GOLD, None])
    m.lathe([(4.38, .247), (4.27, .247)], GOLD, seg=64)
    m.cyl(0, 2.32, 0, .55, 4.32, '#f0e4c8', 'stripes', 24, .02)
    for y in (.34, 3.98, 4.16):
        m.cyl(0, y, 0, .6, .14, GOLD, seg=24)
    m.lathe([(0, 4.44), (4.64, 4.18), (4.78, 4.28), (4.72, 4.7)], '#c0484a', 'canvas', 24, cols=['#f0e4c8', GOLD, None], smooth=False)
    for i in range(24):
        q = i * PI / 12
        m.lathe([(4.72, 4.7), (.65, 5.92), (0, 6.55)], ['#f0e4c8', '#c0484a'][i % 2], 'canvas', 1, a0=q, a1=(i + 1) * PI / 12, smooth=False)
        light = '#8af0e0' if i % 2 else '#ffd27a'
        m.ball(math.sin(q) * 4.78, 4.45, math.cos(q) * 4.78, .1, light, seg=8, rings=5, glow=POWER + .6)
        m.ball(math.sin(q) * 4.48, .11, math.cos(q) * 4.48, .064, light, seg=8, rings=5, glow=POWER + .4)
    m.ball(0, 6.66, 0, .24, GOLD)
    for i in range(6):
        q = i * PI / 3
        m.push(math.sin(q) * 3.75, 0, math.cos(q) * 3.75, 0, q + PI / 2)
        y = .92 + .15 * math.sin(i * 2.1)
        m.cyl(0, 2.25, 0, .035, 4.12, GOLD, seg=8)
        m.cyl(0, .28, 0, .14, .1, GOLD, seg=12)
        m.ball(0, y, 0, .36, '#f2c230', seg=14, rings=8, sy=.75, sz=1.5)
        m.ball(0, y + .42, .37, .24, '#f2c230', seg=14, rings=8)
        m.ball(0, y + .38, .62, .14, '#e8843a', seg=9, rings=5, sy=.45, sx=1.2)
        for side in (-1, 1):
            m.ball(side * .155, y + .49, .535, .042, '#271c31', seg=8, rings=5)
            m.ball(side * .33, y, -.08, .15, '#eda622', seg=9, rings=6, sx=.42, sz=1.65)
        m.box(0, y + .24, -.06, .42, .11, .4, ['#b8443f', '#3f8f8a', '#6d4a9a'][i % 3], bev=.04)
        m.pop()
    m = k('bigwheel'); R = 6.5                                       # seen over the wall
    for s in (-.5, .5): m.ring(0, 0, s, R, .1, '#5f7ec0', 'plate', 32, 6); m.ring(0, 0, s, R * .55, .07, '#5f7ec0', 'plate', 24, 5); [m.tube([(0, 0, s), (math.cos(q) * R, math.sin(q) * R, s)], .05, '#c04a62', seg=5) for q in [i * PI / 5 for i in range(10)]]; m.tube([(-4.225, -8, s * 1.8), (0, .2, s * 1.4), (4.225, -8, s * 1.8)], .2, '#c04a62', 'plate', 8)
    for i in range(10): q = i * PI / 5 + .2; x, y = math.cos(q) * R, math.sin(q) * R; c = ['#d8b13c', '#3fa89a', '#c04a62', '#7a5ac0', '#e0843a'][i % 5]; m.tube([(x, y, -.5), (x, y, .5)], .05, GOLD, seg=5); m.box(x, y - .85, 0, 1.0, .5, .8, c, bev=.12); m.lathe([(.7, -.2), (.1, .1), (0, .12)], c, 'canvas', 8, x, y - .1, 0); [m.cyl(x + a * .42, y - .4, 0, .025, .7, GOLD, seg=5) for a in (-1, 1)]; m.ball(x * 1.03, y * 1.03, .5, .13, '#ffd27a' if i % 2 else '#ff9ab0', seg=7, rings=5, glow=POWER + .7); m.ball(math.cos(q + .314) * R, math.sin(q + .314) * R, .5, .11, '#8af0e0', seg=7, rings=5, glow=POWER + .7)
    m.cyl(0, 0, 0, .6, 1.6, GOLD, 'plate', 14, .05, rx=PI / 2)
    m = k('towerclock'); m.box(0, 5, 0, 4.6, 14, 4.6, '#a59caa', 'ashlar', .1); m.box(0, 9.6, 0, 5.2, .5, 5.2, '#8a82a0', 'ashlar', .1); m.box(0, 12.0, 0, 5.4, .5, 5.4, '#8a82a0', 'ashlar', .1); m.lathe([(3.9, 12.2), (.3, 17.5), (0, 18.4)], '#7f74a0', 'shingle', 4, ry=PI / 4, smooth=False)
    for i in range(4): m.push(0, 7.0, 0, 0, i * PI / 2); m.cyl(0, 0, 2.34, 1.9, .16, GOLD, 'paint', 28, .05, rx=PI / 2); m.cyl(0, 0, 2.44, 1.65, .06, '#ffe6ae', 'paint', 28, .0, rx=PI / 2, glow=LIT + .15); [m.box(math.sin(a) * 1.4, math.cos(a) * 1.4, 2.5, .1, .3, .04, '#3a3242', bev=.01, rz=-a) for a in [j * PI / 6 for j in range(12)]]; m.box(.28, .5, 2.52, .13, 1.2, .05, '#3a3242', bev=.02, rz=-.5); m.box(-.5, .25, 2.54, .09, 1.4, .05, '#3a3242', bev=.02, rz=1.1); m.pop()
    m = k('coil')                                                   # shock therapy
    m.lathe([(1.0, 0), (1.0, .3), (1.0, .3), (.7, .5), (.4, .6), (.4, 3.0)], '#a3aa9a', 'plate', 16); [m.ring(0, .8 + i * .2, 0, .44, .06, '#c8793a', seg=18, ts=5, rx=PI / 2) for i in range(11)]; m.ring(0, 3.3, 0, .8, .3, '#c9d2d0', 'plate', 22, 10, rx=PI / 2); m.ball(0, 3.75, 0, .35, '#9ff3d0', seg=12, rings=8, glow=POWER + .5)
    m = k('soup'); m.lathe([(0, 0), (.9, 0), (1.5, .3), (1.7, 1.2), (1.6, 2.0), (1.75, 2.1), (1.75, 2.25), (1.5, 2.25), (1.5, 1.95), (0, 1.95)], '#4d5a5c', 'plate', 20, cols=[None] * 8 + ['#8fc040']); [m.ball(math.sin(i * 2.4) * .9, 1.98, math.cos(i * 2.4) * .9, .1 + .05 * (i % 3), '#a9d850', seg=8, rings=5, sy=.6, glow=LIT + .12) for i in range(7)]; m.tube([(.5, 2.0, .3), (1.5, 3.6, .9)], .06, WOOD, 'beam', 6)
    m = k('washline'); m.tube([(-3 + i * .5, -.5 * (1 - ((i - 6) / 6) ** 2), 0) for i in range(13)], .014, CREAM, seg=4)
    for i, (c, w, h) in enumerate((('#dfe6e2', .7, .9), ('#5f8fc0', .4, .5), ('#c5463c', .5, .7), ('#e8d9b0', .8, .6), ('#6d4a9a', .35, .55), ('#dfe6e2', .55, .8))): x = -2.4 + i * .95; y = -.5 * (1 - (x / 3) ** 2); m.slab([(x - w / 2, y - h), (x - w * .1, y - h * 1.05), (x + w / 2, y - h * .96), (x + w / 2, y), (x - w / 2, y)], -.012, .012, c, 'canvas', .006, back=True); [m.box(x + s * w * .4, y, 0, .03, .1, .04, WOOD, bev=.005) for s in (-1, 1)]
    m = k('fishhang'); m.ball(0, 0, 0, .9, '#e0879c', seg=14, rings=9, sy=.8, sx=.5, sz=1.5); m.ball(0, -.12, .2, .82, '#e6dcc2', seg=14, rings=9, sy=.7, sx=.5, sz=1.4); m.push(0, 0, -1.12, 0, PI / 2); m.slab([(.0, -.15), (.9, -.7), (.65, 0), (.9, .75), (0, .15)], -.05, .05, '#e0a24e', 'paint', .02, back=True); m.pop()
    [(m.ball(s * .36, .2, .85, .2, '#f4efe0', seg=9, rings=6), m.ball(s * .47, .2, .93, .1, '#20202a', seg=7, rings=5)) for s in (-1, 1)]; m.ball(0, -.15, 1.3, .16, '#b8443f', seg=9, rings=6, sy=.6); m.tube([(0, .7, 0), (0, 3, 0)], .02, IRON2, seg=4)
    m = k('dice')
    for x, z, y, c in ((0, 0, 1.0, '#b8443f'), (.9, .7, 3.0, '#efe3cf')):
        m.push(x * .4, y - .1, z * .3, 0, x + .3); m.box(0, 0, 0, 1.9, 1.9, 1.9, c, bev=.2); [m.cyl(a * .5, b * .5, .96, .17, .03, '#efe3cf' if x == 0 else '#2b2a36', seg=10, bev=0, rx=PI / 2) for a, b in ((-1, -1), (1, 1), (0, 0), (-1, 1), (1, -1))]; [m.cyl(.96, a * .5, b * .5, .17, .03, '#efe3cf' if x == 0 else '#2b2a36', seg=10, bev=0, rz=PI / 2) for a, b in ((-1, -1), (1, 1), (0, 0))]; [m.cyl(-.96, a * .5, b * .5, .17, .03, '#efe3cf' if x == 0 else '#2b2a36', seg=10, bev=0, rz=PI / 2) for a, b in ((-1, -1), (1, 1))]; m.pop()
    m = k('hood'); m.box(0, 0, 0, 3.6, .5, 2.4, '#b9c2be', 'plate', .05); m.box(0, .8, 0, 3.4, 1.1, 2.2, '#a5afaa', 'plate', .04, taper=.35, taperz=.4); m.box(0, 2.6, 0, 1.0, 2.6, .8, '#a5afaa', 'plate', .03); [m.cyl(-1.4 + i * .4, -.35, 1.1, .012, .3, IRON2, seg=5, bev=0) for i in range(8)]; [m.lathe([(0, 0), (.12, 0), (.14, .12), (.14, .12), (0, .12)], IRON, 'plate', 10, -1.4 + i * .8, -.62, 1.1) for i in range(4)]
    m = k('quay')                                                   # 2 m of harbour edge, seen from the land
    m.box(0, .22, -.3, 2.0, .5, .5, '#949ea6', 'ashlar', .05, .012); m.cyl(0, .72, -.3, .16, .5, IRON, 'plate', 12, .04); m.lathe([(.16, .9), (.26, .95), (.24, 1.08), (0, 1.1)], IRON, 'plate', 12, 0, 0, -.3)
    for hand in (-1, 1):
        m.tube([(hand * (1 - .88 * t), .61 + .23 * t * t, -.3) for t in [i / 8 for i in range(9)]], .035, '#cfb98a', seg=6, caps=False)
    m = k('tie')
    m.cyl(0, .5, 0, .075, 1, IRON, 'plate', 10, .012)
    m.cyl(0, .97, 0, .09, .06, GOLD, 'plate', 10, .01)
    m = k('timber')
    m.box(0, .5, 0, .22, 1, .22, WOOD2, 'beam', .015, grain='y')
    m = k('boathouse')
    # The repair opening is 2 m wide and 2.5 m tall. Extend the sides into the sea.
    for a in (-1, 1):
        for i in range(10):
            m.box(a * 1.08, -.845 + .41 * i, -.5, .15, .41, 1, '#84989e', 'ashlar', .015)
        m.box(a * 1.11, 1, -.03, .2, 4.14, .07, CREAM, 'paint', .012)
    m.box(0, 1, -1.02, 2.3, 4.1, .05, '#759694', 'dockwood', .012)
    m.box(0, 3.09, -.5, 2.55, .17, 1.19, '#685a57', 'shingle', .012)
    m.box(0, 3.0, .015, 2.44, .14, .075, CREAM, 'paint', .012)
    m.box(0, -.55, -.01, 2.25, 1.08, .06, '#758283', 'ashlar', .012)
    m = k('ship')                                                   # far out at sea
    for i in range(5): m.box(0, .3 + i * .5, 0, 7 + i * 1.1, .52, 2.4 + i * .35, ['#3a4258', '#3a4258', '#b8443f', '#3a4258', '#8f8078'][i], 'planks', .06, .03)
    for x, h in ((-3, 7), (0.4, 9), (3.6, 6)): m.cyl(x, 2.6 + h / 2, 0, .12, h, WOOD2, 'beam', 6); m.slab([(x - 1.5, 3.4), (x + 1.5, 3.4), (x + 1.1, 2 + h), (x - 1.1, 2 + h)], .15, .25, '#a99f98', 'canvas', .02, back=True); m.ball(x, 2.9 + h, 0, .16, '#ffbf5e', seg=6, rings=4, glow=LIT + .6)
    [m.box(-3 + i * 1.5, 1.75, 1.72, .5, .4, .06, '#ffbf5e', bev=0, glow=LIT + .3) for i in range(5)]

    # ---- more Overflow: hangs on the walls or high up, never stands in the arena
    m = k('bigvalve'); m.lathe([(1.0, 0), (1.05, .1), (1.05, .5), (.8, .6), (.8, 1.0), (0, 1.0)], '#5f7a86', 'plate', 18, rx=PI / 2); [m.bolt(math.sin(q) * .9, math.cos(q) * .9, .5, .08) for q in [i * PI / 4 for i in range(8)]]
    m.ring(0, 0, 1.5, 1.5, .15, '#c8683a', seg=26, ts=8); [m.box(0, 0, 1.45, 2.9, .16, .14, '#c8683a', bev=.04, rz=q) for q in (.3, .3 + PI / 3, .3 + 2 * PI / 3)]; m.cyl(0, 0, 1.2, .2, .9, IRON, 'plate', 12, .04, rx=PI / 2)
    m = k('drip')                                                   # water running out of a pipe mouth, 9 m down the wall
    for i, x in enumerate((-.7, -.3, .1, .45, .8)):
        m.lathe([(.2, -9.1), (.11, -8.8), (.09 + .02 * (i % 3), -4), (.16, 0)], '#6fd0d0', 'paint', 7, x, 0, .1 * (i % 2))
    # Low foam on the grate, well below ankle height.
    m.cyl(0, -9, 0, 1.24, .028, '#182e37', 'plate', 32)
    m.lathe([(1.25, -8.99), (1.18, -8.97), (1.12, -8.98)], '#a0b5b4', 'plate', 32)
    for i in range(-5, 6):
        m.box(i * .2, -8.982, 0, .064, .014, 2 * math.sqrt(1.27 - .04 * i * i), '#698c91', 'plate', .005)
    for i in range(24):
        a = i * 2.4
        m.ball(math.cos(a) * .88, -8.976, math.sin(a) * (.22 + .09 * (i % 4)), .11 + .035 * (i % 4), '#a1efea', seg=7, rings=4, sy=.36, lump=.12, glow=LIT + .1)
    m = k('duckpile'); [(m.push(x, y, z, a, b, 0, s), m.ball(0, .13, 0, .16, '#f2c230', seg=9, rings=6, sy=.75, sz=1.25), m.ball(0, .3, .1, .1, '#f2c230', seg=9, rings=6), m.ball(0, .29, .21, .05, '#e8843a', seg=7, rings=4, sy=.5), m.pop()) for x, y, z, a, b, s in ((0, 0, 0, 0, .3, 3), (1.1, -.05, .2, .5, 2, 2.4), (-1.0, 0, .1, 0, -1.2, 2.6), (.4, .9, -.1, -.4, .9, 2.2))]
    m = k('pipewall')                                               # 6 m of plumbing for a bare wall, 0.7 m deep, from 3.2 m up
    for i, (x, r, c) in enumerate(((-2.3, .34, '#7f9aa0'), (-1.3, .22, '#b0764a'), (-.4, .42, '#6f8a94'), (.9, .26, '#8a7fa0'), (2.0, .36, '#7f9aa0'))):
        m.cyl(x, 6.4, .3, r, 13.6, c, 'plate', 12, 0, grain=True); [m.lathe([(r, -.12), (r + .1, -.1), (r + .1, -.1), (r + .1, .1), (r + .1, .1), (r, .12)], IRON2, 'plate', 12, x, y + i * .5, .3) for y in (.4, 4.2, 8.2)]
    for y in (-.4, 13.2):
        m.box(0, y, .28, 5.8, .46, 1.22, IRON2, 'plate', .08)
        for x in (-2.45, -1.2, 0, 1.2, 2.45): m.bolt(x, y, .9, .1)
    m.tube([(-3, 2.4, .5), (-1.8, 2.4, .62), (.2, 2.4, .85), (2.2, 2.4, .72), (3, 2.4, .5)], .2, '#b0764a', 'plate', 10); m.tube([(-3, 7.6, .5), (0, 7.6, .9), (3, 7.6, .5)], .26, '#6f8a94', 'plate', 10); m.push(.9, 4.6, .55); m.ring(0, 0, .25, .42, .06, '#c8683a', seg=16, ts=6); [m.box(0, 0, .25, .8, .06, .06, '#c8683a', bev=.015, rz=q) for q in (0, PI / 2)]; m.cyl(0, 0, .1, .07, .3, IRON, seg=8, rx=PI / 2); m.pop()
    m.cyl(-.4, 6.0, .72, .36, .16, GOLD, seg=18, rx=PI / 2); m.cyl(-.4, 6.0, .81, .3, .03, CREAM, seg=18, bev=0, rx=PI / 2); m.box(-.32, 6.08, .84, .04, .26, .02, '#b8443f', bev=0, rz=-.8)
    m = k('banner')                                                 # tall cloth for tall walls: duck or plunger
    for v in (0,): m.slab([(-.8, -3.4), (0, -2.9), (.8, -3.4), (.8, 0), (-.8, 0)], .02, .05, '#7a5a9a', 'canvas', .02, grain='y'); m.slab([(-.68, -3.1), (0, -2.68), (.68, -3.1), (.68, -.12), (-.68, -.12)], .05, .06, '#8f72ae', 'canvas', .01, grain='y'); duck2d(m, 0, -1.5, .07, .5, '#e0c070'); m.cyl(0, .02, .06, .05, 1.9, GOLD, seg=8, rz=PI / 2); [m.ball(s * .97, .02, .06, .08, GOLD, seg=8, rings=5) for s in (-1, 1)]
    m = k('banner2'); m.slab([(-.8, -3.4), (0, -2.9), (.8, -3.4), (.8, 0), (-.8, 0)], .02, .05, '#a04a58', 'canvas', .02, grain='y'); m.slab([(-.68, -3.1), (0, -2.68), (.68, -3.1), (.68, -.12), (-.68, -.12)], .05, .06, '#b8646c', 'canvas', .01, grain='y'); m.slab([(-.36, -2.2), (.36, -2.2), (.28, -1.8), (.08, -1.62), (-.08, -1.62), (-.28, -1.8)], .06, .08, CREAM, 'paint', .01); m.box(0, -1.05, .07, .1, 1.15, .02, CREAM, bev=.005); m.cyl(0, .02, .06, .05, 1.9, GOLD, seg=8, rz=PI / 2); [m.ball(s * .97, .02, .06, .08, GOLD, seg=8, rings=5) for s in (-1, 1)]
