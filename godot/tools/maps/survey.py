# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy==2.6.0", "embreex==4.4.0.post1", "pillow==13.0.0"]
# ///
"""tools/maps/survey.sh. Godot exports the built scene, calls plan(), then renders the winners."""
import argparse
from collections import Counter
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

import numpy as np
from embreex.mesh_construction import TriangleMesh
from embreex.rtcore_scene import EmbreeScene
from PIL import Image, ImageDraw, ImageFont
from survey_cover import cover

MAPS = ("classic", "big", "resort")
ROOT = Path(".shots/survey")
DENSITY = 2  # samples per m²
TARGET = 0.86


def cameras(places):
    # One per 4 m square per room and storey, plus every stair and high corners.
    bins, halls = {}, {}
    for room, x, y, z, tall, rise in places:
        eye = [x, y, z]
        level = round(y - 1.65, 2) or 0
        key = room, level, x // 4, z // 4
        if rise:
            key = room, level, x, z, "stair"
        bins.setdefault(key, (room, eye, level, "stair" if rise else "standing"))
        if tall and not rise:
            halls.setdefault((room, level), []).append(eye)
    yield from bins.values()
    for (room, level), points in halls.items():
        if len(points) < 40:
            continue
        for dx, dz in [(1, 1), (-1, 1), (1, -1), (-1, -1)]:
            x, y, z = max(points, key=lambda p: dx * p[0] + dz * p[2])
            yield room, [x, level + 4.6, z], level, "high"


def basis(yaw, pitch):
    y, p = np.radians(yaw), np.radians(pitch)
    forward = np.array([-np.sin(y)*np.cos(p), np.sin(p), -np.cos(y)*np.cos(p)])
    right = np.array([np.cos(y), 0, -np.sin(y)])
    return np.array([right, np.cross(right, forward), forward], np.float32)


def trace_scene(faces):
    scene = EmbreeScene()
    TriangleMesh(scene, np.ascontiguousarray(faces))
    return scene


def sample(faces):
    # Systematic area sampling across the entire triangle soup. Includes the tiny
    # triangles of props without giving them more votes than an equal area of floor.
    a, b, c = faces.transpose(1, 0, 2)
    cross = np.cross(b-a, c-a)
    area = np.linalg.norm(cross, axis=1) * .5
    cumulative = np.cumsum(area, dtype=np.float64) * DENSITY
    tri = np.searchsorted(cumulative, np.arange(.5, cumulative[-1], 1))
    uv = np.random.default_rng(12345).random((len(tri), 2), dtype=np.float32)
    flip = uv.sum(axis=1) > 1
    uv[flip] = 1 - uv[flip]
    points = a[tri] + uv[:, :1]*(b[tri]-a[tri]) + uv[:, 1:]*(c[tri]-a[tri])
    # Godot fronts are clockwise. A ray from the eye points along this normal.
    return tri, points, cross[tri] / (2*area[tri, None])


def bits(ids, size):
    row = np.zeros(size, bool)
    row[ids] = True
    return int.from_bytes(np.packbits(row, bitorder="little"), "little")


