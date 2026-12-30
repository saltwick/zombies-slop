class_name Layout
extends RefCounted
## What is different about the map this run. Every variant group of the map file gives one option, plus up to a few house rules.
## Options are lists of small edits (`do`) to the map dictionary; apply() compiles the edited copy into the grid, so sim,
## client, world builder and validator all see one ordinary map. Schema and examples: docs/MAPS.md.
##
## Sending {seed, picks} is enough: Layout.roll(map, seed, picks) gives the same result everywhere.

const RULES_FILE := "res://data/house_rules.json"

var map: Dictionary                    # the untouched map
var seed: int
var picks: Dictionary = {}             # group id -> option id, "rules" -> [house rule ids]
var flags: Dictionary = {}             # everything options and rules set: price_mul, fog, low_gravity ...
var notes: Array[Dictionary] = []      # [{id, name, desc}] worth telling the players, rules first
var rules: Array[String] = []

static var _rule_table: Dictionary = {}

static func rule_table() -> Dictionary:
	if _rule_table.is_empty():
		_rule_table = MapLoader.table(RULES_FILE)
	return _rule_table

## Rolls every group. `fixed` overrides groups by id and "rules" (a list, [] for none); unknown ids are ignored.
static func roll(source: Dictionary, with_seed: int, fixed: Dictionary = {}) -> Layout:
	var l := Layout.new()
	l.map = source
	l.seed = with_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = with_seed
	var groups: Array = source.get("variants", [])
	var order: Array = []
	for g: Dictionary in groups:          # always draw the same amount of luck, so one override does not change the rest
		order.append(_shuffled(g["options"], rng))
	var luck: Array[float] = []
	for i: int in 2 + rule_table().size() * 2:
		luck.append(rng.randf())
	if not l._choose(groups, order, 0, fixed):
		push_warning("map %s: no set of options satisfies needs/not, taking the first ones" % source.get("id", "?"))
		for g: Dictionary in groups:
			l.picks[g["id"]] = fixed.get(g["id"], g["options"][0]["id"])
	l._pick_rules(luck, fixed)
	l._collect()
	return l

static func option(source: Dictionary, group: String, id: String) -> Dictionary:
	for g: Dictionary in source.get("variants", []):
		if g["id"] == group:
			for o: Dictionary in g["options"]:
				if o["id"] == id:
					return o
	return {}

## Weighted order without repeats: the first one is the pick, the rest are for backtracking.
static func _shuffled(options: Array, rng: RandomNumberGenerator) -> Array:
	var keyed: Array = []
	for o: Dictionary in options:
		var w: float = float(o.get("w", 1.0))
		var r: float = maxf(rng.randf(), 0.000001)
		if w > 0.0:
			keyed.append([pow(r, 1.0 / w), o])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return keyed.map(func(k: Array) -> Dictionary: return k[1])

func _choose(groups: Array, order: Array, k: int, fixed: Dictionary) -> bool:
	if k == groups.size():
		return valid(map, picks)
	var gid: String = groups[k]["id"]
	if fixed.has(gid) and not option(map, gid, str(fixed[gid])).is_empty():
		picks[gid] = str(fixed[gid])
		if _fits_so_far() and _choose(groups, order, k + 1, fixed):
			return true
	else:
		for o: Dictionary in order[k]:
			picks[gid] = o["id"]
			if _fits_so_far() and _choose(groups, order, k + 1, fixed):
				return true
	picks.erase(gid)
	return false

## Like valid(), but groups without a pick yet can still go either way. Finds the clash at once instead of after trying
## every combination of the groups that follow (with 13 groups that took seconds).
func _fits_so_far() -> bool:
	for gid: String in picks:
		var o: Dictionary = option(map, gid, str(picks[gid]))
		for ref: String in o.get("needs", []):
			var is_: String = picks.get(ref.get_slice(".", 0), "")
			if is_ != "" and is_ != ref.get_slice(".", 1):
				return false
		for ref: String in o.get("not", []):
			if picks.get(ref.get_slice(".", 0), "") == ref.get_slice(".", 1):
				return false
	return true

## `needs` and `not` are lists of "group.option".
static func valid(source: Dictionary, chosen: Dictionary) -> bool:
	for gid: String in chosen:
		if gid == "rules":
			continue
		var o: Dictionary = option(source, gid, str(chosen[gid]))
		for ref: String in o.get("needs", []):
			if chosen.get(ref.get_slice(".", 0), "") != ref.get_slice(".", 1):
				return false
		for ref: String in o.get("not", []):
			if chosen.get(ref.get_slice(".", 0), "") == ref.get_slice(".", 1):
				return false
	return true

func _pick_rules(luck: Array[float], fixed: Dictionary) -> void:
	var table: Dictionary = rule_table()
	if fixed.has("rules"):
		for id: Variant in fixed["rules"]:
			if table.has(str(id)):
				rules.append(str(id))
	else:
		var conf: Dictionary = map.get("house_rules", {})
		var pool: Array = conf.get("pool", table.keys())
		var range_: Array = conf.get("count", [0, 1])
		var count: int = int(range_[0]) + floori(luck[0] * (int(range_[1]) - int(range_[0]) + 1))
		var keyed: Array = []
		for i: int in pool.size():
			if table.has(pool[i]) and 2 + i < luck.size():
				keyed.append([pow(maxf(luck[2 + i], 0.000001), 1.0 / maxf(0.001, float(table[pool[i]].get("w", 1.0)))), pool[i]])
		keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for k: Array in keyed:
			if rules.size() < count and _fits(k[1], table):
				rules.append(k[1])
	picks["rules"] = rules.duplicate()

