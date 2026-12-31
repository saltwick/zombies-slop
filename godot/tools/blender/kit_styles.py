"""Wall styles of the kit. Every function fills the same set of module names, see `PARTS` in kit.py, with its own silhouette.
Wall modules are 2 m wide, back at z=0, at most ~0.14 m deep below 2 m so they never surprise a player's elbow. crown/cap modules hang from y=0 down."""
from kit_lib import *

IRON, IRON2, BRASS, CREAM = '#3b3c4a', '#5a5d70', '#c99a4e', '#e6d6b0'


def timber(k, P):
    w, w2, tr = P['wood'], P['wood2'], P['trim']
    m = k('base')                                                   # wainscot of uneven boards
    m.box(0, .09, .055, 2.0, .18, .11, w2, 'beam', .018, .004, skip='lrb')
    x = -1.0
    for i, ww in enumerate((.36, .29, .4, .31, .34, .30)):
        m.box(x + ww / 2, .68 + m.r.uniform(-.006, .006), .03 + m.r.uniform(0, .012), ww - .012, 1.06, .045, col(w, m.r.uniform(.86, 1.12)), 'beam', .012, .004, grain='y', skip='bdu')
        for y in (.3, 1.08): m.nail(x + ww / 2 + m.r.uniform(-.05, .05), y, .055)
        x += ww
    m.box(0, 1.26, .06, 2.0, .11, .13, w2, 'beam', .022, .004, skip='lrb'); m.box(0, 1.345, .07, 2.0, .05, .17, tr, 'beam', .015, .003, skip='lrb')
    m = k('crown'); m.box(0, -.13, .09, 2.0, .26, .2, w2, 'beam', .03, .005, skip='lrb'); m.box(0, -.32, .05, 2.0, .1, .11, w, 'beam', .02, .004, skip='lrb')
    for i in range(4): m.box(-.75 + i * .5, -.27, .14, .13, .15, .16, tr, 'beam', .025, .005, taper=1.25, skip='b')
    m = k('post_base'); m.box(0, .16, .1, .34, .32, .22, w2, 'beam', .03, .006, grain='y', skip='bd'); m.box(0, .36, .09, .29, .1, .2, tr, 'beam', .025, .004, skip='b'); m.box(0, .55, .08, .22, .3, .17, w, 'beam', .03, .003, grain='y', skip='bdu')
    m = k('post_mid'); m.box(0, .5, .08, .22, 1.0, .17, w, 'beam', .03, .003, grain='y', skip='bdu'); m.nail(.03, .3, .166, .024)
    m = k('post_cap'); m.box(0, -.75, .08, .22, .5, .17, w, 'beam', .03, .003, grain='y', skip='bdu'); m.box(0, -.46, .1, .3, .1, .22, tr, 'beam', .025, .004, skip='b')
    m.slab([(-.13, -.42), (.13, -.42), (.36, -.06), (.3, 0), (-.3, 0), (-.36, -.06)], .02, .26, w2, 'beam', .025, grain='y')
    for s, n in ((1, 'panel_a'), (-1, 'panel_b')):                 # diagonal braces, one per direction
        m = k(n); m.box(0, 1.0, .05, .17, 2.36, .1, w, 'beam', .025, .005, rz=s * .72, grain='y', skip='b'); m.box(0, 1.98, .045, 2, .16, .1, w2, 'beam', .025, .004, skip='lrb')
        for a in (-.62, .62): m.nail(a * s * -1, 1 + a * 1.1, .1, .03)
    m = k('panel_c'); m.box(0, 1.98, .045, 2, .16, .1, w2, 'beam', .025, .004, skip='lrb'); m.box(0, .98, .045, .17, 1.9, .1, w, 'beam', .025, .006, grain='y', skip='bdu')
    for s in (-1, 1): m.box(s * .3, 1.62, .045, .13, .8, .085, w, 'beam', .02, .004, rz=s * -.8, grain='y', skip='b')
    m = k('doorframe'); gate(m, w, w2, tr, 'beam')
    m = k('leaf'); x = .02
    for i, ww in enumerate((.36, .42, .38, .4, .38)): m.box(x + ww / 2, 1.42 + m.r.uniform(-.02, .02), 0, ww - .014, 2.72 + m.r.uniform(-.05, .03), .08, col(w, m.r.uniform(.85, 1.1)), 'beam', .016, .006, grain='y'); x += ww
    for y in (.45, 2.35): m.box(.98, y, .062, 1.86, .24, .06, w2, 'beam', .02, .006); m.box(.98, y, -.062, 1.86, .24, .06, w2, 'beam', .02, .006); strap(m, .55, y, .1, 1.0)
    m.box(1.0, 1.4, .06, .22, 2.0, .05, w2, 'beam', .02, .005, rz=-.72, grain='y'); m.ring(1.72, 1.35, .13, .1, .022, IRON2, rx=.25); m.box(1.72, 1.45, .06, .14, .2, .04, IRON, 'plate', .02)
    m = k('window'); hole(m, w, w2, tr, 'beam')
    m = k('col_base'); m.box(0, .22, 0, 2.0, .44, 2.0, P['stone'], 'ashlar', .06, .01, skip='d'); m.box(0, .54, 0, 1.9, .2, 1.9, tr, 'beam', .05, .006, skip='d'); m.box(0, .82, 0, 1.78, .4, 1.78, P['stone'], 'ashlar', .05, skip='du')
    m = k('col_mid'); m.box(0, .5, 0, 1.78, 1.0, 1.78, P['stone'], 'ashlar', .05, skip='du')
    m = k('col_cap'); m.box(0, -.8, 0, 1.78, .4, 1.78, P['stone'], 'ashlar', .05, skip='du'); m.box(0, -.5, 0, 1.92, .22, 1.92, w2, 'beam', .05, .006); m.box(0, -.2, 0, 2.02, .4, 2.02, w, 'beam', .06, .01, skip='u')
    m = k('beam'); m.box(0, -.21, 0, 2.02, .42, .36, w2, 'beam', .04, .008, skip='lru')
    m = k('bracket'); m.box(.62, -.68, 0, 1.75, .22, .22, w, 'beam', .03, .006, rz=.78, skip='')
    m = k('rail'); spindle_rail(m, w, w2, tr)
    guard(k('guard'), w, tr, 'beam')
    m = k('step'); m.box(0, -.04, 0, 2.0, .08, 1.0, w, 'planks', .02, .003, skip='')


