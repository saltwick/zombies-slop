#!/usr/bin/env python3
"""Draws maps as text: tools/maps/src/<id>.map -> data/maps/<id>.json. Format and a worked example: docs/MAPS.md.
Run: python3 tools/maps/build.py [id ...]     (default: every .map file)

A .map file is a JSON header (lines starting with // are comments), then pictures, one character per 2 m cell:
  === floor 0          one letter per room (header "legend"), # or space = solid
  === marks 0          same size, characters from the header's "marks", . = nothing
Levels are only for reading: heights come from the rooms. Several floor/marks pictures per level are fine."""
import json, pathlib, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]

def compact(v, depth=0):
    """JSON with one row per line: people edit these files."""
    pad = "\t" * (depth + 1)
    if isinstance(v, dict) and v and (depth < 1 or any(isinstance(x, (dict, list)) and len(json.dumps(x)) > 100 for x in v.values())):
        return "{\n" + ",\n".join(f"{pad}{json.dumps(k)}: {compact(x, depth + 1)}" for k, x in v.items()) + "\n" + "\t" * depth + "}"
    if isinstance(v, list) and v and isinstance(v[0], (dict, list)):
        return "[\n" + ",\n".join(pad + compact(x, depth + 1) for x in v) + "\n" + "\t" * depth + "]"
    return json.dumps(v, ensure_ascii=False)


DIRS = {"e": (1, 0), "w": (-1, 0), "s": (0, 1), "n": (0, -1)}
AREAS = {"ramps", "plats", "waters", "blockers", "holes"}     # all cells of one mark = one rectangle
LINES = {"doors", "edges"}                                    # mark the cells on both sides, the line runs between them
RAMP = {"e": 1, "w": 2, "s": 3, "n": 4}


class MapError(Exception):
    pass


def parse(path):
    lines = path.read_text().splitlines()
    cut = next((i for i, l in enumerate(lines) if l.startswith("===")), len(lines))
    head = json.loads("\n".join(l for l in lines[:cut] if not l.lstrip().startswith("//")))
    pictures, now = [], None
    for l in lines[cut:]:
        if l.startswith("==="):
            word, level = l[3:].split()[:2]
            now = (word, level, [])
            pictures.append(now)
        elif l.strip():
            now[2].append(l.rstrip("\n"))
    return head, pictures


def rects(cells):
    """Few rectangles that cover a set of cells exactly."""
    left, out = set(cells), []
    while left:
        x0, z0 = min(left, key=lambda c: (c[1], c[0]))
        x1 = x0
        while (x1 + 1, z0) in left:
            x1 += 1
        z1 = z0
        while all((x, z1 + 1) in left for x in range(x0, x1 + 1)):
            z1 += 1
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                left.discard((x, z))
        out.append([x0, z0, x1, z1])
    return out


def line_between(cells, room_of, what):
    """The straight line of cell edges between marked cells of different rooms (or of any two, when they are one room)."""
    marked, segs = set(cells), set()
    for x, z in cells:
        for dx, dz in ((1, 0), (0, 1)):
            o = (x + dx, z + dz)
            if o in marked and room_of(x, z) != room_of(*o):
                segs.add((x + 1, z, x + 1, z + 1) if dx else (x, z + 1, x + 1, z + 1))
    if not segs:
        raise MapError(f"{what}: mark the cells on both sides, in two different rooms")
    xs, zs = [s[0] for s in segs] + [s[2] for s in segs], [s[1] for s in segs] + [s[3] for s in segs]
    line = [min(xs), min(zs), max(xs), max(zs)]
    if (line[0] != line[2] and line[1] != line[3]) or len(segs) != max(line[2] - line[0], line[3] - line[1]):
        raise MapError(f"{what}: the edge is not one straight line without gaps: {sorted(segs)}")
    return line


