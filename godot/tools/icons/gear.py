"""Cutlery, gloves, crates and pickups, front or side on."""
from icons import Icon, star
from icons_b import coin


class Cutlery(Icon):
    """Tilt the entire sticker, including both silhouette passes."""
    def svg(self):
        header, art = super().svg().split(">", 1)
        return header + '><g transform="translate(2 0) rotate(-33 32 32)">' + art.replace('</svg>', '</g></svg>')


def cutlery(out):
    def knife(name, grip, cap='grey'):
        i = out['knife_' + name] = Cutlery()
        i.c(52, 30, 5, cap, 3).dot(52, 30, 2.4)
        i.r(30, 24, 21, 12, 3, grip)
        i.s_('M32 31H49V34H32Z', 'ink', .23)
        i.r(28, 23, 5, 14, 2, cap, 2.8)
        if name != 'flip':
            i.l('M38 28V32M43 28V32', 'ink', 2.5)
        return i

    i = knife('huntsman', 'red', 'gold')
    i.c(16, 30, 15, 'grey').s_('M4 29Q6 16 21 18Q10 19 7 31Z', 'white')
    i.l('M16 30H31', 'ink', 5).dot(16, 30, 3, 'gold')
    for x, y in [(9, 25), (17, 21), (24, 25), (9, 35), (17, 39), (24, 35)]:
        i.dot(x, y, 2, 'dark')
    i = knife('flip', 'teal', 'gold')
    i.p('M2 30L20 24H28V36H20Z', 'gold').s_('M9 30H26V34H20Z', 'dgold')
    i.r(35, 26, 13, 9, 1, 'paper', 2).l('M36 27L42 31L47 27', 'dred', 2)
    i = knife('gut', 'green')
    i.r(12, 22, 8, 24, 2, 'grey').r(10, 37, 12, 12, 3, 'green')
    i.p('M28 25H21L15 16L6 18L3 24L11 23L12 29L5 31V38L14 35H28Z', 'grey')
    i.c(21, 30, 6, 'dark', 3).dot(21, 30, 2.5, 'gold')
    i = knife('gold', 'gold', 'pink')
    i.p('M30 22L19 19Q4 21 5 45Q15 35 30 36Z', 'gold')
    i.s_('M8 36Q11 21 22 22Q14 24 8 36Z', 'white')
    i.e(21, 29, 7, 4, 'orange', 2.4, -12).r(21, 25, 7, 7, 1, 'purple', 2.3, 45)
    forged(out)


def forged(out):
    """The knives on the reel: the same outlines as tools/blender/arms_blades.py, point left, edge down."""
    i = out['knife_bowie'] = Cutlery()
    i.p('M29 22H15Q10 27 1 27Q4 36 12 38H29Z', 'grey').s_('M4 29Q8 36 13 36H28V32H14Q8 32 4 29Z', 'white')
    i.l('M15 26H27', 'dgrey', 2.4)
    i.p('M31 23H50L57 21V39L50 37H31Z', 'brown').r(54, 20, 6, 20, 2, 'gold', 3)
    i.r(28, 14, 5, 32, 2, 'gold', 3).dot(38, 30, 2, 'gold').dot(48, 30, 2, 'gold')
    i = out['knife_falchion'] = Cutlery()
    i.p('M29 22H14Q8 26 1 22Q2 38 12 45Q20 42 29 37Z', 'orange')
    i.s_('M29 22H14Q8 26 1 22Q2 26 4 29Q9 31 15 28Q22 25 29 27Z', 'dred').s_('M5 33Q8 40 12 43Q20 40 28 36V32Q20 34 14 37Q8 37 5 33Z', 'white')
    i.r(32, 24, 20, 12, 3, 'dark').l('M37 25L34 35M42 25L39 35M47 25L44 35', 'red', 2.6)
    i.c(55, 30, 7, 'gold').dot(55, 30, 3, 'dred').p('M27 14H33V46H26L28 38V22Z', 'gold', 3)
    i = out['knife_m9'] = Cutlery()
    i.c(29, 13, 5, 'grey').dot(29, 13, 1.8)
    i.p('M28 24L26 19L23 24L21 19L18 24L16 19L13 24Q8 31 1 32Q8 38 15 38H28Z', 'dblue', 3)
    i.s_('M4 33Q9 37 15 36.5H27V33H14Q9 34 4 33Z', 'white').e(21, 28, 4.6, 2.8, 'dteal', 0).e(21, 28, 2.2, 1.3, 'cyan', 0)
    i.r(32, 24, 23, 12, 2, 'dblue').l('M37 25V35M42 25V35M47 25V35', 'ink', 2.4).r(53, 22, 7, 16, 2, 'grey', 3).r(27, 18, 5, 27, 2, 'grey', 3)
    i = out['knife_butterfly'] = Cutlery()
    i.p('M29 23H12Q6 25 1 31Q8 37 14 37H29Z', 'dpurple').s_('M4 32Q9 36 14 35.5H28V32.5H13Q8 33 4 32Z', 'white')
    for x, c in [(23, 'purple'), (17.5, 'magenta'), (12, 'orange')]:
        i.s_(f'M{x-2} 25H{x+2}L{x+3} 28L{x+1} 31H{x-3}L{x-3.4} 28Z', c)
    i.r(55, 23, 5, 14, 2, 'gold', 3)
    for y in (19, 31):
        i.r(27, y, 31, 10, 3, 'purple')
        for x in (32, 39, 46, 53):
            i.dot(x, y + 5, 2.5, 'gold').dot(x, y + 5, 1.3)
    i = out['knife_karambit'] = Cutlery()
    i.p('M31 20Q14 16 7 28Q3 39 10 50Q12 40 20 37Q26 35 31 36Z', 'green')
    i.s_('M9.5 46Q12 38 19 35Q25 33 30 34.5V31Q19 31 13 36Q9.5 40 9.5 46Z', 'white').l('M28 25L22 27L19 24L14 29L11 28L8 36', 'gold', 2.4)
    i.r(31, 22, 19, 14, 4, 'dteal').l('M36 29H46', 'gold', 2.4).c(54, 29, 8, 'gold').c(54, 29, 3.6, 'white', 2.6).r(28, 19, 5, 19, 2, 'gold', 3)

