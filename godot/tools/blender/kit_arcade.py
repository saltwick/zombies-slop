"""One upright per square metre. Run this file with Python to paint the atlas, kit.sh common for the woodwork."""
from math import pi

# title, trim, body, second ink, controls
GAMES = [
    ('HONK!', '#ffdd46', '#117979', '#3effbf', 'stick'),
    ('TOW JAM', '#ff5656', '#732456', '#ffc43f', 'wheel'),
    ('FLOSS', '#61faff', '#2647a9', '#ff74bb', 'stick'),
    ('NO ROOM', '#b1ff57', '#542574', '#ff68dd', 'buttons'),
    ('QUACK OPS', '#ff8b32', '#205571', '#6cecff', 'guns'),
    ('SOFA FALL', '#fc70dd', '#803344', '#ffdc60', 'stick'),
    ('BAG RAGE', '#ff763f', '#393482', '#ffcb41', 'stick'),
    ('PAY CUT', '#75ffbc', '#135260', '#ffde70', 'dials'),
    ('ROT BASH', '#d6ff35', '#782455', '#ff609b', 'mallet'),
    ('CRAB CAKE', '#ff4b72', '#2d6f7c', '#fff384', 'stick'),
    ('BUG BITE', '#c598fc', '#42307b', '#b4ff42', 'ball'),
    ('CHECK OUT', '#5bdafa', '#9b3042', '#ffcd34', 'dial'),
]

DARK, BLACK, SILVER = '#29253f', '#11152a', '#c3bfd2'


def cabinets(k):
    from kit_lib import POWER, col
    for i, (_, trim, body, ink, control) in enumerate(GAMES):
        m, art = k(f'game{i}'), k(f'game_art{i}')

        def print_face(x, y, z, w, h, u, v, du, dv, kind=0, rx=0, ry=0):
            art.push(x, y, z, rx, ry)
            corners = [(0, 1), (1, 1), (1, 0), (0, 0)]
            art.face([((a - .5)*w, (.5 - b)*h, 0) for a, b in corners], col('#ffffff'), 'paint', kind,
                     uvs=[(u + a*du, i*128 + v + b*dv) for a, b in corners])
            art.pop()

        # Profile from the foot to the lip of the marquee. Each strip has its own front edge.
        hood = [.84, .91, .79][i % 3]
        profile = [(0, .8), (.68, .8), (.81, .98), (.955, .994), (1.02, .78),
                   (1.11, .694), (1.56, .644), (1.69, hood), (1.964, hood), (2, hood - .045)]
        for s in (-1, 1):
            for (a, z), (b, t) in zip(profile, profile[1:]):
                def quad(points, color, glow=0):
                    m.face(points[::s], col(color), 'paint', glow)
                x, r = s*.489, s*.45
                quad([(x, a, z), (x, a, .006), (x, b, .006), (x, b, t)], body)
                quad([(r, a, .006), (r, a, z), (r, b, t), (r, b, .006)], DARK)
                quad([(r, a, z), (x, a, z), (x, b, t), (r, b, t)], trim, POWER + .13)
            m.face([(s*x, 2, z) for x, z in [(.45, .006), (.45, hood-.045), (.489, hood-.045), (.489, .006)][::s]],
                   col(body), 'paint')
            m.push(s*.489, 1.808, .348, ry=s*pi/2)
            for j in range(3):
                m.box(0, .055-j*.056, .002, .38-j*.059, .025, .008, DARK, bev=0)
            for x in (-.25, .25):
                m.nail(x, -.016, .001, .012, SILVER)
            m.pop()
            print_face(s*.493, 1.05, .33, .6, 1.05, 1282, 2, 124, 124, ry=s*pi/2)
        m.box(0, .426, .394, .907, .715, .766, body, bev=.014)
        m.box(0, .055, .391, .937, .11, .768, BLACK, bev=.012, skip='d')
        print_face(0, .45, .781, .888, .664, 1410, 2, 124, 124)
        m.box(0, .47, .79, .322, .465, .046, BLACK, bev=.015)
        m.box(0, .47, .816, .284, .427, .019, '#464358', 'plate', .007)
        for s in (-1, 1):
            x = s*.065
            m.box(x, .558, .83, .097, .128, .019, BLACK, bev=0)
            m.box(x, .558, .844, .068, .096, .015, '#ff5f35', bev=.005, glow=POWER + .4)
            m.box(x, .565, .854, .013, .065, .009, BLACK, bev=0)
            m.box(x, .364, .833, .082, .066, .021, BLACK, bev=0)
            m.box(x, .334, .848, .093, .016, .031, SILVER, bev=0)
        m.bolt(0, .444, .826, .018, SILVER)
        # Monitor, recessed glass and a lip over the speaker.
        m.box(0, 1.368, .229, .911, .781, .445, BLACK, bev=0)
        m.push(0, 1.344, .532, -.12)
        m.box(0, 0, 0, .904, .722, .204, DARK, bev=.03)
        m.box(0, 0, .099, .801, .634, .026, ink, bev=.01)
        m.box(0, 0, .112, .782, .616, .026, BLACK, bev=.012)
        m.pop()
        print_face(0, 1.36, .66, .739, .556, 1, 1, 126, 94, 2, rx=-.12)
        m.box(0, 1.844, hood/2-.014, .918, .312, hood-.047, BLACK, bev=.02)
        print_face(0, 1.854, hood-.031, .891, .225, 1026, 2, 252, 60, 1)
        m.box(0, 1.983, hood-.048, .923, .031, .036, trim, bev=.007, glow=POWER+.12)
        for s in (-1, 1):
            for j in range(5):
                m.box(s*(.233 + j*.031), 1.712, hood-.035, .013, .035, .01, SILVER, bev=0)
        m.box(0, .854, .481, .908, .185, .953, body, bev=.018)
        m.box(0, .833, .956, .746, .093, .018, BLACK, bev=.006)
        print_face(0, .833, .971, .72, .078, 1026, 69, 252, 46)
        m.push(0, .966, .792, .135)
        m.box(0, -.031, 0, .914, .079, .403, DARK, bev=.016)
        m.box(0, -.029, .201, .886, .055, .012, trim, bev=.005, glow=POWER+.12)
        controls(m, control, trim, ink, POWER)
        m.pop()


