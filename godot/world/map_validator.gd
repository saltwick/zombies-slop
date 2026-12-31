class_name MapValidator
extends RefCounted
## Proves that a map can be played in every layout it can roll. Errors are broken promises, warnings are design rules
## (docs/DESIGN.md, Maps) a person should look at. Run: tools/maps/validate.sh [map]

const ALL_UP_TO := 2000
const SAMPLE := 1200
const NEEDED: Array[String] = ["grenades", "power", "portal", "machine", "box", "altar", "tutor", "bench", "shrine", "dial", "perk", "wallbuy", "case", "goose", "toilet"]
const MUST_HAVE: Array[String] = ["power", "box", "altar", "tutor", "bench", "machine", "perk", "wallbuy"]
const SOLID_KEYS: Array[String] = ["rooms", "doors", "blockers", "plats", "ramps", "props", "pillars", "holes", "windows", "edges", "links", "colliders", "slides"]
const ON_WALL: Array[String] = ["wallbuy", "grenades", "altar", "box", "machine", "pap", "perk", "case", "bench", "power", "dial", "tutor"]
const BODY := 0.4
const WORKERS := 4

var map: Dictionary
var errors: Dictionary = {}      # text -> {n, picks}
var warnings: Dictionary = {}
var sample: int = SAMPLE          # how many layouts when there are too many for all; 0 = all floor plans and pairs, no extra samples
var tried: int = 0
var possible: int = 0
var _walks: Dictionary = {}      # hash of the solid parts -> MapWalk
var _picks: Dictionary = {}

func run(source: Dictionary) -> Dictionary:
	map = source
	MapRows.bodies()                         # read it before the threads start
	SlideBuild.table()
	_check_openings()
	var list: Array[Dictionary] = combinations()
	var rules: Array = Layout.rule_table().keys()
	var first: Dictionary = list[0]
	for id: String in rules:
		list.append(_merged(first, {"rules": [id]}))
	# layouts with the same floor plan go to the same worker, so no plan is walked twice
	var walls: Array[String] = _solid_groups()
	var parts: Array = []
	for i: int in WORKERS:
		parts.append([])
	for picks: Dictionary in list:
		parts[absi(walls.map(func(g: String) -> String: return picks[g]).hash()) % WORKERS].append(picks)
	var threads: Array[Thread] = []
	var others: Array[MapValidator] = []
	for i: int in range(1, WORKERS):
		var v := MapValidator.new()
		v.map = map.duplicate(true)
		others.append(v)
		threads.append(Thread.new())
		threads[-1].start(v._check_all.bind(parts[i]))
	_check_all(parts[0])
	for i: int in others.size():
		threads[i].wait_to_finish()
		_take(others[i])
	return report()

func _check_all(list: Array) -> void:
	for picks: Dictionary in list:
		_check(picks)

func _take(v: MapValidator) -> void:
	tried += v.tried
	_walks.merge(v._walks)
	for pair: Array in [[errors, v.errors], [warnings, v.warnings]]:
		for line: String in pair[1]:
			if pair[0].has(line):
				pair[0][line]["n"] += pair[1][line]["n"]
			else:
				pair[0][line] = pair[1][line]

## Variant groups that can move a wall or a floor. The others only move things around.
func _solid_groups() -> Array[String]:
	var out: Array[String] = []
	for g: Dictionary in map.get("variants", []):
		for o: Dictionary in g["options"]:
			for e: Dictionary in o.get("do", []):
				var where: String = str(e.get("to", e.get("in", e.get("from", "")))).get_slice(".", 0)
				if (SOLID_KEYS.has(where) or e["op"] in ["block", "unblock", "door"]) and not out.has(g["id"]):
					out.append(g["id"])
	return out

func report() -> Dictionary:
	return {"map": map.get("id", ""), "possible": possible, "tried": tried, "geometries": _walks.size(), "errors": errors, "warnings": warnings}

static func text(r: Dictionary) -> String:
	var out: String = "%s: %d of %d layouts tried, %d different floor plans, %d errors, %d warnings" % [r["map"], r["tried"], r["possible"], r["geometries"], r["errors"].size(), r["warnings"].size()]
	for kind: String in ["errors", "warnings"]:
		for line: String in r[kind]:
			out += "\n  %s %s  (%dx, first with %s)" % ["ERROR" if kind == "errors" else "warn ", line, r[kind][line]["n"], r[kind][line]["picks"]]
	return out

