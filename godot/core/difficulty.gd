class_name Difficulty
extends RefCounted
## One preset of data/difficulty.json as curves over the effective round. Each instance owns its own copy,
## the queries never write, so the sim thread and the dev panel can each hold one. See docs/DIFFICULTY.md.

const PATH := "res://data/difficulty.json"
const MASTERS: Array[String] = ["ramp", "offset", "pressure", "toughness", "cruelty"]
## Names curve() and explain() accept. zombie_speed is the walker's, walker_share is what runners leave.
const NAMES: Array[String] = ["zombie_hp", "zombie_dmg", "zombie_speed", "runner_speed", "count", "alive_cap", "spawn_interval", "walker_share", "runner_share",
	"spitter_share", "hound_share", "brutes", "dummies", "hounds", "boss_hp", "llama_hp", "price", "income", "tier_luck", "effect_power"]
const ROUNDS := 60
const EPS := 0.000001 # 1 + 6 * (1/6) must floor to 2, and halves round up like Math.round
const MASTER_OF := {"zombie_hp": "toughness", "boss_hp": "toughness", "llama_hp": "toughness", "zombie_dmg": "cruelty", "count": "pressure", "alive_cap": "pressure", "hounds": "pressure", "spawn_interval": "pressure"}

var preset: String = "normal"
var data: Dictionary = {}   # resolved: masters, curves, cadence
var meta: Dictionary = {}
var _file: Dictionary = {}

static func make(preset_id: String, overrides: Dictionary = {}) -> Difficulty:
	var d := Difficulty.new()
	d._file = _read()
	d.meta = d._file.get("_meta", {})
	if preset_id.begins_with("_") or not d._file.has(preset_id):
		push_warning("no difficulty preset '%s', using normal" % preset_id)
		preset_id = "normal"
	d.preset = preset_id
	d.data = _resolve(d._file, preset_id)
	for key: String in overrides:
		if key.contains("."):
			d.set_knob(key, overrides[key])
		elif overrides[key] is Dictionary and d.data.get(key) is Dictionary:
			d.data[key] = _merge(d.data[key], overrides[key])
		else:
			d.set_knob(key, overrides[key])
	return d

## [{id, name, desc}] in lobby order.
static func presets() -> Array[Dictionary]:
	var file: Dictionary = _read()
	var out: Array[Dictionary] = []
	for id: String in file.get("_meta", {}).get("order", []):
		var row: Dictionary = file.get(id, {})
		out.append({"id": id, "name": row.get("name", id), "desc": row.get("desc", "")})
	return out

static func _read() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		return parsed
	push_error("bad or missing " + PATH)
	return {}

static func _resolve(file: Dictionary, id: String, depth: int = 0) -> Dictionary:
	var own: Dictionary = (file.get(id, {}) as Dictionary).duplicate(true)
	var parent: String = own.get("inherits", "")
	own.erase("inherits")
	if parent != "" and depth < 8:
		return _merge(_resolve(file, parent, depth + 1), own)
	return own

## Dictionaries merge, everything else (segment lists too) replaces.
static func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k: String in over:
		if out.get(k) is Dictionary and over[k] is Dictionary:
			out[k] = _merge(out[k], over[k])
		else:
			out[k] = over[k]
	return out

# ---- the maths ----

func effective(r: int) -> float:
	return maxf(1.0, 1.0 + (maxi(r, 1) - 1) * _master("ramp") + _master("offset"))

func _master(id: String) -> float:
	return float(data.get(id, 0.0 if id == "offset" else 1.0))

## A curve at an effective round, before master knob, limit, floor and rounding.
func _raw(c: Dictionary, x: float, n: int) -> float:
	if x < float(c.get("start", 1)) - EPS:
		return 0.0
	var v: float = float(c.get("base", 0.0))
	var segs: Array = c.get("segments", [])
	for i: int in segs.size():
		var s: Dictionary = segs[i]
		var end: float = float(segs[i + 1]["from"]) - 1.0 if i + 1 < segs.size() else INF
		var steps: float = minf(x, end) - (float(s["from"]) - 1.0)
		if steps <= 0.0:
			continue
		if s.has("exp"):
			v *= pow(float(s["exp"]), steps)
		else:
			v += (float(s.get("linear", 0.0)) + float(s.get("linear_per_player", 0.0)) * (n - 1)) * steps
	v *= 1.0 + (n - 1) * float(c.get("per_player", 0.0))
	v /= 1.0 + (n - 1) * float(c.get("divide_per_player", 0.0))
	v += float(c.get("add_per_player", 0.0)) * n
	var every: int = int(c.get("bonus_every_players", 0))
	if every > 0:
		v += n / every
	if c.has("cap"):
		var grown: float = maxf(0.0, x - (float(c.get("cap_from", 1)) - 1.0))
		var slope: float = float(c.get("cap_linear", 0.0)) + float(c.get("cap_linear_per_player", 0.0)) * (n - 1)
		v = minf(v, float(c["cap"]) + float(c.get("cap_per_player", 0.0)) * n + slope * grown)
	if c.has("max"):
		v = minf(v, float(c["max"]) + float(c.get("max_per_player", 0.0)) * n)
	return v

