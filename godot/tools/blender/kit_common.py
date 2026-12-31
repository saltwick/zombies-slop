"""Things every theme shares: window boards, lamps, the blocky furniture of the maps, small clutter, roofs and facades, big set pieces."""
from kit_styles2 import *

WOOD, WOOD2, RED, TEAL, GOLD = '#8f8078', '#6d5c58', '#b8443f', '#3f8f8a', '#d3a24e'
BOOKS = ['#a34a48', '#3f7a6e', '#c99a52', '#6d4a6e', '#4a6a92', '#a8683f', '#d9c7a0']


def boards(k):
    for i in range(6):                                              # centre of each board is its origin, the builder knows the heights
        m = k(f'board{i}'); r = m.r; w = 2.16 + r.uniform(-.06, .1); h = .3 + r.uniform(-.03, .04); e = [r.uniform(-.05, .05) for _ in range(6)]; n = r.uniform(.05, .09)
        P = [(-w / 2 + e[0], -h / 2), (w / 2 + e[1], -h / 2 + e[2] * .4), (w / 2 + e[3] - .02, 0), (w / 2 + e[4], h / 2 + e[5] * .4), (-w / 2 + e[2], h / 2), (-w / 2 - .03 + e[1], h * .12)]
        m.slab(P, -.028, .028, col(WOOD, r.uniform(.85, 1.15)), 'dockwood' if i % 3 == 1 else 'beam', .014, back=True); [m.nail(s * (w / 2 - n - .04), y, .028, .022) for s in (-1, 1) for y in (-.06, .07)]
        if i % 2: m.box(r.uniform(-.4, .4), 0, .04, .07, .36, .03, WOOD2, 'beam', .01, .004, rz=.3)


def lamps(k):
    m = k('lamp_lantern'); g = '#ffbf5e'                            # origin = the light. Chain comes from the builder.
    m.lathe([(.0, -.3), (.05, -.27), (.05, -.27), (.19, -.24), (.21, -.2), (.21, -.16), (.13, -.16)], IRON, 'paint', 8, smooth=False); m.lathe([(.12, -.16), (.155, -.06), (.155, .06), (.11, .16)], g, 'paint', 10, glow=LIT + .75); m.lathe([(.12, .16), (.23, .16), (.23, .2), (.09, .32), (.05, .4), (0, .4)], IRON, 'paint', 8, smooth=False)
    [m.tube([(math.sin(q) * .17, -.17, math.cos(q) * .17), (math.sin(q) * .195, 0, math.cos(q) * .195), (math.sin(q) * .17, .17, math.cos(q) * .17)], .013, IRON2, seg=5) for q in [i * PI / 2 + .4 for i in range(4)]]; m.ring(0, .44, 0, .05, .013, IRON2, seg=10, ts=5)
    m = k('lamp_dome'); m.lathe([(0, .0), (.12, .02), (.12, .02), (.1, .1), (0, .1)], '#ffe0a0', 'paint', 10, glow=LIT + .8); m.lathe([(.36, .0), (.34, .02), (.2, .16), (.1, .22), (.07, .36), (0, .36)], '#4f7f7a', 'paint', 16); m.lathe([(.0, .15), (.18, .13), (.36, .0)][::-1], '#e8e2cf', 'paint', 16, shade=.8) if 0 else m.lathe([(.36, .0), (.19, .14), (.0, .17)], '#e8e2cf', 'paint', 16)
    m = k('lamp_tube'); m.box(0, .08, 0, 1.6, .1, .28, '#c9cfcb', 'paint', .02); [m.cyl(0, .0, z, .03, 1.44, '#dffcf4', 'paint', 8, .005, rz=PI / 2, glow=LIT + .8) for z in (-.07, .07)]; [m.box(s * .75, .02, 0, .06, .1, .24, IRON2, bev=.01) for s in (-1, 1)]
    m = k('lamp_cage'); m.lathe([(0, -.16), (.08, -.13), (.11, 0), (.09, .1)], '#ffd68a', 'paint', 10, glow=LIT + .8); m.lathe([(.12, .1), (.16, .1), (.16, .16), (.1, .26), (0, .26)], '#5d6670', 'plate', 10); [m.tube([(0, -.2, 0), (math.sin(q) * .12, -.14, math.cos(q) * .12), (math.sin(q) * .145, 0, math.cos(q) * .145), (math.sin(q) * .13, .12, math.cos(q) * .13)], .009, IRON2, seg=4) for q in [i * PI / 3 for i in range(6)]]; m.ring(0, 0, 0, .145, .009, IRON2, rx=PI / 2, seg=12, ts=4)
    m = k('lamp_globe'); m.ball(0, 0, 0, .19, '#fff0cf', seg=14, rings=9, glow=LIT + .75); m.lathe([(.1, .15), (.12, .15), (.12, .2), (.05, .26), (0, .26)], GOLD, 'paint', 12); m.lathe([(0, -.24), (.05, -.2), (.08, -.17)], GOLD, 'paint', 10)
    m = k('lamp_chandelier'); m.lathe([(0, -.36), (.06, -.3), (.03, -.22), (.09, -.12), (.05, .0), (.05, .3), (.1, .36), (0, .4)], GOLD, 'paint', 10)
    for i in range(6): q = i * PI / 3; sx, cx = math.sin(q), math.cos(q); m.tube([(sx * .05, -.1, cx * .05), (sx * .3, -.2, cx * .3), (sx * .52, -.1, cx * .52), (sx * .54, .02, cx * .54)], .02, GOLD, seg=5); m.lathe([(.07, 0), (.07, .02), (.03, .03)], GOLD, 'paint', 8, sx * .54, .02, cx * .54); m.cyl(sx * .54, .11, cx * .54, .026, .14, CREAM, seg=6, bev=0); m.ball(sx * .54, .22, cx * .54, .03, '#ffd27a', seg=6, rings=4, sy=1.7, glow=LIT + .9); m.ball(sx * .3, -.28, cx * .3, .035, '#bfe6ee', seg=6, rings=4, sy=1.5)
    m = k('lamp_wall'); m.box(0, -.02, .02, .16, .34, .04, IRON, 'plate', .012); m.tube([(0, .06, .03), (0, .16, .12), (0, .14, .22)], .018, IRON2, seg=5); m.lathe([(.06, -.12), (.1, .0), (.07, .1)], '#ffbf5e', 'paint', 8, 0, 0, .22, glow=LIT + .75); m.lathe([(.12, .1), (.03, .18), (0, .18)], IRON, 'paint', 8, 0, 0, .22, smooth=False); m.lathe([(0, -.16), (.08, -.13), (.08, -.12)], IRON, 'paint', 8, 0, 0, .22, smooth=False)
    m = k('lamp_neon'); [m.ring(0, 0, 0, r, .028, c, seg=22, ts=6, rx=PI / 2, glow=NEON + .7) for r, c in ((.5, '#ffffff'), (.36, '#ffffff'))]; m.cyl(0, .1, 0, .56, .06, '#3a3550', 'paint', 20, .02)
    m = k('rod'); m.cyl(0, .5, 0, .014, 1.0, IRON2, seg=5, bev=0, open=True)
    m = k('chain'); [m.ring(0, .07 + i * .125, 0, .04, .011, IRON2, seg=6, ts=3, ry=(i % 2) * PI / 2) for i in range(8)]                     # 1 m, repeat


def laundry_fire(m):
    """A vented hamper with striped towels, charred at the centre."""
    frame, edge = '#326575', '#afd9cf'
    m.box(0, .06, 0, 1.08, .1, .72, frame, 'paint', .03)
    for y in (.14, .34, .55):
        for sign in (-1, 1):
            m.box(0, y, sign * .36, 1.12, .055, .055, frame, 'paint', .015)
            m.box(sign * .54, y, 0, .055, .055, .72, frame, 'paint', .015)
    for sign in (-1, 1):
        for i in range(-6, 7):
            m.box(i * .09, .31, sign * .36, .033, .5, .035, frame, 'paint', .007)
        for i in range(-3, 4):
            m.box(sign * .54, .31, i * .09, .035, .5, .033, frame, 'paint', .007)
        m.box(0, .59, sign * .36, 1.17, .065, .08, edge, 'paint', .024)
        m.box(sign * .54, .59, 0, .08, .065, .72, edge, 'paint', .024)
        m.tube([(sign * .54, .59, -.17), (sign * .54, .75, -.13), (sign * .54, .75, .13), (sign * .54, .59, .17)], .022, IRON, seg=6)
    for i, tint in enumerate(('#48363a', '#7b999c', CREAM, '#ca624a', '#5bb8b5', CREAM)):
        m.push(.05 * math.sin(i * 3), .16 + i * .125, .045 * math.cos(i * 3), 0, .14 * math.sin(i * 4))
        m.box(0, 0, 0, .87, .14, .6, tint, 'canvas', .062, .014)
        for x in (-.32, .32):
            m.box(x, 0, 0, .05, .15, .61, '#28536b', 'canvas', .015)
        m.pop()
    for i in range(10):
        x, z = m.r.uniform(-.29, .29), m.r.uniform(-.21, .21)
        m.ball(x, .86, z, .125, '#392b2b', seg=7, rings=5, sy=.55, lump=.17)
        m.ball(x, .91, z, .048, '#ff782c', seg=6, rings=4, sy=.45, glow=LIT + .85)