def gloves(out):
    for key, leather, cuff in [
        ('plain', 'brown', 'dbrown'), ('wraps', 'paper', 'white'), ('driver', 'orange', 'dbrown'),
        ('moto', 'dark', 'red'), ('specialist', 'dgreen', 'dark'), ('bloodhound', 'dred', 'dpurple'),
        ('sport', 'pink', 'teal'), ('hydra', 'red', 'dred'), ('midas', 'gold', 'dgold')
    ]:
        i = out['glove_' + key] = Icon()
        i.p('M20 47L8 32Q6 26 11 25Q14 24 19 31L16 15C15 8 23 7 25 13L28 23V10C28 4 36 4 37 10L38 23L40 13C41 6 49 8 49 15L47 25L50 21C54 16 60 20 57 27L48 46Z', leather)
        i.s_('M22 43Q44 45 49 29L55 25L47 45H22Z', 'ink', .22)
        i.r(18, 45, 31, 11, 3, cuff)
        i.l('M24 50H42', 'gold' if key in ('midas', 'plain', 'specialist') else 'white', 3)
        if key == 'plain':
            i.r(24, 27, 20, 12, 2, 'dbrown', 2.6)
            i.l('M28 31H39', 'dgold', 2.4)
        if key == 'wraps':
            i.s_('M18 15Q19 9 23 14L25 21H19ZM30 17V10Q32 5 35 10V17ZM40 20L42 13Q45 9 47 14L46 20Z', 'orange')
            i.l('M23 28L47 24M21 31L47 37M26 42L44 37', 'dpaper', 4)
        if key == 'driver':
            for x in range(24, 49, 7):
                i.dot(x, 29, 2.6)
            i.r(24, 35, 19, 5, 2, 'paper', 2.5)
        if key == 'moto':
            for x in range(20, 45, 7):
                i.r(x, 25, 7, 13, 3, 'red', 2.2)
            i.l('M24 41H43', 'grey', 3)
        if key == 'specialist':
            for x in range(20, 45, 7):
                i.r(x, 21, 7, 8, 2, 'teal', 2.2)
            i.c(34, 36, 6, 'white', 2.6).dot(34, 36, 3.4, 'red')
        if key == 'bloodhound':
            i.c(34, 32, 11, 'red', 3).c(34, 32, 7, 'ink', 1)
            i.s_('M29 27L34 28L39 27L36 32L34 29L32 33ZM30 36L33 33L35 37L38 34L38 37L33 38Z', 'paper')
        if key == 'sport':
            i.l('M24 26L34 30L45 26', 'teal', 5).l('M24 33L34 37L45 33', 'white', 4)
        if key == 'hydra':
            i.r(21, 24, 26, 18, 4, 'dred', 2.6)
            i.dot(29, 32, 5, 'white').dot(39, 32, 5, 'white').dot(30, 32, 2).dot(38, 32, 2)
            i.l('M23 25L34 29L45 25M30 39L34 37L38 39')
        if key == 'midas':
            i.p('M21 30L34 20L47 30L34 42Z', 'red', 3)
            i.s_('M25 30L34 23L39 27Z', 'white').s_('M34 39V31L43 30Z', 'dred')


