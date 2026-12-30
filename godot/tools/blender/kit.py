"""Builds the architecture kit. blender -b --factory-startup -P tools/blender/kit.py [-- theme ...]
One glb per theme in assets/models/kit/. Colours come from the palettes below, shapes from kit_styles*.py."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit_common, kit_sets, kit_landmarks
from kit_styles2 import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/models/kit')
S = dict
THEMES = {
    'tavern': (timber, S(wood='#94827a', wood2='#6c5a58', trim='#b0906c', stone='#a09aa0')),
    'library': (timber, S(wood='#84706e', wood2='#594852', trim='#b88f58', stone='#8f8896')),
    'archive': (deco, S(wood='#7e6e78', wood2='#4a4668', trim='#c9a05a', accent='#b0524e', stone='#8d8898', door='#59588a', colc='#7a789e', pic='#7c5a62', glow='#ffc870')),
    'court': (masonry, S(stone='#a3a1ae', stone2='#8b8b9e', trim='#c99a52', wall='#a08e8a', wl='brick', wood='#857a78', door='#5f7288')),
    'docks': (masonry, S(stone='#949ea6', stone2='#7d8a98', trim='#5aa6a0', wall='#8c8f94', wl='brick', wood='#84807a', door='#4f8088')),
    'pier': (festive, S(c1='#4fa3a8', c2='#ece2c8', trim='#e0a24e', wood='#8a7f78')),
    'wheel': (festive, S(c1='#c04a62', c2='#e9dcc4', trim='#5f7ec0', wood='#7d7480', glow='#ff9ab0')),
    'clock': (gothic, S(stone='#a59caa', stone2='#8a82a0', trim='#c9a05a', wood='#75697a', file='#8a7f98')),
    'industrial': (industrial, S(metal='#93a096', metal2='#5f6f72', trim='#cf8a3e', pipe='#b5714a', stone='#8f8d8c', door='#a08a5a')),
    'powerhouse': (industrial, S(metal='#a3aa9a', metal2='#4d6a72', trim='#4fc2a0', pipe='#c08a4a', stone='#8f9290', door='#5f9088')),
    'boiler': (industrial, S(metal='#9a8a86', metal2='#5f5560', trim='#c8683e', pipe='#b8703e', stone='#8d8488', door='#9a5a48')),
    'ward': (ward, S(tile='#a3b8b0', band='#4f8a82', trim='#c6cfca', paint='#a9bdb2', stone='#94a09c', door='#7fb0a4')),
    'kitchen': (ward, S(tile='#c4bfa6', band='#b8623e', trim='#c2c9c6', paint='#b8ac92', stone='#a39c90', door='#a8b0ae')),
    'laundry': (pool, S(tile='#b8d2d8', band='#4a8ca6', trim='#e8b65a', paint='#d2dedc', stone='#a3aeb2', door='#6aa6b8', glow='#9bf3ff')),
    'fish': (pool, S(tile='#6fb0ae', band='#2f6f8a', trim='#e0a24e', paint='#7cc0bc', stone='#6f9098', door='#3f8a9a', glow='#48f5ff')),
    'pool': (pool, S(tile='#a6d2d0', band='#3a8fae', trim='#f0a868', paint='#e4e0cf', stone='#a3b2b2', door='#58b0b0', glow='#ff8ad0')),
    'crypt': (gothic, S(stone='#9a97a8', stone2='#807e96', trim='#c9a05a', wood='#6f6068', file='#7f8c84', lay='flagstone')),
    'chapel': (gothic, S(stone='#b3aaa4', stone2='#968f9a', trim='#d8b060', wood='#7a6a68', file='#a08a70')),
    'tunnel': (masonry, S(stone='#8c9094', stone2='#737c86', trim='#b58a52', wall='#8f8580', wl='brick', wood='#77706e', door='#6f7f74', lay='concrete')),
    'arcade': (deco, S(wood='#6a5a94', wood2='#352c5c', trim='#ff7ac0', accent='#3fc1b4', stone='#5f588a', door='#7a4aa8', colc='#5a4a90', pic='#2f7a8a', glow='#ff61cd')),
    'ticket': (deco, S(wood='#a8685e', wood2='#7a3f48', trim='#e0b060', accent='#3f8f94', stone='#b0a098', door='#b0524e', colc='#c08a78')),
    'casino': (deco, S(wood='#5f8a70', wood2='#2f5548', trim='#dcae58', accent='#b04550', stone='#8f9a88', door='#9a3f4a', colc='#5f9078', pic='#8a3f4a', glow='#ffde60')),
    'ball': (deco, S(wood='#a8788a', wood2='#6a3f58', trim='#e6c078', accent='#d08a7a', stone='#b09aa0', door='#94506a', colc='#b88a90', pic='#5f6a8a', glow='#ffb076')),
    'lobby': (deco, S(wood='#b07f6a', wood2='#5a4a62', trim='#f0c070', accent='#2f9a9a', stone='#c0b0a4', door='#2f8088', colc='#d89a80', pic='#2f7a8a', glow='#ff9ad0')),
    'funfair': (festive, S(c1='#c0484a', c2='#f0e4c8', trim='#e0a848', wood='#8f7a6c')),
    'tent': (festive, S(c1='#7a4aa0', c2='#e8d8c4', trim='#e0a848', wood='#80708a', glow='#ff9ad4')),
}
PARTS = ['base', 'crown', 'post_base', 'post_mid', 'post_cap', 'panel_a', 'panel_b', 'panel_c', 'doorframe', 'leaf', 'window', 'col_base', 'col_mid', 'col_cap', 'beam', 'bracket', 'rail', 'step']


def build(name, fn, *a):
    parts = {}
    def k(n): parts[n] = M(sum(map(ord, name + n))); return parts[n]
    fn(k, *a)
    if name == 'common': kit_common.powered(parts)
    write(f'{OUT}/{name}.glb', parts); return parts


if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []; os.makedirs(OUT, exist_ok=True)
    for n, (style, P) in THEMES.items():
        if not want or n in want:
            got = build(n, style, P); [print('MISSING', n, p) for p in PARTS if p not in got]
    for n, fn in (('common', lambda k: (kit_common.boards(k), kit_common.lamps(k), kit_common.furniture(k), kit_common.clutter(k), kit_common.bookboard(k), kit_common.posters(k), kit_common.marks(k))), ('outside', kit_common.outside), ('sets', kit_sets.sets), ('landmarks', kit_landmarks.landmarks)):
        if not want or n in want: build(n, fn)
    if not want or 'letters' in want: kit_landmarks.letters(f'{OUT}/letters.glb')
