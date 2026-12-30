#!/usr/bin/env python3
"""Heat maps from bot games. Usage: python3 tools/maps/heat.py <map> [out.png]   (reads .shots/playtest/<map>_*.json, all seeds together)
One row per storey: where zombies stand, where bots walk, where zombies got stuck (jams), where bots went down."""
import glob, json, math, sys
from PIL import Image, ImageDraw

CELL = 11
WHAT = [("zombies", 4), ("bots", 5), ("jams", 6), ("downs", 7)]


def heat(v):
    """0..1 -> dark blue, red, yellow"""
    stops = [(24, 30, 48), (60, 40, 130), (190, 40, 90), (250, 140, 40), (255, 250, 170)]
    p = min(max(v, 0), 0.999) * (len(stops) - 1)
    a, b, f = stops[int(p)], stops[int(p) + 1], p % 1
    return tuple(int(x + (y - x) * f) for x, y in zip(a, b))


def main():
    name = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else f".shots/playtest/{name}_heat.png"
    cells, size, files = {}, [0, 0], [f for f in sorted(glob.glob(f".shots/playtest/{name}_*.json"))]
    for f in files:
        d = json.load(open(f))
        size = d["size"]
        for n in d["nodes"]:
            key = (n[0], n[1], math.floor((n[2] + 2.2) / 4), n[2])
            row = cells.setdefault(key, [n[3], 0, 0, 0, 0])
            for k in range(4):
                row[1 + k] += n[4 + k]
    levels = sorted({k[2] for k in cells})
    top = [max(1, sorted(r[1 + k] for r in cells.values())[-1 - (len(cells) // 200 if k < 2 else 0)]) for k in range(4)]
    deep = max(k[1] for k in cells) + 2
    im = Image.new("RGB", (4 * size[0] * CELL, len(levels) * (deep * CELL + 14)), (10, 12, 18))
    dr = ImageDraw.Draw(im)
    for li, level in enumerate(levels):
        for k in range(4):
            ox, oy = k * size[0] * CELL, li * (deep * CELL + 14)
            dr.text((ox + 4, oy + 1), f"{WHAT[k][0]}  storey {level}  (max {top[k]})", fill=(220, 220, 220))
            for (x, z, lv, y), r in cells.items():
                if lv == level:
                    v = r[1 + k] / top[k]
                    dr.rectangle([ox + x * CELL, oy + 14 + z * CELL, ox + x * CELL + CELL - 2, oy + 14 + z * CELL + CELL - 2], fill=heat(v ** 0.5 if k < 2 else v))
    im.save(out)
    print(out, len(files), "games")


main()
