"""Brush simulation and tileable pattern helpers for the painted world textures. Plain numpy + PIL, no photos.
Everything wraps at the borders. Convention: a texture has a mean brightness of about 0.5 (gamma), the vertex colour
of the model multiplies it by 2, so the vertex colour is the colour you see."""
import os
import numpy as np
from PIL import Image, ImageFilter

N = 1024
YY, XX = np.mgrid[0:N, 0:N].astype(np.float32)
_FX = np.fft.fftfreq(N)[None, :]; _FY = np.fft.fftfreq(N)[:, None]
_F2 = _FX ** 2 + _FY ** 2


def blur(a, s):
    k = np.exp(-2 * np.pi ** 2 * s * s * _F2)
    if a.ndim == 3:
        return np.stack([blur(a[..., i], s) for i in range(a.shape[2])], -1)
    return np.fft.ifft2(np.fft.fft2(a) * k).real.astype(np.float32)


def noise(seed, lo=2, hi=60, beta=1.6, sx=1.0, sy=1.0):
    """Tileable cloud noise in 0..1, mean 0.5. lo/hi: band in cycles per tile. sx/sy stretch it."""
    r = np.random.default_rng(seed)
    f = np.sqrt((_FX * N * sx) ** 2 + (_FY * N * sy) ** 2); f[0, 0] = 1
    amp = np.where((f >= lo) & (f <= hi), f ** -beta, 0)
    v = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * amp).real
    v = v / (v.std() * 5) + .5
    return np.clip(v, 0, 1).astype(np.float32)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def mix(a, b, t):
    if isinstance(t, np.ndarray) and t.ndim == 2 and (np.ndim(a) == 3 or np.ndim(b) == 3 or np.ndim(a) == 1 or np.ndim(b) == 1):
        t = t[..., None]
    return a * (1 - t) + b * t


