#!/usr/bin/env python3
"""Compares the numbers of the browser version (data/original) with data/*.json.
Prints every difference and how many values agree. Read only. Known changes are explained in docs/PARITY.md."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "data"
OLD = ROOT / "original"
TEXT = {"name", "pap", "desc", "joke", "say", "rarity", "color", "icon", "sfx", "id", "label", "tier", "kind", "short"}
same = 0
rows: list[str] = []


def load(path: Path):
    return json.loads(path.read_text())


def diff(where: str, a, b) -> None:
    """a = browser, b = Godot. Extra Godot keys are fine."""
    global same
    if isinstance(a, dict):
        for k, v in a.items():
            if k in TEXT:
                continue
            if not isinstance(b, dict) or k not in b:
                rows.append(f"{where}.{k}: browser {json.dumps(v)[:90]}, not here")
            else:
                diff(f"{where}.{k}", v, b[k])
    elif isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
        for i, v in enumerate(a):
            diff(f"{where}[{i}]", v, b[i])
    elif a == b or (isinstance(a, (int, float)) and isinstance(b, (int, float)) and abs(a - b) < 1e-6):
        same += 1
    else:
        rows.append(f"{where}: browser {json.dumps(a)[:90]}, now {json.dumps(b)[:90]}")


def main() -> int:
    c = load(OLD / "constants.json")
    t = {p.stem: load(p) for p in ROOT.glob("*.json")}
    print("constants keys:", " ".join(c), "\n")
    diff("weapon", c["WEAPONS"], t["weapons"])
    diff("zombie", c["ZDEF"], t["zombies"])
    diff("knife", c["KNIVES"], t["knives"])
    diff("powerup", c["POWERUPS"], t["powerups"])
    # crates: one luggage case took the place of the knife case, the glove case and the crate zombies dropped (Sam, 2026-12-30)
    diff("box.pool", c["BOX"]["pool"], {k: v["box"] for k, v in t["weapons"].items()})
    cards = load(OLD / "cards.json")
    ren = {"whale": "gary"}
    diff("card", {ren.get(x["id"], x["id"]): x for x in cards["CARDS"]}, t["cards"])
    for f, name in (("gum", "gum"), ("ice", "ice_ride"), ("shield", "lid")):
        leaves(f, load(OLD / f"{f}.json"), t[name])
    player(c, t)
    movement(t["movement"])
    print("\n".join(rows))
    print(f"\n{same} values the same, {len(rows)} different or not found")
    return 0


def player(c: dict, t: dict) -> None:
    """Body, points, grenade, machine, gloves and stalls: the same numbers under other names."""
    p, mv = c["PLAYER"], t["movement"]["body"]
    for a, b in (("hp", "hp"), ("regenDelay", "regen_delay"), ("regenPerSec", "regen"), ("mana", "mana"), ("manaRegen", "mana_regen"), ("bleedout", "bleedout"), ("reviveTime", "revive_time"), ("useRange", "use_range"), ("eye", "eye"), ("height", "height"), ("radius", "radius")):
        diff(f"player.{a}", p[a], t["player"].get(b))
    for a, b in (("walk", "walk"), ("sprint", "sprint"), ("jump", "jump"), ("gravity", "gravity"), ("stepUp", "step_up")):
        diff(f"player.{a}", p[a], mv.get(b))
    pts = t["economy"]["points"]
    diff("points", c["PTS"], pts)
    diff("points.start", p["startPoints"], pts["start"])
    diff("points.chair", c["CHAIR"]["pts"], pts["chair"])
    diff("grenade", c["GRENADE"], t["combat"]["grenade"])
    diff("stab", c["STAB"], t["combat"]["stab"])
    diff("knife.walk", c["KNIFE_SPEED"], t["combat"]["melee"]["speed_with_knife"])
    m = c["PAP"]
    diff("machine", [m["cost"], m["dmg"], m["mag"], m["reserve"]], [t["economy"]["machine"]["cost"]] + [t["combat"]["machine"][k] for k in ("damage", "mag", "reserve")])
    stat = {"knife": ("damage", "mul"), "head": ("head_mult", "mul"), "reload": ("reload_time", "mul"), "speed": ("move_speed", "mul"), "heal": ("knife_heal", "add"), "points": ("kill_points", "mul")}
    for g, row in c["GLOVES"].items():
        have = {e["stat"]: e for e in t["gloves"].get(g, {}).get("effects", []) if "stat" in e}
        for k, v in row.items():
            if k in stat:
                diff(f"glove.{g}.{k}", v, have.get(stat[k][0], {}).get(stat[k][1]))
    for k, row in c["PERKS"].items():
        diff(f"perk.{k}.cost", row["cost"], t["perks"].get({"voidt": "mana"}.get(k, k), {}).get("cost"))


def movement(m: dict) -> None:
    """The tables inside client/player.js, read from the source."""
    js = (ROOT.parents[1] / "client" / "player.js").read_text()

    def table(name: str) -> dict:
        body = re.search(name + r" = \{([^}]*)\}", js).group(1)
        return {k: float(v) for k, v in re.findall(r"(\w+): ?([\d.]+)", body)}

    slide = table("SLIDE")
    slide["max"] = slide.pop("hopMax")
    diff("slide", slide, m["slide"])
    diff("hop", table("HOP"), m["hop"])
    diff("push", table("PUSH"), m["push"])
    for what, pattern, now in (("crawl", r"p\.down \? ([\d.]+)", m["body"]["crawl"]), ("aim", r"ads \|\| guard\) speed \*= ([\d.]+)", m["body"]["aim"]), ("back", r"f < 0\) speed \*= ([\d.]+)", m["body"]["back"]),
            ("jump buffer", r"jumpBuf = ([\d.]+); keys", m["jump"]["buffer"]), ("hop top", r"Math\.min\(([\d.]+), speed \* HOP", m["hop"]["top"]), ("bob", r"bob \+= sp \* dt \* ([\d.]+)", m["camera"]["bob_rate"])):
        got = re.search(pattern, js)
        diff(f"move.{what}", float(got.group(1)) if got else None, now)
    got = re.search(r"p\.onGround \? \(moving \? (\d+) : (\d+)\) : \(moving \? (\d+) : (\d+)\)", js)
    diff("move.accel", [float(x) for x in got.groups()], [m["accel"][k] for k in ("ground", "stop", "air", "air_idle")])


def leaves(where: str, a, b) -> None:
    """Tables with another shape: every number of the browser table must exist somewhere under the same key or value."""
    global same
    bag: list[float] = []

    def collect(o) -> None:
        if isinstance(o, dict):
            for v in o.values():
                collect(v)
        elif isinstance(o, list):
            for v in o:
                collect(v)
        elif isinstance(o, (int, float)) and not isinstance(o, bool):
            bag.append(float(o))

    def walk(path: str, o) -> None:
        global same
        if isinstance(o, dict):
            for k, v in o.items():
                walk(f"{path}.{k}", v)
        elif isinstance(o, list):
            for i, v in enumerate(o):
                walk(f"{path}[{i}]", v)
        elif isinstance(o, (int, float)) and not isinstance(o, bool):
            if any(abs(o - x) < 1e-6 for x in bag):
                same += 1
            else:
                rows.append(f"{path}: browser {o}, no such number in the new table")

    collect(b)
    walk(where, a)


if __name__ == "__main__":
    sys.exit(main())
