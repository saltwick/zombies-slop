"""Painted tileable textures of the world. Run: python3 tools/blender/kit_textures.py [layer names]
Writes single tiles to assets/textures/src (not imported) and packs every tile into two texture arrays:
  world_albedo.png  rgb = painted colour, a = height        world_normal.png  r = roughness, g = normal y, b = cavity, a = normal x (the two that need precision sit in the good channels of DXT5)
Layer order = LAYERS, the same numbers are in world/view/mats.gd."""
import sys, os
import numpy as np
from PIL import Image, ImageDraw
from concurrent.futures import ProcessPoolExecutor
from kit_paint import *

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/textures')
LAYERS = ['paint', 'planks', 'beam', 'dockwood', 'cobble', 'brick', 'ashlar', 'plaster',
          'pooltile', 'wardtile', 'checker', 'terrazzo', 'funkcarpet', 'rug', 'plate', 'rust',
          'shingle', 'moss', 'concrete', 'damask', 'stripes', 'flagstone', 'books', 'canvas']
COLS, ROWS = 4, 6


def out(col, h, rough, nstr=6.0, mean=.5, sat=1.0):
    return level(col, mean, sat), np.clip(h, 0, 1), normal(h, nstr), rough


def wood_grain(x, y, ids, seed, freq=1.0):
    """Wavy lines along x with a few knots, 0..1 dark lines."""
    off = rnd(ids, seed) * 700
    n = noise(seed, 1, 14, 1.2, sx=6, sy=.6)
    v = y + (at(n, x + off, y + off) - .5) * 70
    g = .5 + .5 * np.sin(v * .42 * freq + at(noise(seed + 3, 2, 30, 1.2, sx=5), x, y + off) * 7)
    return g ** 3


def l_paint():
    n = noise(1, 2, 40, 1.4); t = mix(rgb('#a9a39f'), rgb('#aeb0b4'), n)
    t = t * (1 + (noise(2, 1, 8)[..., None] - .5) * .12)
    ang = (noise(3, 1, 3) - .5) * 1.6 + .4
    c, h = paint(t, .5 + (n - .5) * .08, ang, 11, big=(60, 20), small=(26, 9), jit=.035, hue=.012, spread=16, bump_amt=.12)
    r = np.random.default_rng(5)                                   # a few chips and scratches
    im = Image.new('L', (N, N)); d = ImageDraw.Draw(im)
    for _ in range(46):
        x, y = r.random(2) * N; a = r.normal() * .5; l = r.random() * 46 + 8
        d.line([x, y, x + np.cos(a) * l, y + np.sin(a) * l], fill=int(110 + r.random() * 120), width=int(1 + r.random() * 2.5))
    s = blur(np.asarray(im, np.float32) / 255, .8)
    c = mix(c, c * .72, s); return out(c, h - s * .1, .62 + s * .2, 3)


def planks(cols, seed, w=512, hh=128, gap=3.5, knots=26, wear=.0, nails='#2f2a2e'):
    x, y = warp(seed, 5, 2, 7); y = y + (noise(seed + 9, 1, 5, sx=3) - .5) * 9
    ids, u, v, _ = rows(x, y, w, hh, .5, seed, .35)
    sd = sd_round(u, v, w, hh, 7, gap + rnd(ids, 4) * 2)
    body = smooth(-1, 9, sd); col = pick(ids, cols, seed, .09)
    g = wood_grain(x, y, ids, seed)
    ys = v - hh / 2; r = np.random.default_rng(seed)
    kn = np.zeros((N, N), np.float32); ring = kn.copy()
    for _ in range(knots):
        kx, ky = r.random(2) * N; dx = (XX - kx + N / 2) % N - N / 2; dy = (YY - ky + N / 2) % N - N / 2
        d = np.hypot(dx * .55, dy); s = 7 + r.random() * 9
        kn = np.maximum(kn, 1 - smooth(s * .5, s, d)); ring = np.maximum(ring, (1 - smooth(s, s * 3.2, d)) * (.5 + .5 * np.sin(d * 1.1)))
    t = col * (1 - .26 * g[..., None]) ; t = mix(t, t * rgb('#8a5a4a') * 1.15, ring * .5); t = mix(t, rgb('#4a2a26'), kn * .8)
    t = mix(t, t * np.array([1.15, 1.08, .95]), smooth(.55, .8, noise(seed + 5, 2, 9, sx=3)))
    if wear: t = mix(t, rgb('#8f9a93'), wear * smooth(.45, .75, noise(seed + 6, 2, 30, sx=4)))
    t = mix(rgb('#241a24'), t, body)
    h = body * (.72 + .22 * rnd(ids, 7)) - g * .05 * body - kn * .08
    nl = np.zeros((N, N), np.float32)
    for ex in (22, w - 22):
        for ey in (30, hh - 30): nl = np.maximum(nl, 1 - smooth(4, 7, np.hypot(u - ex, v - ey)))
    t = mix(t, rgb(nails), nl * .9); h = h - nl * .06
    ang = np.where(np.minimum(u, w - u) < 13, np.pi / 2, (noise(seed + 2, 2, 8, sx=3) - .5) * .5)
    c, h = paint(t, h, ang, seed, big=(70, 12), small=(34, 5), rim=.2, cav=.45, spread=3, jit=.04)
    return out(c, h, mix(.62, .85, 1 - body) + .1 * g, 7)