def unpack(mask, size):
    return np.unpackbits(np.frombuffer(mask.to_bytes((size+7)//8, "little"), np.uint8),
                         bitorder="little")[:size].astype(bool)


def unobstructed(scene, masks, room, origins, rays, distances):
    # Embree intersects both sides. March past back faces and geometry switched
    # off by RoomSight. Also record clear lines with room switching disabled.
    live = np.arange(len(rays))
    clear = np.zeros(len(rays), bool)
    all_on = np.ones(len(rays), bool)
    start = origins
    offset = np.zeros(len(rays), np.float32)
    for _ in range(12):
        if not len(live):
            break
        hit = scene.run(start, rays[live], output=1)
        depth = offset + hit["tfar"]
        reached = depth >= distances[live] - .003
        clear[live[reached]] = True
        front = np.einsum("ij,ij->i", hit["Ng"], rays[live]) > 0
        all_on[live[front & ~reached]] = False
        shown = masks[hit["primID"]] & (1 << room) != 0
        through = ~reached & ~(front & shown)
        live = live[through]
        offset = depth[through] + .001
        start = origins[live] + rays[live]*offset[:, None]
    return clear, all_on & clear


def plan(folder):
    d = json.loads((folder / "world.json").read_text())
    faces = np.fromfile(folder / "faces.bin", np.float32).reshape(-1, 3, 3)
    count, masks, rooms, states = zip(*d["groups"])
    groups = np.repeat(np.arange(len(count)), count)
    tri, points, normals = sample(faces)
    group = groups[tri]
    owner = np.array(rooms)[group]
    visible = np.array(masks, np.int64)[group]
    state = np.array(states)[group]
    print(f"[survey] {len(faces):,} triangles, {len(points):,} surface samples")
    angles = [(yaw, pitch) for pitch in (0, -35, 35, -65, 65) for yaw in range(-180, 180, 45)]
    axes = np.stack([basis(*a) for a in angles])
    slope = math.tan(math.radians(d["fov"] / 2)) * .94  # keep a margin for the sheets
    probes = np.array([b[2] for b in axes])
    static = np.array(states)[groups] == "fixed"
    fixed = trace_scene(faces[static])
    fixed_masks = np.array(masks, np.int64)[groups[static]]
    views, missed, examples, cameras_used = [], {}, {}, []
    for room, pos, level, kind in cameras(d["places"]):
        eye = np.array(pos, np.float32)
        # Test the real dressing as well as the walkable grid. Reject tight spaces
        # and eyes inside props (nearby exits through the back of the mesh).
        hit = fixed.run(np.tile(eye, (len(probes), 1)), probes, output=1)
        back = np.einsum("ij,ij->i", hit["Ng"], probes) < 0
        if hit["tfar"].min() < .57 or (back & (hit["tfar"] < 1.8)).sum() > 4:
            continue
        cameras_used.append((room, pos, level, kind, hit["tfar"]))
    for closed in [False, True]:
        door = trace_scene(faces[np.array(states)[groups] == ("closed" if closed else "open")])
        relevant = np.flatnonzero(state == "closed" if closed else state != "closed")
        # A single set of rays per eye serves every pitch and yaw at that point.
        candidates, rows = [], []
        for room, pos, level, kind, center in cameras_used:
            eye = np.array(pos, np.float32)
            door_depth = door.run(np.tile(eye, (len(probes), 1)), probes, query="DISTANCE")
            if door_depth.min() < .57:
                continue
            delta = points[relevant] - eye
            dist2 = np.einsum("ij,ij->i", delta, delta)
            near = np.flatnonzero((dist2 < (10 if closed else 24)**2) & (dist2 > .5))
            ids = relevant[near]
            dist = np.sqrt(dist2[near])
            rays = delta[near] / dist[:, None]
            cosine = np.einsum("ij,ij->i", rays, normals[ids])
            # At least 8 projected pixels per metre at tile resolution.
            good = (cosine > (.50 if closed else .21)) & (cosine * 540 / (2*slope/.94) > 8*dist)
            ids, rays, dist = ids[good], rays[good], dist[good]
            if not len(ids):
                continue
            origins = np.tile(eye, (len(ids), 1))
            clear, all_on = unobstructed(fixed, fixed_masks, room, origins, rays, dist)
            leaves = door.run(origins, rays, query="DISTANCE") >= dist - .003
            clear &= leaves
            drawn = (visible[ids] & (1 << room)) != 0
            if not closed and room not in d["apart"]:
                hidden = ids[all_on & leaves & ~drawn]
                for other in np.unique(owner[hidden]):
                    key = room, other
                    samples = hidden[owner[hidden] == other]
                    missed.setdefault(key, set()).update(samples)
                    if len(samples) > examples.get(key, (0,))[0]:
                        direction = points[samples].mean(axis=0) - eye
                        x, y, z = direction
                        angles_to = [math.degrees(math.atan2(-x, -z)), math.degrees(math.atan2(y, math.hypot(x, z)))]
                        examples[key] = len(samples), [*pos, *[round(a, 2) for a in angles_to]]
            ids, rays = ids[clear & drawn], rays[clear & drawn]
            x, y, z = (axes @ rays.T).transpose(1, 0, 2)
            # Leave more space around shut doors so their signs and frames survive.
            margin = .65 if closed else 1
            inside = (abs(x) < z*slope*(16/9)*margin) & (abs(y) < z*slope*margin)
            central = (abs(x) < z*.60) & (abs(y) < z*.42)
            for j, (yaw, pitch) in enumerate(angles):
                if min(center[j], door_depth[j]) < 1.4 or central[j].sum() < (3 if closed else 10):
                    continue
                if inside[j].sum() < (5 if closed else 35):
                    continue
                rows.append(bits(ids[inside[j]], len(points)))
                candidates.append(dict(position=pos, yaw=yaw, pitch=pitch, level=level, kind=kind,
                                       room=d["rooms"][room], name=d["names"][room], closed=closed))
        print(f"[survey] {len(rows)} {'closed' if closed else 'open'} views at {len(cameras_used)} eyes")
        selected, possible = cover(rows, .87 if closed else TARGET, 4 if closed else 18)
        if not closed:
            reachable = possible
        else:
            reachable |= possible
        views.extend((candidates[i], rows[i]) for i in selected)

    possible = unpack(reachable, len(points))
    seen = 0
    for rank, (view, mask) in enumerate(views, 1):
        view["rank"] = rank
        view["added"] = round((mask & ~seen).bit_count() / reachable.bit_count(), 6)
        seen |= mask
    covered = unpack(seen, len(points))

    def summary(which):
        total = int((possible & which).sum())
        done = int((covered & which).sum())
        return dict(samples=total, covered=done, share=round(done/total, 5) if total else None)

    def gaps(which):
        bins = Counter(tuple(row) for row in np.floor(points[which]/4).astype(int))
        return [dict(center=(np.array(cell)*4+2).tolist(), m2=n/DENSITY) for cell, n in bins.most_common(10)]

    pictures = sorted((v for v, _ in views), key=lambda v: (v["room"], v["level"], v["closed"]))
    for i, view in enumerate(pictures):
        label = f"{d['map'][0].upper()}-{i+1:03}"
        view.update(id=label, map=d["map"], file=label+".jpg", sheet=f"sheet-{i//6+1:02}.jpg", tile=i%6+1)
    index = dict(map=d["map"], layout=d["layout"], count=len(pictures), fov=d["fov"],
                 exposure=d["exposure"], coverage=summary(True),
                 rooms={r: summary(owner == i) for i, r in enumerate(d["rooms"])},
                 missed=gaps(possible & ~covered), unreachable=gaps(~possible),
                 hidden=[dict(room=d["rooms"][a], hidden=d["rooms"][b], samples=len(s),
                              pose=examples[a, b][1]) for (a, b), s in missed.items()
                         if b >= 0 and b != a and b not in d["apart"] and len(s) >= 3], pictures=pictures)
    (folder / "index.json").write_text(json.dumps(index, indent=2))
    print(f"[survey] {len(pictures)} pictures, {index['coverage']}")


def sheets(folder):
    index = json.loads((folder / "index.json").read_text())
    font = ImageFont.truetype("DejaVuSans-Bold.ttf", 24)
    pictures = index["pictures"]
    for start in range(0, len(pictures), 6):
        page = pictures[start:start+6]
        sheet = Image.new("RGB", (1920, math.ceil(len(page)/2)*584), "#10151b")
        draw = ImageDraw.Draw(sheet)
        for i, row in enumerate(page):
            x, y = i%2*960, i//2*584
            with Image.open(folder / row["file"]) as im:
                if im.size != (1280, 720) or im.convert("L").getextrema()[1] < 50:
                    raise ValueError(f"Check {row['file']} (size or brightness)")
                sheet.paste(im.resize((960, 540), Image.Resampling.LANCZOS), (x, y+44))
            draw.text((x+14, y+6), row["id"], font=font, fill="#ffce6b")
            label = f"{row['name']}    {row['level']:+g} m"
            draw.text((x+122, y+6), label, font=font, fill="white")
            if row["closed"]:
                draw.text((x+810, y+6), "SHUT", font=font, fill="#95efdc")
        sheet.save(folder / page[0]["sheet"], quality=94, subsampling=0)

    def percent(row):
        return f"{row['share']:.1%}" if row["samples"] else "n/a"

    lines = [f"{index['map']} seed {index['layout']['seed']}  {len(pictures)} pictures, "
             f"{math.ceil(len(pictures)/6)} sheets  {percent(index['coverage'])} of candidate-visible area",
             f"Dark, exposure x{index['exposure']}, fog off. Floor levels in metres. Angles in degrees.",
             "  ".join(f"{r} {percent(s)}" for r, s in index["rooms"].items())]
    for key in ["missed", "unreachable"]:
        lines.append(f"{key} (4 m bins, estimated area) " + "  ".join(
            f"{s['m2']:g}m² @ {s['center']}" for s in index[key]))
    for s in index["hidden"]:
        pose = ",".join(f"{n:g}" for n in s["pose"])
        lines.append(f"Check culling from {s['room']} toward {s['hidden']} ({s['samples']} samples)  {pose}")
    lines.append("ID  room  level  x,y,z,yaw,pitch  state  file  sheet/tile  gain (in greedy order)")
    for v in pictures:
        pose = ",".join(f"{n:g}" for n in [*v["position"], v["yaw"], v["pitch"]])
        lines.append(f"{v['id']}  {v['name']} ({v['room']}) {v['level']:+g}m  {pose}  "
                     f"{'shut' if v['closed'] else 'open'}  {v['file']}  {v['sheet']}/{v['tile']}  "
                     f"+{v['added']:.3%} (#{v['rank']})")
    (folder / "index.txt").write_text("\n".join(lines)+"\n")
    print(lines[0])


def pairs(dest, before, pictures):
    """Old and new picture of the same camera side by side, the ones that changed most in brightness first."""
    out = dest / "recheck"
    font = ImageFont.truetype("DejaVuSans-Bold.ttf", 22)
    rows = []
    for p in pictures:
        with Image.open(before / p["file"]) as a, Image.open(out / p["file"]) as b:
            light = [float(np.asarray(im.convert("L")).mean()) for im in (a, b)]
            rows.append((light[1]/max(light[0], 1) - 1, p, a.resize((960, 540)), b.resize((960, 540))))
    rows.sort(key=lambda r: r[0])
    for start in range(0, len(rows), 3):
        page = rows[start:start+3]
        sheet = Image.new("RGB", (1920, len(page)*580), "#10151b")
        draw = ImageDraw.Draw(sheet)
        for i, (change, p, a, b) in enumerate(page):
            draw.text((14, i*580+6), f"{p['id']}  {p.get('name', '')}   before | after   light {change:+.0%}", font=font, fill="#ffce6b")
            sheet.paste(a, (0, i*580+40))
            sheet.paste(b, (960, i*580+40))
        sheet.save(out / f"pairs-{start//3+1:02}.jpg", quality=92)
    darker = [f"{p['id']} {change:+.0%}" for change, p, _, _ in rows if change < -.2]
    print(f"[survey] {len(rows)} pairs in {out}, {len(darker)} more than 20% darker: " + "  ".join(darker))


def run(map_id, args):
    start = time.monotonic()
    dest = ROOT / map_id
    dest.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=dest) as tmp:
        folder = Path(tmp).resolve()
        command = ["tools/run.sh", "--scenario=survey", f"--map={map_id}", f"--seed={args.seed}",
                   "--look=dark", "--uncapped", "--res=1280x720", f"--survey-dir={folder}"]
        if args.command == "shot":
            command.append("--single")
            if args.uncull:
                command.append("--uncull")
            picture = dict(position=args.pose[:3], yaw=args.pose[3], pitch=args.pose[4],
                           closed=args.closed, file=args.name+".jpg")
            (folder / "index.json").write_text(json.dumps(dict(pictures=[picture])))
        if args.command == "recheck":
            command.append("--single")
            before = Path(args.pose).resolve()
            old = json.loads((before / "index.json").read_text())
            command[command.index(f"--seed={args.seed}")] = f"--seed={old['layout']['seed']}"
            wanted = set(filter(None, args.name.split(",")))
            pictures = [{k: v for k, v in p.items() if k != "room"} for p in old["pictures"] if not wanted or p["id"] in wanted]
            if not pictures:
                raise SystemExit("None of these pictures is in " + str(before))
            (folder / "index.json").write_text(json.dumps(dict(pictures=pictures)))
        subprocess.run(command, check=True, env=dict(os.environ, SURVEY_PYTHON=sys.executable,
                                                    T=os.getenv("T", "240")))
        if args.command == "shot":
            (dest / "shots").mkdir(exist_ok=True)
            path = dest / "shots" / picture["file"]
            (folder / picture["file"]).replace(path)
            print(path)
        elif args.command == "recheck":
            out = dest / "recheck"
            out.mkdir(exist_ok=True)
            for old_file in out.glob("*.jpg"):
                old_file.unlink()
            for p in pictures:
                (folder / p["file"]).replace(out / p["file"])
            pairs(dest, before, pictures)
        else:
            sheets(folder)
            for pattern in ["sheet-*.jpg", f"{map_id[0].upper()}-*.jpg"]:
                for old in dest.glob(pattern):
                    old.unlink()
            for path in folder.iterdir():
                if path.name not in ("world.json", "faces.bin"):
                    path.replace(dest / path.name)
    print(f"[survey] {dest} in {time.monotonic()-start:.1f}s", flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=(*MAPS, "all", "shot", "recheck"))
    parser.add_argument("map", nargs="?", choices=MAPS)
    parser.add_argument("pose", nargs="?")
    parser.add_argument("name", nargs="?")
    parser.add_argument("--seed", type=int, default=5)
    parser.add_argument("--closed", action="store_true")
    parser.add_argument("--uncull", action="store_true")
    # Keep a negative x coordinate from being parsed as an option.
    args = parser.parse_args([" " + a if a.startswith("-") and a.count(",") == 4 else a
                              for a in sys.argv[1:]])
    if args.seed == 0:
        parser.error("Godot randomises seed 0. Choose a nonzero seed.")
    if args.command == "recheck":
        if not args.pose or not (Path(args.pose) / "index.json").is_file():
            parser.error("recheck MAP FOLDER_WITH_THE_OLD_PICTURES [ID,ID,...]")
        args.name = args.name or ""
        run(args.map, args)
    elif args.command == "shot":
        args.name = args.name or "shot"
        if not args.pose or not re.fullmatch(r"[\w.-]+", args.name):
            parser.error("shot MAP x,y,z,yaw,pitch [name] [--closed]")
        try:
            args.pose = list(map(float, args.pose.split(",")))
        except ValueError:
            parser.error("Expected x,y,z,yaw,pitch")
        if len(args.pose) != 5 or not all(map(math.isfinite, args.pose)):
            parser.error("Expected five finite numbers")
        run(args.map, args)
    else:
        if args.map or args.closed or args.uncull:
            parser.error("Only shot takes a second map argument, --closed or --uncull")
        for map_id in MAPS if args.command == "all" else [args.command]:
            run(map_id, args)


if __name__ == "__main__":
    if sys.argv[1:2] == ["plan"]:
        plan(Path(sys.argv[2]))
    else:
        main()
