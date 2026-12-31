class_name AiMap
extends RefCounted
## The map as zombie brains use it: MapGrid and Nav plus tables that make the per-tick questions cheap
## (is this spot open ground, can I walk straight from node a to b). Tables fill lazily and are dropped when doors change.

const CELL := 2.0
const STEP := 0.6
const FALL := 9.0             # m/s a body drops when the floor is lower
const WALK_CACHE := 60000

class Win:
	extends RefCounted
	var id: String
	var pos: Vector3          # middle of the window, at floor height
	var outside: Vector3      # where it stands while tearing
	var inside: Vector3       # where it lands
	var dir: Vector3          # into the room
	var yaw: float
	var node: int
	var room: String
	var row: Dictionary       # the grid's own row, shared as Zom.win
	var tear_t: float = 0.0
	var busy_t: float = 0.0

class Way:
	extends RefCounted
	var kind: String
	var from: Vector3
	var to: Vector3
	var secs: float
	var busy_t: float = 0.0

var sim: Sim
var grid: MapGrid
var nav: Nav
var budget: int = 14          # walk tests left this tick
var arena_room: String = ""
var start_room: String = ""

var _n: int = 0
var _version: int = -1
var _plain := PackedByteArray()      # 0 unknown, 1 open ground all around, 2 walls near, 3 an edge to fall off or a slope
var _away := PackedByteArray()       # 1 = arena or machine room: a world of its own
var _walk: Dictionary[int, bool] = {}
var _wins: Dictionary[String, Win] = {}
var _links: Dictionary[int, Way] = {}
var _spawn_rows: Array[Dictionary] = []

func setup(s: Sim) -> void:
	sim = s
	if grid == s.grid and nav == s.nav and _n == s.grid.node_count():
		return
	grid = s.grid
	nav = s.nav
	_n = grid.node_count()
	_version = -1
	_wins.clear()
	_links.clear()
	out_first.clear()
	_rows()

## Doors or blockers changed: forget what we knew.
func sync() -> void:
	if grid != sim.grid or _n != sim.grid.node_count():
		setup(sim)
	if nav.version == _version:
		return
	_version = nav.version
	_plain.resize(_n)
	_plain.fill(0)
	_walk.clear()

func reset_windows() -> void:
	for w: Win in _wins.values():
		w.tear_t = 0.0
		w.busy_t = 0.0
	for l: Way in _links.values():
		l.busy_t = 0.0

func _rows() -> void:
	for id: String in grid.windows:
		var r: Dictionary = grid.windows[id]
		var w := Win.new()
		w.id = id
		w.row = r
		w.pos = r["pos"]
		w.outside = r["out"]
		w.inside = r["into"]
		w.dir = r["dir"]
		w.yaw = atan2(w.dir.x, w.dir.z)
		w.node = int(r.get("node", -1))
		if w.node < 0:
			w.node = grid.node_at(w.inside)
		w.room = str(r.get("room", ""))
		_wins[id] = w
	for r: Dictionary in grid.links:
		if str(r.get("who", "all")) == "players":
			continue
		_add_link(r, r["a"], r["b"], r["from"], r["to"])
		if r["both"]:
			_add_link(r, r["b"], r["a"], r["to"], r["from"])
	_away.resize(_n)
	_away.fill(0)
	arena_room = str((grid.map.get("arena", {}) as Dictionary).get("room", ""))
	_spawn_rows.clear()
	for r: Dictionary in grid.spawns.get("ground", []):
		var row: Dictionary = r.duplicate()
		row["node"] = int(r.get("node", grid.node_at(r["pos"])))
		row["room"] = str(r.get("room", grid.node_room(row["node"])))
		_spawn_rows.append(row)
	for i: int in _n:
		if bool((grid.rooms.get(grid.node_room(i), {}) as Dictionary).get("apart", false)):
			_away[i] = 1
	var first: Array = grid.spawns.get("players", [])
	start_room = grid.room_at(first[0]) if not first.is_empty() else ""

func _add_link(r: Dictionary, a: int, b: int, from: Vector3, to: Vector3) -> void:
	if a < 0 or b < 0:
		return
	var l := Way.new()
	l.kind = str(r["kind"])
	l.secs = float(r["secs"])
	l.from = from
	l.to = to
	_links[a * _n + b] = l

# ---- rows ----
func window(id: String) -> Win:
	return _wins[id]