def cookers(m):
    """Each side of a 2 m island has a range and a prep cabinet, fronts facing the aisle."""
    steel, trim, black = '#b4c3c2', '#778788', '#252931'
    m.box(0, .06, 0, 1.88, .12, 1.8, black, 'plate', .015)
    for facing in (0, PI):
        m.push(ry=facing)
        # Butcher block, drawers and a recessed plinth.
        m.box(.51, .49, .49, .96, .79, .96, trim, 'plate', .012)
        for j in range(3):
            y = .23 + j * .26
            m.box(.51, y, .972, .94, .246, .04, '#638985', 'paint', .012)
            m.box(.51, y + .052, 1, .34, .025, .046, steel, 'plate', .008)
        m.box(.51, .915, .492, .969, .07, .99, '#bb8754', 'planks', .012)
        m.push(-.485, 0, 0)
        m.box(0, .49, .472, 1.01, .81, .94, steel, 'plate', .02)
        m.box(0, .895, .5, 1.016, .047, .99, trim, 'plate', .009)
        m.box(0, .945, .026, 1.01, .095, .047, steel, 'plate', .008)
        # Oven seal, smoked glass, reflected stripe, rack and two hot elements inside.
        m.box(0, .428, .945, .948, .569, .065, black, 'paint', .027)
        m.box(0, .416, .98, .82, .396, .009, '#492e30', 'paint', .004)
        m.box(0, .45, .986, .77, .307, .006, '#20232c', 'paint', 0)
        for y in (.264, .548):
            m.box(0, y, .992, .694, .019, .005, '#ef6526', glow=LIT + .34, bev=0)
        for y in (.33, .414):
            m.box(0, y, .993, .75, .009, .005, '#b67856', bev=0)
        for x in (-.35, .35):
            m.box(x, .65, .998, .055, .042, .073, trim, bev=.006)
        m.cyl(0, .65, 1.033, .021, .82, steel, 'plate', 8, .005, rz=PI / 2)
        m.box(0, .803, .951, .954, .133, .046, '#404450', bev=.008)
        for x in (-.36, -.21, 0, .21, .36):
            m.cyl(x, .8, .981, .049, .023, steel, seg=10, bev=.004, rx=PI / 2)
            m.cyl(x, .8, 1.003, .041, .043, RED, seg=10, bev=.005, rx=PI / 2)
            m.box(x, .822, 1.026, .008, .026, .006, CREAM, bev=0)
        # Four 29 cm burners. Only the one under the pot is lit.
        for x in (-.236, .236):
            for z in (.294, .699):
                m.cyl(x, .926, z, .15, .017, black, seg=14, bev=.003)
                hot = x < 0 and z > .5
                m.ring(x, .938, z, .107, .011, '#ff6c31' if hot else trim, seg=14, ts=4, rx=PI / 2, glow=LIT + .58 if hot else 0)
                for angle in (.78, -.78):
                    m.box(x, .949, z, .34, .014, .023, IRON, bev=.002, ry=angle)
        m.push(-.236, .956, .699)
        m.lathe([(.126, 0), (.158, .021), (.16, .183), (.17, .19), (.154, .201), (.146, .18), (.143, .137), (0, .137)],
                '#bb6f41' if facing else steel, 'plate', 16, cols=[None, None, None, steel, trim, trim, '#96431c'])
        for s in (-1, 1):
            m.box(s * .186, .142, 0, .081, .023, .081, black, bev=.008)
        if facing:
            m.lathe([(.167, .2), (.155, .212), (.097, .239), (0, .245)], steel, 'plate', 16)
            m.cyl(0, .265, 0, .04, .044, black, seg=9, bev=.005)
        m.pop().pop().pop()