def l_planks(): return planks(['#c08a5a', '#b67a4c', '#cb9a66', '#a96f4a', '#bd8454'], 21)
def l_dockwood(): return planks(['#a79c8a', '#94907f', '#b3a48c', '#8a8f86', '#a08f7a'], 31, 1024, 146.2857, 7, 16, .5, '#6e3f2c')


def l_beam():
    x, y = warp(41, 7, 1, 6); ids = np.zeros((N, N), int)
    g = wood_grain(x, y * .8, ids, 41, .625); g2 = noise(42, 4, 90, 1.0, sx=7)
    t = mix(rgb('#b98a62'), rgb('#a4714c'), noise(43, 1, 12, sx=4)); t = t * (1 - .3 * g[..., None]) * (.86 + .28 * g2[..., None])
    cr = smooth(.77, .81, noise(44, 3, 70, .9, sx=22)); t = mix(t, rgb('#3d2529'), cr * .85)
    r = np.random.default_rng(4); ad = np.zeros((N, N), np.float32)        # adze marks: shallow scoops
    for _ in range(60):
        kx, ky = r.random(2) * N; dx = (XX - kx + N / 2) % N - N / 2; dy = (YY - ky + N / 2) % N - N / 2
        ad = np.maximum(ad, 1 - smooth(.3, 1, np.hypot(dx / 46, dy / 34)))
    h = .7 - cr * .35 - g * .07 - ad * .12
    c, h = paint(t, h, (noise(45, 1, 6, sx=3) - .5) * .4, 46, big=(80, 13), small=(36, 5), spread=3, jit=.045)
    return out(c, h, .7 + .1 * g, 7)


def l_cobble():
    x, y = warp(51, 12, 2, 9)
    ids, f1, e, dx, dy = voronoi(x, y, 9, 12, 5, .55, .5)
    sd = np.minimum(e * .5, 40) - 3.5; body = smooth(0, 9, sd); dome = np.sqrt(np.clip(sd / 30, 0, 1))
    t = pick(ids, ['#a7adb4', '#9aa0ae', '#b4afa8', '#8f98a6', '#aba3a6', '#a0adad'], 6, .11)
    t = t * (.86 + .3 * noise(52, 6, 80, 1.0)[..., None]); t = t * (.74 + .36 * dome[..., None])
    sp = smooth(.71, .76, noise(53, 20, 110, .7)); t = mix(t, t * .72, sp * .7)
    gap = mix(rgb('#3b3b45'), rgb('#4d5a45'), smooth(.45, .7, noise(54, 2, 14))); t = mix(gap, t, body)
    h = dome * (.62 + .3 * rnd(ids, 8)) + noise(55, 8, 90, 1) * .08
    ang = np.arctan2(dy, dx) + np.pi / 2
    c, h = paint(t, h, ang, 56, big=(34, 13), small=(16, 6), rim=.24, cav=.4, spread=12, jit=.04)
    return out(c, h, .78 - .12 * dome, 9)


def l_brick():
    x, y = warp(61, 7, 2, 10); w, hh = N / 8, N / 20
    ids, u, v, _ = rows(x, y, w, hh, .5, 6, .06)
    a = (rnd(ids, 1) - .5) * .06; u2 = (u - w / 2) * np.cos(a) - (v - hh / 2) * np.sin(a) + w / 2; v2 = (u - w / 2) * np.sin(a) + (v - hh / 2) * np.cos(a) + hh / 2
    sd = sd_round(u2, v2, w, hh, 7, 3.2 + rnd(ids, 2) * 2) + (noise(62, 10, 70, 1) - .5) * 7
    body = smooth(-1, 6, sd); edge = smooth(0, 14, sd)
    t = pick(ids, ['#b5806a', '#a86f5e', '#bf8f72', '#9c6a62', '#b27a5c', '#a87c74', '#8f6466'], 7, .1)
    t = t * (.85 + .3 * noise(63, 5, 60, 1)[..., None]); t = mix(t * .85, t, edge)
    burnt = rnd(ids, 9) > .93; t = np.where(burnt[..., None], t * .62, t)
    mort = mix(rgb('#8e8580'), rgb('#6f6a70'), noise(64, 6, 60, 1)); t = mix(mort, t, body)
    chip = smooth(.72, .75, noise(65, 5, 40, 1.2)) * body; t = mix(t, t * 1.22, chip * .5)
    h = .25 + body * (.42 + .25 * rnd(ids, 3)) + .06 * noise(66, 10, 90, 1) - chip * .14
    c, h = paint(t, h, (noise(67, 2, 6) - .5) * .6, 68, big=(38, 13), small=(18, 6), rim=.2, cav=.35, spread=8, jit=.045)
    return out(c, h, .86, 8)


def l_ashlar():
    x, y = warp(71, 9, 2, 8); ids, u, v, _ = rows(x, y, N / 4, N / 6, .5, 3, .25)
    w, hh = N / 4, N / 6; sd = sd_round(u, v, w, hh, 16, 6 + rnd(ids, 2) * 4) + (noise(72, 5, 50, 1.1) - .5) * 14
    body = smooth(-1, 10, sd); dome = smooth(0, 44, sd)
    t = pick(ids, ['#a6a2a4', '#9a98a4', '#b2aaa2', '#8f9099', '#a49c9c'], 9, .1)
    t = t * (.82 + .36 * noise(73, 3, 60, 1.1)[..., None]) * (.86 + .16 * dome[..., None])
    pits = smooth(.7, .76, noise(74, 14, 80, .8)); cr = crack(75, 9); t = mix(t, t * .66, np.clip(pits + cr, 0, 1) * .8)
    t = mix(rgb('#454049'), t, body); h = body * (.55 + .2 * rnd(ids, 4)) + dome * .16 - pits * .07 - cr * .14 + noise(76, 4, 60, 1.1) * .1
    c, h = paint(t, h, (noise(77, 1, 5) - .5) * 1.4, 78, big=(48, 17), small=(20, 7), rim=.22, cav=.4, spread=12, jit=.04)
    return out(c, h, .84, 8)