def controls(m, kind, trim, ink, power):
    def button(x, z, color):
        m.cyl(x, .016, z, .044, .02, BLACK, seg=8, bev=0)
        m.cyl(x, .032, z, .034, .023, color, seg=8, bev=.006, glow=power+.22)

    if kind == 'wheel':
        m.push(-.055, .111, .069, -.81)
        m.cyl(0, 0, -.071, .047, .142, BLACK, seg=8, rx=pi/2, bev=0)
        m.ring(0, 0, 0, .155, .024, trim, seg=16, ts=5)
        for a in (-.24, pi+.24, -pi/2):
            m.push(rz=a)
            m.box(.101, 0, 0, .106, .038, .026, SILVER, bev=0)
            m.pop()
        m.cyl(0, 0, .007, .061, .045, BLACK, seg=9, rx=pi/2)
        m.bolt(0, 0, .031, .034, ink)
        m.pop()
        m.cyl(.283, .068, .036, .019, .133, SILVER, seg=6, bev=0)
        m.ball(.283, .14, .036, .044, BLACK, seg=8, rings=4)
    elif kind == 'guns':
        for s, c in [(-1, trim), (1, ink)]:
            x = s*.212
            m.tube([(x+s*.048, .073, .079), (x+s*.102, .022, .192),
                    (x+s*.127, -.206, .218), (x+s*.19, -.151, .205), (x+s*.19, .012, .151)], .012, BLACK, seg=5)
            m.push(x, 0, .01, ry=s*.68)
            m.cyl(0, .035, .077, .064, .066, BLACK, seg=8, bev=.009)
            m.box(0, .085, .079, .063, .161, .066, SILVER, rx=.25)
            m.box(0, .15, .013, .088, .086, .23, c, bev=.015, rx=-.14, glow=power+.07)
            m.cyl(0, .13, -.116, .036, .065, BLACK, seg=8, rx=pi/2)
            m.box(0, .205, .074, .035, .024, .042, BLACK, bev=.005)
            m.box(0, .089, .011, .028, .052, .025, c, bev=.004)
            m.box(0, .165, .132, .05, .036, .012, DARK, bev=0)
            m.pop()
    elif kind == 'mallet':
        m.box(0, .022, .044, .25, .025, .197, BLACK, bev=.012)
        m.cyl(0, .05, .044, .09, .048, ink, seg=12, bev=.01, glow=power+.25)
        m.cyl(.208, .091, .028, .029, .343, SILVER, seg=8, rz=1.03, bev=0)
        m.cyl(.309, .031, .028, .038, .114, DARK, seg=8, rz=1.03, bev=.006)
        m.cyl(.07, .18, .028, .087, .207, trim, seg=10, rz=-.54)
        m.cyl(.07, .18, .028, .092, .093, DARK, seg=10, rz=-.54, bev=0)
    elif kind == 'buttons':
        for j, x in enumerate((-.245, -.115, .173, .29)):
            button(x, .055, [ink, trim, '#ff4949', '#ffc323'][j])
    else:
        for s in ([-1, 1] if kind == 'dials' else [-1]):
            x = s*.21
            m.cyl(x, .022, .04, .084, .035, BLACK, seg=10, bev=0)
            if kind == 'stick':
                m.cyl(x, .085, .04, .017, .116, SILVER, seg=7, bev=0)
                m.cyl(x, .046, .04, .058, .024, trim, seg=8, bev=.004, r2=.032)
                m.ball(x, .148, .04, .054, ink, seg=8, rings=5, glow=power+.1)
            elif kind == 'ball':
                m.ball(x, .033, .04, .078, trim, seg=10, rings=5, glow=power+.25)
            else:
                m.cyl(x, .065, .04, .067, .071, trim, seg=10, bev=.009)
                m.box(x, .101, .014, .014, .006, .046, BLACK, bev=0)
        if kind != 'dials':
            for j, c in enumerate((trim, ink, '#ff5249')):
                button(.066 + j*.117, .031 + (j-1)**2*.037, c)


if __name__ == '__main__':
    from arcade_art import paint
    paint(GAMES)
