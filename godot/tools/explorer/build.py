#!/usr/bin/env python3
"""Explorer page: everything in the game on one phone friendly page. Raw material first (needs the GPU):
  for p in data top models rooms; do godot --path . res://tests/env_view.tscn -- --view=explorer --part=$p --res=1920x1080; done
  A timed out room pass can continue with --resume after moving aside old captures.
  Additional sources in .shots/: play.json stills, spells/m_resort/me frames with times,
  deck/deck_small.mp4 and effects/gun_*.mp4 (pass2 where available).
  python3 tools/explorer/build.py      -> .builds/explorer/index.html (opens from disk, no server needed)"""
import json, os, re, shutil, subprocess, sys
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
R = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
RAW, OUT = R + "/.shots/explorer/", R + "/.builds/explorer/"
root, dest = Path(R), Path(OUT)
tools = root / "tools/explorer"
latest = max([*(root / "data").rglob("*.json"), root / "world/view/rooms.json"], key=lambda f: f.stat().st_mtime_ns)
if latest.stat().st_mtime_ns > Path(RAW + "data.json").stat().st_mtime_ns:
    print(f"WARNING: STALE GAME DATA! {latest} changed since the dump. Run:\n"
          "DISPLAY=:0 godot --path . res://tests/env_view.tscn -- --view=explorer --part=data --res=1920x1080", file=sys.stderr)
# Keep the last build available during a refresh. Only publish data.js after its media.

for d in ("img", "map", "room", "clip", "font", "play", "audio", "gallery"): os.makedirs(OUT + d, exist_ok=True)
D = json.load(open(RAW + "data.json")); T = D["tables"]; S = D["strings"]
rooms = json.load(open(RAW + "rooms.json"))
jobs = []

def fresh(dst, sources):
    path = dest / dst
    return path.is_file() and path.stat().st_size and all(path.stat().st_mtime_ns >= Path(s).stat().st_mtime_ns for s in sources)

def optional(name, default):
    p = tools / name
    return json.loads(p.read_text()) if p.exists() else default

def audio(src, dst):
    if fresh(dst, [src]): return
    tmp = dest / (dst + ".tmp")
    if src.suffix == ".wav":
        shutil.copyfile(src, tmp)
    else:
        # PCM has no encoder delay or padding at loop boundaries. Load only on demand.
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-threads", "1", "-filter_threads", "1",
                        "-i", src, "-c:a", "pcm_s16le", "-f", "wav", tmp], check=True)
    tmp.replace(dest / dst)

def sound_rows():
    bank = json.loads((root / "data/sounds.json").read_text())
    labels = optional("sounds_text.json", {})
    files, rows = {}, []
    groups = dict(gun="Weapons", mechanism="Equipment", magic="Magic and cards",
        reward="Shop and rewards", bed="Room sounds", sustain="Lasting effects", creature="Enemies",
        danger="Warnings", ui="Menus", foley="Movement", moment="Events", player="Player",
        confirm="Hits and kills", score="Music", boss="Boss")
    for key, row in bank.items():
        paths = []
        for f in row["files"]:
            if f not in files:
                src = root / f.removeprefix("res://")
                if not src.is_file():
                    print("Missing sound:", f, file=sys.stderr)
                    continue
                files[f] = "audio/" + src.parent.name + "_" + src.name + ".wav"
                jobs.append((audio, (src, files[f])))
            paths.append(files[f])
        label = labels.get(key, {"name": key, "when": "No description yet.", "used": False})
        rows.append(dict(id=key, files=paths, group=groups.get(row["group"], row["group"]),
                         **{k: row[k] for k in ("loop", "volume", "pitch")}, **label))
    assert len(set(files.values())) == len(files)
    print(f"{len(rows)} sound rows, {len(files)} unique recordings")
    return rows

