#!/usr/bin/env python3
"""Draws the icon set: one style (sticker with a paper edge, ink outline, two flat tones). Writes assets/icons/<id>.svg plus an import file with mipmaps.
Run: python3 tools/ui/icons.py   Add an icon: one entry in icons_a.py / icons_b.py, shapes on a 64 x 64 board, keep 8 px free on every side."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
OUT = os.path.join(os.path.dirname(__file__), '../../assets/icons')
INK = '#1b1430'; EDGE = '#fff8e6'
K = dict(red='#f2553d', dred='#b8322a', orange='#ff9a3c', dorange='#d96b1f', gold='#ffc63f', dgold='#d9912a', green='#74c95a', dgreen='#4a9440', teal='#35c2b0', dteal='#1f8a80',
         cyan='#6fdcf2', dcyan='#3aa5cf', blue='#4a8bf0', dblue='#2f5fc0', purple='#a866f0', dpurple='#7440bd', magenta='#e35fd6', dmagenta='#a83aa8', pink='#ff9cbc', dpink='#dd6b95',
         paper='#f6e7c6', dpaper='#d9bf8c', white='#fffdf6', grey='#b4bace', dgrey='#7f86a3', dark='#4a4170', ddark='#332b54', brown='#b0713f', dbrown='#7d4b29', skin='#a9c77a', dskin='#7d9c55', ink=INK)
def col(c): return K.get(c, c)
class Icon:
    def __init__(s): s.sil = []; s.body = []
    def _add(s, tag, attrs, fill, w):
        s.sil.append(f'<{tag} {attrs}/>')
        s.body.append(f'<{tag} {attrs} fill="{col(fill)}" stroke="{INK}" stroke-width="{w}"/>')
        return s
    def p(s, d, fill, w=3.4): return s._add('path', f'd="{d}"', fill, w)                       # outlined shape
    def c(s, x, y, r, fill, w=3.4): return s._add('circle', f'cx="{x}" cy="{y}" r="{r}"', fill, w)
    def e(s, x, y, rx, ry, fill, w=3.4, rot=0): return s._add('ellipse', f'cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({rot} {x} {y})"', fill, w)
    def r(s, x, y, w_, h, rx, fill, w=3.4, rot=0): return s._add('rect', f'x="{x}" y="{y}" width="{w_}" height="{h}" rx="{rx}" transform="rotate({rot} {x+w_/2} {y+h/2})"', fill, w)
    def poly(s, pts, fill, w=3.4): return s.p('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z', fill, w)
    def s_(s, d, fill, o=1): s.body.append(f'<path d="{d}" fill="{col(fill)}" fill-opacity="{o}"/>'); return s   # flat tone without outline
    def dot(s, x, y, r, fill='ink'): s.body.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{col(fill)}"/>'); return s
    def l(s, d, c='ink', w=3.2): s.body.append(f'<path d="{d}" fill="none" stroke="{col(c)}" stroke-width="{w}"/>'); return s    # a line inside the silhouette
    def tube(s, d, c, w=6):                                                                    # an outlined line
        s.sil.append(f'<path d="{d}" fill="none" stroke-width="{w+3}"/>')
        s.body.append(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w+6}"/><path d="{d}" fill="none" stroke="{col(c)}" stroke-width="{w}"/>'); return s
    def svg(s):
        def big(extra):
            out = []
            for x in s.sil:
                if 'stroke-width' in x:
                    a, b = x.split('stroke-width="'); n, c = b.split('"', 1); x = f'{a}stroke-width="{float(n)+3+extra}"{c}'
                else: x = x.replace('/>', f' stroke-width="{3.4+extra}"/>')
                out.append(x)
            return ''.join(out)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="-4 -4 72 72" stroke-linejoin="round" stroke-linecap="round">'
                f'<g stroke="{INK}" fill="{INK}" stroke-opacity="1">{big(8.2)}</g><g stroke="{EDGE}" fill="{EDGE}">{big(5.6)}</g>{"".join(s.body)}</svg>')
def star(cx, cy, r1, r2, n, a0=-90):
    return [(cx + (r1 if i % 2 == 0 else r2) * math.cos(math.radians(a0 + i * 180 / n)), cy + (r1 if i % 2 == 0 else r2) * math.sin(math.radians(a0 + i * 180 / n))) for i in range(2 * n)]
BOLT = 'M37 9L17 36L29 36L25 55L47 27L34 27Z'
def main():
    import icons_a, icons_b
    icons = {}
    for m in (icons_a, icons_b):
        for k, v in m.draw().items(): icons[k] = v
    os.makedirs(OUT, exist_ok=True)
    for k, v in icons.items():
        path = os.path.join(OUT, k + '.svg'); new = v.svg()
        if not os.path.exists(path) or open(path).read() != new: open(path, 'w').write(new)
        imp = path + '.import'
        if not os.path.exists(imp): open(imp, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/icons/%s.svg"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=true\ndetect_3d/compress_to=0\nsvg/scale=2.5\n' % k)
    print(len(icons), 'icons')
if __name__ == '__main__': main()