func _eval(name: String, r: int, players: int = 1) -> float:
	var c: Dictionary = data["curves"][name]
	var v: float = _raw(c, effective(r), maxi(players, 1))
	match MASTER_OF.get(name, ""):
		"": pass
		var m:
			v = v / _master(m) if name == "spawn_interval" else v * _master(m)
	if c.has("limit"):
		v = minf(v, float(c["limit"]))
	if c.has("min"):
		v = maxf(v, float(c["min"]))
	match c.get("round", ""):
		"nearest": return floorf(v + 0.5 + EPS)
		"floor": return floorf(v + EPS)
	return v

# ---- what the game asks ----

func zombie_hp(r: int) -> float:
	return _eval("zombie_hp", r)

## Multiplier on the damage of the zombie's type.
func zombie_dmg(r: int) -> float:
	return _eval("zombie_dmg", r)

## Multiplier on the type's speed. Only walkers and runners speed up; no type means walker.
func zombie_speed(r: int, type: String = "") -> float:
	match type:
		"", "walker": return _eval("walker_speed", r)
		"runner": return _eval("runner_speed", r)
	return 1.0

func count(r: int, players: int) -> int:
	return maxi(1, int(_eval("count", r, players)))

func alive_cap(r: int, players: int) -> int:
	return maxi(1, int(_eval("alive_cap", r, players)))

## Seconds. The 0.7x of hound rounds is not in here.
func spawn_interval(r: int, players: int) -> float:
	return _eval("spawn_interval", r, players)

## type -> share of a normal wave, adds up to 1. Brutes and dummies are swapped in afterwards.
func mix(r: int, players: int) -> Dictionary:
	var spit: float = clampf(_eval("spitter_share", r, players), 0.0, 1.0)
	var hound: float = clampf(_eval("hound_share", r, players), 0.0, 1.0 - spit)
	var run: float = clampf(_eval("runner_share", r, players), 0.0, 1.0)
	var rest: float = 1.0 - spit - hound
	return {"walker": rest * (1.0 - run), "runner": rest * run, "spitter": spit, "hound": hound}

func brutes(r: int, players: int) -> int:
	return int(_eval("brutes", r, players))

func dummies(r: int) -> int:
	return int(_eval("dummies", r))

## Pack size on a hound round.
func hounds(r: int, players: int) -> int:
	return maxi(1, int(_eval("hounds", r, players)))

func boss_hp(r: int, players: int) -> float:
	return _eval("boss_hp", r, players)

func llama_hp(r: int, players: int) -> float:
	return _eval("llama_hp", r, players)

func price(r: int) -> float:
	return _eval("price", r)

func income(r: int) -> float:
	return _eval("income", r)

func tier_luck(r: int) -> float:
	return clampf(_eval("tier_luck", r), 0.0, 1.0)

## How much of its strength everything keeps that hits for a share of a walker's health (spells, statuses, glow-up effects, the deck). Guns fall behind the
## health curve by themselves, these never would.
func effect_power(r: int) -> float:
	return clampf(_eval("effect_power", r), 0.0, 1.0)

## "" or "hound". Counted in real rounds, not effective ones, so the rhythm stays readable.
func special(r: int) -> String:
	return "hound" if _due("special", r) else ""

func llama_round(r: int) -> bool:
	return _due("llama", r)

func _due(id: String, r: int) -> bool:
	var c: Dictionary = data["cadence"][id]
	var first: int = int(c["first"])
	var every: int = int(c["every"])
	return every > 0 and r >= first and (r - first) % every == 0

# ---- for the dev panel ----

## Rounds 1..60 of one of NAMES.
func curve(name: String, players: int = 1) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not NAMES.has(name):
		push_warning("no such curve: " + name)
		return out
	out.resize(ROUNDS)
	for i: int in ROUNDS:
		var r: int = i + 1
		match name:
			"zombie_speed": out[i] = zombie_speed(r)
			"runner_speed": out[i] = zombie_speed(r, "runner")
			"walker_share": out[i] = mix(r, players)["walker"]
			"runner_share": out[i] = mix(r, players)["runner"]
			"spitter_share": out[i] = mix(r, players)["spitter"]
			"hound_share": out[i] = mix(r, players)["hound"]
			"count": out[i] = count(r, players)
			"alive_cap": out[i] = alive_cap(r, players)
			"hounds": out[i] = hounds(r, players)
			_: out[i] = _eval(name, r, players)
	return out