func _merged(a: Dictionary, b: Dictionary) -> Dictionary:
	var c: Dictionary = a.duplicate()
	c.merge(b, true)
	return c

func _bad(line: String) -> void:
	_note(errors, line)

func _warn(line: String) -> void:
	_note(warnings, line)

func _note(into: Dictionary, line: String) -> void:
	if not into.has(line):
		into[line] = {"n": 0, "picks": _picks}
	into[line]["n"] += 1

# ---- which layouts to try

## All of them, or when that is too many: every pair of options at least once plus random ones.
func combinations() -> Array[Dictionary]:
	var groups: Array = map.get("variants", [])
	possible = 1
	for g: Dictionary in groups:
		possible *= g["options"].size()
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	if possible <= mini(ALL_UP_TO, maxi(sample, 100)):
		for k: int in possible:
			var picks: Dictionary = {"rules": []}
			var rest: int = k
			for g: Dictionary in groups:
				picks[g["id"]] = g["options"][rest % g["options"].size()]["id"]
				rest /= g["options"].size()
			if Layout.valid(map, picks):
				out.append(picks)
	else:
		var wanted: Array[Dictionary] = []
		for a: int in groups.size():
			for b: int in a:
				for oa: Dictionary in groups[a]["options"]:
					for ob: Dictionary in groups[b]["options"]:
						var both: Dictionary = {"rules": [], groups[a]["id"]: oa["id"], groups[b]["id"]: ob["id"]}
						if Layout.valid(map, both):
							wanted.append(both)
		# Include every combination that changes the floor plan, even when
		# shop and weather permutations make the full product too large.
		var plans: Array[Dictionary] = [{"rules": []}]
		var solid := _solid_groups()
		for g: Dictionary in groups:
			if not solid.has(g.id):
				continue
			var next: Array[Dictionary] = []
			for plan: Dictionary in plans:
				for o: Dictionary in g.options:
					var pick := _merged(plan, {g.id: o.id})
					if Layout.valid(map, pick):
						next.append(pick)
			plans = next
		while wanted.size() < sample:
			wanted.append({"rules": []})
		wanted.append_array(plans)
		for i: int in wanted.size():
			var picks: Dictionary = Layout.roll(map, 1000 + i, wanted[i]).picks
			var key: int = picks.hash()
			if not seen.has(key):
				seen[key] = true
				out.append(picks)
	for g: Dictionary in groups:
		for o: Dictionary in g["options"]:
			if not out.any(func(p: Dictionary) -> bool: return p[g["id"]] == o["id"]):
				_bad("option %s.%s can never be rolled" % [g["id"], o["id"]])
	return out

# The normal walk buys everything and samples large products. Check the opening separately.
# A free route must first cross the start boundary. Project the product onto edits at
# that boundary, including the cell on the far side. Unknown locations stay in the product.
# Check each possible shop independently against every resulting start, including through walls.
func _check_openings() -> void:
	var base := MapGrid.compile(map)
	if base.spawn_node < 0:
		return
	var start: String = base.node_room(base.spawn_node)
	var bounds := Rect2()
	for r: Variant in base.rooms[start].get("rects", [base.rooms[start]]):
		var rect: Dictionary = MapCompiler.rect(r)
		var b := Rect2(rect.x0, rect.z0, rect.x1 - rect.x0 + 1, rect.z1 - rect.z0 + 1)
		bounds = bounds.merge(b) if bounds.has_area() else b
	var plans: Array[Dictionary] = [{}]
	var changes: Dictionary = {} # item id -> group -> option -> edits
	for group: Dictionary in map.get("variants", []):
		var alters := false
		for o: Dictionary in group.options:
			for e: Dictionary in o.get("do", []):
				var key: String = str(e.get("to", e.get("in", e.get("from", "")))).get_slice(".", 0)
				if key == "items":
					for row: Dictionary in e.get("rows", [e]):
						var by_group: Dictionary = changes.get_or_add(row.id, {})
						var edits: Dictionary = by_group.get_or_add(group.id, {})
						edits.get_or_add(o.id, []).append({"op": "add", "rows": [row], "to": "items"} if e.op == "add" else e)
				elif _near_start(key, e, bounds.grow(1.1)):
					alters = true
		if alters:
			var expanded: Array[Dictionary] = []
			for picks: Dictionary in plans:
				for option: Dictionary in group.options:
					expanded.append(_merged(picks, {group.id: option.id}))
			plans = expanded
	_check_altar_rooms(changes)
	# Compose even options from different groups that change different fields of a single shop.
	var possible_items: Array = map.get("items", []).duplicate()
	var editor := Layout.new()
	for id: String in changes:
		var tables: Array = [{"items": possible_items.filter(func(it: Dictionary) -> bool: return it.id == id)}]
		for edits: Dictionary in changes[id].values():
			var next := tables.duplicate()
			for option: Array in edits.values():
				for table: Dictionary in tables:
					var copy: Dictionary = table.duplicate(true)
					for e: Dictionary in option:
						editor._edit(copy, e.duplicate(true))
					next.append(copy)
			tables = next
		for table: Dictionary in tables:
			for row: Dictionary in table.items:
				if not possible_items.has(row):
					possible_items.append(row)
	for picks: Dictionary in plans:
		_picks = picks
		var m: Dictionary = map.duplicate(true)
		for group: Dictionary in map.get("variants", []):
			if picks.has(group.id):
				for e: Dictionary in Layout.option(map, group.id, picks[group.id]).get("do", []):
					editor._edit(m, e.duplicate(true))
		var w := MapWalk.new()
		w.setup(m, false)
		_check_start(w, start, possible_items)