def gate(m, w, w2, tr, lay, h=3.0):
    """Portal for a 4 m wide gap. Clear opening 3.7 x 2.85."""
    for s in (-1, 1):
        m.box(s * 1.9, .2, 0, .34, .4, .62, w2, lay, .03, .008, grain='y', skip='d'); m.box(s * 1.9, 1.62, 0, .27, 2.5, .5, w, lay, .035, .012, grain='y', skip='du')
        m.box(s * 1.5, 2.62, 0, .2, .86, .3, w, lay, .03, .005, rz=s * .8, grain='y'); m.bolt(s * 1.9, .9, .26, .04); m.bolt(s * 1.9, 2.3, .26, .04)
    m.box(0, 3.05, 0, 4.5, .4, .56, w2, lay, .05, .02, rz=.008); m.box(0, 3.3, 0, 4.7, .12, .7, tr, lay, .03, .008)
    for x in (-1.2, 0, 1.2): m.box(x, 3.07, .29, .24, .3, .06, tr, lay, .02, .005)


def strap(m, x, y, z, l, c=IRON):
    m.box(x, y, z, l, .1, .025, c, 'plate', .012, .003); m.slab([(x + l / 2 - .02, y - .05), (x + l / 2 + .12, y), (x + l / 2 - .02, y + .05)], z - .012, z + .012, c, 'plate', .006)
    for i in range(4): m.bolt(x - l / 2 + .1 + i * (l - .2) / 3, y, z + .012, .022, IRON2)


def hole(m, w, w2, tr, lay):
    """Round a 1.9 x 2.48 gap: frame on the wall face (z=0), reveal going back 0.5."""
    for s in (-1, 1): m.box(s * 1.03, 1.27, .03, .2, 2.62, .16, w, lay, .03, .008, grain='y', skip='b'); m.box(s * .97, 1.25, -.28, .05, 2.5, .56, w2, lay, .01, grain='y', skip='b')
    m.box(0, 2.62, .05, 2.5, .24, .22, w2, lay, .035, .01, skip='b', rz=-.012); m.box(0, 2.78, .07, 2.66, .09, .28, tr, lay, .025, .005, skip='b'); m.box(0, 2.49, -.28, 1.95, .05, .56, w2, lay, .01, skip='b')
    m.box(0, .035, .05, 2.44, .1, .3, w2, lay, .025, .008, skip='bd'); m.box(0, .03, -.28, 1.95, .05, .56, w2, lay, .01, skip='bd')
    m.slab([(-.12, 2.5), (.12, 2.5), (.17, 2.86), (0, 2.96), (-.17, 2.86)], .1, .22, tr, lay, .02, grain='y')


