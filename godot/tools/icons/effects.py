"""Entity effects, ground effects and combinations."""
from icons import Icon, BOLT, star
from icons_a import flame, flake


def ice(i):
    i.p('M7 35L24 25H47L57 33L51 49L29 55L9 48Z', 'dcyan')
    i.p('M7 35L24 25H47L57 33L48 41L27 45Z', 'cyan', 3)
    i.s_('M14 36L28 27H36L21 39ZM28 41L43 27H47L34 40Z', 'white')
    i.l('M27 46L29 54M48 42L50 48', 'ink', 2.5)


def waves(i):
    i.p('M7 32Q13 37 20 31Q27 37 33 31Q40 37 46 31Q52 36 57 32V50Q51 55 46 50Q39 56 33 50Q26 56 20 50Q13 55 7 50Z', 'blue')
    i.l('M12 42Q16 44 20 40Q27 46 33 40Q40 46 46 40L52 43', 'white', 3.6)


def drop(i, x=32, y=8):
    i.p(f'M{x} {y}q10 13 10 18a10 10 0 0 1 -20 0q0 -5 10 -18Z', 'blue')
    i.l(f'M{x-5} {y+16}q-1 5 4 6', 'white', 3)


def halo(i, y=15):
    i.e(32, y, 20, 7, 'gold').e(32, y, 12, 2, 'ink', 1)


def dome(i, color='teal'):
    i.p('M7 47C7 10 57 10 57 47Q32 55 7 47Z', color)
    i.s_('M9 43Q33 49 55 42L55 46Q32 53 9 46Z', 'dteal')
    i.l('M15 36Q17 30 22 29', 'white', 4)


def spark(i):
    i.p('M36 6L19 26H30L25 43L47 19H36L43 6Z', 'gold')


def cloud(i, color):
    i.p('M16 49C4 48 3 30 15 28C12 13 33 7 39 20C47 16 55 24 51 33C63 41 53 54 42 49Q29 59 16 49Z', color)