# Check the joint product of edits that can create, remove or move an altar.
# A school swap changes its spells only. This needs no geometry or random sample.
func _check_altar_rooms(changes: Dictionary) -> void:
	var ids: Dictionary = {}
	for it: Dictionary in map.get("items", []):
		if it.kind == "altar":
			ids[it.id] = true
	for id: String in changes:
		for edits: Dictionary in changes[id].values():
			for option: Array in edits.values():
				for e: Dictionary in option:
					if e.get("v", {}).get("kind") == "altar" or (e.op == "add" and e.rows[0].get("kind") == "altar"):
						ids[id] = true
	var plans: Array[Dictionary] = [{}]
	for group: Dictionary in map.get("variants", []):
		if not ids.keys().any(func(id: String) -> bool: return changes.get(id, {}).has(group.id)):
			continue
		var more: Array[Dictionary] = []
		for plan: Dictionary in plans:
			for o: Dictionary in group.options:
				more.append(_merged(plan, {group.id: o.id}))
		plans = more
	var editor := Layout.new()
	for plan: Dictionary in plans:
		_picks = plan
		var table := {"items": map.get("items", []).duplicate(true)}
		for group: String in plan:
			for id: String in ids:
				for e: Dictionary in changes.get(id, {}).get(group, {}).get(plan[group], []):
					editor._edit(table, e.duplicate(true))
		var occupied: Dictionary = {}
		for it: Dictionary in table.items:
			if it.get("kind") != "altar" or it.get("off", false):
				continue
			if occupied.has(it.room):
				_bad("two altars in %s: %s and %s" % [it.room, occupied[it.room], it.id])
			occupied[it.room] = it.id

func _near_start(key: String, e: Dictionary, bounds: Rect2) -> bool:
	if e.op == "door":
		key = "doors"
	if e.op in ["block", "unblock"]:
		key = "blockers"
	if key in ["spawns", "rooms", "links", "slides", "windows"]:
		return true
	if not SOLID_KEYS.has(key):
		return false
	var rows: Array = e.get("rows", [e])
	if e.has("id") and e.op != "block":
		var old: Variant = Layout.new()._row(map, key, e.id)
		if old == null:
			return true
		rows = [old, _merged(old, e.get("v", {}))]
	for r: Dictionary in rows:
		var l: Array = r.get("line", [])
		if r.has("x0"):
			l = [r.x0, r.z0, r.x1 + 1, r.z1 + 1]
		if l.is_empty() or Rect2(l[0], l[1], l[2] - l[0], l[3] - l[1]).abs().intersects(bounds, true):
			return true
	return false