def furniture(k):
    """2x2 m footprint, exact heights of the maps: the collision box is the whole cell."""
    m = k('table')                                                  # .9: a banquet bench table that fills the cell
    for i in range(5): m.box(-.8 + i * .4, .85, 0, .39, .1, 1.98, col(WOOD, m.r.uniform(.88, 1.12)), 'beam', .02, .005, grain='z')
    m.box(0, .77, 0, 1.8, .07, 1.7, WOOD2, 'beam', .015)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box(sx * .72, .37, sz * .72, .18, .76, .18, WOOD2, 'beam', .03, .012, grain='y', taper=1.15)
        m.box(sx * .72, .3, 0, .1, .1, 1.5, WOOD2, 'beam', .02, .005)
    tankard(m, .4, .9, .35); tankard(m, -.5, .9, -.3, -1); m.lathe([(.2, 0), (.24, .03), (.22, .05), (0, .03)], '#cfc3a8', 'paint', 12, -.1, .9, .4); m.cyl(-.1, .95, .4, .13, .05, '#b98a4a', seg=9, lump=0) if 0 else m.ball(-.1, .96, .4, .12, '#b98a4a', seg=8, rings=5, sy=.5, lump=.1); bottle(m, .15, .9, -.55, '#4f8f5a'); m.box(-.55, .925, .55, .2, .05, .3, '#a34a48', bev=.012, ry=.4)
    m = k('bar')                                                    # 1.2
    m.box(0, .56, 0, 1.96, 1.0, 1.7, WOOD, 'beam', .02, .003, grain='y'); m.box(0, .08, 0, 2.0, .16, 1.86, WOOD2, 'beam', .02, skip='d'); m.box(0, 1.14, 0, 2.02, .12, 2.02, '#a5846a', 'beam', .035, .004)
    for z in (-1, 1): [m.box(-.66 + i * .66, .6, z * .87, .54, .66, .04, col(WOOD, 1.16), 'beam', .025, .003, grain='y') for i in range(3)]; m.cyl(0, .26, z * .97, .03, 2.0, GOLD, 'paint', 8, 0, rz=PI / 2); [m.box(x, .26, z * .92, .04, .05, .1, GOLD, bev=.01) for x in (-.8, .8)]
    m = k('bar_top'); [bottle(m, -.8 + i * .29, 0, m.r.uniform(-.1, .06), ['#4f8f5a', '#a8683f', '#3f7a8e', '#c99a52'][i % 4], m.r.uniform(.85, 1.15)) for i in range(6)]; tankard(m, .6, 0, .3)
    m = k('crate')                                                  # 1.4
    H = 1.4; m.box(0, H / 2, 0, 1.86, H - .06, 1.86, col(WOOD, .92), 'planks', .01, skip='')
    for sx in (-1, 1):
        for sz in (-1, 1): m.box(sx * .91, H / 2, sz * .91, .2, H, .2, WOOD2, 'beam', .03, .008, grain='y')
    for y in (.1, H - .1):
        for s in (-1, 1): m.box(0, y, s * .93, 1.66, .2, .13, WOOD2, 'beam', .025, .006); m.box(s * .93, y, 0, .13, .2, 1.66, WOOD2, 'beam', .025, .006)
    for i in range(4): m.push(0, 0, 0, 0, i * PI / 2); m.box(0, H / 2, .94, 1.9, .17, .09, WOOD, 'beam', .02, .005, rz=.56); m.pop()
    m.box(.2, H - .01, -.1, 1.6, .05, .3, WOOD, 'beam', .012, .004, ry=.2); duck2d(m, .42, .95, .995, .2, '#3b3242', th=.003)
    m = k('coffin')                                                 # 1.0, holds two at a pinch
    for z, c in ((-.5, '#7a5a58'), (.5, '#6a5462')): m.push(0, 0, z, 0, PI / 2); P2 = lambda f: [(x * f, y * f) for x, y in ((-.28, -.96), (.28, -.96), (.47, .5), (.3, .96), (-.3, .96), (-.47, .5))]; m.push(0, 0, 0, -PI / 2); m.slab(P2(.94), .06, .7, c, 'beam', .02, grain='y'); m.slab(P2(1.0), .7, .82, col(c, 1.12), 'beam', .04, grain='y'); m.slab(P2(.74), .8, .9, c, 'beam', .04, grain='y'); m.box(0, .1, .93, .1, .9, .05, GOLD, bev=.015); m.box(0, .3, .93, .46, .1, .05, GOLD, bev=.015); m.pop(); [m.tube([(s * .47, .42, z2 - .12), (s * .54, .38, z2), (s * .47, .42, z2 + .12)], .02, GOLD, seg=5) for s in (-1, 1) for z2 in (-.4, .3)]; m.pop()
    m.box(-.85, .05, 0, .16, .1, 1.96, WOOD2, 'beam', .02); m.box(.85, .05, 0, .16, .1, 1.96, WOOD2, 'beam', .02); m.box(.5, .95, .45, .3, .03, .4, CREAM, bev=.005, ry=.3)
    m = k('vat'); H = 2.4                                            # gravy
    m.box(0, .1, 0, 2.0, .2, 2.0, IRON, 'plate', .03, skip='d'); m.lathe([(.7, .2), (.96, .42), (.96, .42), (.96, 2.1), (.96, 2.1), (1.0, 2.14), (1.0, 2.3), (.95, 2.34), (.84, 2.34), (.84, 2.22), (.0, 2.22)], '#8fa39a', 'plate', 20, cols=[None, None, None, None, None, GOLD, GOLD, GOLD, None, '#7d4a2a'])
    for y in (.7, 1.6): m.lathe([(.96, y - .06), (1.0, y - .05), (1.0, y + .05), (.96, y + .06)], IRON2, 'plate', 20)
    for i in range(4): m.push(0, 0, 0, 0, i * PI / 2 + PI / 4); m.box(0, 1.2, 1.08, .13, 2.3, .13, IRON, 'plate', .02, grain='y') if 0 else None; m.pop()
    for i in range(4): m.push(0, 0, 0, 0, i * PI / 2); m.box(0, 1.2, .97, .2, 1.1, .05, IRON2, 'plate', .02); m.box(0, 1.2, .995, .12, 1.0, .02, '#c8793a', 'paint', .01, glow=POWER + .35); [m.bolt(s * .3, 1.95, .95, .03) for s in (-1, 1)]; m.pop()
    m.tube([(.6, .5, .74), (.72, .5, .92), (.72, .32, .97)], .05, GOLD, seg=7); m.ball(.3, 2.24, .2, .09, '#93592f', seg=8, rings=4, sy=.4); m.ball(-.35, 2.24, -.25, .13, '#93592f', seg=8, rings=4, sy=.4); m.ball(-.1, 2.24, .45, .06, '#a8683a', seg=8, rings=4, sy=.5)
    m = k('bed')                                                    # .8 waiting room gurney
    m.box(0, .3, 0, 1.8, .06, 1.9, '#b9c6c2', 'plate', .01); m.box(0, .52, 0, 1.92, .26, 1.96, '#cfd8cc', 'canvas', .07, .01); m.box(0, .58, .3, 1.98, .24, 1.3, '#5f9a92', 'canvas', .06, .012); m.box(0, .7, -.66, 1.3, .2, .5, '#ece6d2', 'canvas', .08, .012)
    for sx in (-1, 1):
        for sz in (-1, 1): m.cyl(sx * .84, .2, sz * .84, .035, .3, '#b9c6c2', seg=8); m.cyl(sx * .84, .07, sz * .84, .07, .05, IRON, seg=10, rz=PI / 2)
        m.tube([(sx * .97, .45, -.6), (sx * .97, .79, -.55), (sx * .97, .79, .35), (sx * .97, .45, .4)], .025, '#d5dedb', seg=6)
    m = k('surgery'); m.box(0, .3, 0, 1.0, .6, 1.2, '#8fa8a4', 'plate', .05); m.box(0, .05, 0, 1.5, .1, 1.6, '#6d8582', 'plate', .03); m.box(0, .78, 0, 1.96, .3, 1.98, '#c9d6d0', 'paint', .06); m.box(0, .95, 0, 1.8, .1, 1.86, '#6fae9f', 'canvas', .04, .01)      # a very serious desk
    m.box(-.45, 1.0, .3, .5, .02, .36, CREAM, bev=.004, ry=.2); m.lathe([(.12, 0), (.12, .03), (.03, .05), (.02, .1), (0, .1)], GOLD, 'paint', 10, .5, .99, .3); m.box(.4, 1.02, -.4, .4, .06, .3, '#b8443f', bev=.015, ry=-.3); m.lathe([(.07, 0), (.08, .16), (.07, .16), (0, .14)], '#e8e2cf', 'paint', 9, -.6, .99, -.4)
    m = k('barrels')                                                # 1.4
    for x, z, s in ((-.5, -.5, 1), (.5, -.48, .98), (-.48, .5, .97), (.5, .5, 1.0)): barrel(m, x, 0, z, .49, .95 * s)
    barrel(m, 0, .95, 0, .4, .45, True); m.box(.5, .97, .5, .5, .04, .5, WOOD, 'beam', .01, ry=.4)
    m = k('boat')                                                   # 1.0 a rowing boat, 2 m of it
    for i in range(6): y = .16 + i * .15; f = .55 + .42 * math.sin((i + 1) / 6 * PI / 2); [m.box(s * f * .96, y, 0, .07, .17, 1.98, col(['#4f8f9a', '#e6dcc2'][i == 4 or i == 5], m.r.uniform(.92, 1.06)), 'beam', .02, .006, rz=s * -.42 * (1 - i / 6), grain='z') for s in (-1, 1)]
    m.box(0, .12, 0, 1.2, .1, 1.98, WOOD2, 'dockwood', .02, grain='z'); m.box(0, .97, .95, 1.98, .07, .1, GOLD, 'beam', .02); m.box(0, .97, -.95, 1.98, .07, .1, GOLD, 'beam', .02); [m.box(s * .96, .98, 0, .12, .07, 2.0, GOLD, 'beam', .02) for s in (-1, 1)]; m.box(0, .62, 0, 1.8, .07, .4, WOOD, 'beam', .02); m.cyl(.3, .98, 0, .035, 1.96, WOOD, 'beam', 7, rx=PI / 2, ry=.0, grain=True); m.box(.3, .98, .8, .22, .03, .4, WOOD, 'beam', .015)
    m = k('bookshelf'); shelf_block(m, 3.0)                          # 3.0
    m = k('stack'); shelf_block(m, 2.7)
    m = k('chips'); m.box(0, .45, 0, 1.3, .9, 1.3, '#5a2f38', 'beam', .08, taper=.8); m.box(0, .06, 0, 1.6, .12, 1.6, GOLD, 'paint', .04); m.box(0, .88, 0, 2.0, .2, 2.0, '#6b3a34', 'beam', .07); m.box(0, .985, 0, 1.76, .02, 1.76, '#3d8a62', 'canvas', .004)  # 1.0 card table
    for i, (x, z) in enumerate(((-.55, .4), (-.4, .52), (.5, -.5), (.62, -.34))): m.lathe([(.075, j * .02) for j in range(4 + i * 2)] + [(0, .02 * (3 + i * 2))], RED, 'paint', 9, x, .99, z, cols=[[RED, CREAM, TEAL][(j + i) % 3] for j in range(5 + i * 2)])
    for i in range(5): m.box(-.3 + i * .15, 1.0 + i * .003, .1 + abs(i - 2) * .04, .2, .006, .3, CREAM, bev=0, ry=-.3 + i * .15); m.box(-.3 + i * .15, 1.003 + i * .003, .08 + abs(i - 2) * .04, .07, .004, .08, RED if i % 2 else IRON, bev=0, ry=.78)
    from kit_arcade import cabinets
    cabinets(k)
    m = k('washer'); m.box(0, .9, 0, 1.98, 1.78, 1.9, '#d6e0dc', 'paint', .06)                                                    # 1.8
    for s in (0, PI):
        m.push(0, 0, 0, 0, s); m.box(0, 1.58, .96, 1.9, .3, .04, '#5a7f92', 'paint', .02); [m.cyl(-.7 + i * .25, 1.58, 1.0, .06, .06, CREAM, seg=10, rx=PI / 2) for i in range(3)]; m.box(.55, 1.58, .985, .5, .14, .01, '#9ff3d0', bev=0, glow=POWER + .4)
        m.lathe([(.62, 0), (.62, .05), (.52, .1), (.46, .1), (.44, .03), (0, .06)], '#b9c6c2', 'paint', 20, 0, .8, .95, PI / 2, cols=[None, '#9fb0ae', '#9fb0ae', '#6d8086', '#2f6a80']); m.box(.6, .8, 1.03, .1, .2, .06, IRON2, bev=.02); m.ball(-.12, .72, .98, .14, '#e08a5a', seg=8, rings=5, sz=.4, lump=.1); m.ball(.14, .84, .98, .12, '#e6dcc2', seg=8, rings=5, sz=.4, lump=.1); m.pop()
    m.box(.3, 1.82, .2, .7, .04, .5, '#e6dcc2', 'canvas', .015, .01, ry=.2)
    cookers(k('hob'))
    laundry_fire(k('laundry_fire'))
    m = k('drum'); m.lathe([(.9, 0), (.97, .04), (.97, .04), (.97, 1.12), (.97, 1.12), (1.0, 1.14), (1.0, 1.18), (.9, 1.2), (0, 1.2)], RED, 'canvas', 20, cols=[None, None, None, None, None, GOLD, GOLD, CREAM]); m.lathe([(.98, .08), (1.0, .1), (1.0, .2), (.98, .22)], GOLD, 'paint', 20); [m.box(math.sin(q) * .985, .64, math.cos(q) * .985, .05, .95, .03, CREAM, bev=.01, ry=q, rz=(.32 if i % 2 else -.32)) for i, q in enumerate([i * PI / 8 for i in range(16)])]; duck2d(m, .05, 1.21, 0, .01, CREAM) if 0 else None    # 1.2
    m = k('sofa'); m.box(0, .3, 0, 1.9, .4, 1.0, '#a85468', 'canvas', .1, .01); m.box(0, .75, -.4, 1.9, .7, .28, '#a85468', 'canvas', .1, .01); [m.box(s * .88, .52, 0, .26, .5, 1.0, '#9a4a60', 'canvas', .1) for s in (-1, 1)]; [m.box(s * .38, .54, .06, .72, .18, .74, '#b8647a', 'canvas', .07, .01) for s in (-1, 1)]