func _fits(id: String, table: Dictionary) -> bool:
	for other: String in rules:
		if table[id].get("not", []).has(other) or table[other].get("not", []).has(id):
			return false
	return true

func _steps() -> Array:
	var out: Array = []
	for id: String in rules:
		out.append(rule_table()[id])
	for g: Dictionary in map.get("variants", []):
		out.append(option(map, g["id"], str(picks.get(g["id"], ""))))
	return out

func _collect() -> void:
	flags = (map.get("flags", {}) as Dictionary).duplicate(true)
	for id: String in rules:
		notes.append({"id": "house:" + id, "name": rule_table()[id].get("name", id), "desc": rule_table()[id].get("desc", "")})
	for g: Dictionary in map.get("variants", []):
		var o: Dictionary = option(map, g["id"], str(picks.get(g["id"], "")))
		if o.has("say"):
			notes.append({"id": "%s.%s" % [g["id"], o["id"]], "name": g.get("name", g["id"]), "desc": o["say"]})
	for step: Dictionary in _steps():
		for k: String in step.get("flags", {}):
			_flag(k, step["flags"][k])

## *_mul flags multiply, *_add flags add up, everything else: the last one wins.
func _flag(k: String, v: Variant) -> void:
	if k.ends_with("_mul"):
		flags[k] = float(flags.get(k, 1.0)) * float(v)
	elif k.ends_with("_add"):
		flags[k] = float(flags.get(k, 0.0)) + float(v)
	else:
		flags[k] = v

## The map with this run's edits. A new dictionary, the original stays clean.
func patched() -> Dictionary:
	var m: Dictionary = map.duplicate(true)
	for step: Dictionary in _steps():
		for e: Dictionary in step.get("do", []):
			_edit(m, e.duplicate(true))
	m["flags"] = flags.duplicate(true)
	m["layout"] = {"seed": seed, "picks": picks.duplicate(true)}
	return m

func apply(grid: MapGrid) -> void:
	grid.load_map(patched())

func _edit(m: Dictionary, e: Dictionary) -> void:
	match str(e["op"]):
		"add":                                       # rows to any list of the map; "quest.runes" works too
			_list(m, e["to"]).append_array(e["rows"])
		"set":                                       # changes fields of one row (or room), or of a table without id
			var row: Variant = _row(m, e["in"], e.get("id"))
			if row != null:
				(row as Dictionary).merge(e["v"], true)
			else:
				push_warning("layout: no %s in %s" % [e.get("id"), e["in"]])
		"drop":
			var list: Array = _list(m, e["from"])
			for i: int in range(list.size() - 1, -1, -1):
				if str(list[i].get("id", "")) == str(e["id"]):
					list.remove_at(i)
		"block":                                     # closes cells or an edge until somebody opens the id
			e.erase("op")
			_list(m, "blockers").append(e)
		"unblock":
			_edit(m, {"op": "drop", "from": "blockers", "id": e["id"]})
		"door":                                      # {id, open, cost, mul, locked}
			_door(m, e)
		_:
			push_warning("layout: unknown op " + str(e["op"]))

func _door(m: Dictionary, e: Dictionary) -> void:
	var row: Variant = _row(m, "doors", e["id"])
	if row == null:
		push_warning("layout: no door " + str(e["id"]))
		return
	var d: Dictionary = row
	if e.get("locked", false):                       # nobody can buy it: from here on it is a blocker, not a door
		var b: Dictionary = {"id": d["id"], "look": e.get("look", "boards"), "h": d.get("h", 0.0), "door": true, "a": d["a"], "b": d["b"]}
		for k: String in ["x0", "z0", "x1", "z1", "line", "y", "room"]:
			if d.has(k):
				b[k] = d[k]
		_edit(m, {"op": "drop", "from": "doors", "id": d["id"]})
		_list(m, "blockers").append(b)
		return
	if e.has("open"):
		d["open"] = e["open"]
	if e.has("cost"):
		d["cost"] = e["cost"]
	if e.has("mul"):
		d["cost"] = roundi(float(d["cost"]) * float(e["mul"]) / 50.0) * 50

func _list(m: Dictionary, path: String) -> Array:
	var at: Dictionary = m
	var parts: PackedStringArray = path.split(".")
	for i: int in parts.size() - 1:
		at = at.get_or_add(parts[i], {})
	return at.get_or_add(parts[-1], [])

func _row(m: Dictionary, path: String, id: Variant) -> Variant:
	var at: Variant = m
	for part: String in path.split("."):
		if not (at as Dictionary).has(part):
			(at as Dictionary)[part] = {}
		at = at[part]
	if id == null:
		return at
	if at is Dictionary:
		return at.get(id)
	for r: Dictionary in at:
		if str(r.get("id", "")) == str(id):
			return r
	return null