def spindle_rail(m, w, w2, tr):
    m.box(0, .98, 0, 2.02, .08, .13, tr, 'beam', .025, .003, skip='lr'); m.box(0, .12, 0, 2.02, .07, .09, w2, 'beam', .02, .003, skip='lr')
    for i in range(5):
        x = -.8 + i * .4; m.lathe([(.03, 0), (.03, .1), (.055, .16), (.03, .24), (.05, .42), (.055, .5), (.028, .62), (.028, .7), (.04, .78), (.03, .82)], w, 'beam', 6, x, .14, 0, grain=True)
    for s in (-1,): m.box(s * 1.0, .52, 0, .14, 1.04, .14, w2, 'beam', .025, .003, grain='y'); m.ball(s * 1.0, 1.12, 0, .09, tr, 'beam', 8, 6)


def guard(m, bars, trim, lay='plate'):
    """One tall grille over a drop, one unit high, stretched to the height it needs."""
    for x in (-1, -.6, -.2, .2, .6): m.cyl(x, .5, 0, .05 if x == -1 else .025, 1, bars, lay, 8, .006)
    for y in (.03, .97): m.box(0, y, 0, 2, .028, .1, trim, lay, .008)


def masonry(k, P):
    s1, s2, tr, lay, br = P['stone'], P['stone2'], P['trim'], P.get('lay', 'ashlar'), P['wall']
    m = k('base'); x = -1.0
    for ww in (.62, .5, .88): m.box(x + ww / 2, .22 + m.r.uniform(-.01, .01), .055, ww - .02, .44, .12, col(s1, m.r.uniform(.9, 1.08)), lay, .035, .008, skip='bd'); x += ww
    m.box(0, .49, .05, 2.0, .09, .15, s2, lay, .03, .004, skip='lrb')
    m = k('crown'); m.box(0, -.09, .13, 2.0, .18, .3, s2, lay, .04, .006, skip='lrb'); m.box(0, -.23, .08, 2.0, .1, .18, s1, lay, .025, .004, skip='lrb')
    for i in range(3): m.slab([(-.8 + i * .67 - .09, -.55), (-.8 + i * .67 + .09, -.55), (-.8 + i * .67 + .12, -.27), (-.8 + i * .67 - .12, -.27)], 0, .17, s2, lay, .03)
    m = k('post_base'); m.box(0, .3, .09, .62, .6, .2, s1, lay, .04, .01, skip='bd'); m.box(0, .65, .09, .7, .1, .22, s2, lay, .03, .005, skip='b'); quoin(m, .72, .6, s1, s2, lay)
    m = k('post_mid'); quoin(m, 0, 1.0, s1, s2, lay)
    m = k('post_cap'); quoin(m, -1.0, .6, s1, s2, lay); m.box(0, -.34, .1, .66, .12, .22, s2, lay, .03, .005, skip='b'); m.box(0, -.15, .12, .76, .28, .26, s1, lay, .04, .008, skip='b')
    m = k('panel_a')                                                # blind arch
    for i in range(9):
        a = PI * (i + .5) / 9; m.box(math.cos(a) * .74, 1.05 + math.sin(a) * .74, .05, .26, .24, .13, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.06)), lay, .03, .006, rz=a - PI / 2, skip='b')
    for s in (-1, 1):
        for y in (.15, .5, .85): m.box(s * .74, y, .05, .27, .33, .13, col(s1, m.r.uniform(.9, 1.08)), lay, .03, .006, skip='b')
    m.slab([(-.13, 1.72), (.13, 1.72), (.2, 2.08), (-.2, 2.08)], .06, .2, s2, lay, .03)
    m = k('panel_b')                                                # wall anchor and patched bricks
    m.box(0, 1.1, .03, .12, 1.0, .04, IRON, 'plate', .015, .004, rz=.7, skip='b'); m.box(0, 1.1, .035, .12, 1.0, .04, IRON, 'plate', .015, .004, rz=-.75, skip='b'); m.bolt(0, 1.1, .06, .075, IRON2)
    for a, b in ((-.6, .3), (-.42, .38), (.55, 1.72), (.7, 1.62), (.62, .2)): m.box(a, b, .02, .23, .105, .06, col(br, m.r.uniform(1.0, 1.25)), 'brick', .015, .006, rz=m.r.uniform(-.12, .12), skip='b')
    m = k('panel_c')                                                # boarded service hatch
    m.box(0, 1.0, .02, 1.0, 1.1, .06, '#2a2834', 'paint', .01, skip='b')
    for s in (-1, 1): m.box(s * .58, 1.0, .05, .16, 1.4, .12, s1, lay, .03, .006, skip='b')
    m.box(0, 1.68, .06, 1.5, .2, .15, s2, lay, .03, .008, skip='b'); m.box(0, .36, .07, 1.44, .14, .2, s2, lay, .03, .006, skip='b')
    for i in range(4): m.cyl(-.33 + i * .22, 1.0, .08, .022, 1.2, IRON2, 'paint', 6)
    m = k('doorframe')
    for s in (-1, 1):
        for i in range(6): m.box(s * (1.93 - (i % 2) * .04), .24 + i * .46, 0, .32 + (i % 2) * .1, .44, .6, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.06)), lay, .045, .01, skip='')
    for i in range(9): u = (i - 4) / 4.5; m.box(u * 2.05, 3.12 + (1 - u * u) * .12, 0, .49, .52, .58, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.06)), lay, .045, .008, rz=-u * .16)
    m.slab([(-.22, 2.86), (.22, 2.86), (.34, 3.66), (-.34, 3.66)], -.36, .36, s2, lay, .05, back=True)
    m = k('leaf'); iron_leaf(m, P)
    m = k('window')
    for s in (-1, 1):
        for i in range(5): m.box(s * (1.08 + (i % 2) * .04), .27 + i * .5, .03, .26 + (i % 2) * .1, .48, .16, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.08)), lay, .035, .008, skip='b')
        m.box(s * .97, 1.25, -.28, .05, 2.5, .56, s1, lay, .01, skip='b')
    for i in range(5): u = (i - 2) / 2.0; m.box(u * 1.02, 2.66 + (1 - u * u) * .07, .05, .5, .32, .2, col(s2 if i % 2 else s1, m.r.uniform(.92, 1.06)), lay, .035, .006, rz=-u * .12, skip='b')
    m.box(0, 2.5, -.28, 1.95, .05, .56, s1, lay, .01, skip='b'); m.box(0, .03, .07, 2.5, .13, .34, s2, lay, .03, .008, skip='b'); m.box(0, .03, -.28, 1.95, .05, .56, s1, lay, .01, skip='b')
    m = k('col_base'); m.box(0, .2, 0, 2.0, .4, 2.0, s1, lay, .06, .012, skip='d'); m.box(0, .5, 0, 1.86, .2, 1.86, s2, lay, .06, .006, skip='d'); m.box(0, .8, 0, 1.7, .4, 1.7, br, P['wl'], .05, skip='du')
    m = k('col_mid'); m.box(0, .5, 0, 1.7, 1.0, 1.7, br, P['wl'], .05, skip='du')
    for sx in (-1, 1):
        for sz in (-1, 1): m.box(sx * .8, .25, sz * .8, .26, .42, .26, s1, lay, .035, .008); m.box(sx * .8, .75, sz * .8, .2, .46, .2, s2, lay, .035, .008)
    m = k('col_cap'); m.box(0, -.8, 0, 1.7, .4, 1.7, br, P['wl'], .05, skip='du'); m.box(0, -.52, 0, 1.88, .2, 1.88, s2, lay, .05, .006); m.box(0, -.21, 0, 2.02, .42, 2.02, s1, lay, .07, .012, skip='u')
    m = k('beam'); m.box(0, -.2, 0, 2.02, .4, .4, P.get('wood', '#8a8078'), 'beam', .04, .008, skip='lru')
    m = k('bracket'); m.slab([(0, -1.1), (.16, -1.1), (.9, -.2), (.9, 0), (0, 0)], -.12, .12, s1, lay, .04, back=True)
    m = k('rail'); iron_rail(m, P.get('railc', IRON), tr)
    guard(k('guard'), P.get('railc', IRON), tr)
    m = k('step'); m.box(0, -.06, 0, 2.0, .12, 1.0, s1, lay, .035, .006)