def effects():
    src = root / ".shots/gallery"
    rows = optional("effects.json", [])
    if not rows:
        # Old comparison films, until the gallery has its own list.
        src = root / ".shots/effects"
        sources = {p.stem: p for d in (src, src / "pass2") for p in sorted(d.glob("*.mp4"))
                   if p.with_suffix(".jpg").exists() and not p.stem.startswith("reel")}
        for k, p in sources.items():
            weapon = k.removeprefix("gun_")
            group = {"gun": "Weapons", "card": "Cards", "boom": "Explosions"}.get(k.split("_")[0], "Other effects")
            rows.append(dict(id=k, name=k.replace("_", " ").capitalize(), group=group, when="Comparison clip. The current game is on the right.",
                clip=str(p.relative_to(src)), poster=str(p.with_suffix(".jpg").relative_to(src)),
                sounds=[weapon] if weapon in T["weapons"] else ["boom"] if group == "Explosions" else []))
    missing = 0
    for row in rows:
        for k in ("clip", "poster", "dark"):
            if not row.get(k): continue
            file = (src / row[k]).resolve()
            if not file.is_relative_to(src) or not file.is_file() or not file.stat().st_size:
                del row[k]
                missing += 1
                continue
            dst = "gallery/" + file.name
            if not fresh(dst, [file]) or (dest / dst).stat().st_size != file.stat().st_size:
                shutil.copy2(file, OUT + dst + ".tmp")
                os.replace(OUT + dst + ".tmp", OUT + dst)
            row[k] = dst
    print(f"{len(rows)} effects, {missing} gallery files pending")
    return rows

sounds = sound_rows()
gallery = effects()


def webp(src, dst, width, q=74):
    if fresh(dst, [src]): return
    im = Image.open(src).convert("RGB"); im.thumbnail((width, width * 3)); im.save(OUT + dst, "WEBP", quality=q, method=5)