class Build:
    def __init__(self, path):
        self.head, pictures = parse(path)
        self.legend, self.marks = self.head.pop("legend"), self.head.pop("marks", {})
        self.m = {k: v for k, v in self.head.items()}
        size = {(max(map(len, p[2])), len(p[2])) for p in pictures}
        if len(size) != 1:
            raise MapError(f"pictures differ in size: { {f'{p[0]} {p[1]}': (max(map(len, p[2])), len(p[2])) for p in pictures} }")
        self.w, self.h = size.pop()
        if "size" in self.head:                        # rows below the pictures: arena and boiler room given as rects
            if self.head["size"][0] < self.w or self.head["size"][1] < self.h:
                raise MapError(f"size {self.head['size']} is smaller than the pictures {self.w}x{self.h}")
        self.m.setdefault("size", [self.w, self.h])
        self.floor = {}                                # level -> {cell: room}
        for word, level, rows in pictures:
            if word == "floor":
                self._floor(level, rows)
        for word, level, rows in pictures:
            if word == "marks":
                self._marks(level, rows)
        self._rooms()
        if "altar_sites" in self.m:
            self._altars()

    def _altars(self):
        # First two sites sit behind the cheap exits. Deal one damage and one
        # control/support school there. Only the school changes, never the stall.
        deals = json.loads((HERE / "src/altars.json").read_text())
        sites = self.m.pop("altar_sites")
        base = deals["a"]
        if len(sites) != 6 or len(set(base)) != 6:
            raise MapError("expected six separate altar sites and schools")
        spots = []
        for index, (room, x, z, face) in enumerate(sites):
            fx, fz = DIRS[face]
            item_id = f"altar_{chr(ord('a') + index)}"
            self._list("items").append(dict(id=item_id, kind="altar", school=base[index],
                                            room=room, cx=x, cz=z, fx=fx, fz=fz))
            spots.append(item_id)
        self.m["schools"] = {"offered": sorted(base), "spots": spots}
        options = []
        for key, schools in deals.items():
            if sorted(schools) != sorted(base) or len(set(schools[:2]) & {"fire", "lightning", "toon"}) != 1:
                raise MapError(f"bad altar mix {key}")
            edits = [{"op": "set", "in": "items", "id": name, "v": {"school": school}}
                     for name, school, old in zip(spots, schools, base) if school != old]
            options.append({"id": key, "w": 1, "do": edits})
        self._list("variants").append(dict(id="altars", name="The altars", options=options))

    def _cells(self, rows):
        for z, row in enumerate(rows):
            for x, c in enumerate(row):
                yield x, z, c

    def _floor(self, level, rows):
        grid = self.floor.setdefault(level, {})
        for x, z, c in self._cells(rows):
            if c in "# ":
                continue
            if c not in self.legend:
                raise MapError(f"floor {level} at {x},{z}: '{c}' is not in the legend")
            grid[x, z] = self.legend[c]

    def _rooms(self):
        for rid, room in self.m["rooms"].items():
            cells = {c for grid in self.floor.values() for c, r in grid.items() if r == rid}
            if not cells and "rects" not in room:
                raise MapError(f"room {rid} is not drawn on any floor")
            if cells:
                room["rects"] = rects(cells)
        for rid in {r for g in self.floor.values() for r in g.values()}:
            if rid not in self.m["rooms"]:
                raise MapError(f"the legend names room {rid}, the header does not describe it")

    def _marks(self, level, rows):
        found = {}
        for x, z, c in self._cells(rows):
            if c not in ".# ":
                if c not in self.marks:
                    raise MapError(f"marks {level} at {x},{z}: '{c}' is not in marks")
                found.setdefault(c, []).append((x, z))
        grid = self.floor.get(level, {})
        for c, cells in found.items():
            spec = dict(self.marks[c])
            to, what = spec.pop("to"), f"mark '{c}' on level {level}"
            rooms = {grid.get(p) for p in cells} - {None}
            if to in AREAS:
                self._area(to, spec, cells, rooms, what)
            elif to in LINES:
                spec["line"] = line_between(cells, lambda x, z: grid.get((x, z)), what)
                y = max(self.m["rooms"][r]["h"] for r in rooms)
                self._list(to).append({"y": y, **({"a": sorted(rooms)[0], "b": sorted(rooms)[-1]} if to == "doors" and "a" not in spec else {}), **spec})
            else:
                for n, p in enumerate(cells):
                    row = dict(spec)
                    if len(cells) > 1 and "id" in row:
                        row["id"] += str(n)
                    self._one(to, row, p, grid, what)

    def _area(self, to, spec, cells, rooms, what):
        if len(rooms) > 1 or len(rects(cells)) != 1:
            raise MapError(f"{what}: {to} must be one rectangle in one room, use a second character for another one")
        x0, z0, x1, z1 = rects(cells)[0]
        if "dir" in spec:
            spec["dir"] = RAMP.get(spec["dir"], spec["dir"])
        self._list(to).append({"room": rooms.pop(), "x0": x0, "z0": z0, "x1": x1, "z1": z1, **spec})

    def _face(self, spec, p, grid, what):
        """Things hang on the wall behind them: look away from the only solid neighbour."""
        if "face" in spec:
            return DIRS[spec.pop("face")]
        solid = [d for d in DIRS.values() if (p[0] - d[0], p[1] - d[1]) not in grid or grid[p[0] - d[0], p[1] - d[1]] != grid[p]]
        if len(solid) != 1:
            raise MapError(f"{what} at {p}: {len(solid)} walls next to it, say \"face\": \"n|e|s|w\"")
        return solid[0]

    def _one(self, to, row, p, grid, what):
        x, z = p
        if to == "windows":
            near = [d for d in DIRS.values() if (x + d[0], z + d[1]) in grid] if "face" not in row else [DIRS[row.pop("face")]]
            if len(near) != 1:
                raise MapError(f"{what} at {p}: a window goes in a solid cell next to exactly one room cell, or give it a face")
            dx, dz = near[0]
            room = grid[x + dx, z + dz]
            self._list("windows").append({"id": f"w{len(self._list('windows')) + 1}", "x": x, "z": z, "dx": dx, "dz": dz, "room": room, "y": self.m["rooms"][room]["h"], **row})
            return
        if p not in grid:
            raise MapError(f"{what} at {p} is in solid ground")
        room = grid[p]
        if to in ("items", "quest.clues"):
            fx, fz = self._face(row, p, grid, what)
            row = {"id": row.get("kind", "item"), **row, "room": room, "cx": x, "cz": z, "fx": fx, "fz": fz}
            if to == "quest.clues":
                row.setdefault("y", self.m["rooms"][room]["h"] + 2.2)
        elif to in ("props", "pillars", "spawns.ground"):
            row = {**row, "room": room, "x": x, "z": z}
        elif to == "spawns.boss":
            self.m.setdefault("spawns", {})["boss"] = [x, z, self.m["rooms"][room]["h"]]
            return
        elif to.startswith("spawns."):
            row = [x, z, self.m["rooms"][room]["h"]]
        else:                                          # quest.runes, quest.ducks, decor, lights, surfaces
            row = {**row, "room": room, "cx": x, "cz": z}
        self._list(to).append(row)

    def _list(self, path):
        at = self.m
        *way, last = path.split(".")
        for part in way:
            at = at.setdefault(part, {})
        return at.setdefault(last, [])


def main(ids):
    paths = [HERE / "src" / f"{i}.map" for i in ids] or sorted((HERE / "src").glob("*.map"))
    bad = 0
    for p in paths:
        try:
            m = Build(p).m
            out = ROOT / m.pop("out", f"data/maps/{m['id']}.json")
            out.write_text(compact(m) + "\n")
            print(f"{m['id']}: {m['size'][0]}x{m['size'][1]} cells, {len(m['rooms'])} rooms, {len(m.get('items', []))} items -> {out.relative_to(ROOT)}")
        except (MapError, KeyError, ValueError) as e:
            bad = 1
            print(f"{p.name}: {type(e).__name__}: {e}", file=sys.stderr)
    return bad


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