def tankard(m, x, y, z, s=1): m.lathe([(.075, 0), (.08, .03), (.065, .05), (.065, .17), (.072, .19), (.055, .19), (0, .17)], WOOD, 'beam', 9, x, y, z, cols=[GOLD, GOLD, None, None, GOLD, '#efe6cf']); m.ring(x + s * .09, y + .1, z, .045, .012, GOLD, seg=8, ts=4)
def bottle(m, x, y, z, c, s=1.0): m.lathe([(r * s, h * s) for r, h in ((.0, 0), (.07, 0), (.075, .02), (.075, .2), (.03, .28), (.026, .36), (.034, .37), (.034, .4), (0, .4))], c, 'paint', 8, x, y, z); m.lathe([(.078 * s, .07 * s), (.078 * s, .16 * s)], CREAM, 'paint', 8, x, y, z)
def barrel(m, x, y, z, r, h, side=False):
    p = [(0, .03), (.86, .03), (.86, 0), (.88, 0), (.97, .22), (1.0, .5), (.97, .78), (.88, 1), (.86, 1), (.86, .95), (0, .95)]
    if side: m.push(x, y + r * 1.0, z, PI / 2, .5); x = z = 0; y = -h / 2 - .2; h = h + .4
    m.lathe([(a * r, b * h) for a, b in p], WOOD, 'beam', 14, x, y, z, grain=True)
    for q in (.1, .3, .7, .9): f = .9 + .1 * math.sin(q * PI) + .015; m.lathe([(f * r, (q - .03) * h), ((f + .02) * r, (q - .025) * h), ((f + .02) * r, (q + .025) * h), (f * r, (q + .03) * h)], IRON2, 'plate', 14, x, y, z)
    if side: m.pop()


def shelf_block(m, H):
    """A full 2x2 m bookcase, books on two sides, leaning on its reputation."""
    m.box(0, .09, 0, 2.0, .18, 2.0, WOOD2, 'beam', .03, skip='d'); m.box(0, H / 2, 0, 1.92, H - .2, 1.3, '#3a2a30', 'paint', .0, skip='du')
    for s in (-1, 1): m.box(s * .95, H / 2, 0, .1, H, 1.98, WOOD, 'beam', .025, .005, grain='y'); [m.box(s * 1.0, .75 + i * (H - .5) / 2, 0, .02, (H - .9) / 2, 1.5, col(WOOD, 1.15), 'beam', .012, grain='y') for i in range(2)]
    m.box(0, H - .06, 0, 2.02, .12, 2.02, WOOD2, 'beam', .035, .004); m.box(0, H - .16, 0, 1.96, .08, 1.98, GOLD, 'paint', .02)
    n = 5; sh = (H - .36) / n
    for f in (0, PI):
        m.push(0, 0, 0, 0, f)
        for i in range(n):
            y = .18 + i * sh; m.box(0, y + .02, .8, 1.82, .05, .38, WOOD, 'beam', .012); x = -.88
            while x < .84:
                w = m.r.uniform(.05, .11); h = m.r.uniform(.6, .88) * (sh - .08)
                if m.r.random() < .06: x += .14; continue
                c = BOOKS[m.r.randrange(7)]; t = m.r.uniform(-.02, .02) if m.r.random() < .8 else .2; z = .84 + m.r.uniform(-.02, .03); m.box(x + w / 2, y + .045 + h / 2, z, w - .006, h, .26, c, 'paint', .012, skip='bd', rz=t); m.box(x + w / 2, y + .045 + h * .8, z + .131, w - .004, .022, .004, GOLD, bev=0, skip='blrud', rz=t); x += w
        m.pop()


def marks(k):
    """Paint on the floor, 4 mm thick: breaks up big rooms and can never be in the way. Origin in the middle, y up."""
    def flat(m, pts, c, y=.004, layer='concrete'): m.face([(x, y, -z) for x, z in pts], col(c), layer, 0.0, 1.0, axis=1)
    def band(m, r0, r1, c, y=.004, n=28, a0=0.0, a1=2 * PI): [flat(m, [(math.cos(a) * r1, math.sin(a) * r1), (math.cos(b) * r1, math.sin(b) * r1), (math.cos(b) * r0, math.sin(b) * r0), (math.cos(a) * r0, math.sin(a) * r0)], c, y) for a, b in [(a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n) for i in range(n)]]
    disc = lambda m, x, z, r, c, y, sz=1.0: flat(m, [(x + math.cos(i * PI / 9) * r, z + math.sin(i * PI / 9) * r * sz) for i in range(18)], c, y)
    m = k('mark_duck'); band(m, 2.5, 2.7, '#b9b2a4'); band(m, 2.2, 2.32, '#b9b2a4'); [flat(m, [(math.cos(a) * 2.18, math.sin(a) * 2.18), (math.cos(a + .1) * 1.75, math.sin(a + .1) * 1.75), (math.cos(a - .1) * 1.75, math.sin(a - .1) * 1.75)][::1], '#b9b2a4') for a in [i * PI / 6 for i in range(12)]]
    disc(m, -.1, -.35, 1.05, '#c9a850', .005, .62); disc(m, .55, .5, .52, '#c9a850', .006); flat(m, [(.98, .3), (1.5, .42), (1.0, .68)], '#b8704a', .007); disc(m, .7, .62, .1, '#3a3440', .008); flat(m, [(-1.0, -.3), (-.8, -.1), (-1.5, .35)], '#c9a850', .006)
    m = k('mark_compass'); band(m, 2.5, 2.68, '#a9a0b0'); band(m, 1.0, 1.08, '#a9a0b0'); [flat(m, [(math.cos(a) * L_, math.sin(a) * L_), (math.cos(a + .39) * .55, math.sin(a + .39) * .55), (0, 0), (math.cos(a - .39) * .55, math.sin(a - .39) * .55)], c, .005 + .001 * (i % 2)) for i, (a, L_, c) in enumerate([(i * PI / 4 + (0 if i % 2 == 0 else 0), 2.4 if i % 2 == 0 else 1.6, '#b7a0b8' if i % 2 == 0 else '#8f86a4') for i in (1, 3, 5, 7, 0, 2, 4, 6)])]
    m = k('mark_star'); band(m, 2.45, 2.7, '#c0b6a8'); [flat(m, [(math.cos(a) * 2.2, math.sin(a) * 2.2), (math.cos(a + PI / 5) * .95, math.sin(a + PI / 5) * .95), (0, 0), (math.cos(a - PI / 5) * .95, math.sin(a - PI / 5) * .95)], '#b98a8a' if i % 2 else '#c0b6a8', .005) for i, a in enumerate([PI / 2 + j * 2 * PI / 5 for j in range(5)])]
    m = k('mark_hop'); q = [(0, 0), (0, 1), (-.5, 2), (.5, 2), (0, 3), (-.5, 4), (.5, 4), (0, 5)]
    for x, z in q: X, Z = x * .62, (z - 2.5) * .62; [flat(m, [(X + a, Z + b), (X + c, Z + b), (X + c, Z + d), (X + a, Z + d)], ['#c9b8b0', '#a9b8c4'][int(z) % 2]) for a, b, c, d in ((-.29, -.29, .29, -.24), (-.29, .24, .29, .29), (-.29, -.24, -.24, .24), (.24, -.24, .29, .24))]
    m = k('mark_lane'); [flat(m, [(-.06, z), (.06, z), (.06, z + .55), (-.06, z + .55)], '#b9b2a4') for z in (-.95, .1)]                                      # 2 m of dashes along z
    m = k('mark_hazard'); [flat(m, [(-1 + i * .4, -.13), (-1 + i * .4 + .2, -.13), (-1 + i * .4 + .32, .13), (-1 + i * .4 + .12, .13)], '#b9b2a4', .005) for i in range(5)]; flat(m, [(-1, -.16), (1.12, -.16), (1.12, .16), (-1, .16)], '#4a4650')
    m = k('drain'); disc(m, 0, 0, .42, '#6f7478', .004); disc(m, 0, 0, .35, '#1c2026', .006); [m.box(x, .012, 0, .045, .012, 2 * math.sqrt(.33 ** 2 - x * x), '#7f878c', 'plate', .003, skip='d') for x in (-.24, -.12, 0, .12, .24)]; band(m, .42, .62, '#3f4448', .003, 18)
    m = k('grille'); m.box(0, .01, 0, 1.3, .02, .7, '#6f7478', 'plate', .005, skip='d'); [m.box(-.54 + i * .12, .022, 0, .06, .008, .56, '#1c2026', bev=0, skip='d') for i in range(10)]


