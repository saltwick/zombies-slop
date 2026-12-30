extends SceneTree
## Measures a map the way zombies feel it: godot --headless --path . -s tools/maps/probe.gd -- <map> [--seeds=1,2,3] [--group=option ...] [--worst=12]
## All doors open. Times are for a runner (zombies.json) following the real flow field, climbs and drops at the speeds of ai.json.
##   from every way in to every area: median and worst · how long until the first one reaches a spot · how fast high spots are answered

var _run: float
var _up: float
var _over: float
var _reach: float                        # the spawner never uses a hole further away than this many cells
var g: MapGrid
var nav: Nav

func _init() -> void:
	var id: String = "resort"
	var seeds: PackedStringArray = ["1"]
	var picks: Dictionary = {}
	var worst: int = 12
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = a.trim_prefix("--seeds=").split(",")
		elif a.begins_with("--worst="):
			worst = int(a.get_slice("=", 1))
		elif a.begins_with("--"):
			picks[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			id = a
	var ai: Dictionary = MapLoader.table("res://data/ai.json")
	_run = float(MapLoader.table("res://data/zombies.json")["runner"]["speed"])
	_up = float(ai["climb"]["up"])
	_over = float(ai["climb"]["over"])
	_reach = float(ai.get("spawn", {}).get("max_path", 40.0))
	for s: String in seeds:
		_one(id, int(s), picks, worst)
	quit()

func _one(id: String, seed_: int, picks: Dictionary, worst: int) -> void:
	var l: Layout = Layout.roll(MapLoader.read(id), seed_, picks)
	g = MapGrid.compile(l.patched())
	for d: String in g.doors:
		g.set_open(d)
	nav = Nav.new()
	nav.setup(g)
	print("\n%s seed %d %s\n%d nodes" % [id, seed_, l.picks, g.node_count()])
	var ins: Array[Dictionary] = []
	for w: String in g.windows:
		ins.append({"name": w, "node": g.windows[w]["node"]})
	for r: Dictionary in g.spawns["ground"]:
		if not g.rooms[r["room"]].get("apart", false):
			ins.append({"name": "%s@%d,%d" % [r["room"], floori(r["pos"].x * 0.5), floori(r["pos"].z * 0.5)], "node": r["node"]})
	var first: PackedFloat32Array = []
	first.resize(g.node_count())
	first.fill(INF)
	var by_room: Dictionary = {}
	var pairs: Array = []
	var usec: int = 0
	var real: Array = [0.0, "", "", Vector3.ZERO]
	var none: Dictionary = {}
	var fields: int = 0
	for n: int in range(0, g.node_count(), 3):
		var room: String = g.node_room(n)
		if g.rooms[room].get("apart", false) or nav._alias[n] != n:
			continue
		var t: int = Time.get_ticks_usec()
		var f: FlowField = nav.field(n)
		usec += Time.get_ticks_usec() - t
		fields += 1
		var known: Dictionary = {n: 0.0}
		for i: Dictionary in ins:
			var s: float = _secs(f, i["node"], known)
			first[n] = minf(first[n], s)
			if s == INF:
				none[n] = true
				continue
			if f.dist[i["node"]] < _reach and s > real[0]:
				real = [s, i["name"], room, g.node_center(n)]
			by_room.get_or_add(room, []).append(s)
			pairs.append([s, i["name"], room, g.node_center(n)])
	print("flow field %.2f ms on average of %d" % [usec / 1000.0 / fields, fields])
	print("area           to it: median worst | first one there: median worst")
	for room: String in by_room:
		var a: Array = by_room[room]
		a.sort()
		var near: Array = []
		for n: int in range(0, g.node_count(), 3):
			if g.node_room(n) == room and first[n] < INF:
				near.append(first[n])
		near.sort()
		print("%-12s %12.1f %6.1f | %10.1f %6.1f" % [room, a[a.size() / 2], a[-1], near[near.size() / 2], near[-1]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("  longest way the spawner can choose (under %d cells): %.1f s from %s to %s %s" % [int(_reach), real[0], real[1], real[2], real[3]])
	for n: int in none:
		print("  nobody gets to %s %s" % [g.node_room(n), g.node_center(n)])
	for i: int in mini(worst, pairs.size()):
		print("  far: %.1f s from %s to %s %s" % pairs[i])
	_high()

## Seconds along the field from a node, INF when it does not arrive.
func _secs(f: FlowField, from: int, known: Dictionary) -> float:
	var trail: PackedInt32Array = []
	var n: int = from
	while not known.has(n):
		if n < 0 or f.next[n] < 0:
			return INF
		trail.append(n)
		n = f.next[n]
	var t: float = known[n]
	for k: int in range(trail.size() - 1, -1, -1):
		var a: int = trail[k]
		t += _step(a, n)
		known[a] = t
		n = a
	return t

func _step(a: int, b: int) -> float:
	var l: Dictionary = nav.link(a, b)
	if not l.is_empty():
		return float(l["secs"])
	var p: Vector3 = g.node_center(a)
	var q: Vector3 = g.node_center(b)
	var flat: float = Vector2(q.x - p.x, q.z - p.z).length()
	var up: float = q.y - p.y
	if g.span_dir[a] == 0 and g.span_dir[b] == 0 and up > 0.6:
		return flat * 0.5 / _run + up / _up + flat * 0.5 / _over
	return maxf(flat / _run, -up / 9.0)

## You are up there, the crowd stands right below: how long until the first one is with you?
func _high() -> void:
	var rows: Dictionary = {}
	for n: int in g.node_count():
		var room: String = g.node_room(n)
		if g.rooms[room].get("apart", false) or nav._alias[n] != n:
			continue
		var c: Vector3 = g.node_center(n)
		var known: Dictionary = {n: 0.0}
		var best: float = INF
		var over: bool = false
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				var i: int = (floori(c.z * 0.5) + z) * g.width + floori(c.x * 0.5) + x
				if i < 0 or i >= g.cell_count.size():
					continue
				for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
					if c.y - g.node_center(s).y > 1.7 and nav._alias[s] == s:
						over = true
						best = minf(best, _secs(nav.field(n), s, known))
		if over:
			rows.get_or_add(room, []).append([best, c])
	print("high spots, crowd below within 6 m: median worst")
	for room: String in rows:
		var a: Array = rows[room]
		a.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		print("%-12s %10.1f %6.1f  %s" % [room, a[a.size() / 2][0], a[-1][0], a[-1][1]])