func _check_start(w: MapWalk, start: String, items: Array) -> void:
	var g := w.grid
	for p: Vector3 in g.spawns.players:
		if g.room_at(p) != start or g.node_at(p) < 0 or not w.there[g.node_at(p)]:
			_bad("all players must start together in " + start)
	var cells: Array[Vector3] = []
	for n: int in g.node_count():
		if g.node_room(n) == start:
			cells.append(g.node_center(n))
		elif w.there[n]:
			_bad("free route from %s to %s before buying a door" % [start, g.node_room(n)])
			break
	var exits: Dictionary = {}
	for d: Dictionary in g.doors.values():
		if start not in [d.get("a"), d.get("b")]:
			continue
		if d.get("open", false) or int(d.get("cost", 0)) <= 0:
			_bad("start exit %s must be paid" % d.id)
		elif int(d.cost) == 750:
			exits[d.b if d.a == start else d.a] = true
	if exits.size() < 2:
		_bad("need two 750 exits to different places from " + start)
	var rows := MapRows.new()
	rows.g = g
	var guns: Dictionary = {}
	var use: Dictionary = MapLoader.table("res://data/economy.json").use
	var altar: Dictionary = MapLoader.table("res://data/abilities.json").shop
	for row: Dictionary in items:
		if row.get("off", false):
			continue
		var it := rows.item(row)
		var at: Vector3 = it.pos
		if it.room == start or g.room_at(at) == start or g.room_at(it.stand) == start:
			if it.kind != "wallbuy" or it.get("weapon") not in ["rifle", "shotgun"] or int(it.get("cost", 0)) != 500:
				_bad("only 500 wall guns in %s, found %s" % [start, it.id])
			else:
				guns[it.weapon] = true
			continue
		var cfg := altar if it.kind in ["altar", "tutor"] else use
		for c: Vector3 in cells:
			if absf(c.y - at.y) > float(cfg.height):
				continue
			var dx := maxf(0.0, absf(c.x - at.x) - 1.0)
			var dz := maxf(0.0, absf(c.z - at.z) - 1.0)
			if dx * dx + dz * dz <= float(cfg.reach) * float(cfg.reach):
				_bad("%s is within purchase range of %s" % [it.id, start])
				break
	if guns.size() != 2:
		_bad("need two different starter guns in " + start)

# ---- one layout

func _check(picks: Dictionary) -> void:
	_picks = picks
	tried += 1
	var m: Dictionary = Layout.roll(map, 1, picks).patched()
	var solid: Array = []
	for key: String in SOLID_KEYS:
		var v: Variant = m.get(key)
		if key == "doors":                    # price and first state do not change where you can go
			v = v.map(func(d: Dictionary) -> Array: return [d["id"], d.get("x0"), d.get("z0"), d.get("x1"), d.get("z1"), d.get("line"), d.get("y"), d.get("h"), d.get("a"), d.get("b")])
		solid.append(v)
	var hash_: int = solid.hash()
	var stands: Dictionary = {}
	for it: Dictionary in m.get("items", []):
		if MapRows.bodies().has(str(it["kind"])) and not it.get("off", false):
			stands[[it["kind"], it.get("cx"), it.get("cz"), it.get("room"), it.get("at")].hash()] = str(it["id"])
	var w: MapWalk = _walk(hash_, m, stands)
	for key: int in stands:                              # a machine that moved: is there still a way past it? If that is not obvious, walk it
		if not w.stands.has(key) and not w.harmless(w.grid.items[stands[key]]["node"]):
			w = _walk([hash_, stands.keys()].hash(), m, stands)
			break
	_check_items(w, m)
	_check_quest(w, m)

func _walk(hash_: int, m: Dictionary, stands: Dictionary) -> MapWalk:
	var w: MapWalk = _walks.get(hash_)
	if w == null:
		w = MapWalk.new()
		w.setup(m)
		w.stands = stands
		_walks[hash_] = w
		_check_floor(w)
	else:
		var open: Dictionary = w.grid.open
		MapRows.new().build(w.grid, m)
		w.grid.open = open
	return w