func windows() -> Array[Win]:
	return _wins.values()

func spawn_rows() -> Array[Dictionary]:
	return _spawn_rows

func link(a: int, b: int) -> Way:
	return _links.get(a * _n + b)

func away(node: int) -> bool:
	return node >= 0 and node < _n and _away[node] == 1

func random_node(rng: RandomNumberGenerator) -> int:
	return rng.randi() % _n if _n > 0 else -1

# ---- ways ----
func dist(goal: int, node: int) -> float:
	return nav.dist(goal, node)

func next(goal: int, node: int) -> int:
	return nav.next(goal, node)

func has_field(goal: int) -> bool:
	return nav.has_field(goal)

func reachable(node: int) -> bool:
	return nav.reachable(node)

func center(node: int) -> Vector3:
	return grid.node_center(node)

func height(node: int, x: float, z: float) -> float:
	if grid.carousel and grid.carousel.over(Vector3(x, 0, z)):
		return grid.carousel.center.y
	return grid.span_floor[node] if grid.span_dir[node] == 0 else grid.node_floor(node, x, z)

func is_step(a: int, b: int) -> bool:
	return _links.is_empty() or not _links.has(a * _n + b)

## Can a body walk straight from one node to another? Remembered per pair, so a crowd shares the answer.
func walk(a: int, b: int, wide: bool) -> bool:
	if a == b:
		return true
	var key: int = (a * _n + b) * 2 + (1 if wide else 0)
	var known: Variant = _walk.get(key)
	if known != null:
		return known
	if budget <= 0:
		return false
	budget -= 1
	if _walk.size() > WALK_CACHE:
		_walk.clear()
	var ok: bool = _clear(grid.node_center(a), grid.node_center(b), 1.0 if wide else 0.5)
	_walk[key] = ok
	return ok

## Nav.clear, but the walk also has to end on the floor of the target: under a balcony is not on it.
func _clear(from: Vector3, to: Vector3, radius: float) -> bool:
	var way: Vector3 = to - from
	var n: int = ceili(Vector2(way.x, way.z).length() / 0.45)
	var p: Vector3 = from
	for i: int in range(1, n + 1):
		p.x = from.x + way.x * i / n
		p.z = from.z + way.z * i / n
		if grid.blocked(p, radius):
			return false
		var h: float = grid.floor_at(p)
		if h < p.y - STEP:
			return false
		p.y = h
	return absf(p.y - to.y) < 1.0

## Same question for a body that stands at `pos` in node a. Where one can fall off, the exact spot matters.
func straight(a: int, pos: Vector3, b: int, wide: bool) -> bool:
	if a == b or kind_of(a) != 3:
		return walk(a, b, wide)
	if budget <= 0:
		return false
	budget -= 1
	return _clear(pos, grid.node_center(b), 1.0 if wide else 0.45)

## Edges out of a node, for detours: indices from out_first[n] to out_first[n + 1] into out_to and out_edge.
var out_first := PackedInt32Array()
var out_to := PackedInt32Array()
var out_edge := PackedInt32Array()

func build_out() -> void:
	if out_first.size() == _n + 1:
		return
	var m: int = nav._from.size()
	out_first.resize(_n + 1)
	out_first.fill(0)
	out_to.resize(m)
	out_edge.resize(m)
	for e: int in m:
		out_first[nav._from[e] + 1] += 1
	for i: int in _n:
		out_first[i + 1] += out_first[i]
	var at: PackedInt32Array = out_first.duplicate()
	for c: int in _n:
		for e: int in range(nav._first[c], nav._first[c + 1]):
			var k: int = at[nav._from[e]]
			at[nav._from[e]] = k + 1
			out_to[k] = c
			out_edge[k] = e

func edge_cost(e: int) -> float:
	return nav._cost[e]

## Node under a point somewhere near a known node.
func node_from(_near: int, pos: Vector3) -> int:
	return grid.node_at(pos)

## Close enough to swing: nothing solid between two bodies next to each other.
func touching(a: int, b: int, from: Vector3, to: Vector3) -> bool:
	if a == b or a < 0 or b < 0:
		return true
	if grid.cell_mode[grid.span_cell[a]] != MapGrid.MULTI and grid.cell_mode[grid.span_cell[b]] != MapGrid.MULTI:
		return true # solid cells are 2 m thick, nobody reaches through those
	var eye := Vector3(from.x, maxf(from.y, to.y) + 1.2, from.z)
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var l: float = way.length()
	return l < 0.1 or grid.ray(eye, way / l, l) >= l - 0.05

