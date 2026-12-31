"""The reviewers of a map survey. Run from godot/.
tools/maps/survey_reports.py split [sheets per reviewer]   who looks at what, as ready tasks
tools/maps/survey_reports.py merge                         their reports -> .shots/survey/findings.txt and flagged-NN.jpg
"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(".shots/survey").resolve()
REPORTS = ROOT / "reports"
BRIEF = Path("../.agents/skills/map-review/reviewer.md").resolve()


def jobs(each):
    for folder in sorted(p.parent for p in ROOT.glob("*/index.json")):
        sheets = sorted(p.name for p in folder.glob("sheet-*.jpg"))
        parts = max(1, -(-len(sheets) // each))
        for i in range(parts):
            yield folder, f"{folder.name}_{i+1}", sheets[i*len(sheets)//parts:(i+1)*len(sheets)//parts]


def split(each):
    REPORTS.mkdir(exist_ok=True)
    plan = {}
    for folder, name, sheets in jobs(each):
        plan[name] = sheets
        print(f"## {name}\nRead {BRIEF} and do what it says. Your sheets: {folder}/{sheets[0]} to {sheets[-1]} (all {len(sheets)}). "
              f"Write your report to {REPORTS}/{name}.json. Work alone, no subagents.\n")
    (REPORTS / "plan.json").write_text(json.dumps(plan))


def merge():
    plan = json.loads((REPORTS / "plan.json").read_text())
    found, lines = [], []
    for name, sheets in plan.items():
        path = REPORTS / (name + ".json")
        if not path.exists():
            lines.append(f"MISSING {name}: no report")
            continue
        rows = json.loads(path.read_text())
        opened = {s for r in rows for s in r.get("looked_at", [])}
        if unread := [s for s in sheets if s not in {Path(o).name for o in opened}]:
            lines.append(f"MISSING {name}: did not open {', '.join(unread)}")
        found += [(name.rsplit("_", 1)[0], f"{name}.{i}", r) for i, r in enumerate(rows) if "what" in r]
    found.sort(key=lambda f: (-f[2]["bad"], -f[2]["sure"], f[2]["kind"], f[1]))
    lines += [f"{key} b{r['bad']} s{r['sure']} {r['kind']} {','.join(r['ids'])} | {r['where']} | {r['what']}" for _, key, r in found]
    (ROOT / "findings.txt").write_text("\n".join(lines) + "\n")
    # One picture for each finding, six on a sheet, for the eyes of whoever decides.
    font = ImageFont.truetype("DejaVuSans-Bold.ttf", 20)
    for old in ROOT.glob("flagged-*.jpg"):
        old.unlink()
    for start in range(0, len(found), 6):
        page = found[start:start+6]
        sheet = Image.new("RGB", (1920, -(-len(page)//2)*620), "#10151b")
        draw = ImageDraw.Draw(sheet)
        for i, (map_id, key, r) in enumerate(page):
            x, y = i % 2 * 960, i // 2 * 620
            picture = ROOT / map_id / (r["ids"][0] + ".jpg")
            if picture.exists():
                sheet.paste(Image.open(picture).resize((960, 540)), (x, y + 76))
            draw.text((x+10, y+4), f"{key}  {r['ids'][0]}  b{r['bad']} s{r['sure']}  {r['where'][:52]}", font=font, fill="#ffce6b")
            draw.text((x+10, y+28), r["what"][:78] + "\n" + r["what"][78:156], font=font, fill="white")
        sheet.save(ROOT / f"flagged-{start//6+1:02}.jpg", quality=90)
    print("\n".join(line for line in lines if line.startswith("MISSING")))
    print(f"{len(found)} findings in {ROOT}/findings.txt, pictures in flagged-*.jpg")


if __name__ == "__main__":
    if sys.argv[1:2] == ["split"]:
        split(int(sys.argv[2]) if len(sys.argv) > 2 else 13)
    elif sys.argv[1:2] == ["merge"]:
        merge()
    else:
        raise SystemExit(__doc__)