def quoin(m, y0, h, s1, s2, lay):
    n = max(1, round(h / .34)); hh = h / n
    for i in range(n): m.box(0, y0 + (i + .5) * hh, .07, .56 if i % 2 else .44, hh - .012, .16, col(s1 if i % 2 else s2, m.r.uniform(.92, 1.08)), lay, .035, .006, skip='b')


def iron_leaf(m, P):
    c = P.get('door', '#5d6b78'); m.box(.98, 1.42, 0, 1.92, 2.74, .07, c, 'plate', .02, .006)
    for y in (.16, 1.0, 1.86, 2.68): m.box(.98, y, 0, 1.96, .14, .15, col(c, .72), 'plate', .02, .004)
    for x in (.09, 1.87): m.box(x, 1.42, 0, .15, 2.76, .15, col(c, .72), 'plate', .02, .004, grain='y')
    for x in (.09, 1.87, .7, 1.3):
        for y in (.16, 1.0, 1.86, 2.68):
            for z in (.076, -.076): m.bolt(x, y, z, .032, IRON2, 0 if z > 0 else PI)
    for y in (.55, 2.3): m.cyl(.0, y, 0, .06, .3, IRON2, 'plate', 8)
    m.ring(1.55, 1.42, .14, .14, .025, BRASS, seg=12); m.cyl(1.55, 1.42, .1, .03, .1, BRASS, 'paint', 8, rx=PI / 2)