def posters(k):
    """Bills. Flat shapes only, no words: words come from the data files."""
    disc = lambda m, x, y, r, c, z, sy=1.0: m.slab([(x + math.cos(q) * r, y + math.sin(q) * r * sy) for q in [i * PI / 8 for i in range(16)]], z - .002, z, c, 'paint', .001)
    for v, (bg, c1, c2) in enumerate((('#3f8f94', '#f2c230', '#efe3c0'), ('#e8c96a', '#b8443f', '#3a3242'), ('#7a4a8a', '#8fc06a', '#efe3c0'), ('#c5563c', '#efe3c0', '#3a3242'), ('#efe3c0', '#3f7a9a', '#e0843a'), ('#2f4a6a', '#e8b45c', '#d88aa0'))):
        m = k(f'poster{v}'); r = m.r; a, b = .29, .42; m.slab([(-a, -b + r.uniform(0, .03)), (a - r.uniform(0, .04), -b), (a, b), (-a + .02, b - r.uniform(0, .03))], 0, .006, bg, 'canvas', .002); m.slab([(-a + .035, -b + .05), (a - .05, -b + .04), (a - .035, b - .035), (-a + .05, b - .05)], .006, .008, bg, 'paint', .002, edge=1.35)
        [m.box(x * .8, y, .008, .05, .035, .004, '#d9d4c4', bev=0) for x, y in ((-a, b - .02), (a, b - .02))]
        if v == 0: disc(m, 0, 0, .2, c2, .01); duck2d(m, 0, -.02, .012, .17, c1)
        if v == 1: m.slab([(-.13, -.3), (.13, -.3), (.1, -.16), (.03, -.1), (-.03, -.1), (-.1, -.16)], .008, .012, c1, 'paint', .002); m.box(0, .08, .01, .035, .36, .004, c2, bev=.001); [m.box(s * .17, .02 + i * .1, .01, .09, .02, .003, c2, bev=0, rz=s * .4) for s in (-1, 1) for i in range(3)]
        if v == 2: disc(m, 0, .04, .17, c1, .011, 1.15); [(disc(m, s * .07, .08, .045, c2, .014), disc(m, s * .06, .075, .018, '#2b2a36', .016), m.box(s * .075, .145, .015, .1, .02, .004, '#2b2a36', bev=0, rz=s * -.35)) for s in (-1, 1)]; m.box(0, -.06, .013, .15, .035, .004, '#2b2a36', bev=0); [m.box(-.045 + i * .045, -.05, .016, .02, .02, .003, c2, bev=0) for i in range(3)]; m.box(0, -.28, .01, .36, .05, .003, c2, bev=0)
        if v == 3: [m.slab([(math.cos(q) * .05, math.sin(q) * .05), (math.cos(q - .13) * .3, math.sin(q - .13) * .3), (math.cos(q + .13) * .3, math.sin(q + .13) * .3)], .006, .009, c1, 'paint', .001) for q in [i * PI / 4 for i in range(8)]]; disc(m, 0, 0, .13, c2, .012); m.slab([(-.05, -.06), (.08, 0), (-.05, .06)], .01, .015, c1, 'paint', .001)
        if v == 4: m.slab([(-.16, .16), (0, -.04), (.16, .16)], .007, .011, c1, 'paint', .002); m.box(0, -.14, .009, .025, .2, .004, c1, bev=0); m.box(0, -.25, .009, .16, .025, .004, c1, bev=0); disc(m, .1, .21, .05, c2, .013); m.box(-.05, .2, .012, .014, .22, .003, c2, bev=0, rz=.3)
        if v == 5: [disc(m, -.02 + i * .02, -.2 + i * .13, .19 - i * .035, [c1, c2][i % 2], .009 + i * .002, .5) for i in range(4)]; disc(m, .06, .28, .035, '#b8443f', .018)


def powered(parts):
    """The same lamp for the power grid: everything that burns always (code 1.x) becomes code 2.x."""
    import copy
    for n in [n for n in parts if n.startswith('lamp_') and n != 'lamp_neon']:
        m = copy.copy(parts[n]); m.uv2 = [(l, g + 1 if 1 <= g < 2 else g) for l, g in m.uv2]; parts[n + '_p'] = m


def bookboard(k):
    for v in range(3):                                              # 1.86 m of shelf, some real books in front of the painted ones
        m = k(f'bookboard{v}'); m.box(0, 0, .1, 1.86, .045, .24, WOOD2, 'beam', .012, .003); x = -.85
        while x < .8:
            if m.r.random() < .5:
                for _ in range(m.r.randrange(2, 5)):
                    w, h = m.r.uniform(.04, .075), m.r.uniform(.28, .46); m.box(x, .02 + h / 2, .1, w, h, .18, col(BOOKS[m.r.randrange(7)], m.r.uniform(.8, 1.1)), bev=.008, rz=m.r.uniform(-.05, .05), skip='db'); x += w + .006
            x += m.r.uniform(.15, .4)


