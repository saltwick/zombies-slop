"""Arcade screen loops, marquees and vinyl. Run python3 tools/blender/kit_arcade.py."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ASSETS = Path(__file__).resolve().parents[2] / 'assets'
NAVY, WHITE, LEMON, HOT, SKY = '#10112d', '#fff4da', '#ffda37', '#ff3b60', '#45dfff'
INK = dict(k=NAVY, w=WHITE, y=LEMON, o='#ff8329', r=HOT, c=SKY, b='#4270cf',
           g='#7ced6b', d='#148c8f', p='#ef79ef', v='#863c9f', t='#92513e')

SPRITES = [
    '......www./.....wwkw./.....wwwyy/.....ww.../w....ww.../wwwwwww.../.wccwww.../..wwww..../...o.o..../..oo.oo...', # goose
    '....yyyy..../..rrrrrrrr../.rccckccckr./.rccckccckr./rrrrrrrrrrrr/rwwrrrrrrwwr/oyyokkkkoyyo/rrrwwwwwrrrr/.kk......kk.', # van
    '.www..www./wwwwwwwwww/wwwwwwwwww/wkkwwwwkkw/wwkwwwwkww/wwwkkkkwww/.cwwwwwwc./.cww..wwc./.cww..wwc./..c....c..', # tooth
    '....cc..../...cccc.../...cwwc.../.cccccccc./cccccccccc/ckkwcckkwc/cccccccccc/.ddrrrrdd./..dddddd../..y....y..', # guest
    '....yyy.../...yykky../...ywwwyoo/...ykkyyoo/y...yyy.../yyyyyyyy../.yooyyyy../.oyyyyyo../..ooooo...', # duck
    '.pppppppppp./.pwwppwwppp./.pppppppppp./vvppppppppvv/pvppppppppvp/ppvvvvvvvvpp/vppppppppppv/.vvvvvvvvvv./..t......t..', # sofa
    '....oooo..../...o....o.../.yyyyyyyyyy./oyyoyyyyoyyo/oyyoywwwoyyo/oyyoyywwoyyo/oyyoyyyyoyyo/oooooooooooo/..k......k..', # case
    'wwwwwwww../wggggggww./wwwwwwwwww/wkkkkkkwww/wwwwwwwwww/wkkkkwwwww/wwwwwwwwww/wwwwwggggw/wwwwwwwwww/w.w.w.w.w.', # payslip
    '.vvvvvvv../vgggggggg./ggggggddgg/gwwwggwwwg/gwkwwgwkwg/gggggggggd/.gkkwkkkd./.gkwkkwkd./..dddddd..', # zombie
    'rr.r....r.rr/rrrr.ww.rrrr/.rr.wkkw.rr./..rrrrrrrr../.roorrrroor./r.rrrrrrrr.r/.r.oooooo.r./.r.r....r.r.', # crab
    '.y....y./..yyyy../.ygwwgy./ygwkkwgy/ygwkkwgy/.yggggy./.ydggdy./..yyyy../.v....v.', # bug
    '....yy..../..yyyyyy../.yy....yy./.yy....yy./..yyyyyy../....oo..../....yy..../....yyyyy./....yy..../....yyyyy.', # key
]
LINES = ['BRAKE FOR NOBODY', 'PARKING INCLUDED', 'MIND THE GAPS', 'VACANCY: EARTH', 'DUCK AND COVER',
         'SOME ASSEMBLY', 'CARRY ON ONLY', 'MINIMUM WAGE', 'HIT THE STAFF', 'FRESH IS RELATIVE',
         'BED AND BREAKFAST', 'KEEP THE DEPOSIT']


def sprite(i, scale=1):
    rows = SPRITES[i].split('/')
    art = Image.new('RGBA', (max(map(len, rows)), len(rows)))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != '.':
                ImageDraw.Draw(art).point((x, y), INK[key])
    return art.resize((art.width*scale, art.height*scale), Image.Resampling.NEAREST)


def label(text, w, h):
    font = ImageFont.truetype(str(ASSETS / 'fonts/LondrinaSolid-Black.ttf'), 100)
    l, t, r, b = font.getbbox(text)
    mask = Image.new('L', (r-l, b-t))
    ImageDraw.Draw(mask).text((-l, -t), text, 255, font)
    return mask.resize((w, h), Image.Resampling.LANCZOS)


def vinyl(i, title, trim, body, ink):
    sign = Image.new('RGB', (256, 64), body)
    d = ImageDraw.Draw(sign)
    for x in range(-24, 260, 32):
        d.polygon([(x, 64), (x+21, 0), (x+41, 0), (x+13, 64)], NAVY)
    for y in (3, 57):
        d.rectangle((0, y, 255, y+3), trim)
    w = 198 if len(title) < 8 else 228
    stamp = label(title, w, 43)
    mask = Image.new('L', sign.size)
    mask.paste(stamp, ((256-w)//2, 9))
    if i % 3:
        mask = mask.transform(sign.size, Image.Transform.AFFINE, (1, .15, -5, 0, 1, 0))
    sign.paste(ink, (1, 4, 257, 68), mask.filter(ImageFilter.MaxFilter(9)))
    sign.paste(NAVY, mask=mask.filter(ImageFilter.MaxFilter(9)))
    paint = Image.new('RGB', sign.size, WHITE)
    ImageDraw.Draw(paint).rectangle((0, 33, 255, 63), trim if i%2 == 0 else ink)
    sign.paste(paint, mask=mask)
    panel = Image.new('RGB', (128, 128), body)
    d = ImageDraw.Draw(panel)
    for n, c in enumerate([NAVY, trim, ink, NAVY]):
        d.polygon([(0, 0+n*9), (64, 64+n*9), (128, n*9), (128, 11+n*9), (64, 75+n*9), (0, 11+n*9)], c)
        d.rectangle((0, 103+n*4, 127, 105+n*4), c)
    for x in (5, 101):
        icon = sprite(i, 2)
        panel.paste(icon, (x, 66), icon)
    side = Image.new('RGB', (128, 128), body)
    d = ImageDraw.Draw(side)
    for x in range(-80, 130, 30):
        d.polygon([(x, 128), (x+75, 0), (x+90, 0), (x+15, 128)], NAVY)
    d.ellipse((8, 25, 120, 99), trim, ink, 4)
    icon = sprite(i, 8)
    icon = icon.resize((icon.width, int(icon.height*.62)), Image.Resampling.NEAREST)
    at = (64-icon.width//2, 61-icon.height//2)
    side.paste(NAVY, (*at, at[0]+icon.width, at[1]+icon.height), icon.getchannel('A').filter(ImageFilter.MaxFilter(7)))
    side.paste(icon, at, icon)
    side.paste(sign.resize((128, 24)), (0, 102))
    strip = Image.new('RGB', (256, 64), NAVY)
    for x in (8, 218):
        for k in range(3):
            ImageDraw.Draw(strip).polygon([(x+k*10, 48), (x+9+k*10, 16), (x+15+k*10, 16), (x+6+k*10, 48)], trim)
    strip.paste(WHITE, (41, 13, 215, 44), label(LINES[i], 174, 31))
    return sign, strip, side, panel


def frame(i, f, trim, body, ink):
    pic = Image.new('RGB', (128, 96), NAVY)
    d = ImageDraw.Draw(pic)
    def put(n, x, y, scale=1):
        art = sprite(n, scale)
        pic.paste(art, (x-art.width//2, y-art.height//2), art)
    def bar(x, y, w, h, c):
        d.rectangle((x, y, x+w-1, y+h-1), c)
    def stars():
        for j in range(38):
            bar((j*53)%125, (j*j*9)%91+3, 2, 2, body if j%2 else ink)

    t = min(f, 8-f)
    if i == 0:
        for y in (9, 74):
            bar(0, y, 128, 13, '#148e68')
            for x in range(2, 128, 9):
                bar(x, y+5, 3, 4, '#74ee68')
        for x in range(0, 128, 18):
            bar(x, 47, 10, 2, LEMON)
        for y, step in [(34, 10), (61, -10)]:
            for x in range(-1, 3):
                put(1, x*80 + step*f + 10, y, 2)
        put(i, 64, 75-13*t, 2)
    elif i == 1:
        bar(0, 0, 128, 46, '#fe6277')
        d.ellipse((46, 10, 82, 46), LEMON)
        for j in range(11):
            x = j*13
            d.polygon([(x-17, 44), (x, 20+j*7%17), (x+16, 43)], '#873378')
        bar(0, 43, 128, 53, '#23968a')
        for y in range(53):
            w = 8+y*3//2
            bar(64-w, 43+y, w*2, 1, WHITE if (y-f*3)%12<6 else HOT)
            bar(68-w, 43+y, w*2-8, 1, '#34325c')
            if (y-f*3)%12<6:
                bar(62, 43+y, 4, 1, LEMON)
        put(0, 54+t*5, 50+t*2)
        put(1, 48+t*8, 73, 3)
    elif i == 2:
        for box in [(5, 7, 122, 88), (30, 31, 97, 65), (52, 8, 76, 25), (52, 71, 76, 88)]:
            d.rounded_rectangle(box, 4, outline='#3487fc', width=3)
        for x in range(19, 120, 11):
            for y in (19, 77):
                bar(x, y, 3, 3, LEMON)
        for x in (19, 107):
            for y in range(29, 72, 11):
                bar(x, y, 3, 3, LEMON)
        put(i, 46+t*8, 48, 2)
        for x, y in [(19, 39+6*t), (108, 57-6*t)]:
            d.ellipse((x-7, y-7, x+7, y+7), HOT)
            d.line((x, y+4, x+5, y+10), WHITE, 3)
    elif i == 3:
        stars()
        for y in (18, 37, 56):
            for x in range(16, 116, 22):
                if y != 56 or x < 75:
                    put(i, x+t*3-4, y)
        put(1, 45+t*11, 81, 2)
        bar(82, 69-f*7, 3, 7, trim)
    elif i == 4:
        bar(0, 0, 128, 68, '#305fa2')
        for x in range(0, 140, 15):
            d.ellipse((x-9, 54+x%9, x+13, 77), '#1b9f78')
            bar(x, 81+x%7, 9, 2, SKY)
        put(i, 34+t*11, 28+t*4, 3)
        put(i, 95-t*9, 65, 2)
        x = 87-t*7
        d.ellipse((x-12, 30, x+12, 54), outline=WHITE, width=2)
        d.line((x-16, 42, x+16, 42), HOT, 2)
        d.line((x, 26, x, 58), HOT, 2)
    elif i == 5:
        for x in (21, 96):
            bar(x, 5, 4, 84, ink)
        bar(21, 88, 79, 4, ink)
        for y, n in [(80, 3), (64, 2), (48, 1)]:
            for x in range(n):
                put(i, 37+x*24, y, 2)
        put(i, 83, 13+6*f, 2)
        put(i, 113, 25)
        d.polygon([(106, 36), (119, 36), (112, 42)], trim)
    elif i == 6:
        for j in range(3):
            y = 86-j*23
            bar(7, y, 114, 4, HOT)
            x = 89 if j%2 == 0 else 26
            for a in [x, x+9]:
                bar(a, y-20, 2, 20, SKY)
            for a in range(y-18, y, 5):
                bar(x, a, 9, 2, SKY)
            put(i, 14+f*13 if j%2 else 112-f*13, y-6)
        put(8, 30, 26, 3)
        put(0, 71+t*5, 76, 2)
    elif i == 7:
        for y in range(7, 91, 10):
            bar(63, y, 2, 5, body)
        for x, y, c in [(8, 21+t*7, trim), (114, 50-t*6, ink)]:
            bar(x, y, 6, 27, c)
        put(i, 24+t*20, 33+f*4, 2)
        for x, n in [(37, '0'), (84, '3')]:
            pic.paste(WHITE, (x, 8, x+10, 21), label(n, 10, 13))
    elif i == 8:
        bar(0, 0, 128, 96, '#3a244d')
        for j in range(6):
            x, y = 24+40*(j%3), 41+(j//3)*37
            d.ellipse((x-17, y-7, x+17, y+6), NAVY, ink, 2)
            if (j+f//2)%3 == 1:
                put(i, x, y-9-3*(f%2), 3)
    elif i == 9:
        for y in (31, 57, 83):
            bar(9, y, 110, 3, SKY)
        for x in (17, 95):
            for a in range(33, 83, 5):
                bar(x, a, 12, 2, LEMON)
            for a in (x, x+10):
                bar(a, 33, 2, 50, LEMON)
        put(i, 41+t*10, 22, 2)
        for x in (31, 72):
            d.rounded_rectangle((x, 69, x+28, 82), radius=6, fill=LEMON)
            bar(x, 74, 29, 5, HOT)
            bar(x, 73, 29, 2, '#6bdf49')
        put(2, 98-t*13, 48)
    elif i == 10:
        stars()
        for j in range(11):
            x = (j*11+t*8)%88
            put(i, 13+x if j<6 else 104-x, 22 if j<6 else 41)
        for x in (15, 33, 91, 110):
            d.ellipse((x-6, 55, x+6, 65), HOT)
            bar(x-2, 61, 5, 7, WHITE)
        put(8, 46+t*9, 81, 2)
        bar(64, 65-f*6, 3, 7, ink)
    else:
        for row, c in enumerate([HOT, LEMON, SKY, '#59df94']):
            for j in range(7):
                if row < 2 or abs(j-3)>row-2:
                    bar(j*17+5, 9+row*9, 15, 7, c)
                    bar(j*17+6, 10+row*9, 12, 1, WHITE)
        put(i, 43+t*10, 74-t*8, 2)
        bar(28+t*9, 84, 37, 5, trim)
    return pic


def paint(games):
    atlas = Image.new('RGB', (1536, 1536), NAVY)
    for i, (title, trim, body, ink, _) in enumerate(games):
        for f in range(8):
            atlas.paste(frame(i, f, trim, body, ink), (f*128, i*128))
        items = vinyl(i, title, trim, body, ink)
        for item, (x, y) in zip(items, [(1024, 0), (1024, 64), (1280, 0), (1408, 0)]):
            atlas.paste(item, (x, y+i*128))
    atlas.save(ASSETS / 'textures/arcade.png')