def crack(seed, n, wid=1.7, branch=2.2, step=9, length=60):
    """Thin branching lines, wraps."""
    r = np.random.default_rng(seed); im = Image.new('L', (N * 3, N * 3)); d = ImageDraw.Draw(im)
    def go(x, y, a, l, w):
        for i in range(int(l)):
            a += r.normal() * .2; nx, ny = x + np.cos(a) * step, y + np.sin(a) * step
            ww = max(1, w * (1 - i / l) * (0.7 + r.random() * .6))
            for ox in (0, N, 2 * N):
                for oy in (0, N, 2 * N): d.line([x + ox, y + oy, nx + ox, ny + oy], fill=255, width=int(round(ww)))
            x, y = nx, ny
            if r.random() < branch / l and w > 1.4: go(x, y, a + r.choice([-1, 1]) * (.6 + r.random() * .6), l * .5, w * .6)
    for _ in range(n): go(*(r.random(2) * N), r.random() * 6.3, length * (.5 + r.random()), wid * 2)
    return blur(np.asarray(im.crop((N, N, 2 * N, 2 * N)), np.float32) / 255, .8)


def l_plaster():
    n = noise(81, 1, 20, 1.5); t = mix(rgb('#c9b69c'), rgb('#b7a08a'), n); t = t * (.93 + .16 * noise(82, 3, 50, 1.2)[..., None])
    cr = crack(83, 7, 1.6); hole = noise(84, 1, 5, 1.2) + (noise(85, 10, 60, 1) - .5) * .13     # missing plaster shows brick
    m = smooth(.80, .81, hole); lip = smooth(.785, .80, hole) * (1 - m)
    ids, u, v, _ = rows(*warp(86, 5, 2, 9), N / 8, N / 20, .5, 4); sd = sd_round(u, v, N / 8, N / 20, 7, 4); b = smooth(-1, 6, sd)
    br = mix(rgb('#7b706c'), pick(ids, ['#a86f5e', '#b5806a', '#9c6a62'], 3, .1), b)
    drip = smooth(.62, .85, noise(87, 2, 30, 1.3, sx=.25, sy=3)); t = mix(t, t * rgb('#d9c49e') * 1.1, drip * .45)
    t = mix(t, t * .5, cr * .8); t = mix(t, t * 1.12, lip); t = mix(t, br * .82, m)
    h = .8 + (n - .5) * .1 - cr * .2 - m * .5 + m * b * .22 + (noise(88, 4, 50, 1.2) - .5) * .06
    c, h = paint(t, h, (noise(89, 1, 4) - .5) * 3, 80, big=(66, 24), small=(26, 9), rim=.16, cav=.3, spread=22, jit=.03)
    return out(c, h, .88, 6)


def tiles(n, cols, seed, grout='#7a8583', r=6, gap=3, miss=.0, crackn=0, gloss=.22, tilt=.12, streak=.5):
    w = N / n; x, y = warp(seed, 2.5, 2, 8); ids, u, v, _ = rows(x, y, w, w, 0, seed)
    sd = sd_round(u, v, w, w, r, gap); body = smooth(-1, 4, sd); bev = smooth(0, w * .13, sd)
    t = pick(ids, cols, seed, .07); q = np.clip((u + v) / (2 * w), 0, 1)
    t = t * (1.06 - .16 * q)[..., None]                                                # each tile has its own painted sheen
    sh = smooth(.0, .06, np.abs(((u - v * .6) / w) % 1 - .3) * -1 + .08) * (rnd(ids, 8) > .55) * bev; t = mix(t, t * 1.13 + .02, sh * streak)
    gone = (rnd(ids, 11) < miss).astype(np.float32) * smooth(-2, 2, sd + 3)
    g = mix(rgb(grout), rgb(grout) * .72, noise(seed + 2, 4, 40, 1)); t = mix(g, t, body)
    h = .3 + body * .35 + bev * .12 + body * ((rnd(ids, 5) - .5) * (u / w - .5) + (rnd(ids, 6) - .5) * (v / w - .5)) * tilt * 2
    rough = mix(.8, gloss, body)
    if miss: t = mix(t, rgb('#8b8378') * (.8 + .4 * noise(seed + 3, 8, 70, 1)[..., None]), gone); h = mix(h, .22 + .1 * noise(seed + 4, 8, 60, 1), gone); rough = mix(rough, .9, gone)
    if crackn: cr = crack(seed + 5, crackn, 1.3); t = mix(t, t * .5, cr * .8); h = h - cr * .1
    dirt = smooth(.55, .8, noise(seed + 6, 2, 24, 1.4)); t = mix(t, t * rgb('#d8cfae') * 1.02, dirt * .5)
    c, h = paint(t, h, .7 + (noise(seed + 7, 1, 4) - .5) * .8, seed, big=(30, 11), small=(14, 5), rim=.2, cav=.25, spread=9, jit=.025)
    return out(c, h, rough + dirt * .15, 6)