## Everything that depends on walls only.
func _check_floor(w: MapWalk) -> void:
	var g: MapGrid = w.grid
	if g.spawn_node < 0:
		_bad("the player spawn is inside something solid")
		return
	var stuck: Dictionary = {}
	var safe: Dictionary = {}
	var lost: Dictionary = {}
	for n: int in g.node_count():
		var room: String = g.node_room(n)
		if g.rooms[room].get("apart", false):
			continue
		if w.there[n] and not w.back[n]:
			stuck[room] = stuck.get(room, 0) + 1
		if not w.nav.reachable(n) and w.nav._alias[n] == n and g.span_block[n] < 0:
			safe[room] = safe.get(room, 0) + 1
		if w.there[n]:
			lost[room] = true
	for r: String in stuck:
		_bad("room %s: you can get in but not out on foot (%d cells)" % [r, stuck[r]])
	for r: String in safe:
		_warn("room %s: %d cells no zombie can reach (add a climb link, or is it a solid leftover?)" % [r, safe[r]])
	for i: int in g.room_ids.size():
		var r: String = g.room_ids[i]
		var row: Dictionary = g.rooms[r]
		if row.get("apart", false):
			continue
		if not lost.has(r):
			if row.get("blip", false):          # a ledge that is meant for Blip: it has to work, and you have to get off again
				_check_ledge(w, i, r)
			else:
				_bad("room %s cannot be reached on foot" % r)
			continue
		if not row.get("dead_end", false):
			var ways: int = w.exits(i).size()
			if ways < 2:
				_bad("room %s has %d way out with every door bought (flag it dead_end if that is the idea)" % [r, ways])
		elif w.deepest(i) > 12.0:
			_warn("room %s is a dead end %.0f m deep" % [r, w.deepest(i)])
		if w.ring(i).size == Vector2i.ZERO and not row.get("passage", false):
			_warn("room %s has no training loop of 25 m inside it" % r)
	for id: String in g.windows:
		var win: Dictionary = g.windows[id]
		if win["node"] < 0 or g.blocked(win["into"], BODY):
			_bad("window %s: no room to land behind it" % id)
		elif not w.nav.reachable(win["node"]):
			_bad("window %s: zombies cannot reach the players" % id)
	_check_junctions(g)
	_check_steps(w)
	_check_views(g)
	for s: Dictionary in g.spawns["ground"]:
		if s["node"] < 0:
			_bad("ground spawn at %s is inside something solid" % s["pos"])
		elif not g.rooms[s["room"]].get("apart", false) and not w.nav.reachable(s["node"]):
			_bad("ground spawn at %s: zombies cannot reach the players" % s["pos"])
	for p: Vector3 in g.spawns["players"]:
		if g.blocked(p, BODY) or not w.there[maxi(g.node_at(p), 0)]:
			_bad("player spawn at %s is blocked or cut off" % p)
	for l: Dictionary in g.links:
		if l["a"] < 0 or l["b"] < 0:
			_bad("%s link from %s to %s starts or ends in a wall" % [l["kind"], l["from"], l["to"]])

## A room's access id names the area one purchase buys. Inspect both storeys at a
## seam, even if a closed door or a one-way drop keeps spawn's flood away from it.
func _check_junctions(g: MapGrid) -> void:
	var areas: Dictionary = {}
	for r: String in g.rooms:
		areas[r] = g.rooms[r].get("access", r)
	for d: Dictionary in g.doors.values():
		if d.has("a") and d.has("b") and areas.get(d.a) == areas.get(d.b):
			_bad("door %s charges inside one access area" % d.id)
	for l: Dictionary in g.links:
		if l.a < 0 or l.b < 0 or l.get("who") == "zombies" or g.block_ix.has(l.get("needs", "")):
			continue
		if areas[g.node_room(l.a)] != areas[g.node_room(l.b)]:
			_bad("free %s link from %s to %s" % [l.kind, g.node_room(l.a), g.node_room(l.b)])
	for a: int in g.node_count():
		var cell: int = g.span_cell[a]
		for i: int in [cell + 1, cell + g.width]:
			if i >= g.cell_count.size() or (i == cell + 1 and i % g.width == 0):
				continue
			for b: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
				if g.span_block[a] >= 0 or g.span_block[b] >= 0:
					continue
				var edge: Array = g.pair_edge.get(a * g.node_count() + b, [])
				if not edge.is_empty() and edge[0] != MapGrid.K_RAIL:
					continue
				if edge.is_empty() and g.span_room[a] == g.span_room[b]:
					continue
				var mid := (g.node_center(a) + g.node_center(b)) * 0.5
				var ha := g.node_floor(a, mid.x, mid.z)
				var hb := g.node_floor(b, mid.x, mid.z)
				mid.y = maxf(ha, hb)
				if minf(g.span_ceil[a], g.span_ceil[b]) < mid.y + 1.8:
					continue
				var ra := g.node_room(a)
				var rb := g.node_room(b)
				var flat := is_equal_approx(ha, hb) and g.span_dir[a] == 0 and g.span_dir[b] == 0
				# High glazing and the solid slide at its lip are real barriers.
				if not edge.is_empty():
					if g.blocked(mid, BODY, 1.8, 1.2):
						continue
					if flat:
						_bad("rail on level floor between %s and %s at %s" % [ra, rb, mid])
				elif g.blocked(mid, BODY):
					continue
				if areas[ra] != areas[rb]:
					_bad("free crossing between %s and %s at %s" % [ra, rb, mid])
				elif flat and edge.is_empty() and not g.rooms[ra].get("passage", false) and not g.rooms[rb].get("passage", false):
					var normal := Vector3.RIGHT if i == cell + 1 else Vector3.BACK
					var top := minf(g.span_ceil[a], g.span_ceil[b])
					if is_inf(top):
						top = minf(g.rooms[ra].h + g.rooms[ra].ceil, g.rooms[rb].h + g.rooms[rb].ceil)
					var lintel := Vector3(mid.x, top - 0.05, mid.z)
					if g.ray(lintel - normal * 0.4, normal, 0.8) >= 0.8:
						_bad("unframed opening between %s and %s at %s" % [ra, rb, mid])

