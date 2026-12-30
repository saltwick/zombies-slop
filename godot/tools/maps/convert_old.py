#!/usr/bin/env python3
"""Browser maps (data/original/map_*.json, read only) -> data/maps/<id>.json in the new schema (docs/MAPS.md).
Names come from data/renames.json, everything the browser game did not have (benches, tutor, variants) from tools/maps/old_<id>.json.
Run: python3 tools/maps/convert_old.py"""
import json, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCHOOL = {"ice": "ice", "gale": "lightning", "time": "holy", "tether": "shield", "shade": "fire", "rats": "toon"}
PERK = {"voidt": "mana"}


def load(p):
    return json.loads((ROOT / p).read_text())


def renames():
    p = ROOT / "data/renames.json"
    return json.loads(p.read_text()) if p.exists() else {}


def compact(v, depth=0):
    """JSON with one row per line: people edit these files."""
    pad = "\t" * (depth + 1)
    if isinstance(v, dict) and v and (depth < 1 or any(isinstance(x, (dict, list)) and len(json.dumps(x)) > 100 for x in v.values())):
        return "{\n" + ",\n".join(f"{pad}{json.dumps(k)}: {compact(x, depth + 1)}" for k, x in v.items()) + "\n" + "\t" * depth + "}"
    if isinstance(v, list) and v and isinstance(v[0], (dict, list)):
        return "[\n" + ",\n".join(pad + compact(x, depth + 1) for x in v) + "\n" + "\t" * depth + "]"
    return json.dumps(v, ensure_ascii=False)


def hints(mid, o, names, rooms):
    misc, out = names.get("misc", {}), dict(o["hints"])
    for k in out:
        out[k] = misc.get(f"hint.{mid}.{k}", out[k])
    out["clueRooms"] = {r: rooms[r]["name"] for r in o["hints"]["clueRooms"]}
    return out


def convert(mid):
    o, names, extra = load(f"data/original/map_{mid}.json"), renames(), load(f"tools/maps/old_{mid}.json")
    room_names, door_names = names.get("rooms", {}).get(mid, {}), names.get("doors", {})
    rooms = {}
    for rid, r in o["rooms"].items():
        row = {"name": room_names.get(rid, r["name"]), "theme": r["theme"], "zone": r["theme"], "h": r["h"], "ceil": r["ceil"], "sky": r["sky"],
               "rects": [[r["x0"], r["z0"], r["x1"], r["z1"]]] + [[c["x0"], c["z0"], c["x1"], c["z1"]] for c in o["carve"] if c["room"] == rid]}
        if rid == "void":
            row["oval"] = o["void"]
        if rid in ("void", "forge"):
            row["apart"] = True
        rooms[rid] = row
    items = []
    dropped = extra.pop("dropped", [])  # things that are no longer in the game
    for it in o["interact"]:
        if it["id"] in dropped:
            continue
        it = dict(it)
        if it["kind"] == "altar":
            it["school"] = SCHOOL[it.pop("power")]
        if it["kind"] == "perk":
            it["perk"] = PERK.get(it["perk"], it["perk"])
        if it["kind"] == "pap":
            it["kind"] = "machine"
        items.append(it)
    moved = extra.pop("moved", {})    # things that hung in a doorway in the browser game
    for it in items:
        it.update(moved.pop(it["id"], {}))
    labels = extra.pop("labels", {})  # doors the browser game called "Works <-> Court"
    assert not moved, f"moved: no such item {moved}"
    m = {
        "id": mid, "name": names.get("maps", {}).get(mid, o["name"]), "size": [o["W"], o["H"]], "loose_ceilings": True,
        "rooms": rooms, "joins": o["links"],
        "doors": [{**d, "label": labels.get(d["id"], door_names.get(d["id"], d["label"]))} for d in o["doors"]],
        "plats": o["plats"], "ramps": [{**r, "stairs": True} for r in o["ramps"]], "props": o["props"],
        "pillars": [{"x": x, "z": z} for x, z in o["pillars"]], "windows": o["windows"],
        "spawns": {"players": o["playerSpawns"], "ground": o["groundSpawns"], "arena": o["voidSpawns"], "forge": o["forgeSpawns"], "boss": o["bossSpawn"]},
        "arena": {"room": "void", "z0": o["voidZ"], "cx": o["void"]["cx"], "cz": o["void"]["cz"], "rx": o["void"]["rx"], "rz": o["void"]["rz"]},
        "items": items, "start_boxes": o["startBoxes"],
        "quest": {"runes": o["runes"], "clues": o["clues"], "ducks": o["ducks"]},
        "schools": {"offered": sorted({i["school"] for i in items if i["kind"] == "altar"}), "spots": [i["id"] for i in items if i["kind"] == "altar"]},
        "menu_cam": o["menuCam"], "hints": hints(mid, o, names, rooms),
    }
    for key, v in extra.items():      # rows are appended, tables merged
        if key.startswith("#"):
            continue
        if isinstance(v, list) and isinstance(m.get(key), list):
            m[key] = m[key] + v
        elif isinstance(v, dict) and isinstance(m.get(key), dict):
            m[key] = {**m[key], **{k: {**m[key][k], **x} if isinstance(x, dict) and k in m[key] else x for k, x in v.items()}}
        else:
            m[key] = v
    (ROOT / f"data/maps/{mid}.json").write_text(compact(m) + "\n")
    print(mid, len(items), "items,", len(m.get("variants", [])), "variant groups")


if __name__ == "__main__":
    for mid in ("classic", "big"):
        convert(mid)