## A curve (or "special", "llama") in plain words.
func explain(name: String) -> String:
	if data["cadence"].has(name):
		var k: Dictionary = data["cadence"][name]
		return "%s: from round %d, every %d rounds." % [meta["cadence"][name]["label"], int(k["first"]), int(k["every"])]
	var id: String = {"zombie_speed": "walker_speed", "walker_share": "runner_share"}.get(name, name)
	if not data["curves"].has(id):
		return "No such curve: " + name
	var c: Dictionary = data["curves"][id]
	var m: Dictionary = meta["curves"][id]
	var t: PackedStringArray = ["%s (%s). %s" % [m["label"], m["unit"], m["desc"]], "Starts at %s." % _num(c.get("base", 0.0))]
	if int(c.get("start", 1)) > 1:
		t.append("Nothing before round %d." % int(c["start"]))
	var segs: Array = c.get("segments", [])
	for i: int in segs.size():
		var s: Dictionary = segs[i]
		var span: String = "From round %d" % int(s["from"])
		if i + 1 < segs.size():
			span += " to %d" % (int(segs[i + 1]["from"]) - 1)
		if s.has("exp"):
			t.append("%s: times %s every round." % [span, _num(s["exp"])])
		else:
			var line: String = "%s: add %s every round" % [span, _num(s.get("linear", 0.0))]
			if s.has("linear_per_player"):
				line += ", and %s more for each extra player" % _num(s["linear_per_player"])
			t.append(line + ".")
	for key: String in c:
		if key in ["base", "start", "segments", "round", "cap_from"]:
			continue
		var label: String = meta["fields"].get(key, {}).get("label", key)
		t.append("%s %s%s." % [label.left(1).to_upper() + label.substr(1), _num(c[key]), " (from round %d)" % int(c["cap_from"]) if key == "cap_linear" else ""])
	var master: String = MASTER_OF.get(id, "")
	if master != "":
		t.append("%s by %s, now %s." % ["Divided" if id == "spawn_interval" else "Multiplied", master, _num(_master(master))])
	t.append("Read at effective round 1 + (round - 1) x %s + %s." % [_num(_master("ramp")), _num(_master("offset"))])
	t.append("Round 1, 10, 20, 30 solo: %s." % ", ".join([1, 10, 20, 30].map(func(r: int) -> String: return _num(curve(name, 1)[r - 1]))))
	return " ".join(t)

static func _num(v: Variant) -> String:
	var f: float = float(v)
	if absf(f - roundf(f)) < 0.0005:
		return str(int(roundf(f)))
	return str(snappedf(f, 0.001))

## Every knob: {path, group, label, unit, desc, value, min, max, step}. An editor is built from this alone.
func describe() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in MASTERS:
		var m: Dictionary = meta["masters"][id]
		out.append(_knob(id, "master", m["label"], m["unit"], m["desc"], data.get(id, 0.0 if id == "offset" else 1.0), m["range"]))
	for id: String in data["curves"]:
		var c: Dictionary = data["curves"][id]
		var m: Dictionary = meta["curves"][id]
		for key: String in c:
			if key == "segments":
				for i: int in (c[key] as Array).size():
					for f: String in c[key][i]:
						out.append(_field_knob("%s.segments.%d.%s" % [id, i, f], m, f, c[key][i][f], "segment %d " % (i + 1)))
			elif key != "round":
				out.append(_field_knob("%s.%s" % [id, key], m, key, c[key], ""))
	for id: String in data["cadence"]:
		var m: Dictionary = meta["cadence"][id]
		for key: String in data["cadence"][id]:
			out.append(_field_knob("%s.%s" % [id, key], m, key, data["cadence"][id][key], ""))
	return out

func _field_knob(path: String, curve_meta: Dictionary, field: String, value: Variant, prefix: String) -> Dictionary:
	var f: Dictionary = meta["fields"][field]
	var slope: bool = field in ["linear", "linear_per_player", "cap_linear", "cap_linear_per_player"]
	var range_: Array = f["range"] if f.has("range") else curve_meta["linear" if slope else "value"]
	var unit: String = f.get("unit", str(curve_meta.get("unit", "")) + (" per round" if slope else ""))
	return _knob(path, path.get_slice(".", 0), "%s: %s%s" % [curve_meta["label"], prefix, f["label"]], unit, "%s %s" % [curve_meta["desc"], f["desc"]], value, range_)