def draw(output):
    def new(key):
        output[key] = Icon()
        return output[key]

    # Familiar status marks, with no ground line. Use the UI kit's exact
    # silhouettes where these effects already appear in the HUD.
    from icons_a import draw as kit
    base = kit()
    for key in ('frozen', 'wet', 'flattened', 'marked'):
        output['status_' + key] = base[key]
    i = new('status_burning')
    flame(i, 0, 4, .95, 'red', 'gold')
    i.p('M45 7Q54 15 49 21Q40 20 45 7Z', 'orange', 3)
    flake(new('status_chilled'), r=21)
    i = new('status_shocked')
    i.p(BOLT, 'gold').s_('M30 38L39 31L28 47Z', 'dgold')
    i.tube('M12 18L17 22M47 42L52 46', 'orange', 3)
    i = new('status_tiny')
    i.p('M8 16L16 8L25 17L30 12V30H12L17 25Z', 'gold')
    i.p('M56 48L48 56L39 47L34 52V34H52L47 39Z', 'gold')
    i.c(44, 20, 9, 'skin').dot(41, 20, 2).dot(47, 20, 2)
    i = new('status_pinned')
    i.p('M10 54L26 28L36 38Z', 'grey')
    i.p('M15 25Q20 19 28 23L39 14L36 10L43 6L58 21L54 28L50 25L41 36Q45 44 39 49Z', 'red')
    i.s_('M32 39L51 21L54 25L50 23L39 36L39 46Z', 'dred')
    i.l('M23 26L29 32', 'white', 3)
    i = new('status_blinded')
    i.p('M6 32Q32 -1 58 32Q32 65 6 32Z', 'white').c(32, 32, 10, 'teal').dot(32, 32, 5)
    i.tube('M13 53L51 11', 'red', 6)
    i = new('status_tripped')
    i.c(47, 43, 9, 'skin').dot(50, 40, 2)
    i.tube('M12 30L24 24L36 37L21 42L13 51M24 25L32 10M35 36L47 23', 'orange', 6)

    i = new('surface_ice')
    ice(i)
    i.poly(star(42, 19, 11, 4, 4), 'white', 3)
    i = new('surface_water')
    i.p('M8 34Q18 32 22 21Q32 6 49 18Q35 16 37 29L51 36L10 40Z', 'cyan')
    waves(i)
    i = new('surface_live_water')
    waves(i)
    spark(i)
    i = new('surface_fire')
    i.p('M7 51Q7 38 13 24Q15 33 21 34Q30 21 28 9Q44 18 40 33Q48 32 50 20Q59 37 57 51Z', 'orange')
    i.s_('M14 49Q14 43 17 40L24 45L33 29L40 44L49 36L51 49Z', 'gold')
    i = new('surface_holy')
    i.e(32, 44, 25, 10, 'gold').e(32, 44, 15, 4, 'white', 2.6)
    i.poly(star(32, 24, 17, 6, 4), 'white')
    i = new('surface_holy_fire')
    i.e(32, 48, 25, 7, 'gold').e(32, 48, 17, 3, 'white', 2.5)
    flame(i, 6, 1, .81, 'red')
    i.poly(star(32, 33, 9, 3.5, 4), 'white', 2.5)
    i = new('surface_hole')
    i.e(32, 34, 25, 15, 'purple').e(32, 35, 18, 9, 'ink', 2)
    i.l('M18 27Q26 22 36 23', 'magenta', 3)
    i = new('surface_steam')
    i.tube('M15 49C27 34 5 36 17 19M32 52C47 33 19 32 33 10M48 49C60 34 39 36 50 19', 'white', 5)
    i = new('surface_gas')
    cloud(i, 'green')
    i.l('M18 29L25 36M18 36L25 29M36 29L43 36M36 36L43 29M27 44Q30 40 34 44')
    i.c(49, 11, 4, 'skin', 3)
    i = new('surface_bubble')
    i.c(32, 32, 23, 'teal').s_('M43 14Q58 42 26 52Q49 56 53 35Q54 21 43 14Z', 'dteal')
    i.l('M16 29Q17 21 26 17', 'white', 5).dot(17, 38, 2.5, 'white')
    i = new('surface_tesla_dome')
    dome(i)
    spark(i)
    i = new('surface_flame_dome')
    dome(i)
    flame(i, 10, 0, .72)

    i = new('react_steam_bath')
    flame(i, -2, 1, .91)
    i.p('M33 32L47 26L57 36L54 52L37 54L29 46Z', 'cyan')
    i.s_('M35 33L46 29L32 45Z', 'white')
    i.tube('M46 19Q40 15 46 9', 'white', 3)
    i = new('react_live_water')
    drop(i, 20, 12)
    waves(i)
    i.p('M43 7L28 31H38L32 49L54 22H44L50 7Z', 'gold')
    i = new('react_big_freeze')
    waves(i)
    flake(i, 32, 24, 16)
    i = new('react_water_on_ice')
    ice(i)
    drop(i, 31, 6)
    i = new('react_fanned_flames')
    flame(i, 13, 2, .94)
    i.tube('M10 23H24Q32 22 28 15M7 34H34M13 45H22', 'white', 4)
    i = new('react_splash')
    waves(i)
    i.p('M12 30Q4 14 17 5Q15 17 25 26ZM52 30Q60 14 47 5Q49 17 39 26Z', 'cyan', 3)
    drop(i, 32, 2)
    i = new('thunder')
    i.p('M37 24L22 42H33L25 60L48 36H37L45 24Z', 'gold')
    i.p('M16 34C5 33 3 19 14 16C13 3 32 0 38 11C47 7 55 15 51 23C58 30 50 38 42 34Z', 'purple')
    i.l('M17 23Q17 14 26 13', 'white', 4)
    i.tube('M5 44Q10 50 8 57M59 43Q54 49 56 57', 'white', 4)
    i = new('react_holy_fire')
    flame(i, 5, 10, .84)
    halo(i, 14)
    i = new('react_fire_on_holy')
    i.p('M32 44C20 45 9 40 6 20Q19 20 32 34Q45 20 58 20C55 40 44 45 32 44Z', 'white')
    flame(i, 9, 0, .72)
    halo(i, 49)
    i = new('react_hole_geyser')
    i.e(32, 47, 25, 10, 'purple').e(32, 47, 19, 5, 'ink', 1)
    i.p('M24 48L12 16L25 25L30 6L39 25L52 13L40 48Z', 'orange')
    i.s_('M29 48L25 34L32 38L37 30L35 48Z', 'gold')
    i = new('react_gas_bang')
    cloud(i, 'green')
    i.poly(star(30, 30, 24, 11, 7), 'red', 3)
    flame(i, 17, 17, .42, 'gold', 'white')
    i = new('react_tesla_dome')
    i.c(31, 33, 22, 'cyan').l('M16 29Q18 21 24 20', 'white', 4)
    i.p('M41 7L21 35H33L26 56L52 26H39L49 7Z', 'gold')
    i = new('react_flaming_dome')
    i.p('M17 48Q4 39 13 20L22 28Q31 17 27 6Q45 12 43 26L52 14Q61 38 47 48Z', 'red')
    i.s_('M21 36L32 20L39 33L47 28L44 38Z', 'gold')
    i.c(32, 42, 14, 'cyan').l('M24 39Q25 35 30 34', 'white', 4)
    i = new('react_speed_ball')
    i.tube('M11 19H25M7 32H22M11 45H25', 'white', 4)
    i.c(37, 32, 20, 'dteal')
    flake(i, 37, 32, 12, 'cyan')
    for name, left in [('shatter', True), ('shatter_cold', False)]:
        i = new('react_' + name)
        flame(i, -4 if left else 16, 0, .9, 'red', 'gold')
        if left:
            i.p('M32 37L47 12L56 22L45 36L55 42L33 55Z', 'cyan')
            i.s_('M36 37L48 16L49 22Z', 'white')
        else:
            i.p('M28 13L22 34L31 33L20 54L6 38L10 16Z', 'cyan')
            i.s_('M13 19L23 17L11 32Z', 'white')
            i.p('M45 50L54 39L56 52Z', 'cyan', 3)
    i = new('react_paper_planes')
    i.tube('M9 42L16 39M15 54L26 48', 'cyan', 3)
    i.p('M7 24L57 10L44 51L29 39L21 46L19 34Z', 'skin')
    i.p('M19 34L57 10L29 39L21 46Z', 'dskin', 2.8)
    i.dot(39, 35, 2).dot(45, 38, 2)
    i = new('react_overcharge')
    drop(i, 32, 7)
    i.p('M17 18L6 40H17L13 55L31 31H20Z', 'gold')
    i.p('M48 18L33 40H44L40 55L58 31H47Z', 'gold')