# ---- fire ----
## The surfaces module while something burns on the ground, else null.
func fire_module() -> SimModule:
	var s: SimModule = sim.surfaces
	if s == null or not s.has_method("avoid_cost") or (s.has_method("avoiding") and not s.call("avoiding")):
		return null
	return s

func burn(fire: SimModule, node: int) -> float:
	return fire.call("avoid_cost", node)

# ---- bodies ----
func kind_of(n: int) -> int:
	return _plain[n] if _plain[n] != 0 else _look(n)

func _drops(n: int) -> bool:
	if grid.span_dir[n] != 0:
		return true
	var c: Vector3 = grid.node_center(n)
	for k: int in 9:
		@warning_ignore("integer_division")
		var m: int = grid.node_at(c + Vector3((k % 3 - 1) * CELL, 0.0, (k / 3 - 1) * CELL))
		if m >= 0 and (grid.span_dir[m] != 0 or grid.span_floor[m] < grid.span_floor[n] - STEP):
			return true
	return false

func _look(n: int) -> int:
	var i: int = grid.span_cell[n]
	var kind: int = 2
	if grid.cell_mode[i] == MapGrid.FLAT:
		kind = 1
		var h: float = grid.cell_h[i] + STEP
		var x: int = i % grid.width
		@warning_ignore("integer_division")
		var z: int = i / grid.width
		if x < 1 or z < 1 or x >= grid.width - 1 or z >= grid.depth - 1:
			kind = 2
		else:
			for k: int in 9:
				@warning_ignore("integer_division")
				var j: int = i + (k / 3 - 1) * grid.width + k % 3 - 1
				if grid.cell_mode[j] != MapGrid.FLAT or grid.cell_h[j] > h or grid.cell_lid[j] < grid.cell_h[i] + 2.0:
					kind = 2
					break
	if _drops(n):
		kind = 3
	_plain[n] = kind
	return kind

## Slides a body out of walls and ledges, finds its node and lets it fall. The one place that ends every movement.
func fit(z: Zom, rad: float, dt: float) -> void:
	var p: Vector3 = z.pos
	var n: int = z.node
	var known: int = 0
	if n >= 0:
		known = _plain[n]
		if known == 0:
			known = _look(n)
	if known != 1:
		p = grid.push_out(p, rad, minf(z.height, 1.9), STEP)
		if p.x == INF:
			p = z.ok_pos
			p.y = z.pos.y
	var i: int = floori(p.z * 0.5) * grid.width + floori(p.x * 0.5)
	if n < 0 or grid.span_cell[n] != i or grid.cell_mode[i] == MapGrid.MULTI:
		n = grid.node_at(p)
		if n < 0: # inside something solid: back to where it was fine
			p = z.ok_pos
			n = grid.node_at(p)
			if n < 0:
				z.pos = p
				return
	var h: float = height(n, p.x, p.z)
	p.y = maxf(h, p.y - FALL * dt) if p.y > h else h
	z.node = n
	z.pos = p
	z.ok_pos = p

## A throw may be faster than walls are thick: walk it in small steps where the ground is not wide open.
func keep_in(z: Zom, motion: Vector3, rad: float) -> void:
	if z.node >= 0 and kind_of(z.node) == 1:
		z.pos += motion
	else:
		z.pos = grid.slide(z.pos, motion, minf(rad, 0.6), minf(z.height, 1.9), STEP)

## Put it down here, whatever it did before.
func land(z: Zom, at: Vector3, node: int = -1) -> void:
	z.node = node if node >= 0 else grid.node_at(at)
	z.pos = at
	if z.node >= 0:
		z.pos.y = height(z.node, at.x, at.z)
	z.ok_pos = z.pos
	z.last_pos = z.pos

func inside(node: int, p: Vector3) -> bool:
	return grid.span_cell[node] == floori(p.z * 0.5) * grid.width + floori(p.x * 0.5)

## Nearest point of a node's cell, on its floor.
func closest(node: int, p: Vector3) -> Vector3:
	var c: Vector3 = grid.node_center(node)
	var x: float = clampf(p.x, c.x - 0.95, c.x + 0.95)
	var z: float = clampf(p.z, c.z - 0.95, c.z + 0.95)
	return Vector3(x, grid.node_floor(node, x, z), z)