## The range stretches when a preset already sits outside it, so a slider never clips a value by opening.
func _knob(path: String, group: String, label: String, unit: String, desc: String, value: Variant, range_: Array) -> Dictionary:
	var v: float = float(value)
	return {"path": path, "group": group, "label": label, "unit": unit, "desc": desc, "value": v,
		"min": minf(float(range_[0]), v), "max": maxf(float(range_[1]), v), "step": float(range_[2])}

## "ramp", "zombie_hp.segments.2.exp", "count.cap", "special.every". False when there is no such knob.
func set_knob(path: String, value: Variant) -> bool:
	if not (value is float or value is int):
		return false
	var parts: PackedStringArray = path.split(".")
	if parts.size() == 1:
		if not MASTERS.has(path):
			return false
		data[path] = maxf(0.05, float(value)) if path != "offset" else float(value)
		return true
	var node: Variant = data["curves"].get(parts[0], data["cadence"].get(parts[0]))
	for i: int in range(1, parts.size() - 1):
		if node is Dictionary:
			node = node.get(parts[i])
		elif node is Array and parts[i].is_valid_int() and int(parts[i]) >= 0 and int(parts[i]) < node.size():
			node = node[int(parts[i])]
		else:
			return false
	var key: String = parts[parts.size() - 1]
	# a curve may gain a field it did not have (a cap, a floor), but no invented ones
	if not node is Dictionary or not (node.has(key) or (parts.size() == 2 and data["curves"].has(parts[0]) and meta["fields"].has(key))):
		return false
	node[key] = float(value)
	return true

## This preset's entry as it would be saved: only what differs from its parent.
func to_dict() -> Dictionary:
	var row: Dictionary = _file.get(preset, {})
	var parent: String = row.get("inherits", "")
	var out: Dictionary = {}
	if parent != "":
		out["inherits"] = parent
	for k: String in ["name", "desc"]:
		if data.has(k):
			out[k] = data[k]
	var diff: Dictionary = _diff(_resolve(_file, parent), data) if parent != "" else data
	for k: String in diff:
		if k != "name" and k != "desc":
			out[k] = diff[k]
	return out

static func _diff(base: Dictionary, now: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in now:
		if now[k] is Dictionary and base.get(k) is Dictionary:
			var sub: Dictionary = _diff(base[k], now[k])
			if not sub.is_empty():
				out[k] = sub
		elif not base.has(k) or base[k] != now[k]:
			out[k] = now[k]
	return out

## The whole file with this preset's edits in it, laid out like the hand-written one: an entry that did not change keeps its line.
func to_json() -> String:
	var all: Dictionary = _file.duplicate(true)
	all[preset] = to_dict()
	var old: Dictionary = {} # indent, key and value -> the line as it was
	var read := JSON.new()
	for line: String in FileAccess.get_file_as_string(PATH).split("\n"):
		var text: String = line.strip_edges().trim_suffix(",")
		if read.parse("{%s}" % text) == OK:
			for k: String in (read.data as Dictionary):
				old[line.left(line.length() - line.lstrip("\t").length()) + k + JSON.stringify(read.data[k])] = text
	return _write(all, "", old) + "\n"

## A table of tables takes one line per entry, anything else stays on its own line.
static func _write(d: Dictionary, tabs: String, old: Dictionary) -> String:
	var inner: String = tabs + "\t"
	var lines: PackedStringArray = []
	for k: String in d:
		var v: Variant = d[k]
		if v is Dictionary and (v as Dictionary).values().any(func(x: Variant) -> bool: return x is Dictionary):
			lines.append("%s%s: %s" % [inner, JSON.stringify(k), _write(v, inner, old)])
		else:
			var was: String = old.get(inner + k + JSON.stringify(v), "")
			var fresh: String = JSON.stringify(v, "", false, true) if v is float else _inline(v) # a master knob reads 2.0, not 2
			lines.append(inner + (was if was != "" else "%s: %s" % [JSON.stringify(k), fresh]))
	return "{\n%s\n%s}" % [",\n".join(lines), tabs]

static func _inline(v: Variant) -> String:
	if v is Dictionary:
		var out: PackedStringArray = []
		for k: String in v:
			out.append("%s: %s" % [JSON.stringify(k), _inline(v[k])])
		return "{%s}" % ", ".join(out)
	if v is Array:
		var out: PackedStringArray = []
		for x: Variant in v:
			out.append(_inline(x))
		return "[%s]" % ", ".join(out)
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return str(int(v))
	return JSON.stringify(v, "", false, true)

func save(path: String = PATH) -> Error:
	var text: String = to_json() # first: it reads the file that opening for writing would empty
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	return OK