def iron_rail(m, c, tr):
    m.box(0, .98, 0, 2.02, .06, .1, c, 'plate', .02, .002, skip='lr'); m.box(0, .14, 0, 2.02, .05, .06, c, 'plate', .015, .002, skip='lr')
    for i in range(8): m.cyl(-.88 + i * .25, .56, 0, .016, .82, c, 'paint', 5, 0)
    for i in range(4): m.ring(-.75 + i * .5, .8, 0, .11, .013, tr, seg=10, ts=4)
    m.cyl(-1.0, .52, 0, .045, 1.04, c, 'plate', 8); m.ball(-1.0, 1.1, 0, .075, tr, 'paint', 8, 6)


def industrial(k, P):
    c, c2, tr, pc = P['metal'], P['metal2'], P['trim'], P['pipe']
    m = k('base'); m.box(0, .5, .03, 1.98, 1.0, .05, c, 'plate', .012, .003, skip='bd'); m.box(0, .08, .07, 2.0, .16, .12, c2, 'plate', .02, skip='lrb'); m.box(0, 1.03, .06, 2.0, .09, .12, tr, 'paint', .02, skip='lrb')
    for i in range(5): m.bolt(-.8 + i * .4, .92, .055, .026, IRON2); m.bolt(-.8 + i * .4, .24, .055, .026, IRON2)
    m = k('crown'); m.box(0, -.06, .1, 2.0, .06, .24, c2, 'plate', .015, skip='lrb'); m.box(0, -.22, .03, 2.0, .3, .04, c2, 'plate', .01, skip='lrb'); m.box(0, -.38, .1, 2.0, .06, .24, c2, 'plate', .015, skip='lrb')
    for i in range(3): m.box(-.67 + i * .67, -.22, .1, .04, .28, .18, c2, 'plate', .01, skip='b')
    def I(m, y, h):
        m.box(0, y, .02, .34, h, .05, c2, 'plate', .012, grain='y', skip='bdu'); m.box(0, y, .1, .05, h, .14, c2, 'plate', .008, grain='y', skip='bdu'); m.box(0, y, .185, .34, h, .045, c, 'plate', .012, grain='y', skip='du')
    m = k('post_base'); I(m, .5, 1.0); m.box(0, .05, .11, .5, .1, .24, c2, 'plate', .015, skip='bd')
    for s in (-1, 1): m.bolt(s * .18, .1, .18, .035)
    for i in range(3): m.box(0, .35 + i * .22, .21, .345, .11, .01, '#d8b13c' if i % 2 == 0 else IRON, 'paint', .003, skip='b')
    m = k('post_mid'); I(m, .5, 1.0)
    for s in (-1, 1): m.bolt(s * .11, .25, .207, .024); m.bolt(s * .11, .75, .207, .024)
    m = k('post_cap'); I(m, -.5, 1.0); m.box(0, -.05, .11, .54, .1, .26, c2, 'plate', .015, skip='b')
    for s in (-1, 1): m.slab([(s * .17, -.5), (s * .5, -.1), (s * .17, -.1)][::s], .06, .14, c, 'plate', .01)
    m = k('panel_a')                                                # gauges on a board
    m.box(0, .95, .04, 1.3, 1.0, .05, c2, 'plate', .02, .004, skip='b')
    for x, y, r in ((-.38, 1.15, .2), (.12, 1.2, .15), (.45, 1.12, .12)): gauge(m, x, y, .07, r, tr)
    for i in range(3): m.tube([(-.38 + i * .4, .8, .08), (-.38 + i * .4, .4, .08), (-.38 + i * .4, .1, .06)], .025, pc)
    for i in range(3): m.box(-.35 + i * .3, .66, .08, .16, .1, .05, ['#c5463c', '#4f9a6a', '#d8b13c'][i], 'paint', .02)
    m = k('panel_b')                                                # pipes with a valve wheel
    for i, x in enumerate((-.62, -.36, .48)): m.cyl(x, 1.1, .11, [.09, .06, .11][i], 2.2, [pc, c, tr][i], 'plate', 10, .012, grain=True); [m.cyl(x, y, .11, [.12, .085, .145][i], .09, c2, 'plate', 10) for y in (.4, 1.4, 2.16)]
    m.tube([(-.36, .9, .12), (-.1, .9, .15), (.1, .9, .15), (.48, .9, .12)], .05, c, 'plate', 8); m.ring(.05, .9, .27, .16, .022, '#b8463a', seg=14); m.cyl(.05, .9, .2, .025, .14, IRON2, rx=PI / 2); [m.box(.05, .9, .27, .3, .025, .02, '#b8463a', bev=.005, rz=a) for a in (0, PI / 2)]
    m = k('panel_c'); vent(m, 0, 1.2, .03, 1.1, .7, c, c2)
    m = k('doorframe')
    for s in (-1, 1): m.box(s * 1.92, 1.5, 0, .22, 3.0, .56, c2, 'plate', .025, .003, grain='y', skip='d'); [m.bolt(s * 1.92, .4 + i * .55, .28, .035) for i in range(5)]
    m.box(0, 3.1, 0, 4.4, .36, .6, c2, 'plate', .03, .004)
    for i in range(10): m.box(-1.95 + i * .433, 3.1, .305, .43, .3, .012, '#d8b13c' if i % 2 else IRON, 'paint', .004, skip='b')
    m = k('leaf'); iron_leaf(m, {**P, 'door': P.get('door', '#7f8a86')})
    m = k('window')
    for s in (-1, 1): m.box(s * 1.04, 1.27, .04, .18, 2.7, .14, c2, 'plate', .02, grain='y', skip='b'); m.box(s * .97, 1.25, -.28, .05, 2.5, .56, c, 'plate', .01, grain='y', skip='b'); [m.bolt(s * 1.04, .3 + i * .5, .11, .028) for i in range(5)]
    m.box(0, 2.62, .05, 2.4, .2, .2, c2, 'plate', .02, skip='b'); m.box(0, 2.5, -.28, 1.95, .05, .56, c, 'plate', .01, skip='b'); m.box(0, .03, .06, 2.4, .1, .26, tr, 'plate', .02, skip='b'); m.box(0, .03, -.28, 1.95, .05, .56, c, 'plate', .01, skip='b')
    m = k('col_base'); m.box(0, .25, 0, 2.0, .5, 2.0, P['stone'], 'concrete', .06, .008, skip='d'); m.box(0, .75, 0, 1.6, .5, 1.6, c, 'plate', .04, skip='du')
    for i in range(4): m.push(0, 0, 0, 0, i * PI / 2); [m.box(-.8 + j * .4, .38, 1.006, .4, .18, .01, '#d8b13c' if j % 2 else IRON, 'paint', .003, skip='b') for j in range(5)]; m.pop()
    m = k('col_mid'); m.box(0, .5, 0, 1.6, 1.0, 1.6, c, 'plate', .04, skip='du')
    for sx in (-1, 1):
        for sz in (-1, 1): m.box(sx * .82, .5, sz * .82, .2, 1.0, .2, c2, 'plate', .02, grain='y', skip='du')
    for i in range(4): m.push(0, 0, 0, 0, i * PI / 2); m.box(0, .5, .81, 1.75, .12, .05, c2, 'plate', .015, skip='b', rz=.5); m.pop()
    m = k('col_cap'); m.box(0, -.6, 0, 1.6, .8, 1.6, c, 'plate', .04, skip='du'); m.box(0, -.1, 0, 2.02, .22, 2.02, c2, 'plate', .03)
    m = k('beam'); m.box(0, -.03, 0, 2.02, .05, .36, c2, 'plate', .01, skip='lru'); m.box(0, -.22, 0, 2.02, .36, .05, c2, 'plate', .008, skip='lr'); m.box(0, -.42, 0, 2.02, .05, .36, c2, 'plate', .012, skip='lr')
    m = k('bracket'); m.box(.5, -.55, 0, 1.4, .1, .1, c2, 'plate', .015, rz=.78)
    m = k('rail'); [m.cyl(0, y, 0, .032, 2.02, tr if y > .9 else c2, 'paint', 8, 0, rz=PI / 2, open=True) for y in (.98, .55)]; m.cyl(-1, .5, 0, .036, 1.0, c2, 'paint', 8); m.box(0, .09, 0, 2.02, .16, .025, c2, 'plate', .006, skip='lr'); m.box(-1, .02, 0, .16, .04, .16, c2, 'plate', .01)
    guard(k('guard'), c2, tr, 'paint')
    m = k('step'); m.box(0, -.03, 0, 2.0, .06, 1.0, c, 'plate', .012); [m.box(-.8 + i * .4, .006, 0, .2, .012, .9, col(c, 1.2), 'plate', .004) for i in range(5)]