def rgb(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def solid(h):
    return np.broadcast_to(rgb(h), (N, N, 3)).copy()


def at(img, x, y):
    return img[np.mod(np.rint(y).astype(int), N), np.mod(np.rint(x).astype(int), N)]


def warp(seed, amp, lo=2, hi=10):
    return XX + (noise(seed, lo, hi) - .5) * 2 * amp, YY + (noise(seed + 1, lo, hi) - .5) * 2 * amp


def rows(x, y, w, h, shift=.5, seed=0, jitter=0.0):
    """Running bond. Returns id (int), u, v in cell pixels, distance to the cell edge in pixels."""
    nr = int(round(N / h)); nc = int(round(N / w)); r = np.random.default_rng(seed)
    row = np.floor(y / h).astype(int); rr = np.mod(row, nr)
    off = r.random(nr) * jitter * w + np.where(np.arange(nr) % 2, shift * w, 0)
    xs = x + off[rr]; col = np.floor(xs / w).astype(int); cc = np.mod(col, nc)
    u = xs - col * w; v = y - row * h
    return rr * nc + cc, u, v, np.minimum(np.minimum(u, w - u), np.minimum(v, h - v))


def sd_round(u, v, w, h, r, gap):
    """Signed distance inside (positive) a rounded rectangle of cell size w,h with a gap around."""
    qx = np.abs(u - w / 2) - (w / 2 - gap - r); qy = np.abs(v - h / 2) - (h / 2 - gap - r)
    return -(np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r)


def voronoi(x, y, nx, ny, seed, jit=.8, rowshift=0.0):
    """Tileable cells. Returns id, F1, F2-F1 (edge distance-ish, pixels), dx, dy to the centre."""
    r = np.random.default_rng(seed); w = N / nx; h = N / ny
    px = .5 + (r.random((ny, nx)) - .5) * jit; py = .5 + (r.random((ny, nx)) - .5) * jit
    sh = (np.arange(ny) % 2) * rowshift
    cy = np.floor(y / h).astype(int)
    best = np.full((N, N), 1e9, np.float32); sec = best.copy(); idd = np.zeros((N, N), int); bx = best.copy(); by = best.copy()
    for j in (-1, 0, 1):
        yy = cy + j; ym = np.mod(yy, ny); xx0 = np.floor(x / w - sh[ym]).astype(int)
        for i in (-1, 0, 1):
            xx = xx0 + i; xm = np.mod(xx, nx)
            dx = x - (xx + sh[ym] + px[ym, xm]) * w; dy = y - (yy + py[ym, xm]) * h
            d = np.hypot(dx, dy); n = d < best
            sec = np.where(n, best, np.minimum(sec, d)); best = np.where(n, d, best)
            idd = np.where(n, ym * nx + xm, idd); bx = np.where(n, dx, bx); by = np.where(n, dy, by)
    return idd, best, sec - best, bx, by


def pick(ids, cols, seed, jitter=.04):
    """One palette colour per element with a little brightness change."""
    r = np.random.default_rng(seed); n = int(ids.max()) + 1
    pal = np.stack([rgb(c) for c in cols])[r.integers(0, len(cols), n)]
    pal = pal * (1 + (r.random((n, 1)) - .5) * 2 * jitter) + (r.random((n, 3)) - .5) * jitter * .5
    return pal[ids].astype(np.float32)


def rnd(ids, seed):
    r = np.random.default_rng(seed); return r.random(int(ids.max()) + 1).astype(np.float32)[ids]


# ---------------------------------------------------------------- brush
_brushes = {}


def brush(l, w, ang, var):
    """Bristle mask, ang in 0..23 (7.5 degree steps over 180)."""
    k = (l, w, ang, var)
    if k in _brushes: return _brushes[k]
    r = np.random.default_rng(var * 97 + l); L = l * 2; W = w * 2; pad = 4
    a = np.zeros((W + pad * 2, L + pad * 2), np.float32)
    v = np.linspace(-1, 1, W); u = np.linspace(-1, 1, L)
    ends = 1 - r.random(W) * .45; starts = 1 - r.random(W) * .22
    streak = .55 + .45 * np.convolve(r.random(W + 4), np.ones(3) / 3, 'same')[2:-2]
    body = np.clip((1 - np.abs(v) ** 3)[:, None] * 1.6, 0, 1)
    m = body * streak[:, None] * np.clip((ends[:, None] - u[None]) * 6, 0, 1) * np.clip((starts[:, None] + u[None]) * 9, 0, 1)
    m *= (1 - .35 * (u[None] * .5 + .5))
    a[pad:-pad, pad:-pad] = m
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).rotate(-ang * 7.5, Image.BICUBIC, expand=True)
    im = im.resize((max(3, im.width // 2), max(3, im.height // 2)), Image.LANCZOS)
    out = np.asarray(im, np.float32) / 255; _brushes[k] = out
    return out


def strokes(img, target, n, l, w, angle, seed, op=.85, jit=.03, hue=.015, where=None, bump=None, spread=6.0):
    """Stamp n brush strokes on img (in place). Colour comes from target under the stroke. angle: field or number, radians."""
    r = np.random.default_rng(seed); tb = blur(target, max(1.2, w * .22)) if target.ndim == 3 else target
    done = 0; tries = 0
    while done < n and tries < n * 6:
        m = min(n * 2, 60000); xs = r.random(m) * N; ys = r.random(m) * N
        if where is not None:
            keep = at(where, xs, ys) > r.random(m); xs, ys = xs[keep], ys[keep]
        tries += m
        for x, y in zip(xs[:n - done], ys[:n - done]):
            xi, yi = int(x), int(y)
            a = float(angle[yi, xi]) if isinstance(angle, np.ndarray) else angle
            q = int(round((np.degrees(a) + r.normal() * spread) / 7.5)) % 24
            b = brush(l, w, q, int(r.integers(0, 5))); bh, bw = b.shape
            iy = np.arange(yi - bh // 2, yi - bh // 2 + bh) % N; ix = np.arange(xi - bw // 2, xi - bw // 2 + bw) % N
            c = tb[yi, xi] * (1 + r.normal() * jit) + r.normal(size=3) * hue
            ii = np.ix_(iy, ix); al = (b * op)[..., None]
            img[ii] = img[ii] * (1 - al) + c * al
            if bump is not None: bump[ii] += (b - .4) * r.normal() * .5
            done += 1
    return img


def tangent_angle(h, s=3):
    """Brush along the contour of the shape instead of across it."""
    g = blur(h, s); gy = np.roll(g, -1, 0) - np.roll(g, 1, 0); gx = np.roll(g, -1, 1) - np.roll(g, 1, 1)
    return np.arctan2(gy, gx) + np.pi / 2


def paint(target, h, angle, seed, big=(44, 15), small=(20, 6), rim=.16, cav=.35, density=1.0, op=.85, jit=.03, hue=.012, spread=8.0, bump_amt=.05):
    """The common painterly finish: painted bevel light, deep cavities, two sizes of visible strokes. h in 0..1.
    Returns colour, height with brush relief."""
    s = blur(h, 1.6); gy = np.roll(s, -2, 0) - np.roll(s, 2, 0); gx = np.roll(s, -2, 1) - np.roll(s, 2, 1)
    light = np.clip((gx * .45 + gy * .9) * 2.2, -1, 1)          # light from the upper left; down in the picture is -v
    cavity = np.clip((blur(h, 9) - s) * 2.2, 0, 1)
    t = target * (1 - cavity[..., None] * cav)
    t = np.where(light[..., None] > 0, t + (1.08 - t) * light[..., None] * rim * 2, t * (1 + light[..., None] * rim * 2.4))
    img = t.copy().astype(np.float32); bump = np.zeros((N, N), np.float32)
    area = N * N
    strokes(img, t, int(area / (big[0] * big[1]) * 1.6 * density), *big, angle, seed, op, jit, hue, bump=bump, spread=spread)
    detail = np.clip(np.abs(blur(img, 1) - t).sum(-1) * 5 + .15, 0, 1)
    strokes(img, t, int(area / (small[0] * small[1]) * 1.2 * density), *small, angle, seed + 1, op, jit * .8, hue, where=detail, bump=bump, spread=spread)
    img = mix(img, t, .22 + .35 * smooth(.1, .5, np.abs(light)))
    return np.clip(img, 0, 1), np.clip(h + blur(bump, .7) * bump_amt, 0, 1.2)


def level(img, mean=.5, sat=1.0):
    g = img.mean(-1, keepdims=True); img = g + (img - g) * sat
    lum = (img * np.array([.3, .59, .11])).sum(-1).mean(); return np.clip(img * mean / lum, 0, 1)


def normal(h, strength):
    s = blur(h, .8); gx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * strength; gy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)       # +Y up (OpenGL), picture rows go down
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def write(im, path, **kw):
    """In one go: an import running in another shell must never read half a file."""
    im.save(path + '.tmp', 'PNG', **kw); os.replace(path + '.tmp', path)


def save(path, a):
    write(Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)), path)