def l_pooltile(): return tiles(16, ['#a9d3d6', '#9ac7d0', '#b7dedb', '#8fbccb', '#a6d6cc'], 91, '#dfe4de', 5, 3.2, .012, 2, .16)
def l_wardtile(): return tiles(8, ['#c4d2cc', '#b9cac6', '#ccd6cd', '#bccfca'], 101, '#6f7b78', 5, 3, .03, 6, .24, .1)


def l_checker():
    n = 6; w = N / n; x, y = warp(111, 3, 2, 7); i, j = np.floor(x / w).astype(int), np.floor(y / w).astype(int); ids = (j % n) * n + i % n
    u, v = x - i * w, y - j * w; sd = sd_round(u, v, w, w, 4, 2); body = smooth(-1, 3, sd); dark = ((i + j) % 2)[..., None]
    t = np.where(dark == 1, rgb('#5b5563'), rgb('#e6dcc6')) * (.92 + .16 * rnd(ids, 3)[..., None])
    mb = np.abs(noise(112, 2, 24, 1.3) + at(noise(113, 2, 20), x + rnd(ids, 2) * 600, y) - 1); vein = 1 - smooth(.0, .035, mb)
    t = mix(t, np.where(dark == 1, rgb('#8d8794'), rgb('#c0ae9c')), vein * .7)
    cr = crack(114, 6, 1.4); t = mix(t, t * .55, cr * .8); t = mix(rgb('#4a4149'), t, body)
    sc = smooth(.6, .85, noise(115, 2, 20, 1.3)); t = mix(t, t * rgb('#d9cbb0'), sc * .5)
    c, h = paint(t, .35 + body * .4 - cr * .1, .6 + (noise(116, 1, 4) - .5), 117, big=(40, 14), small=(18, 6), rim=.18, cav=.25, spread=10, jit=.02)
    return out(c, h, .25 + sc * .25 + (1 - body) * .4, 5, .5)


def l_terrazzo():
    t = mix(rgb('#cbbfb2'), rgb('#bdb3ad'), noise(121, 2, 30)); h = np.full((N, N), .5, np.float32)
    for k, (n, cols) in enumerate([(13, ['#d98f7e', '#6f9a9c', '#e3b46c', '#8f7f92', '#efe6d6']), (26, ['#7c8f8f', '#d9a27e', '#5d5a6a', '#f2eadb', '#c57a74']), (44, ['#8a7f86', '#efe6d6', '#6f8a8a'])]):
        ids, f1, e, dx, dy = voronoi(*warp(122 + k, 10, 4, 20), n, n, 12 + k, .9); s = N / n * (.12 + .2 * rnd(ids, 3))
        chip = np.maximum(np.abs(dx) * (.8 + rnd(ids, 5) * .7) + np.abs(dy) * .4, np.abs(dy) * (.8 + rnd(ids, 6) * .7)); m = 1 - smooth(s - 2, s + 1, chip)
        t = mix(t, pick(ids, cols, 7 + k, .08), m * .92); h = h + m * .02
    cr = crack(126, 3, 1.4); t = mix(t, t * .55, cr * .7)
    seam = np.minimum(XX % 512, 512 - XX % 512); seam = np.minimum(seam, np.minimum(YY % 512, 512 - YY % 512)); br = 1 - smooth(3, 5, seam); t = mix(t, rgb('#c79a5a'), br); h = h + br * .05 - cr * .1
    c, h = paint(t, h, (noise(127, 1, 5) - .5) * 3, 128, big=(26, 10), small=(12, 5), rim=.12, cav=.2, spread=20, jit=.02)
    return out(c, h, .22 + cr * .4, 4)


def _aa(draw, k=2):
    im = Image.new('L', (N * k, N * k)); d = ImageDraw.Draw(im); draw(d, k, N * k); return np.asarray(im.resize((N, N), Image.LANCZOS), np.float32) / 255


def pile(t, h, seed, l=9, w=4, op=.7):
    """Carpet: thousands of tiny tufts."""
    img = t.copy().astype(np.float32); b = np.zeros((N, N), np.float32)
    strokes(img, t, 26000, l, w, np.pi / 2, seed, op, .09, .012, bump=b, spread=16)
    return np.clip(img, 0, 1), np.clip(h + blur(b, .6) * .1, 0, 1)