def clutter(k):
    """Small things without collision. All stay under knee height or on walls."""
    m = k('bucket'); m.lathe([(0, 0), (.12, 0), (.16, .28), (.175, .3), (.15, .3), (.12, .05), (0, .05)], '#8b98a0', 'plate', 12); m.tube([(-.16, .28, 0), (-.12, .1, .14), (.12, .1, .14), (.16, .28, 0)], .008, IRON2, seg=4)
    m = k('plunger'); m.lathe([(.12, 0), (.13, .02), (.1, .1), (.04, .15), (.018, .17)], RED, 'paint', 12); m.cyl(0, .42, 0, .018, .52, WOOD, 'beam', 6)
    m = k('mop'); m.cyl(0, .75, 0, .02, 1.4, WOOD, 'beam', 6, rz=.0); [m.tube([(0, .16, 0), (math.sin(q) * .1, .1, math.cos(q) * .1), (math.sin(q) * .17, .015, math.cos(q) * .17)], .02, '#cfc3a8', seg=4) for q in [i * .7 for i in range(9)]]
    m = k('bottles'); [bottle(m, a, 0, b, c) for a, b, c in ((-.14, .02, '#4f8f5a'), (.02, -.1, '#a8683f'), (.14, .08, '#3f7a8e'))]; m.push(-.05, .07, .22, 0, .4, PI / 2); bottle(m, 0, 0, 0, '#c99a52'); m.pop()
    m = k('bookpile'); y = 0
    for i in range(6): h = m.r.uniform(.04, .08); m.box(m.r.uniform(-.03, .03), y + h / 2, 0, .3, h, .22, BOOKS[i], bev=.01, ry=m.r.uniform(-.6, .6)); y += h
    m = k('candles'); [(m.lathe([(.05, 0), (.055, .02), (.035, .04), (.035, h), (.02, h + .01), (0, h)], CREAM, 'paint', 8, x, 0, z), m.ball(x, h + .06, z, .022, '#ffc860', seg=6, rings=4, sy=2, glow=LIT + .7)) for x, z, h in ((0, 0, .26), (.12, .05, .16), (-.09, .1, .1))]
    m = k('rubble'); [m.box(m.r.gauss(0, .22), .05, m.r.gauss(0, .2), m.r.uniform(.1, .24), m.r.uniform(.08, .16), m.r.uniform(.1, .2), '#8d8a90', 'ashlar', .03, .02, rx=m.r.uniform(-.4, .4), ry=m.r.uniform(0, 3), rz=m.r.uniform(-.4, .4)) for i in range(11)]
    m = k('bricks'); [m.box(m.r.gauss(0, .2), .04 + (i % 3 == 0) * .07, m.r.gauss(0, .18), .22, .08, .11, '#8a7f7c', 'brick', .015, .008, ry=m.r.uniform(0, 3)) for i in range(9)]
    m = k('sleepers')                                              # load-bearing stacks, as wide as the footing
    for i in range(4):
        for j in range(4):
            m.box((j - 1.5) * .67, (i + .5) * .285, 0, .67, .285, 4, WOOD if i % 2 else WOOD2, 'beam', .023, grain='z')
    for z in (-1.28, 1.28): m.box(0, 1.14, z, 1.25, .05, .96, IRON2, 'plate', .015)
    m = k('planks'); [m.box(m.r.uniform(-.1, .1), .03 + i * .05, m.r.uniform(-.1, .1), 1.3, .045, .18, WOOD, 'beam', .01, .008, ry=m.r.uniform(-.3, .3)) for i in range(4)]
    m = k('papers'); [m.box(m.r.gauss(0, .3), .006 + i * .002, m.r.gauss(0, .3), .21, .003, .3, [CREAM, '#e8c96a', '#dfe6e2'][i % 3], bev=0, ry=m.r.uniform(0, 3), skip='d') for i in range(8)]
    m = k('tuft'); grass(m, 9, .26, '#8a9a5e')
    m = k('tuft2'); grass(m, 6, .16, '#7f9464'); [m.ball(m.r.uniform(-.12, .12), .13, m.r.uniform(-.12, .12), .022, c, seg=5, rings=3) for c in ('#efe3c0', '#e8b45c')]
    m = k('mushrooms'); [(m.lathe([(.02, 0), (.015, h)], CREAM, 'paint', 6, x, 0, z), m.lathe([(0, h - .005), (r, h - .01), (r * .8, h + r * .45), (0, h + r * .7)], '#6fb0b8', 'paint', 9, x, 0, z, glow=.12)) for x, z, h, r in ((0, 0, .14, .07), (.09, .04, .09, .05), (-.07, .07, .07, .045))]
    m = k('ivy'); [leafy(m, math.sin(i * 1.7) * .3 * (1 - i / 34), 1.5 - i * .05, .03, .11, '#6f8f58') for i in range(30)]; m.tube([(math.sin(i * .5) * .1, 1.5 - i * .15, .02) for i in range(10)], .012, '#5a4a3c', seg=4)   # hangs from y=1.6 down
    m = k('planter'); m.lathe([(.0, 0), (.22, 0), (.3, .4), (.34, .42), (.34, .48), (.28, .48), (.27, .42), (0, .42)], '#b06a4a', 'paint', 12, cols=[None, None, None, None, None, None, '#4a3a34']); [m.slab([(-.05, 0), (.05, 0), (.09, .3), (.0, .75), (-.09, .3)], -.004, .004, '#5f9a5e', 'paint', .003, back=True) if 0 else palm(m, i) for i in range(8)]
    m = k('barrel'); barrel(m, 0, 0, 0, .34, .8)
    m = k('crate_s'); m.box(0, .22, 0, .6, .42, .44, WOOD, 'planks', .012); [m.box(s * .28, .22, 0, .06, .46, .5, WOOD2, 'beam', .015, grain='y') for s in (-1, 1)]; [m.box(0, y, .225, .6, .08, .03, WOOD2, 'beam', .01) for y in (.06, .4)]
    m = k('stool'); m.lathe([(0, .52), (.19, .52), (.2, .55), (.19, .58), (0, .58)], WOOD, 'beam', 12); [m.box(math.sin(q) * .13, .27, math.cos(q) * .13, .045, .54, .045, WOOD2, 'beam', .012, .004, grain='y', rx=math.cos(q) * -.16, rz=math.sin(q) * .16) for q in (.5, 2.6, 4.7)]
    m = k('chair'); m.box(0, .44, 0, .42, .05, .42, WOOD, 'beam', .015); [m.box(a * .18, .22, b * .18, .045, .44, .045, WOOD2, 'beam', .01, grain='y') for a in (-1, 1) for b in (-1, 1)]; [m.box(a * .18, .72, -.19, .045, .52, .04, WOOD2, 'beam', .01, grain='y', rx=-.1) for a in (-1, 1)]; [m.box(0, y, -.2, .38, .09, .03, WOOD, 'beam', .012) for y in (.7, .88)]
    # The elbow fits over the end of a straight run and turns up to the ceiling.
    for part, r, drop, c in (('pipe', .1, .62, '#9a7a62'), ('pipe_s', .05, .98, '#6f8f92'), ('cable', .018, .32, '#2b2a36')):
        m = k(part + '_return')
        pts = [(0, 0, -r)] + [(0, r * 1.5 * (1 - math.cos(a)), r * 1.5 * math.sin(a)) for a in [i * PI / 8 for i in range(5)]]
        m.tube(pts + [(0, drop, 1.5 * r)], r * 1.04, c, 'plate', 8)
        m.cyl(0, drop - r * .48, 1.5 * r, 1.32 * r, r, IRON2, 'plate', 10, .004)
    m = k('hook')
    m.box(0, 0, .08, .22, .32, .18, IRON, 'plate', .025)
    m.ring(0, 0, .2, .095, .025, GOLD, seg=10, ts=5, ry=PI / 2)
    m = k('handrail')
    m.box(0, .93, 0, 2.01, .076, .09, GOLD, 'plate', .018)
    for x in (-.93, .93): m.cyl(x, .415, 0, .033, .99, IRON2, 'plate', 7)
    m = k('rail_end')
    m.cyl(0, .5, 0, .048, 1, '#dfe6e2', 'paint', 10)
    m.cyl(0, .045, 0, .105, .09, '#4a8ca6', 'plate', 12)
    m.cyl(0, .98, 0, .065, .065, GOLD, 'paint', 10)
    m = k('pipe'); m.cyl(0, 0, 0, .1, 2.0, '#9a7a62', 'plate', 10, 0, rz=PI / 2, open=True, grain=True); [m.cyl(s, 0, 0, .135, .1, IRON2, 'plate', 10, .015, rz=PI / 2) for s in (-.95,)]; m.box(.2, .12, 0, .05, .26, .2, IRON2, 'plate', .01)      # along x, wall bracket up
    m = k('pipe_s'); m.cyl(0, 0, 0, .05, 2.0, '#6f8f92', 'plate', 8, 0, rz=PI / 2, open=True); m.cyl(-.5, 0, 0, .07, .07, IRON2, 'plate', 8, .01, rz=PI / 2)
    m = k('pipe_drop'); m.cyl(0, -1.5, 0, .08, 3.0, '#9a7a62', 'plate', 10, 0, open=True, grain=True); [m.cyl(0, y, 0, .11, .1, IRON2, 'plate', 10, .015) for y in (-.05, -1.4, -2.8)]; m.ring(0, -1.9, .16, .12, .018, '#b8463a', seg=12); m.cyl(0, -1.9, .1, .02, .12, IRON2, seg=6, rx=PI / 2)
    m = k('cable'); m.tube([(-1 + i / 6, -.32 * (1 - ((i - 6) / 6) ** 2), 0) for i in range(13)], .018, '#2b2a36', seg=5, caps=False)     # 2 m sagging
    m = k('bunting'); pts = [(-1 + i / 6, -.24 * (1 - ((i - 6) / 6) ** 2), 0) for i in range(13)]; m.tube(pts, .009, CREAM, seg=4, caps=False)
    for i in range(6):
        x, y, _ = pts[i * 2 + 1]
        m.push(x, y, 0, rx=.44 * math.sin(i * 2.4 + .5))
        m.slab([(0, -.27), (.11, 0), (-.11, 0)], -.004, .004, ['#c5463c', '#e8b45c', '#3f9a94', '#e6dcc2', '#8f5a9a', '#5f8fc0'][i], 'canvas', .003, back=True)
        m.pop()
    m = k('bulbs'); m.tube(pts, .01, '#2b2a36', seg=4, caps=False); [m.ball(pts[i * 2 + 1][0], pts[i * 2 + 1][1] - .07, 0, .05, ['#ffd27a', '#ff9a7a', '#8af0e0'][i % 3], seg=6, rings=4, sy=1.25, glow=POWER + .6) for i in range(6)]
    m = k('shelf'); m.box(0, 0, .13, 1.8, .06, .26, WOOD, 'beam', .015, .004); [m.slab([(0, -.24), (.05, -.24), (.05, 0), (0, 0)], -.0, .2, WOOD2, 'beam', .01) if 0 else m.box(x, -.12, .08, .06, .2, .14, WOOD2, 'beam', .015) for x in (-.6, .6)]; x = -.8
    while x < .8:
        q = m.r.random()
        if q < .55: bottle(m, x, .03, .13, ['#4f8f5a', '#a8683f', '#3f7a8e', '#c99a52', '#8f3f55'][m.r.randrange(5)], m.r.uniform(.8, 1.1)); x += .18
        elif q < .8: m.box(x, .13, .13, .09, .2, .16, BOOKS[m.r.randrange(7)], bev=.01); x += .12
        else: tankard(m, x, .03, .13); x += .22
    m = k('clock'); m.cyl(0, 0, .05, .3, .1, WOOD2, 'beam', 18, .03, rx=PI / 2); m.cyl(0, 0, .1, .25, .02, CREAM, seg=18, bev=0, rx=PI / 2); [m.box(math.sin(i * PI / 6) * .2, math.cos(i * PI / 6) * .2, .113, .018, .045, .004, IRON, bev=0, rz=-i * PI / 6) for i in range(12)]; m.box(.04, .06, .118, .022, .16, .005, IRON, bev=0, rz=-.6); m.box(-.08, .02, .121, .016, .2, .005, RED, bev=0, rz=1.3)
    m = k('buoy'); lifebuoy(m, 0, 0, .1, .34)
    m = k('duck'); m.ball(0, .13, 0, .16, '#f2c230', seg=10, rings=7, sy=.75, sz=1.25); m.ball(0, .3, .1, .1, '#f2c230', seg=10, rings=7); m.ball(0, .29, .21, .05, '#e8843a', seg=7, rings=4, sy=.5); [m.ball(s * .05, .33, .17, .017, IRON, seg=5, rings=4) for s in (-1, 1)]; [m.box(s * .05, .365, .175, .06, .014, .02, IRON, bev=.004, rz=s * .5) for s in (-1, 1)]     # eyebrows, of course
    m = k('flipflop')
    for x, c in ((-.08, '#e2557f'), (.08, '#3fc1b4')):
        m.push(x, 0, 0, rx=-PI / 2)
        m.slab([(math.cos(q) * .055, math.sin(q) * .13) for q in [i * PI / 5 for i in range(10)]], 0, .02, c, 'paint', .006)
        m.tube([(-.046, 0, .018), (0, .069, .048), (.046, 0, .018)], .009, CREAM, seg=5)
        m.pop()
    m = k('cone'); m.box(0, .02, 0, .36, .04, .36, '#d8b13c', bev=.012); m.lathe([(.13, .04), (.1, .16), (.1, .16), (.065, .32), (.065, .32), (.03, .48), (0, .48)], '#d8b13c', 'paint', 12, cols=[None, None, CREAM, None, None, None])
    m = k('wetsign'); [m.slab([(-.16, 0), (.16, 0), (.12, .58), (-.12, .58)], -.012, .012, '#e8c23c', 'paint', .008, back=True) for _ in (0,)]; m.push(0, 0, -.18, .3); m.slab([(-.16, 0), (.16, 0), (.12, .58), (-.12, .58)], -.012, .012, '#e8c23c', 'paint', .008, back=True); m.pop(); duck2d(m, .01, .3, .016, .09, IRON, th=.004)
    m = k('suitcase'); m.box(0, .2, 0, .62, .4, .2, '#a8683f', 'canvas', .04); [m.box(s * .2, .2, 0, .05, .42, .22, WOOD2, bev=.01) for s in (-1, 1)]; m.tube([(-.07, .4, 0), (-.05, .46, 0), (.05, .46, 0), (.07, .4, 0)], .014, WOOD2, seg=5)
    m = k('sack'); m.ball(0, .2, 0, .26, '#b9a27c', 'canvas', 9, 6, sy=.85, lump=.06); m.lathe([(.07, .38), (.05, .43), (.11, .52), (0, .5)], '#b9a27c', 'canvas', 8)
    m = k('spider'); [m.tube([(0, 0, .03), (math.sin(q) * .5, math.cos(q) * .5, .03)], .004, '#c9cdd6', seg=3, caps=False) for q in [0, .4, .8, 1.2, 1.57]]; [m.tube([(math.sin(q) * r, math.cos(q) * r, .03) for q in (0, .4, .8, 1.2, 1.57)], .0035, '#c9cdd6', seg=3, caps=False) for r in (.15, .27, .4)]       # web, corner at origin
    m = k('sign'); m.box(0, 0, .03, 1.3, .42, .06, WOOD, 'planks', .02, .008); [m.box(s * .6, 0, .04, .07, .46, .08, WOOD2, 'beam', .015, .003, grain='y') for s in (-1, 1)]; [m.nail(s * .6, y, .08, .02) for s in (-1, 1) for y in (-.14, .14)]
    m = k('poster'); m.box(0, 0, .012, .64, .9, .012, CREAM, bev=.002, skip='b')
    m = k('frame'); m.box(0, 0, .03, .74, .56, .05, GOLD, 'paint', .025, skip='b'); m.box(0, 0, .056, .6, .42, .008, '#5d6a72', bev=0, skip='b'); m.ball(0, -.02, .06, .13, '#c9a48a', seg=10, rings=6, sz=.1, sy=1.2); m.ball(0, .1, .06, .14, '#5a4038', seg=9, rings=5, sz=.12, sy=.5); [m.box(s * .05, .03, .075, .05, .012, .004, IRON, bev=0, rz=s * .5) for s in (-1, 1)]