def gauge(m, x, y, z, r, tr):
    m.cyl(x, y, z, r, .08, tr, 'paint', 14, .02, rx=PI / 2); m.cyl(x, y, z + .035, r * .82, .02, CREAM, 'paint', 14, 0, rx=PI / 2); a = m.r.uniform(-1.8, .9)
    for i in range(7): q = -2.2 + i * .73; m.box(x + math.sin(q) * r * .64, y + math.cos(q) * r * .64, z + .047, .012, r * .2, .006, IRON if i < 5 else '#c5463c', bev=0, rz=-q)
    m.box(x + math.sin(a) * r * .3, y + math.cos(a) * r * .3, z + .052, .018, r * .75, .008, '#c5463c', bev=.002, rz=-a)


def vent(m, x, y, z, w, h, c, c2):
    m.box(x, y, z, w, h, .03, '#1e1d28', bev=.005, skip='b')
    for s in (-1, 1): m.box(x + s * w / 2, y, z + .03, .08, h + .08, .08, c2, 'plate', .015, skip='b'); m.box(x, y + s * h / 2, z + .03, w + .08, .08, .08, c2, 'plate', .015, skip='b')
    n = int(h / .11)
    for i in range(n): m.box(x, y - h / 2 + (i + .5) * h / n, z + .035, w - .06, .075, .015, c, 'plate', .004, .003, rx=-.6)