def l_funkcarpet():
    """The carpet every bowling alley had. Dark ground, loud shapes."""
    r = np.random.default_rng(13); t = mix(rgb('#4b3f6b'), rgb('#3f3a63'), noise(131, 3, 30)); h = np.full((N, N), .5, np.float32)
    cols = ['#e2557f', '#3fc1b4', '#f0b545', '#8b6be0', '#ef7f3f', '#5aa0e6']; pts = []
    for k in range(400):
        x, y = r.random(2) * N
        if all(np.hypot((x - a + N / 2) % N - N / 2, (y - b + N / 2) % N - N / 2) > 128 for a, b in pts): pts.append((x, y))
    for i, (x, y) in enumerate(pts):
        kind = i % 5; a = r.random() * 6.3; s = 40 + r.random() * 26; c = rgb(cols[int(r.integers(0, 6))])
        def shape(d, k, M, kind=kind, x=x, y=y, a=a, s=s):
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    X, Y = (x + ox) * k, (y + oy) * k; S = s * k; W = int(9 * k); rot = lambda p, q: (X + p * np.cos(a) - q * np.sin(a), Y + p * np.sin(a) + q * np.cos(a))
                    if kind == 0: d.line([rot(p * S / 3 - S, np.sin(p * 1.6) * S * .34) for p in np.arange(0, 6.2, .2)], fill=255, width=W, joint='curve')
                    elif kind == 1: d.polygon([rot(np.cos(q * 2.094) * S * .8, np.sin(q * 2.094) * S * .8) for q in range(3)], outline=255, width=W)
                    elif kind == 2: d.ellipse([X - S * .62, Y - S * .62, X + S * .62, Y + S * .62], outline=255, width=W)
                    elif kind == 3: d.line([rot(-S, -S * .3), rot(-S * .35, S * .3), rot(0, -S * .3), rot(S * .35, S * .3), rot(S, -S * .3)], fill=255, width=W)
                    else: d.polygon([rot(np.cos(q * .628) * S * (.75 if q % 2 else .3), np.sin(q * .628) * S * (.75 if q % 2 else .3)) for q in range(10)], fill=255)
        t = mix(t, c, _aa(shape))
    ids, f1, e, dx, dy = voronoi(XX, YY, 14, 14, 3, 1); dot = 1 - smooth(5, 7, f1); t = mix(t, pick(ids, cols, 5), dot * .8)
    t = mix(t, t * .72, smooth(.6, .85, noise(133, 2, 16)) * .7); c, h = pile(t, h, 134); return out(c, h, .95, 4, .36, 1.05)


def l_rug():
    """Hotel carpet: medallions in two tones and gold."""
    k = 4; w = N / k; i, j = np.floor(XX / w), np.floor(YY / w); sh = (j % 2) * w / 2; u = (XX + sh) % w - w / 2; v = YY % w - w / 2
    a = np.arctan2(v, u); d = np.hypot(u, v) / (w / 2); star = d * (1 + .16 * np.cos(a * 8)); dia = (np.abs(u) + np.abs(v)) / (w / 2)
    t = np.broadcast_to(rgb('#a4605c'), (N, N, 3)).copy(); t = mix(t, rgb('#7c4356'), smooth(.93, .96, dia) * 1.0)
    t = mix(t, rgb('#d8ae68'), smooth(.88, .9, dia) * (1 - smooth(.955, .975, dia))); t = mix(t, rgb('#c98873'), 1 - smooth(.70, .73, star)); t = mix(t, rgb('#7c4356'), 1 - smooth(.56, .59, star))
    pet = np.abs(np.cos(a * 4)) * .5; t = mix(t, rgb('#e0b979'), 1 - smooth(pet - .03, pet, d * 1.02)); t = mix(t, rgb('#a4605c'), 1 - smooth(.13, .15, d)); t = mix(t, rgb('#e0b979'), 1 - smooth(.06, .08, d))
    n = noise(141, 2, 18); t = mix(t, t * .78, smooth(.55, .85, n) * .8); t = mix(t, t * 1.12, smooth(.55, .85, 1 - n) * .5)
    c, h = pile(t, .5 + 0 * d, 142); return out(c, h, .95, 4)


def l_plate():
    w = N / 4; x, y = warp(151, 2, 1, 5); ids, u, v, _ = rows(x, y, w * 2, w, .5, 2); sd = sd_round(u, v, w * 2, w, 12, 3); body = smooth(-1, 4, sd); bev = smooth(0, 14, sd)
    t = pick(ids, ['#a2abb0', '#98a3ab', '#aeb0ae', '#939ea2'], 3, .09); t = t * (.88 + .24 * noise(152, 3, 60, 1.2, sx=.4, sy=2)[..., None])
    rv = np.zeros((N, N), np.float32)
    for ex in np.arange(26, w * 2, (w * 2 - 52) / 6):
        for ey in (24, w - 24): rv = np.maximum(rv, np.sqrt(np.clip(1 - ((u - ex) ** 2 + (v - ey) ** 2) / 81, 0, 1)))
    rust = smooth(.6, .72, noise(153, 3, 50, 1.2) + (1 - bev) * .14 + blur(rv, 6) * .12); t = mix(t, mix(rgb('#a5623c'), rgb('#7a4636'), noise(154, 8, 70, 1)), rust * .8)
    dent = noise(155, 2, 9); sc = crack(156, 10, .9, 1, 14, 16); t = mix(t, t * 1.25, sc * .5); t = mix(rgb('#33333c'), t, body)
    h = body * .5 + bev * .06 + rv * .28 + (dent - .5) * .28 + rust * .03
    c, h = paint(t, h, (noise(157, 1, 5) - .5) * 1.2, 158, big=(52, 17), small=(20, 7), rim=.22, cav=.35, spread=10, jit=.03)
    return out(c, h, .42 + rust * .4 + (1 - body) * .3, 7)


def l_rust():
    """Corrugated sheet with old paint."""
    p = N / 16; s = .5 + .5 * np.cos(XX * 2 * np.pi / p); n = noise(161, 2, 40, 1.3) + (noise(162, 2, 40, 1.2, sx=.3, sy=4) - .5) * .5
    t = mix(rgb('#a9b0a8'), rgb('#9aa8a6'), noise(163, 2, 20)); r = smooth(.56, .66, n); t = mix(t, mix(rgb('#b06a3c'), rgb('#7d4534'), noise(164, 6, 60, 1)), r * .9)
    t = t * (.68 + .38 * s[..., None]); seam = np.abs((YY % N) - N * .5); sl = 1 - smooth(2, 6, seam); t = mix(t, t * .45, sl); h = s * .7 + r * .04 - sl * .1
    c, h = paint(t, h, np.pi / 2, 165, big=(58, 12), small=(24, 6), rim=.14, cav=.2, spread=5, jit=.04); return out(c, h, .5 + r * .4, 6)


