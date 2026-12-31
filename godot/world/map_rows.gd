class_name MapRows
extends RefCounted
## Compile step for everything that has a place but is not solid: door and window rows, interactables, spawns, quest spots, links.

var g: MapGrid
static var _table: Dictionary = {}

## data/bodies.json: how big the things you press F on are.
static func bodies() -> Dictionary:
	if _table.is_empty():
		_table = MapLoader.table("res://data/bodies.json")
	return _table

func build(grid: MapGrid, m: Dictionary) -> void:
	g = grid
	for d: Dictionary in m.get("doors", []):
		g.doors[str(d["id"])] = _door(d)
	for b: Dictionary in m.get("blockers", []):
		g.blockers[str(b["id"])] = _door(b)
	for w: Dictionary in m.get("windows", []):
		g.windows[str(w["id"])] = _window(w)
	for it: Dictionary in m.get("items", []):
		if not it.get("off", false):
			g.items[str(it["id"])] = item(it)
	var s: Dictionary = m.get("spawns", {})
	g.spawns = {"players": _points(s.get("players", [])), "arena": _points(s.get("arena", [])), "forge": _points(s.get("forge", [])), "ground": []}
	for r: Dictionary in s.get("ground", []):
		if r.get("off", false):
			continue
		var pos: Vector3 = place(r)
		g.spawns["ground"].append({"pos": pos, "room": r.get("room", g.room_at(pos)), "node": g.node_at(pos), "only": r.get("only", []), "weight": float(r.get("weight", 1.0))})
	if s.has("boss"):
		g.spawns["boss"] = _points([s["boss"]])[0]
	g.spawn_node = g.node_at(g.spawns["players"][0]) if not g.spawns["players"].is_empty() else -1
	g.quest = {}
	for key: String in m.get("quest", {}):
		var v: Variant = m["quest"][key]
		if v is Array and not v.is_empty() and v[0] is Dictionary and (v[0].has("cx") or v[0].has("at")):
			var out: Array[Dictionary] = []
			for r: Dictionary in v:
				if not r.get("off", false):
					out.append(_spot(r))
			g.quest[key] = out
		else:
			g.quest[key] = v
	for l: Dictionary in m.get("links", []):
		if l.get("off", false):
			continue
		var row: Dictionary = l.duplicate()
		row["from"] = MapCompiler.vec(l["from"])
		row["to"] = MapCompiler.vec(l["to"])
		row["a"] = g.node_at(row["from"])
		row["b"] = g.node_at(row["to"])
		row["both"] = bool(l.get("both", false))
		row["secs"] = float(l.get("secs", 1.5))
		g.links.append(row)

	g.decor = _placed(m.get("decor", []))
	g.lights = _placed(m.get("lights", []))
	g.surfaces = _placed(m.get("surfaces", []))