def grass(m, n, h, c):
    for i in range(n):
        q = i * 2.4; l = m.r.uniform(.6, 1.2) * h; x, z = math.sin(q) * .05 * (i % 3), math.cos(q) * .05 * (i % 3); s = math.sin(q); t = math.cos(q); w = .018; a = np.array([x, 0, z]); d = np.array([s, 0, t]); p = np.array([t, 0, -s]) * w; up = [(0, 1, 0)] * 4
        for f in (1, -1): Q = [a - p, a + p, a + p * .7 + d * l * .3 + np.array([0, l * .7, 0]), a - p * .7 + d * l * .3 + np.array([0, l * .7, 0])]; m.face(Q[::f], col(c, m.r.uniform(.85, 1.15)), 'paint', 0, [.55, .55, 1, 1][::f], up); T = [Q[3], Q[2], a + d * l * .7 + np.array([0, l, 0])]; m.face(T[::f], col(c, 1.2), 'paint', 0, 1.0, up[:3])


def leafy(m, x, y, z, s, c):
    for i in range(3): q = m.r.uniform(-1.2, 1.2) + (i - 1) * 1.6; ox, oy = math.sin(q) * s, -abs(math.cos(q)) * s * .6 + m.r.uniform(-.02, .04); zz = z + m.r.uniform(0, .05); m.slab([(x + ox, y + oy - s * .6), (x + ox + s * .5, y + oy), (x + ox, y + oy + s * .5), (x + ox - s * .5, y + oy)], zz, zz + .008, col(c, m.r.uniform(.75, 1.25)), 'paint', .004, edge=1.1)