def l_shingle():
    """Overlapping slates, lower edge casts a shadow. Picture down = down the roof."""
    x, y = warp(171, 5, 2, 8); w, hh = N / 9, N / 8; ids, u, v, _ = rows(x, y, w, hh, .5, 5, .1)
    cut = rnd(ids, 3) * 13; low = hh - 4 - cut + (np.abs(u - w / 2) / w) ** 3 * -46; sx = np.minimum(u, w - u) - 2.5
    inside = np.minimum(low - v, sx * 1.4); body = smooth(-1, 5, inside); t = pick(ids, ['#8c93a6', '#7d879c', '#9a98a6', '#868a92', '#747c94', '#9c8f98'], 5, .13)
    t = t * (.8 + .34 * (v / hh))[..., None] * (.88 + .24 * noise(172, 5, 70, 1, sx=1.5)[..., None])
    t = mix(t * .3, t, body); ms = smooth(.62, .74, noise(173, 2, 22) + (1 - v / hh) * .1); t = mix(t, rgb('#7f9464') * (.75 + .5 * noise(174, 20, 90, .7)[..., None]), ms * .75 * body)
    h = body * (.25 + .5 * v / hh + .15 * rnd(ids, 6)) + ms * .06
    c, h = paint(t, h, np.pi / 2 + (noise(175, 1, 6) - .5) * .5, 176, big=(36, 13), small=(18, 6), rim=.22, cav=.35, spread=8, jit=.05); return out(c, h, .7, 9)


def l_moss():
    n = noise(181, 3, 60, 1.1); t = mix(rgb('#6f8a4c'), rgb('#9aab5a'), n); t = mix(t, rgb('#58754e'), smooth(.55, .8, noise(182, 2, 14))); img = t.copy()
    b = np.zeros((N, N), np.float32); ang = np.pi / 2 + (noise(183, 2, 8) - .5) * 2.4
    for k, (nn, l, w) in enumerate([(5200, 26, 9), (12000, 17, 5), (9000, 12, 4)]): strokes(img, t * (.82 + k * .15), nn, l, w, ang, 184 + k, .9, .13, .02, bump=b, spread=24)
    ids, f1, e, dx, dy = voronoi(XX, YY, 11, 11, 8, 1); fl = (1 - smooth(3, 5.5, f1)) * (rnd(ids, 4) > .7); img = mix(img, pick(ids, ['#efe3c0', '#e8b45c', '#d79ab0'], 3), fl)
    h = blur(b, .9) * .22 + n * .3 + .3; img = img * (.72 + .5 * np.clip(blur(b, 1.2) * .5 + .5, 0, 1))[..., None]; return out(np.clip(img, 0, 1), np.clip(h, 0, 1), .95, 7)


def l_concrete():
    n = noise(191, 1, 24, 1.4); t = mix(rgb('#aaa8a4'), rgb('#9a9ba0'), n) * (.9 + .2 * noise(192, 6, 90, .9)[..., None]); st = smooth(.6, .85, noise(193, 1, 26, 1.3, sx=.3, sy=3)); t = mix(t, t * rgb('#c9bfa8'), st * .6)
    seam = np.minimum(np.abs(XX - N / 2), np.minimum(np.abs(YY - 2), np.abs(YY - N / 2))); seam = np.minimum(seam, np.minimum(XX, N - XX)); sl = 1 - smooth(2, 5, seam)
    hole = np.zeros((N, N), np.float32)
    for hx in (128, 384, 640, 896):
        for hy in (128, 384, 640, 896): hole = np.maximum(hole, 1 - smooth(9, 12, np.hypot(XX - hx, YY - hy)))
    cr = crack(194, 6, 1.8); pit = smooth(.74, .78, noise(195, 16, 90, .6)); t = mix(t, t * .5, np.clip(sl * .8 + cr * .8 + pit * .35 + hole * .7, 0, 1)); h = .7 + (n - .5) * .16 - sl * .16 - cr * .2 - pit * .08 - hole * .25
    c, h = paint(t, h, (noise(196, 1, 4) - .5) * 2.4, 197, big=(60, 22), small=(24, 9), rim=.16, cav=.3, spread=16, jit=.03); return out(c, h, .86, 6)


def worn(t, h, seed, amt=.72):
    """Old paper: seams, peeled corners that show plaster, water stains."""
    seam = np.minimum(XX % 512, 512 - XX % 512); sl = 1 - smooth(1, 3.5, seam); peel = noise(seed, 2, 16, 1.5) + (noise(seed + 1, 14, 60, 1) - .5) * .1 + sl * .02; m = smooth(amt, amt + .012, peel); lip = smooth(amt - .02, amt, peel) * (1 - m)
    t = mix(t, t * .62, sl * .7); st = noise(seed + 2, 1, 10, 1.6); ringy = smooth(.60, .63, st) * (1 - smooth(.63, .70, st)); t = mix(t, t * rgb('#d2b183'), ringy * .6 + smooth(.62, .7, st) * .3)
    t = mix(t, t * 1.25 + .06, lip * .8); t = mix(t, mix(rgb('#b9a48c'), rgb('#a08c7a'), noise(seed + 3, 4, 50, 1)), m); return t, h - m * .3 + lip * .1 - sl * .05, m