def sheet(kind, names, cw, ch, cols):
    """All renders of one kind on one picture: a phone loads three files, not 130."""
    # Sheet positions depend on the full ordered model list.
    layout = Path(RAW) / f"sheet_{kind}.json"
    signature = json.dumps([names, cw, ch, cols])
    if layout.exists() and layout.read_text() == signature and fresh(f"img/{kind}.webp", [RAW + f"m_{n}.png" for n in names]): return
    big = Image.new("RGBA", (cw * cols, ch * -(-len(names) // cols)))
    for i, n in enumerate(names):
        im = Image.open(RAW + f"m_{n}.png").convert("RGBA"); box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
        if box: im = im.crop(box)
        k = min((cw - 12) / im.width, (ch - 12) / im.height); im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
        big.paste(im, (i % cols * cw + (cw - im.width) // 2, i // cols * ch + (ch - im.height) // 2))
    big.save(OUT + f"img/{kind}.tmp", "WEBP", quality=82, method=5)
    os.replace(OUT + f"img/{kind}.tmp", OUT + f"img/{kind}.webp")
    layout.write_text(signature)

def floor(mid, level):
    """Dims what is not on this floor, so a floor reads at a glance."""
    if fresh(f"map/{mid}_{level}.webp", [RAW + f"top_{mid}_{level}.png", R + f"/data/maps/{mid}.json"]): return
    im = Image.open(RAW + f"top_{mid}_{level}.png").convert("RGB"); src = json.load(open(R + f"/data/maps/{mid}.json"))
    a = np.asarray(im).astype(int); void = np.abs(a - [61, 61, 107]).sum(2) < 26; im = Image.fromarray(np.where(void[..., None], [18, 15, 38], a).astype("uint8"))
    s = im.width / (src["size"][0] * 2.0); mask = Image.new("L", im.size, 0); dr = ImageDraw.Draw(mask)
    def rect(x0, z0, x1, z1, grow=0.35): dr.rectangle([(x0 * 2 - grow) * s, (z0 * 2 - grow) * s, (x1 * 2 + 2 + grow) * s, (z1 * 2 + 2 + grow) * s], fill=255)
    for k, r in D["maps"][mid]["rooms"].items():
        if r["level"] == level and not r["apart"]:
            for q in r["rects"]: rect(*q)
    for d in src["doors"]:
        if "x0" in d: rect(d["x0"], d["z0"], d["x1"], d["z1"], 0.1)
    mask = mask.filter(ImageFilter.GaussianBlur(2))
    dark = Image.blend(im, Image.new("RGB", im.size, "#120f26"), 0.80)
    if mid != "resort": dark = Image.new("RGB", im.size, "#120f26")
    lit = im.point(lambda v: min(255, int(v * (1.28 if mid != "resort" else 1.1))))
    Image.composite(lit, dark, mask).save(OUT + f"map/{mid}_{level}.webp", "WEBP", quality=82, method=5)

def active(table):
    return [k for k, v in T[table].items() if isinstance(v, dict) and v.get("name") and not v.get("off")]

def clip(n, src, effect=False):
    # The effects reel is a three-way comparison. Only the right panel shows current Godot.
    if fresh(f"clip/{n}.mp4", [src + "/times.txt" if os.path.isdir(src) else src]): return
    args = ["ffmpeg", "-v", "error", "-y", "-threads", "1", "-filter_threads", "1"]
    frames = None
    if n == "cards":
        args += ["-i", src, "-vf", "scale=960:-2"]
    elif effect:
        args += ["-i", src, "-vf", "crop=iw/3:360:iw*2/3:66"]
    else:
        # These captures have their original timing, including stalls. See tools/spell_film.sh.
        times = [float(t) for t in open(src + "/times.txt")]
        frames = "".join(f"file 'file:{src}/{i:04}.jpg'\nduration {b-a:.4f}\n" for i, (a, b) in enumerate(zip(times, times[1:] + [times[-1] + .2])))
        args += ["-protocol_whitelist", "file,pipe", "-f", "concat", "-safe", "0", "-i", "pipe:0", "-vf", "scale=848:-2,fps=20"]
    subprocess.run(args + ["-an", "-c:v", "libx264", "-threads", "1", "-pix_fmt", "yuv420p", "-crf", "22",
                           "-preset", "veryfast", "-movflags", "+faststart", OUT + f"clip/{n}.mp4"],
                   input=frames.encode() if frames else None, check=True)

# Only pack models actually used by the guide. Old raw renders can remain on disk.
models = [f"gun_{k}{up}" for k in active("weapons") for up in ("", "_up")]
models += [f"tier_{k}_{i}" for k in ("pistol", "ak") for i in range(len(T["tiers"])) if os.path.isfile(RAW + f"m_tier_{k}_{i}.png")]
models += ["arm_" + k for t in ("knives", "gloves") for k in active(t)]
models += ["prop_" + k for k in "box machine bench altar_tutor power goose_stand toilet shrine portal dial case_stash".split()]
for t, prefix in [("perks", "perk"), ("powerups", "pickup"), ("schools", "altar"), ("drinks", "drink")]:
    models += [f"prop_{prefix}_{k}" for k in active(t)]
models += ["char_" + k for k in ("llama", "heart", "boss1", "boss2", "boss3")]
for m in D["maps"].values():
    m["bodies"] = {}
    for k in active("zombies"):
        if not os.path.exists(f"{R}/client/crowd/baked/{k}.res"):
            continue
        own = f"{k}_{m['cast']}"
        body = own if os.path.exists(f"{R}/client/crowd/baked/{own}.res") else k
        model = "char_" + ("" if k == "hound" else "zombie_") + body
        m["bodies"][k] = model
        if model not in models: models.append(model)
clips = {}
for n in active("spells"):
    clips[n] = f"clip/{n}.mp4"
    jobs.append((clip, (n, f"{R}/.shots/spells/m_resort/me/{n}")))
clips["cards"] = "clip/cards.mp4"
jobs.append((clip, ("cards", f"{R}/.shots/deck/deck_small.mp4")))
for n in active("weapons"):
    if n in clips: continue
    file = "gun_" + n
    src = next((f"{R}/.shots/effects/{sub}{file}.mp4" for sub in ("pass2/", "") if os.path.isfile(f"{R}/.shots/effects/{sub}{file}.mp4")), None)
    if src:
        clips[n] = f"clip/{n}.mp4"
        jobs.append((clip, (n, src, True)))
PLAY = json.load(open(R + "/tools/explorer/play.json"))
SHEETS = {"guns": ([m for m in models if m[:4] in ("gun_", "tier")], 460, 250, 8), "chars": ([m for m in models if m.startswith("char_")], 420, 420, 5), "things": ([m for m in models if m[:4] in ("prop", "arm_")], 340, 340, 9)}
jobs += [(sheet, (k, *v)) for k, v in SHEETS.items()]
rooms = [r for r in rooms if not (r["map"] == "big" and r["room"] in ("forge", "void")) and not (r["room"] in ("forge", "void") and r["file"].endswith("_1"))]
jobs += [(floor, (m, l)) for m, ls in (("resort", (-1, 0, 1, 2)), ("classic", (0,)), ("big", (0,))) for l in ls]
jobs += [(webp, (RAW + f"room_{r['map']}_{r['file']}.png", f"room/{r['map']}_{r['file']}.webp", 1280)) for r in rooms]
jobs += [(webp, (R + "/" + p["src"], f"play/{p['id']}.webp", 1280)) for p in PLAY]
jobs += [(webp, (RAW + f"dark_{r['file']}.png", f"room/dark_{r['file']}.webp", 1280)) for r in rooms if r.get("dark")]
with ThreadPoolExecutor(4) as ex:
    for f in [ex.submit(fn, *a) for fn, a in jobs]: f.result()
for a, b in (("LondrinaSolid-Black.ttf", "londrina.ttf"), ("AtkinsonHyperlegibleNext.ttf", "atkinson.ttf")): shutil.copyfile(f"{R}/assets/fonts/{a}", OUT + "font/" + b)

# ---- data the page needs, no more
def pick(row, *ks): return {k: row[k] for k in ks if k in row and row[k] not in ("", None, [], {})}
used = set()
def ic(n):
    if n and os.path.exists(f"{R}/assets/icons/{n}.svg"): used.add(n); return n
    return ""
def rows(t, *ks):
    return [{"id": k, **pick(T[t][k], "name", "desc", "flavor", *ks), "icon": ic(T[t][k].get("icon", ""))} for k in active(t)]

economy, quest = T["economy"], T["quest"]
assert sum(c["count"] for c in T["cards"].values()) == T["weapons"]["cards"]["mag"]
assert all(T["spells"][k]["cost"] == economy["altar_cost"] for k in active("spells"))
assert sorted(active("spells")) == sorted(i for school in T["schools"].values() for i in school["spells"])
assert all(g.get("spell") in active("spells") for g in T["glowups"].values() if g.get("spell"))
for m in D["maps"].values():
    assert sorted(i["school"] for i in m["items"] if i["kind"] == "altar") == sorted(active("schools"))
    assert all(i["crate"] in active("crates") for i in m["items"] if i["kind"] == "case")

out = {"weapons": rows("weapons", "pap_name", "mods", "kind", "class", "native", "rpm", "pellets", "range", "reload", "box", "head", "radius"), "sigs": {k: pick(v, "name", "desc", "flavor") for k, v in T["signatures"].items() if isinstance(v, dict)},
  "guns": D["guns"], "tiers": rows("tiers", "color", "damage", "mod_slots", "price"), "mods": rows("mods", "kinds"), "perks": rows("perks", "color", "cost", "base", "twist"),
  "glows": rows("glowups", "spell", "rarity", "kind", "stack", "requires", "quest", "goal"), "spells": rows("spells", "school", "cost", "mana", "cd", "cd_early", "mana_per_m", "mana_s", "mana_w"),
  "schools": rows("schools", "spells", "color"), "drinks": rows("drinks", "cost", "color", "secs"),
  "keys": D["keys"], "mana": T["player"]["mana"], "deck": pick(T["card_rules"]["deck"], "hand", "hand2", "max_hand", "draw", "odds"),
  "economy": pick(economy, "spell_slots", "altar_cost", "perk_slots", "goose", "bar"), "flush": economy["toilet"]["cooldown"],
  "glow": pick(T["progress"]["glow"], "every", "cards", "odds", "spell_weight"),
  "slots": pick(T["slots"], "cost", "chance"), "pumps": {k: v["hold"] for k, v in T["pumps"].items() if "hold" in v},
  "surges": {k: pick(v, "cost", "rest", "warn", "most", "alone") for k, v in T["surges"].items() if "cost" in v},
  "toss": T["attractions"]["springboard"]["toss"]["most"], "slide": T["slides"]["ride"]["max"],
  "blip": {**pick(T["blip"]["base"], "name", "desc", "flavor", "range", "mana", "cd"), "ups": [{"id": u, **pick(x, "name", "desc", "flavor", "cost", "needs"), "icon": ic(x.get("icon", ""))} for u, x in T["blip"]["tree"].items()]},
  "reactions": rows("reactions", "a", "b"), "statuses": rows("statuses"), "zombies": rows("zombies", "hp", "speed", "dmg", "reach"), "cards": rows("cards", "kind", "count", "page", "rounds"), "powerups": rows("powerups", "color", "dur"),
  "knives": rows("knives", "rarity", "dmg", "range", "cooldown"), "gloves": rows("gloves", "rarity"), "crates": rows("crates", "cost", "color", "odds", "guns", "knives", "gloves"), "house": rows("house_rules"),
  "curves": D["curves"], "maps": D["maps"], "rooms": rooms, "clips": clips, "models": {m: [k, i % v[3], i // v[3], v[3], -(-len(v[0]) // v[3])] for k, v in SHEETS.items() for i, m in enumerate(v[0])}, "play": [{**pick(p, "id", "name", "desc"), "img": f"play/{p['id']}.webp"} for p in PLAY],
  "how": S["how_to_play"], "quest": [S[k].format(n=int(quest["piece"]["count"]), many=quest["piece"]["many"], shrine=quest["shrine"]["name"]) for k in quest["texts"].values()], "price": {"wash": T["economy"]["machine"]["cost"], "box": T["economy"]["box"]["cost"], "bench_ammo": T["progress"]["bench"]["ammo"], "mod": [T["progress"]["bench"]["mod_price"], T["progress"]["bench"]["mod_step"]]}}
for n in ("speaker", "keyboard", "chat", "fire", "blip", "moon", "status_wet", "map", "door", "box", "machine", "bench", "power", "altar", "tutor", "quest", "goose", "toon", "eye", "screen", "zombie", "glow", "gun_rifle", "dice", "info", "tunnel", "skull", "duck", "shield", "coins", "jug", "gun_cards", "help", "tutor", "clock", "gear", "person", "hammer", "play", "zoomies", "points", "banana", "warning"): ic(n)
for k in T["weapons"]: ic("weapon_" + k)
for k in T["perks"]: ic(k)
out["icons"] = {n: re.sub(r"\s*\n\s*", "", open(f"{R}/assets/icons/{n}.svg").read()).replace(' width="64" height="64"', "") for n in sorted(used)}
def lean(v):
    if isinstance(v, float) and v == int(v): return int(v)
    if isinstance(v, list): return [lean(x) for x in v]
    if isinstance(v, dict): return {k: lean(x) for k, x in v.items()}
    return v.replace("—", ", ") if isinstance(v, str) else v
STRING_GROUPS = {
    "Menus": "title tagline menu_ pause_ ask_ me_ color_ name_ back how_ credits_ crash_ dev_",
    "Lobby and joining": "lobby_ join_ invite_ net_ chat_ kick_ wait_ host_",
    "Loading and updates": "loading_ version_ update_",
    "Settings": "settings_ set_ opt_ cost_",
    "Controls": "keys_ key_",
    "Prompts": "prompt_ altar_",
    "Shop": "spot_ plan_ tab_plan ticket_ bench_ reel_ shop_ need_ slots_",
    "Map signs": "sign_ slide_ bar_sign resort_signs",
    "Rooms and maps": "map_ resort_rooms room_joke",
    "Spells": "spells.",
    "Glow-ups": "glow_ rarity_",
    "Cards and toys": "toys.",
    "Awards": "award",
    "Quest and bosses": "boss_ quest_ llama_",
    "Announcements": "ev_ events. announcer_ surge_ streak_",
    "End of game": "over_ game_over",
    "Scoreboard": "tab_",
}
TABLE_GROUPS = dict(zombies="Enemies", mods="Weapon mods", glowups="Glow-ups", blip="Blip",
    tiers="Weapon tiers", signatures="Gun Wash", house_rules="House rules", schools="Schools and upgrades",
    cards="Cards and toys", quest="Quest and bosses", powerups="Power-ups", renames="Alternate names",
    signs="Map signs", stats="Stat descriptions", reactions="Spell combinations", surfaces="Surfaces", difficulty="Difficulty")

def copy_rows():
    changes = {r["ref"]: r for r in optional("copy_changes.json", [])}
    rows = {}
    fields = set("name desc flavor flavour short pap_name label base twist title many arena_name page say text body words".split())

    def walk(value, path, group, all_fields=False):
        if isinstance(value, dict):
            for k, v in value.items():
                if (k.startswith("_") and k != "_meta") or (path[0] == "strings" and k == "id"): continue
                walk(v, path + [k], group, all_fields or (path[0] == "maps" and k == "hints"))
        elif isinstance(value, list):
            for i, v in enumerate(value):
                walk(v, path + [str(i)], group, all_fields)
        elif isinstance(value, str) and value.strip():
            ref = "copy:" + ".".join(path)
            if not all_fields and path[-1] not in fields and ref not in changes: return
            if path[0] == "signs" and path[-1] != "words": return
            if path[0] in ("ai","attractions","boss","progress","pumps","slides","surges"): group = "Game rules"
            if path[0] == "stats" and path[-1] == "base": return
            if path[0] == "maps":
                group = "Map signs" if path[-1] == "label" else "Rooms and maps"
            rows[ref] = dict(id=ref[5:], group=group, text=value)
            if path[0] in T and "{" in value and path[-1] in ("desc", "base", "twist"):
                preview = T
                for k in path:
                    preview = preview[int(k)] if isinstance(preview, list) else preview[k]
                if preview != value: rows[ref]["preview"] = preview
            if ref in changes:
                rows[ref]["change"] = changes.pop(ref)

    for key, value in S.items():
        group = next((g for g, prefixes in STRING_GROUPS.items() if key.startswith(tuple(prefixes.split()))), "HUD")
        walk(value, ["strings", key], group, True)
    for table, value in D.get("copy_tables", T).items():
        walk(value, [table], TABLE_GROUPS.get(table, table.capitalize()), table == "renames")
    mismatches = [r["id"] for r in rows.values() if "change" in r and r["change"]["after"] != r["text"]]
    if mismatches: print("WARNING: game text differs from reviewed text:", *mismatches, file=sys.stderr)
    if changes:
        print("WARNING: review references missing from game dump:", *changes.keys(), file=sys.stderr)
    order = list(STRING_GROUPS) + ["HUD"]
    print(f"{len(rows)} texts, {sum('change' in r for r in rows.values())} reviewed changes")
    return sorted(rows.values(), key=lambda r: order.index(r["group"]) if r["group"] in order else len(order))

out["sounds"] = sounds
out["effects"] = gallery
out["copy"] = copy_rows()
open(OUT + "data.js.tmp", "w").write("window.GAME = {\n" + ",\n".join(json.dumps(k) + ":" + json.dumps(v if k == "copy" else lean(v), ensure_ascii=False, separators=(",", ":")) for k, v in out.items()) + "\n};\n")
os.replace(OUT + "data.js.tmp", OUT + "data.js")
for f in ("index.html", "page.css", "page.js"):
    shutil.copyfile(tools / f, OUT + f + ".tmp")
    os.replace(OUT + f + ".tmp", OUT + f)
# Remove superseded samples only once the new list and its files are live.
live = {row[k] for row in gallery for k in ("poster", "clip", "dark") if row.get(k)}
for file in (dest / "gallery").iterdir():
    if file.suffix in (".jpg", ".mp4") and "gallery/" + file.name not in live: file.unlink()
n = sum(len(f) for _, _, f in os.walk(OUT)); b = sum(os.path.getsize(os.path.join(p, f)) for p, _, fs in os.walk(OUT) for f in fs)
print(f"{n} files, {b / 1e6:.1f} MB, data.js {os.path.getsize(OUT + 'data.js') / 1e3:.0f} kB")