func _placed(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in rows:
		var row: Dictionary = r.duplicate()
		row["pos"] = place(r)
		row["yaw"] = deg_to_rad(float(r.get("yaw", 0.0)))
		out.append(row)
	return out

## A place given as cell (cx,cz or x,z, plus room or y on maps with levels) or as metres (`at`). Feet on the floor, plus dy.
func place(r: Dictionary) -> Vector3:
	if r.has("at"):
		return MapCompiler.vec(r["at"])
	var x: float = float(r["cx"] if r.has("cx") else r["x"]) * 2.0 + 1.0
	var z: float = float(r["cz"] if r.has("cz") else r["z"]) * 2.0 + 1.0
	var i: int = floori(z * 0.5) * g.width + floori(x * 0.5)
	var n: int = g.cell_count[i]
	if n == 0:
		return Vector3(x, g.cell_h[i], z)
	var s: int = g.cell_first[i]
	if n > 1:
		var ix: int = g.room_ids.find(str(r["room"])) if r.has("room") else -1
		for k: int in range(s, s + n):
			if (ix >= 0 and g.span_room[k] == ix) or (ix < 0 and r.has("y") and absf(g.span_floor[k] - float(r["y"])) < 1.0):
				s = k
	return Vector3(x, g.node_floor(s, x, z) if g.span_dir[s] else g.span_floor[s], z)

func _points(a: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Variant in a:
		out.append(place(p if p is Dictionary else ({"cx": p[0], "cz": p[1]} if p.size() == 2 else {"cx": p[0], "cz": p[1], "y": p[2]})))
	return out

## `stand` = where you stand to use it: in front of its body.
func item(it: Dictionary) -> Dictionary:
	var r: Dictionary = it.duplicate()
	var spot: Vector3 = place(it)
	var f := Vector3(it.get("fx", 0), 0, it.get("fz", 0))
	if it.has("yaw"):
		f = Vector3(sin(deg_to_rad(it["yaw"])), 0, cos(deg_to_rad(it["yaw"])))
	r["facing"] = f
	r["yaw"] = atan2(f.x, f.z)
	r["pos"] = spot if it.has("at") else spot - f * 0.55
	r["stand"] = r["pos"] + f * 0.95 if it.has("at") else spot + f * 0.4
	var body: Dictionary = bodies().get(str(it["kind"]), {})
	if not body.is_empty():
		r["stand"] = r["pos"] + f * maxf(0.95, float(body["front"]) + 0.42)
	r["node"] = g.node_at(r["stand"])
	r["room"] = it.get("room", g.room_at(spot))
	return r

func _spot(row: Dictionary) -> Dictionary:
	var r: Dictionary = row.duplicate()
	var p: Vector3 = place(row)
	r["node"] = g.node_at(p)
	if row.has("fx"):                                   # painted on the wall behind the cell
		r["dir"] = Vector3(row["fx"], 0, row["fz"])
		p -= r["dir"] * 0.95
		p.y = row["y"]
	r["pos"] = p + Vector3(0, float(row.get("dy", 0.0)), 0)
	return r

func _window(w: Dictionary) -> Dictionary:
	var r: Dictionary = w.duplicate()
	var y: float = w.get("y", g.rooms[w["room"]]["h"])
	var d := Vector3(w["dx"], 0, w["dz"])
	r["y"] = y
	r["dir"] = d
	r["pos"] = Vector3(float(w["x"]) * 2.0 + 1.0, y, float(w["z"]) * 2.0 + 1.0)
	r["face"] = r["pos"] + d                            # the boards hang here on the room side
	r["into"] = r["pos"] + d * 2.0
	var outer: int = int(w["z"]) * g.width + int(w["x"])
	r["out"] = r["pos"]
	if g.cell_count[outer] == 0:
		# Leave room for the zombie's back inside even a one-cell pocket.
		var depth := 1.5
		for i: int in [1, 2]:
			var x := int(w["x"]) - i * int(w["dx"])
			var z := int(w["z"]) - i * int(w["dz"])
			if x >= 0 and z >= 0 and x < g.width and z < g.depth and g.cell_count[z * g.width + x] > 0:
				break
			depth += 1.0
		r["pocket"] = depth
		r["out"] = r["face"] - d * minf(2.2, depth - 0.55)
	r["node"] = g.node_at(r["into"])
	return r

func _door(d: Dictionary) -> Dictionary:
	var r: Dictionary = d.duplicate()
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var y: float = d.get("y", d.get("h", 0.0) if d.has("x0") else (g.rooms[d["a"]]["h"] if d.has("a") else 0.0))
	if d.has("line"):
		var l: Array = d["line"]
		a = Vector3(minf(l[0], l[2]), 0, minf(l[1], l[3])) * 2.0
		b = Vector3(maxf(l[0], l[2]), 0, maxf(l[1], l[3])) * 2.0
		r["dir"] = Vector3(1, 0, 0) if a.x == b.x else Vector3(0, 0, 1)
	else:
		a = Vector3(d["x0"], 0, d["z0"]) * 2.0
		b = Vector3(float(d["x1"]) + 1.0, 0, float(d["z1"]) + 1.0) * 2.0
		r["dir"] = _door_dir(d)
	r["size"] = b - a + Vector3(0, float(d.get("h", 2.8)) if d.has("line") else 2.8, 0)
	r["pos"] = (a + b) * 0.5 + Vector3(0, y, 0)
	r["thin"] = d.has("line")
	return r

## Cell doors: the way through is where the cells just outside the block are open.
func _door_dir(d: Dictionary) -> Vector3:
	var z: int = int(d["z0"])
	var x: int = int(d["x0"]) - 1
	return Vector3(1, 0, 0) if x >= 0 and g.cell_count[z * g.width + x] > 0 and g.cell_count[z * g.width + int(d["x1"]) + 1] > 0 else Vector3(0, 0, 1)