def parcel(i):
    i.r(10, 20, 44, 33, 3, 'brown').r(8, 12, 48, 13, 3, 'dpaper')
    for x in (15, 42):
        i.r(x, 12, 7, 41, 1, 'teal', 2.5)
    i.s_('M24 38L32 29L40 38H35V47H29V38Z', 'white')


def draw(out):
    cutlery(out)
    gloves(out)
    i = out['crate_knife'] = Icon()
    i.p('M8 35L16 14H48L56 35Z', 'brown')
    i.r(19, 8, 9, 32, 4, 'grey', rot=-14)
    i.tube('M34 34L41 11M33 10L32 18Q33 27 46 21L49 13', 'white', 3.5)
    i.r(8, 32, 48, 22, 3, 'orange').r(23, 39, 18, 7, 3, 'gold', 3)
    i = out['crate_glove'] = Icon()
    i.p('M9 30H55L50 55H14Z', 'blue')
    i.p('M23 36L11 23Q9 16 20 20L19 13C18 5 38 4 41 15L46 29Z', 'red')
    i.r(7, 30, 50, 9, 3, 'cyan')
    i.l('M23 46H41', 'white', 4)
    parcel(out.setdefault('crate_drop', Icon()))
    i = out['powerup_crate'] = Icon()
    parcel(i)
    i.p('M48 7Q63 25 50 28Q35 28 48 7Z', 'cyan', 3)
    for key, color in [('maxammo', 'teal'), ('insta', 'red'), ('double', 'gold'), ('nuke', 'orange'),
                       ('carpenter', 'blue'), ('zoomies', 'purple'), ('firesale', 'dpink'), ('gum', 'green')]:
        i = out['powerup_' + key] = Icon()
        i.p('M11 31H53L47 55H17Z', color)
        i.s_('M36 36H50L46 53H34Z', 'ink', .19)
        i.r(9, 26, 46, 10, 3, 'paper', 3)
        i.poly(star(32, 45, 9, 4.6, 5), 'white', 2.4)
        if key == 'maxammo':
            for x, y in [(16, 13), (27, 6), (38, 13)]:
                i.p(f'M{x} 30V{y+7}l5 -7 5 7V30Z', 'gold', 3)
        if key == 'insta':
            i.r(26, 9, 8, 24, 2, 'dpaper', 3, 24)
            i.r(17, 9, 33, 15, 3, 'red', 3.4, 24).l('M36 12L32 21', 'paper', 6)
        if key == 'double':
            for x, y in [(23, 21), (41, 16)]:
                coin(i, x, y, 11, False).poly(star(x, y, 6, 3, 5), 'paper', 1)
        if key == 'nuke':
            i.p('M19 29V21C19 4 45 4 45 21V29Z', 'red').l('M23 20H41', 'pink', 4)
            i.tube('M9 12L13 17M55 12L51 17', 'gold', 3)
        if key == 'carpenter':
            i.p('M12 26L39 7L47 17L39 25L35 22L34 28L28 27L25 32Z', 'grey')
            i.r(37, 9, 17, 11, 3, 'orange', 3, 47)
        if key == 'zoomies':
            i.p('M36 5L17 22H29L24 33L47 15H35L41 5Z', 'gold')
            i.poly(star(47, 25, 6, 2, 4), 'pink', 2)
        if key == 'firesale':
            i.r(14, 8, 36, 23, 6, 'dred', 3.4, -10)
            i.l('M28 28L36 11', 'paper', 4).dot(23, 16, 3, 'white').dot(41, 23, 3, 'white')
        if key == 'gum':
            i.r(18, 11, 28, 20, 4, 'skin', 3)
            i.r(26, 14, 11, 17, 5, 'green', 2.6, 21).r(17, 6, 30, 9, 3, 'teal', 3)