## What the flow field calls one step has to be one for a body too: no rail or wall in the way that only the collision knows about.
func _check_steps(w: MapWalk) -> void:
	var g: MapGrid = w.grid
	var bad: Dictionary = {}
	for c: int in g.node_count():
		var q: Vector3 = g.node_center(c)
		for k: int in range(w.nav._first[c], w.nav._first[c + 1]):
			var a: int = w.nav._from[k]
			var p: Vector3 = g.node_center(a)
			if a > c or w.nav.standing(a) != a or w.nav._cost[k] > 1.01 or absf(p.x - q.x) + absf(p.z - q.z) > 2.1:
				continue
			var mid: Vector3 = (p + q) * 0.5
			mid.y = maxf(g.node_floor(a, mid.x, mid.z), g.node_floor(c, mid.x, mid.z))
			if g.blocked(mid, BODY):
				var way: String = "%s to %s" % [g.node_room(a), g.node_room(c)]
				if not bad.has(way):
					bad[way] = [0, mid]
				bad[way][0] += 1
	for way: String in bad:
		_bad("%s: the map says walk, but something blocks a body at %s (%d places)" % [way, bad[way][1], bad[way][0]])

func _check_ledge(w: MapWalk, room: int, id: String) -> void:
	for n: int in w.grid.node_count():
		if w.grid.span_room[n] != room or w.blip()[n] == 0:
			continue
		if w.back[n] == 0:
			_bad("room %s: you can blip in but not get out" % id)
		return
	_bad("room %s: Blip does not get there" % id)

## Not more than two windows in any quarter of the view from the middle of a room.
func _check_views(g: MapGrid) -> void:
	var angles: Dictionary = {}
	for win: Dictionary in g.windows.values():
		var r: Dictionary = g.rooms[win["room"]]
		var mid := Vector2.ZERO
		var rects: Array = r["rects"] if r.has("rects") else [[r["x0"], r["z0"], r["x1"], r["z1"]]]
		mid = Vector2(float(rects[0][0]) + float(rects[0][2]) + 1.0, float(rects[0][1]) + float(rects[0][3]) + 1.0)
		angles.get_or_add(win["room"], []).append(Vector2(win["pos"].x, win["pos"].z).angle_to_point(mid))
	for r: String in angles:
		for a: float in angles[r]:
			var n: int = 0
			for b: float in angles[r]:
				var d: float = fposmod(b - a, TAU)
				n += 1 if d < PI * 0.5 else 0
			if n > 2:
				_warn("room %s: %d windows within 90 degrees seen from its middle" % [r, n])
				break

