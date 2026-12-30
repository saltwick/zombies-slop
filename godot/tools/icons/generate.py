#!/usr/bin/env python3
"""Generate the table-specific stickers with the UI kit's palette and renderer.

From godot/: python3 tools/icons/generate.py && tools/check.sh
Then: godot --headless --script tools/icons/check.gd
"""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ui"))
import effects, gear, cast, weapons, drinks


# Drawn for crates that are out of the game for now.
RESTING = {'crate_knife', 'crate_glove', 'crate_drop'}


def references(value):
    if isinstance(value, list):
        for item in value:
            yield from references(item)
    elif isinstance(value, dict):
        for key, item in value.items():
            if key == "icon":
                yield item
            else:
                yield from references(item)


def main():
    directory = ROOT / "assets/icons"
    drawings = {}
    for page in (cast, gear, effects, weapons, drinks):
        page.draw(drawings)
    ids = {key for f in (ROOT / 'data').glob('*.json') if f.stem != 'renames'
           for key in references(json.loads(f.read_text()))}
    if drawings.keys() - ids - RESTING:
        sys.exit(f"Unreferenced stickers: {sorted(drawings.keys() - ids - RESTING)}")
    for key, art in drawings.items():
        path = directory / (key + '.svg')
        svg = art.svg()
        if not path.exists() or path.read_text() != svg:
            path.write_text(svg)
        settings = path.with_suffix('.svg.import')
        if not settings.exists():
            settings.write_text(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/icons/{key}.svg"

[params]

compress/mode=0
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
detect_3d/compress_to=0
svg/scale=2.5
''')
    missing = ids - {f.stem for f in directory.glob('*.svg')}
    if missing:
        sys.exit(f'Missing icons: {sorted(missing)}')
    print(f'{len(drawings)} stickers generated, {len(ids)} referenced icons covered.')


if __name__ == '__main__':
    main()
