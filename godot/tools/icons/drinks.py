"""Stickers of the bar's drinks (data/drinks.json) and of the slot machine."""
from icons import Icon, star
from icons_a import flame


def draw(output):
    def new(key):
        output[key] = Icon()
        return output[key]

    i = new('drink_sea_legs')
    i.tube('M36 24L43 7', 'red', 4)
    i.p('M17 15H47L43 55H21Z', 'white')
    i.s_('M19.4 26Q25 21 31 26Q38 31 44.6 25L42 53H22.4Z', 'cyan').s_('M36 28Q41 29 44.4 26L42 53H34Z', 'dcyan')
    i.l('M23 35Q27 32 31 35Q35 38 39 35', 'white', 3)
    i.c(47, 16, 8, 'orange').l('M47 11V21M42 16H52', 'white', 2)

    i = new('drink_brolly')
    i.tube('M34 44L42 12', 'paper', 3)
    i.c(29, 41, 16, 'brown').s_('M38 31A14 14 0 0 1 24 54A15 15 0 0 0 38 31Z', 'dbrown')
    i.e(29, 31, 13, 5, 'white').e(29, 31, 8, 2.6, 'pink', 1.5)
    i.p('M23 19Q30 4 45 8Q57 13 56 28Q47 20 41 23Q33 16 23 19Z', 'red').s_('M42 9Q50 12 54.5 25Q47 20 42.5 21.5Q44 14 42 9ZM37 8Q31 12 29.5 17L25.6 17.4Q30 8.5 37 8Z', 'white')

    i = new('drink_bottomless')
    i.tube('M43 28Q56 27 55 37Q54 47 43 46', 'grey', 5)
    i.p('M14 22H44V52Q44 56 40 56H18Q14 56 14 52Z', 'gold').s_('M35 24H42.4V52Q42 54.4 39 54.4H35Z', 'dgold')
    i.l('M21 33V48M28 33V48', 'dgold', 3)
    i.p('M11 24C5 14 15 9 20 13C23 6 34 6 36 12C45 8 51 17 46 24Q42 28 38 25Q33 30 28 25Q20 31 11 24Z', 'white')

    i = new('drink_courage')
    i.p('M13 19H51L47 54H17Z', 'white')
    i.s_('M16 31H48L45.6 52.4H18.4Z', 'orange').s_('M38 31H48L45.6 52.4H36Z', 'dorange')
    i.r(22, 24, 15, 15, 3, 'cyan', 2.6, 14).l('M27 29L31 28', 'white', 2.6)
    i.l('M19 25L20 29', 'white', 3)

    i = new('drink_night_shift')
    i.l('M22 17Q18 12 23 7M33 17Q29 12 34 7', 'ink', 3)
    i.sil.append('<path d="M22 17Q18 12 23 7M33 17Q29 12 34 7" fill="none" stroke-width="5"/>')
    i.tube('M44 29Q56 28 54 37Q52 44 42 43', 'purple', 4)
    i.e(29, 54, 24, 5, 'white')
    i.p('M11 23H47Q47 52 29 52Q11 52 11 23Z', 'purple').s_('M39 25H45.2Q45 48 30 50.4Q40 44 39 25Z', 'dpurple')
    i.e(29, 24, 18, 4.6, 'dbrown')
    i.poly(star(27, 38, 7, 3, 5), 'gold', 2)

    i = new('drink_salt_rim')
    i.p('M29 36H35V52H43Q45 56 41 57H23Q19 56 21 52H29Z', 'white', 3)
    i.p('M9 16H55Q53 38 32 38Q11 38 9 16Z', 'green').s_('M43 18H53Q51 34 35 36.4Q44 30 43 18Z', 'dgreen')
    i.r(6, 12, 52, 7, 3.4, 'white', 3)
    i.c(49, 13, 8, 'green', 3).c(49, 13, 4.4, 'paper', 1.4)

    i = new('drink_flambe')
    i.p('M32 5C40 14 48 20 44 34H20C15 24 24 21 25 12C28 15 30 15 32 5Z', 'orange')
    i.s_('M32 17C36 23 40 27 37 34H27C24 28 30 26 32 17Z', 'gold')
    i.p('M29 45H35V53H42Q44 57 40 57H24Q20 57 22 53H29Z', 'gold', 3)
    i.p('M10 32H54Q51 48 32 48Q13 48 10 32Z', 'red').s_('M43 34H52Q48 45 36 46.4Q43 42 43 34Z', 'dred')

    i = new('drink_nightcap')
    i.p('M29 44H35V53H42Q44 57 40 57H24Q20 57 22 53H29Z', 'white', 3)
    i.p('M15 23H49Q50 46 32 46Q14 46 15 23Z', 'red').s_('M40 25H47.4Q47 42 35 44.4Q41 38 40 25Z', 'dred')
    i.p('M15 20Q18 6 33 7Q45 7 54 17L45 20Z', 'blue').s_('M30 9Q41 9 50 17L38 19Q38 12 30 9Z', 'dblue')
    i.r(11, 17, 38, 8, 4, 'white', 3)
    i.c(54, 20, 5, 'white', 3)
