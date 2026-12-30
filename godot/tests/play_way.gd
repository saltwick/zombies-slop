class_name PlayWay
extends RefCounted
## The autopilot's sense of direction: a graph of what a person can walk (no climbing), from the same nav data the zombies use.

const FOOT := 1.61

var grid: MapGrid
var star := AStar3D.new()
var _nav: Nav
var _open: int = -1
var _hot: PackedInt32Array = []

func _init(g: MapGrid) -> void:
	grid = g
	_nav = Nav.new()
	_nav.setup(grid)
	for i: int in grid.node_count():
		star.add_point(i, grid.node_center(i))
	refresh()

## True when doors changed and the graph was built again.
func refresh() -> bool:
	if grid.open.size() == _open:
		return false
	_open = grid.open.size()
	_nav.refresh()
	var n: int = grid.node_count()
	for c: int in n:
		for e: int in range(_nav._first[c], _nav._first[c + 1]):
			var a: int = _nav._from[e]
			var on_foot: bool = _nav._cost[e] <= FOOT or (_nav._cost[e] < INF and _nav._links.has(a * n + c) and str(_nav._links[a * n + c].get("who", "all")) != "zombies")
			if on_foot:
				star.connect_points(a, c, false)
	return true

func node(p: Vector3) -> int:
	var n: int = grid.node_at(p + Vector3.UP * 0.3)
	return n if n >= 0 else star.get_closest_point(p)

## Ground near zombies is expensive, so paths bend around a crowd.
func fear(zombies: Dictionary[int, ZView]) -> void:
	for n: int in _hot:
		star.set_point_weight_scale(n, 1.0)
	_hot.clear()
	for z: ZView in zombies.values():
		var c: int = grid.node_at(z.pos + Vector3.UP * 0.3)
		if c < 0:
			continue
		for n: int in [c] + Array(star.get_point_connections(c)):
			star.set_point_weight_scale(n, 12.0)
			_hot.append(n)

func path(from: Vector3, to: int) -> PackedVector3Array:
	var a: int = node(from)
	return star.get_point_path(a, to) if a >= 0 and to >= 0 else PackedVector3Array()

func can_reach(from: Vector3, to: int) -> bool:
	return not path(from, to).is_empty()

func straight(a: Vector3, b: Vector3) -> bool:
	return _nav.clear(a, b, 0.42)

## Where to stand to use a thing: the walkable node closest on foot from which it is in reach and in view. -1 when there is none.
func stand(at: Vector3, reach: float, from: Vector3) -> int:
	var best: int = -1
	var score: float = INF
	var cx: int = floori(at.x / MapGrid.CELL)
	var cz: int = floori(at.z / MapGrid.CELL)
	for dx: int in range(-2, 3):
		for dz: int in range(-2, 3):
			var n: int = grid.node_at(Vector3((cx + dx + 0.5) * MapGrid.CELL, at.y + 0.5, (cz + dz + 0.5) * MapGrid.CELL))
			if n < 0:
				continue
			var p: Vector3 = grid.node_center(n)
			var d := Vector2(at.x - p.x, at.z - p.z)
			if d.length() > reach or absf(p.y - at.y) > 2.0 or grid.blocked(p, 0.4):
				continue
			var way: PackedVector3Array = path(from, n)
			if way.is_empty():
				continue
			var s: float = way.size() + d.length() * 1.5
			if s < score:
				score = s
				best = n
	return best

## The same for a door: from its nearest edge, wide gates have many.
func stand_door(d: Dictionary, reach: float, from: Vector3) -> int:
	var half: Vector3 = d["size"] * 0.5 if d.get("size") is Vector3 else Vector3.ONE
	var lo: Vector3 = Vector3(d["x0"] * MapGrid.CELL, 0, d["z0"] * MapGrid.CELL) if d.has("x0") else d["pos"] - half
	var hi: Vector3 = Vector3((d["x1"] + 1) * MapGrid.CELL, 0, (d["z1"] + 1) * MapGrid.CELL) if d.has("x0") else d["pos"] + half
	var best: int = -1
	var score: float = INF
	for cx: int in range(floori(lo.x / MapGrid.CELL) - 1, floori(hi.x / MapGrid.CELL) + 2):
		for cz: int in range(floori(lo.z / MapGrid.CELL) - 1, floori(hi.z / MapGrid.CELL) + 2):
			var n: int = grid.node_at(Vector3((cx + 0.5) * MapGrid.CELL, d["pos"].y + 0.5, (cz + 0.5) * MapGrid.CELL))
			if n < 0:
				continue
			var p: Vector3 = grid.node_center(n)
			var gap: float = Vector2(clampf(p.x, lo.x, hi.x) - p.x, clampf(p.z, lo.z, hi.z) - p.z).length()
			if gap > reach or absf(p.y - d["pos"].y) > 2.0 or grid.blocked(p, 0.4):
				continue
			var way: PackedVector3Array = path(from, n)
			var s: float = way.size() + gap + Vector2(p.x - d["pos"].x, p.z - d["pos"].z).length() * 0.5
			if not way.is_empty() and s < score:
				score = s
				best = n
	return best

## A few steps away with the most air around the way there. Zombies count where they stand now.
func escape(from: Vector3, zombies: Dictionary[int, ZView], keep: Vector3) -> int:
	var start: int = node(from)
	if start < 0:
		return -1
	var parent: Dictionary[int, int] = {start: start}
	var air: Dictionary[int, float] = {start: 99.0}
	var deep: Dictionary[int, int] = {start: 0}
	var queue: Array[int] = [start]
	var best: int = -1
	var score: float = -INF
	var near: Array[Vector3] = []
	for z: ZView in zombies.values():
		if z.pos.distance_squared_to(from) < 700.0:
			near.append(z.pos)
	var i: int = 0
	while i < queue.size() and queue.size() < 260:
		var n: int = queue[i]
		i += 1
		if deep[n] >= 11:
			continue
		for m: int in star.get_point_connections(n):
			if parent.has(m):
				continue
			var p: Vector3 = star.get_point_position(m)
			var d: float = 12.0
			for z: Vector3 in near:
				d = minf(d, Vector3(p.x - z.x, (p.y - z.y) * 2.0, p.z - z.z).length())
			parent[m] = n
			deep[m] = deep[n] + 1
			air[m] = minf(air[n], d)
			queue.append(m)
			if deep[m] >= 3:
				var s: float = air[m] * 1.6 + d + deep[m] * 0.35 + star.get_point_connections(m).size() * 0.25
				s += (p - from).normalized().dot(keep) * 1.5 # do not turn on the spot
				if s > score:
					score = s
					best = m
	return best