def ward(k, P):
    a, b, tr, t = P['tile'], P['band'], P['trim'], P['paint']
    m = k('base'); m.box(0, .06, .035, 2.0, .12, .07, b, 'paint', .015, skip='lrb'); m.box(0, .66, .012, 2.0, 1.1, .03, a, 'wardtile', .004, skip='lrbdu'); m.box(0, 1.24, .03, 2.0, .1, .06, b, 'paint', .02, skip='lrb'); m.box(0, .94, .075, 2.0, .15, .05, tr, 'paint', .022, skip='lrb'); [m.box(s, .94, .03, .1, .1, .08, IRON2, bev=.01, skip='b') for s in (-.5, .5)]
    m = k('crown'); m.box(0, -.07, .05, 2.0, .14, .1, t, 'paint', .03, skip='lrb'); m.box(0, -.18, .03, 2.0, .08, .06, b, 'paint', .015, skip='lrb')
    m = k('post_base'); m.box(0, .12, .06, .52, .24, .14, b, 'paint', .02, skip='bd'); m.box(0, .62, .05, .44, .76, .1, a, 'wardtile', .02, skip='bdu')
    m = k('post_mid'); m.box(0, .5, .05, .44, 1.0, .1, t, 'plaster', .02, skip='bdu')
    m = k('post_cap'); m.box(0, -.6, .05, .44, .8, .1, t, 'plaster', .02, skip='bdu'); m.box(0, -.14, .07, .54, .28, .15, t, 'paint', .03, skip='b')
    m = k('panel_a')                                                # notice board full of paper
    m.box(0, .95, .03, 1.5, .95, .05, '#a8845c', 'paint', .01, skip='b'); [m.box(s * .76, .95, .045, .06, 1.02, .07, '#8d6a4a', 'beam', .015, grain='y', skip='b') for s in (-1, 1)]; [m.box(0, .95 + s * .49, .045, 1.58, .06, .07, '#8d6a4a', 'beam', .015, skip='b') for s in (-1, 1)]
    for i in range(9): x = -.58 + (i % 5) * .29 + m.r.uniform(-.04, .04); y = 1.18 - (i // 5) * .42 + m.r.uniform(-.05, .05); m.box(x, y, .062 + i * .001, .22, .3, .004, ['#efe8d2', '#e8c96a', '#9ecbd0', '#e8a49a', '#efe8d2'][i % 5], bev=0, rz=m.r.uniform(-.14, .14), skip='b'); m.ball(x, y + .11, .072, .018, '#c5463c', seg=6, rings=4); [m.box(x, y - .02 - j * .05, .066 + i * .001, .14, .014, .002, '#6a6470', bev=0, skip='b') for j in range(3)]
    m = k('panel_b')                                                # light box with an x-ray of something silly
    m.box(0, 1.0, .05, 1.3, .9, .1, tr, 'paint', .03, skip='b'); m.box(0, 1.0, .101, 1.16, .76, .01, '#cfe9ef', 'paint', 0, glow=POWER + .35, skip='blrud'); m.box(-.3, 1.0, .108, .44, .64, .004, '#2c4a5e', bev=0, skip='b'); m.box(.27, 1.0, .108, .5, .64, .004, '#2c4a5e', bev=0, skip='b'); bone(m, -.3, 1.0, .112, .34); duck2d(m, .27, .92, .112, .2, '#bfe6ee')
    m = k('panel_c'); vent(m, 0, 1.75, .02, .7, .36, t, tr)
    m.box(-.4, .8, .05, .5, .6, .1, tr, 'paint', .03, skip='b'); m.box(-.4, .8, .1, .16, .4, .01, '#c5463c', bev=.003, skip='b'); m.box(-.4, .8, .1, .4, .16, .01, '#c5463c', bev=.003, skip='b')
    m = k('doorframe')
    for s in (-1, 1): m.box(s * 1.93, 1.5, 0, .26, 3.0, .5, b, 'paint', .03, .003, grain='y', skip='d'); m.box(s * 1.78, 1.5, 0, .05, 3.0, .56, tr, 'paint', .01, skip='d')
    m.box(0, 3.08, 0, 4.2, .3, .5, b, 'paint', .03, .003); m.box(0, 3.42, .1, 1.7, .38, .2, tr, 'paint', .04); m.box(0, 3.42, .205, 1.56, .26, .01, '#7fe0c0', 'paint', 0, glow=NEON + .4, skip='blrud')
    m = k('leaf'); m.box(.97, 1.42, 0, 1.88, 2.74, .07, P['door'], 'paint', .02, .003); m.box(.97, .3, 0, 1.8, .44, .09, tr, 'plate', .012); m.box(.97, 1.25, 0, 1.8, .16, .11, tr, 'plate', .02); m.cyl(1.1, 1.98, 0, .34, .1, tr, 'paint', 18, .02, rx=PI / 2); m.cyl(1.1, 1.98, 0, .27, .115, '#24384a', 'paint', 18, 0, rx=PI / 2)
    for q in (.5, -.6): m.box(1.1, 1.98, .062, .5, .012, .004, '#8fb6c4', bev=0, rz=q)
    m = k('window'); hole(m, t, b, tr, 'paint')
    column_round(k, P['stone'], tr, 'wardtile', a); m = k('beam'); m.box(0, -.16, 0, 2.02, .32, .34, t, 'plaster', .03, skip='lru')
    m = k('bracket'); m.box(.4, -.4, 0, 1.1, .08, .08, tr, bev=.02, rz=.78); m = k('rail'); chrome_rail(m, tr, b); guard(k('guard'), tr, b, 'paint'); m = k('step'); m.box(0, -.05, 0, 2.0, .1, 1.0, a, 'terrazzo', .02)


def bone(m, x, y, z, l, c='#d7f0f2'):
    m.box(x, y, z, l * .2, l, .004, c, bev=0, skip='b')
    for s in (-1, 1): [m.cyl(x + t * l * .13, y + s * l * .5, z, l * .14, .005, c, seg=8, bev=0, rx=PI / 2) for t in (-1, 1)]


def duck2d(m, x, y, z, s, c, layer='paint', beak='#e8a24a', th=.006, glow=0.0):
    """Our crest. The duck looks left and thinks little of you."""
    m.lathe([(0, -th / 2), (1, -th / 2), (1, th / 2), (0, th / 2)], c, layer, 14, x + s * .1, y, z, PI / 2, 0, 0, glow, False, sq=1) if 0 else None
    def disc(cx, cy, rx, ry, cc, dz=0.0): P = [(cx + math.cos(a) * rx, cy + math.sin(a) * ry) for a in [2 * PI * i / 14 for i in range(14)]]; m.slab(P, z - th / 2, z + th / 2 + dz, cc, layer, .001, glow)
    disc(x + s * .12, y - s * .1, s * .72, s * .42, c); disc(x - s * .38, y + s * .5, s * .32, s * .31, c, .001); m.slab([(x - s * .6, y + s * .38), (x - s * .62, y + s * .58), (x - s * .98, y + s * .5), (x - s * 1.0, y + s * .38)][::-1], z, z + th + .001, beak, layer, .001, glow)
    m.slab([(x + s * .62, y + s * .1), (x + s * 1.0, y + s * .34), (x + s * .8, y - s * .14)][::-1], z, z + th, c, layer, .001, glow); disc(x - s * .44, y + s * .56, s * .06, s * .06, IRON, .003)


def chrome_rail(m, c, c2):
    m.cyl(0, .97, 0, .045, 2.02, c, 'paint', 10, 0, rz=PI / 2, open=True); m.cyl(0, .5, 0, .025, 2.02, c, 'paint', 8, 0, rz=PI / 2, open=True); m.cyl(-1, .48, 0, .04, .96, c, 'paint', 10); m.cyl(-1, .03, 0, .1, .06, c2, 'paint', 12)


def column_round(k, st, tr, lay, c, n=16):
    """For 2x2 m solid cells: a fat round column on a square plinth."""
    m = k('col_base'); m.box(0, .15, 0, 2.0, .3, 2.0, st, 'ashlar', .05, .006, skip='d'); m.lathe([(.98, .3), (.98, .42), (.9, .5), (.9, .56), (.96, .62), (.84, .72), (.84, 1.0)], tr, 'paint', n); m.shade_y = None
    m = k('col_mid'); m.lathe([(.84, 0), (.84, 1.0)], c, lay, n, var=0)
    m = k('col_cap'); m.lathe([(.84, -1.0), (.84, -.6), (.9, -.54), (.9, -.48), (.86, -.44), (.98, -.22), (.98, -.22), (.98, -.16)], tr, 'paint', n); m.box(0, -.08, 0, 2.02, .18, 2.02, st, 'ashlar', .04)