func _check_items(w: MapWalk, m: Dictionary) -> void:
	var g: MapGrid = w.grid
	var have: Dictionary = {}
	var spots: Dictionary = {}
	var schools: Dictionary = {}
	for win: Dictionary in g.windows.values():
		spots[g.node_at(win["into"])] = "window " + str(win["id"])
	for id: String in g.items:
		var it: Dictionary = g.items[id]
		var kind: String = it["kind"]
		var stand: Vector3 = it["stand"]
		var n: int = it["node"]
		if n < 0 or g.blocked(stand, BODY):
			_bad("%s: nowhere to stand in front of it" % id)
			continue
		n = w.nav._alias[n]                # a machine fills its cell: the way ends in the one in front of it
		if g.node_at(it["pos"]) < 0:
			_bad("%s stands inside something solid" % id)
		var at: int = g.node_at(it["pos"] + it["facing"] * 0.55)
		if spots.has(at):
			_bad("%s and %s are in the same place" % [id, spots[at]])
		spots[at] = id
		var way: String = _in_a_door(g, it)
		if way != "":
			_bad("%s hangs in %s" % [id, way])
		if g.rooms[it["room"]].get("apart", false):
			have[kind] = have.get(kind, 0) + (1 if g.items.values().any(func(o: Dictionary) -> bool: return o["kind"] == "portal") else 0)
			continue
		if w.there[n] and w.back[n]:
			have[kind] = have.get(kind, 0) + 1
			if kind == "altar":
				schools[str(it.get("school", ""))] = true
		elif it.get("blip", false):
			if NEEDED.has(kind):
				_bad("%s is needed but can only be reached with Blip" % id)
			elif w.blip()[n] == 0:
				_bad("%s: Blip does not get there either" % id)
		else:
			_bad("%s cannot be reached on foot" % id)
	for kind: String in MUST_HAVE:
		if not have.has(kind):
			_bad("no %s can be reached" % kind)
	for s: String in m.get("schools", {}).get("offered", []):
		if not schools.has(s):
			_bad("the map offers the school %s but no altar has it" % s)
	for id: String in m.get("start_boxes", []):
		if not g.items.has(id):
			_bad("start box %s does not exist" % id)

## Things on a wall need the wall: "" or the door or window that would open behind or into it.
func _in_a_door(g: MapGrid, it: Dictionary) -> String:
	if not ON_WALL.has(str(it["kind"])):
		return ""
	var f: Vector3 = it["facing"]
	var half: float = float((MapRows.bodies().get(str(it["kind"]), {}) as Dictionary).get("w", 1.4)) * 0.5
	var side := Vector3(absf(f.z), 0, absf(f.x)) * half
	var it_box := AABB(it["pos"] - f * 0.8 - side, Vector3.ZERO).expand(it["pos"] + f * 0.4 + side + Vector3(0, 2.4, 0)).grow(-0.05)
	for d: Dictionary in g.doors.values():
		var size: Vector3 = d["size"]
		if it_box.intersects(AABB(d["pos"] - Vector3(size.x, 0, size.z) * 0.5, size)):
			return "door " + str(d["id"])
	for w: Dictionary in g.windows.values():
		var along := Vector3(absf(w["dir"].z), 0, absf(w["dir"].x)) * float(MapCompiler.WINDOW["half"])
		if it_box.intersects(AABB(w["face"] - along, Vector3.ZERO).expand(w["face"] + along + Vector3(0, 2.4, 0))):
			return "window " + str(w["id"])
	return ""

func _check_quest(w: MapWalk, m: Dictionary) -> void:
	var g: MapGrid = w.grid
	for key: String in g.quest:
		var rows: Variant = g.quest[key]
		if not rows is Array:
			continue
		for r: Variant in rows:
			if not (r is Dictionary and r.has("pos")):
				continue
			var n: int = r["node"]
			if n < 0:
				_bad("%s %s is inside something solid" % [key, r.get("id")])
			elif w.there[n] == 0 and w.blip()[n] == 0:
				_bad("%s %s can be reached neither on foot nor with Blip" % [key, r.get("id")])
	for d: Dictionary in g.decor:
		if g.node_at(d["pos"]) < 0 and not d.get("in_wall", false):
			_warn("decor %s at %s is inside something solid" % [d["kind"], d["pos"]])
	for id: String in g.doors:
		var door: Dictionary = g.doors[id]
		if float(door.get("cost", 0)) <= 0.0 and not door.get("open", false):
			_bad("door %s has no price" % id)
	if m.get("start_boxes", []).is_empty() and g.items_of("box").size() > 1:
		_warn("no start_boxes: the first box can be anywhere")
