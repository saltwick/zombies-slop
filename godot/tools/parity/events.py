#!/usr/bin/env python3
"""Lists events the browser game sends or listens to, events the sim sends, and which of them nobody on the client hears. Also sound names and text keys that do not exist."""
import json, pathlib, re
G = pathlib.Path(__file__).resolve().parents[2]
B = G.parent
def read(paths): return "\n".join(p.read_text(errors="ignore") for p in paths)
gd = lambda *d: [p for x in d for p in sorted((G / x).rglob("*.gd")) if "mock" not in p.parts]
sim, cl = read(gd("sim")), read(gd("client", "ui", "world"))
sent = set(re.findall(r'\bev(?:_to|_near)?\(\s*(?:[\w.\[\]"]+,\s*)?"(\w+)"', sim))
heard = set(re.findall(r'\.on\(\s*"(\w+)"', cl)) | set(re.findall(r'"(\w+)":\s*_\w+', cl))
js_s = read(sorted((B / "server").glob("*.js"))); js_c = read(sorted((B / "client").rglob("*.js")))
js_sent = set(re.findall(r"\bev\('(\w+)'", js_s)); js_heard = set(re.findall(r"ctx\.on\('(\w+)'", js_c))
print("sim sends, no listener:", sorted(sent - heard))
print("browser server sends, sim does not:", sorted(js_sent - sent))
print("browser client hears, Godot client does not:", sorted(js_heard - heard))
snd = json.loads((G / "data/sounds.json").read_text())
names = set(snd)
used = set(re.findall(r'(?:\bsound|ctx\.sound|Ui\.sound|play)\(\s*"(\w+)"', cl))
print("sounds used but unknown:", sorted(used - names))
js_snd = set(re.findall(r"(?:sound|play\??\.?)\('(\w+)'", js_c))
print("browser sound names without a row:", sorted(js_snd - names))
keys = set()
for f in (G / "data/strings").glob("*.json"): keys |= set(json.loads(f.read_text()))
for f in (G / "data/copy").glob("*.json"):
    d = json.loads(f.read_text()); keys |= set(d) if isinstance(d, dict) else set()
tx = set(re.findall(r'Data\.text\("(\w+)"', sim + cl)) | set(re.findall(r'toast\(\w+,\s*"(\w+)"', sim))
print("text keys missing:", sorted(k for k in tx - keys if not k.endswith("_")))