def l_damask():
    w = N / 4; hh = N / 3; j = np.floor(YY / hh); u = ((XX + (j % 2) * w / 2) % w) / w * 2 - 1; v = (YY % hh) / hh * 2 - 1; au = np.abs(u)
    d1 = np.hypot(au * 1.25, v * .95 + .1) + .1 * np.cos(np.arctan2(v, au) * 6); body = 1 - smooth(.5, .53, d1); inner = (1 - smooth(.2, .23, np.hypot(au * 1.5, v + .05))) ; ring = (1 - smooth(.34, .37, d1)) - (1 - smooth(.27, .3, d1))
    leaf = 1 - smooth(.12, .15, np.hypot((au - .34) * 1.0 + (v - .62) * .55, (v - .62) * .5)); stem = (1 - smooth(.018, .035, np.abs(au - .16 * np.sin(v * 3.2 + 1.2)))) * (np.abs(v) > .4); tip = 1 - smooth(.06, .09, np.hypot(au * 1.6, v + .78))
    m = np.clip(np.maximum.reduce([body - ring - inner, leaf, stem * .9, tip]), 0, 1); t = np.broadcast_to(rgb('#a3949c'), (N, N, 3)) * (.94 + .12 * noise(201, 2, 30)[..., None]); t = mix(t, rgb('#cdb99a'), m * .85); t = mix(t, rgb('#84757f'), np.clip(inner + ring, 0, 1) * .6)
    t, h, pm = worn(t, .6 + m * .05, 202, .76); c, h = paint(t, h, np.pi / 2 + (noise(206, 1, 5) - .5) * .8, 207, big=(34, 12), small=(14, 5), rim=.14, cav=.2, spread=10, jit=.03); return out(c, h, .8 - m * .25 + pm * .1, 5)


def l_stripes():
    p = N / 8; u = (XX % p) / p; a = smooth(.02, .04, u) * (1 - smooth(.48, .5, u)); pin = (smooth(.70, .715, u) - smooth(.735, .75, u)) + (smooth(.78, .795, u) - smooth(.815, .83, u)); t = np.broadcast_to(rgb('#c3b49c'), (N, N, 3)) * (.94 + .12 * noise(211, 2, 30)[..., None]); t = mix(t, rgb('#94838a'), a); t = mix(t, rgb('#a98a5c'), pin * .8)
    w = p; vv = (YY % (N / 8)) / (N / 8); fl = 1 - smooth(.10, .13, np.hypot(((u - .26)), vv - .5) * (1 + .25 * np.cos(np.arctan2(vv - .5, u - .26) * 5))); t = mix(t, rgb('#d8c08e'), fl * .85)
    t, h, pm = worn(t, .6 + a * .02, 212, .74); c, h = paint(t, h, np.pi / 2, 217, big=(44, 11), small=(16, 5), rim=.14, cav=.2, spread=6, jit=.03); return out(c, h, .84, 5)


def l_flagstone():
    x, y = warp(221, 16, 2, 8); ids, f1, e, dx, dy = voronoi(x, y, 4, 5, 9, .75, .4); sd = e * .5 - 7 + (noise(222, 8, 60, 1) - .5) * 9; body = smooth(-1, 9, sd); bev = smooth(0, 30, sd)
    t = pick(ids, ['#a19ea8', '#918f9e', '#aca39f', '#88899a', '#9c949a'], 5, .1) * (.8 + .4 * noise(223, 3, 60, 1.1)[..., None]); cr = crack(224, 9, 2.0) * body; pit = smooth(.7, .75, noise(225, 12, 80, .8))
    t = mix(t, t * .58, np.clip(cr + pit * .5, 0, 1) * .85); t = t * (.84 + .18 * bev[..., None]); gap = mix(rgb('#36333e'), rgb('#52603f'), smooth(.45, .65, noise(226, 2, 14))); t = mix(gap, t, body)
    h = body * (.5 + .22 * rnd(ids, 4)) + bev * .1 - cr * .16 - pit * .06 + noise(227, 4, 50, 1.1) * .12
    c, h = paint(t, h, np.arctan2(dy, dx) + np.pi / 2, 228, big=(48, 17), small=(20, 7), rim=.22, cav=.42, spread=14, jit=.04); return out(c, h, .8 - .1 * bev, 8)