def palm(m, i):
    q = i * PI / 4 + .2; s, c = math.sin(q), math.cos(q); g = col('#5f9a5e', m.r.uniform(.85, 1.15)); P = [np.array([s * r, y, c * r]) for r, y in ((0, .45), (.14, .85), (.36, 1.02), (.6, .9))]; W = [.02, .08, .09, .0]; sd = np.array([c, 0, -s])
    for j in range(3):
        Q = [P[j] - sd * W[j], P[j] + sd * W[j], P[j + 1] + sd * W[j + 1], P[j + 1] - sd * W[j + 1]]
        for f in (1, -1): m.face((Q if j < 2 else Q[:3])[::f], g, 'paint', 0, .7 + j * .15, [(0, 1, 0)] * 4)


def outside(k):
    """Roofs and house fronts behind the sky rooms. Fronts are 6 m wide, storeys 3 m high, face +z."""
    lit = '#ffbe6a'
    for v in range(3):
        m = k(f'storey{v}'); wall = ['#8f7f84', '#7d8290', '#93807a'][v]; lay = ['brick', 'plaster', 'brick'][v]; m.box(0, 1.5, -.2, 6.0, 3.0, .4, wall, lay, .0, skip='lrbdu', grain='x'); m.box(0, 2.92, .06, 6.04, .16, .2, '#8a8690', 'ashlar', .04, .006)
        for i, x in enumerate((-2, 0, 2)):
            on = (i + v) % 2 == 0; g = LIT + .28 if on else 0; m.box(x, 1.5, .02, 1.1, 1.7, .08, WOOD2 if v != 1 else '#4a5568', 'paint', .02, .01, skip='b'); m.box(x, 1.5, .065, .92, 1.52, .01, lit if on else '#2b3450', bev=0, glow=g, skip='blrud'); m.box(x, 1.5, .08, .05, 1.52, .03, WOOD2, bev=.008); m.box(x, 1.7, .08, .92, .05, .03, WOOD2, bev=.008); m.box(x, .58, .1, 1.3, .1, .22, '#8a8690', 'ashlar', .03, .006); m.box(x, 2.44, .08, 1.34, .16, .16, '#8a8690', 'ashlar', .03, .006, rz=m.r.uniform(-.02, .02))
            if v == 0: [m.box(x + s * .78, 1.5, .06, .4, 1.6, .05, '#4f7a72', 'dockwood', .015, .012, rz=m.r.uniform(-.05, .05), grain='y') for s in (-1, 1)]
            if v == 1 and i == 1: [m.box(x, y, .5, 1.5, .05, .06, IRON, bev=.01) for y in (.75, 1.25)]; m.box(x, .7, .3, 1.6, .06, .7, IRON, 'plate', .02); [m.box(x - .7 + j * .2, 1.0, .6, .025, .56, .025, IRON, bev=0) for j in range(8)]; [m.ball(x - .45 + j * .3, .82, .4, .16, ['#7f9464', '#c5463c', '#7f9464', '#e8b45c'][j], seg=7, rings=5, lump=.15) for j in range(4)]
        if v == 1: [m.box(x, 1.5, .03, .16, 3.0, .09, WOOD2, 'beam', .02, .01, grain='y') for x in (-2.9, -1, 1, 2.9)]; [m.box(x, .3, .03, 1.9, .14, .09, WOOD2, 'beam', .02, .01) for x in (-2, 0, 2)]
    m = k('roof'); gable(m, 6.3, 5.4, 2.7, '#7b83a0'); chimney(m, 1.7, 1.6, -1.6); m.cyl(-1.4, 1.75, .9, .3, .3, WOOD2, seg=4, rx=PI / 2) if 0 else None
    m = k('roof2'); gable(m, 6.3, 5.4, 3.5, '#8a7486'); chimney(m, -1.8, 1.4, -.8); m.push(0, .1, -2.35, 0, PI / 2)
    m.box(0, 1.35, 2.35, 1.6, 1.5, 1.2, '#93807a', 'plaster', .03); m.box(0, 1.4, 2.97, .8, .9, .04, lit, bev=.0, glow=LIT + .28, skip='blrud'); m.box(0, 1.4, 2.98, .05, .9, .05, WOOD2, bev=.01); m.box(0, 1.4, 2.98, .8, .05, .05, WOOD2, bev=.01); [m.box(s * .48, 2.36, 2.3, 1.3, .1, 1.6, '#8a7486', 'shingle', .03, rz=s * -.75) for s in (-1, 1)]; m.pop()
    m = k('roof3'); m.box(0, .2, -2.6, 6.2, .4, 5.4, '#8a8690', 'ashlar', .05); [m.box(-2.6 + i * 1.3, .6, .0, .7, .5, .35, '#8a8690', 'ashlar', .05, .01) for i in range(5)]; m.lathe([(1.0, .4), (1.05, 2.0), (1.05, 2.0), (1.2, 2.05), (.0, 3.2)], WOOD, 'beam', 12, 1.2, .8, -2.6, cols=[None, None, '#7b83a0', '#7b83a0'], grain=True); [m.box(1.2 + a * .7, .6, -2.6 + b * .7, .12, 1.4, .12, WOOD2, 'beam', .02) for a in (-1, 1) for b in (-1, 1)]; m.tube([(-1.6, .4, -1.5), (-1.6, 3.2, -1.5)], .03, IRON2); m.tube([(-2.1, 3.0, -1.5), (-1.1, 3.0, -1.5)], .02, IRON2); m.tube([(-2.0, 2.7, -1.5), (-1.2, 2.7, -1.5)], .02, IRON2)
    m = k('eave'); m.box(0, .05, .28, 2.04, .12, .7, '#7b83a0', 'shingle', .03, .008, rx=.45); m.box(0, -.12, .48, 2.04, .1, .12, IRON, 'paint', .04); m.cyl(-.9, -.35, .5, .012, .3, CREAM, seg=4) if 0 else None      # roof edge above walls under the sky
    m = k('coping'); m.box(0, .07, 0, 2.02, .16, .9, '#8f8c96', 'ashlar', .045, .01, skip='d')
    m = k('awning'); n = 8
    for i in range(n): m.push(-.875 + i * .25, 0, 0, .5); m.box(0, .02, .5, .245, .03, 1.1, RED if i % 2 else CREAM, 'canvas', .01, .004); m.pop(); m.slab([(-1 + i * .25, -.76), (-.875 + i * .25, -.84), (-.75 + i * .25, -.76), (-.75 + i * .25, -.55), (-1 + i * .25, -.55)], .93, .955, RED if i % 2 else CREAM, 'canvas', .006, back=True)
    [m.tube([(s * .95, -.6, .02), (s * .95, -.52, .92)], .02, IRON2) for s in (-1, 1)]


def gable(m, w, d, h, c):
    """Ridge along z, so the front shows a pointed gable."""
    a = math.atan2(h, w / 2); l = math.hypot(h, w / 2) + .35
    for s in (-1, 1): m.push(s * w / 4 + s * .1, h / 2 - .08, -d / 2 + .3, 0, 0, -s * a); m.push(0, 0, 0, 0, 0 if s > 0 else PI); m.box(0, .06, 0, l, .16, d + .5, c, 'shingle', .04, .02, grain='z'); m.pop(); m.pop()
    m.slab([(-w / 2 + .1, 0), (w / 2 - .1, 0), (0, h - .1)], -.3, .02, '#93807a', 'plaster', .01); [m.box(s * w / 4, h / 2, .1, .16, l - .3, .14, WOOD2, 'beam', .03, .01, rz=s * (PI / 2 - a) * 1.0, grain='y') for s in (-1, 1)]; m.box(0, h * .3, .07, w * .62, .14, .1, WOOD2, 'beam', .025, .01); m.box(0, h * .62, .07, .14, h * .7, .1, WOOD2, 'beam', .025, .01, grain='y'); m.cyl(0, h * .5, .08, .3, .06, WOOD2, seg=12, rx=PI / 2); m.cyl(0, h * .5, .1, .22, .05, '#ffbe6a', seg=12, rx=PI / 2, glow=LIT + .28, bev=0)


def chimney(m, x, y, z): m.box(x, y + 1.0, z, .7, 2.4, .7, '#8f7f84', 'brick', .03, .015); m.box(x, y + 2.24, z, .86, .16, .86, '#8a8690', 'ashlar', .04); [m.lathe([(.1, 0), (.12, .3), (.14, .32), (.1, .34), (0, .3)], '#b06a4a', 'paint', 8, x + s * .18, y + 2.32, z) for s in (-1, 1)]