def l_books():
    """Four shelves of spines. Never look at the titles, there are none."""
    r = np.random.default_rng(23); t = np.zeros((N, N, 3), np.float32) + rgb('#1d1620'); h = np.zeros((N, N), np.float32); cols = ['#a34a48', '#3f7a6e', '#c99a52', '#6d4a6e', '#4a6a92', '#a8683f', '#d9c7a0', '#5f7a48', '#8a3f55']; sh = N // 4
    for s in range(4):
        x = 0; base = (s + 1) * sh - 26
        while x < N:
            w = int(r.integers(22, 54)); w = w if N - x - w > 24 else N - x; H = int(r.integers(int(sh * .55), int(sh * .84))); c = rgb(cols[int(r.integers(0, 9))]) * (.85 + r.random() * .3)
            if r.random() < .07: x += int(w * .8); continue
            y0 = base - H; uu = np.linspace(-1, 1, w); sha = np.sqrt(np.clip(1 - (uu * .92) ** 2, 0, 1)); t[y0:base, x:x + w] = c * (.55 + .5 * sha)[None, :, None]; h[y0:base, x:x + w] = .35 + .4 * sha[None] + r.random() * .15
            g = rgb('#e6c67c') if r.random() < .75 else c * 1.4
            for b in ([.1, .14, .82] if r.random() < .6 else [.12, .3, .34, .8]): yy = y0 + int(b * H); t[yy:yy + 5, x + 2:x + w - 2] = g * (.6 + .45 * sha[2:-2])[None, :, None]; h[yy:yy + 5, x + 2:x + w - 2] += .05
            if r.random() < .5: yy = y0 + int(.42 * H); t[yy:yy + int(H * .2), x + w // 4:x + w - w // 4] = g * .9
            x += w
        yy = slice(base, base + 26); t[yy] = rgb('#a8764f') * (.9 + .2 * noise(231, 3, 60, 1, sx=6)[yy][..., None]); h[yy] = .95; t[base + 22:base + 26] *= .5; k = min(N, base + 26 + 34); fade = np.linspace(.3, 1, k - base - 26)[:, None, None] if k > base + 26 else 1
        if k > base + 26: t[base + 26:k] *= fade
    t[:34] *= np.linspace(.3, 1, 34)[:, None, None]
    c, h = paint(t, h, np.pi / 2, 232, big=(30, 8), small=(14, 4), rim=.16, cav=.3, spread=4, jit=.05); return out(c, h, .7, 5, .4)


def l_canvas():
    """Tent cloth: broad stripes, weave, folds."""
    p = N / 4; u = (XX + (noise(241, 1, 5) - .5) * 16) % p / p; s = smooth(.0, .015, u) * (1 - smooth(.5, .515, u)); fold = noise(242, 1, 12, 1.3, sx=2, sy=.25); t = mix(rgb('#dccfb6'), rgb('#8d7f86'), s) * (.8 + .4 * fold[..., None]); we = .5 + .25 * (np.sin(XX * np.pi / 2) + np.sin(YY * np.pi / 2)); st = smooth(.6, .8, noise(243, 1, 10)); t = mix(t, t * rgb('#c9b08c'), st * .5)
    e = np.minimum(np.abs(u - .008), np.abs(u - .508)); stitch = (1 - smooth(.008, .014, np.abs(e - .02))) * (np.sin(YY * .22) > 0); t = mix(t, rgb('#6e5a5e'), stitch * .7)
    c, h = paint(t, fold * .5 + .2 + we * .03, np.pi / 2 + (fold - .5) * .8, 244, big=(60, 18), small=(22, 7), rim=.16, cav=.25, spread=7, jit=.03); return out(c, h, .92, 6)


def make(name):
    c, h, n, r = globals()['l_' + name](); r = np.clip(np.broadcast_to(r, (N, N)), .05, 1); cav = np.clip(1 - (blur(h, 10) - h) * 2.4, 0, 1)
    os.makedirs(ROOT + '/src', exist_ok=True); save(f'{ROOT}/src/{name}.png', np.dstack([c, h])); save(f'{ROOT}/src/{name}_n.png', np.dstack([r, n[..., 1] * .5 + .5, cav, n[..., 0] * .5 + .5])); return name


CALM = {'planks': .5, 'beam': .55, 'brick': .6, 'rug': .75, 'dockwood': .85, 'rust': .8}     # colour kept: the lamps are warm already, orange wood on top turned whole rooms orange


def calm(im, k):
    """Less colour, same light and dark, mean back to neutral, so a tint in themes.json is the colour you get."""
    a = np.asarray(im).astype(np.float32); g = (a[..., :3] * [.3, .59, .11]).sum(-1, keepdims=True); c = g + (a[..., :3] - g) * k
    c = c * (127.5 / c.reshape(-1, 3).mean(0)) ** .5; return Image.fromarray(np.concatenate([np.clip(c, 0, 255), a[..., 3:]], -1).astype(np.uint8), 'RGBA')


def pack(suf):
    im = Image.new('RGBA', (COLS * N, ROWS * N))
    for i, l in enumerate(LAYERS): t = Image.open(f'{ROOT}/src/{l}{suf}.png').convert('RGBA'); im.paste(calm(t, CALM[l]) if not suf and l in CALM else t, ((i % COLS) * N, (i // COLS) * N))
    write(im, f'{ROOT}/' + ('world_normal' if suf else 'world_albedo') + '.png', compress_level=1)


def grime():
    """Four unrelated clouds for dirt, moss, puddles and sparkle. Sampled by world position."""
    save(f'{ROOT}/grime.png', np.dstack([noise(301, 1, 24, 1.5), noise(302, 2, 60, 1.3), noise(303, 2, 20, 1.5), noise(304, 6, 90, .8)])[::2, ::2])


if __name__ == '__main__':
    names = [a for a in sys.argv[1:] if a in LAYERS] or ([] if 'pack' in sys.argv else LAYERS)          # pack: only put the sheets together again
    with ProcessPoolExecutor(8) as ex:
        ex.submit(grime)
        for f in [(n, ex.submit(make, n)) for n in names]:
            try: f[1].result(); print('ok', f[0], flush=True)
            except Exception as e: print('FAIL', f[0], repr(e), flush=True)
    os.path.exists(ROOT + '/src/.gdignore') or open(ROOT + '/src/.gdignore', 'w').close()
    if all(os.path.exists(f'{ROOT}/src/{l}_n.png') for l in LAYERS):
        with ProcessPoolExecutor(2) as ex: list(ex.map(pack, ['', '_n']))
