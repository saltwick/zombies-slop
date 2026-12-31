class_name Nav
extends RefCounted
## Flow fields over the spans of a MapGrid. Costs are those of the browser game (../server/ai.js): step 1, diagonal 1.42,
## drop 1.6, climb 5 + 2.5 per metre. Map links (ladder, vault, pipe, slide, drop) add ways between any two nodes.
## Belongs to the sim thread. Fields are computed on demand and kept (LRU). For hot loops take `field(goal)` once and
## read `dist[n]` / `next[n]`.
##
## Search: Dijkstra with buckets one cell wide. No edge is shorter than 1, so nothing in the current bucket can still get
## better and every node is finished the first time it is popped. No heap, no decrease key.

const STEP := 0.6
const EPS := 0.01
const KEEP := 96
const DX: PackedInt32Array = [1, -1, 0, 0, 1, 1, -1, -1]
const DZ: PackedInt32Array = [0, 0, 1, -1, 1, -1, 1, -1]

var grid: MapGrid
var version: int = 0                   # goes up whenever old fields are dropped
var _n: int
var _first: PackedInt32Array           # edges INTO a node: _first[c].._first[c + 1]
var _from: PackedInt32Array
var _cost: PackedFloat32Array          # what counts now, INF while a door is shut
var _open_cost: PackedFloat32Array
var _gated: PackedInt32Array           # triples: edge, first and last+1 in _gates
var _gates: PackedInt32Array           # block indices that must all be open
var _extra: PackedFloat32Array         # layout or fire: added for walking through a node
var _walls: Dictionary[int, float] = {}  # edge -> dearer because something that will not stay stands across it
var _alias: PackedInt32Array           # node nobody can stand on -> neighbour to use as goal
var _covered: Dictionary               # like a machine, until its blocker is removed
var _links: Dictionary = {}            # a * n + b -> link row
var _cache: Dictionary[int, FlowField] = {}
var _spawn: FlowField

func setup(from_grid: MapGrid) -> void:
	grid = from_grid
	var b := NavBuilder.new()
	b.build(grid)
	_n = grid.node_count()
	_first = b.first
	_from = b.from
	_open_cost = b.cost
	_cost = b.cost.duplicate()
	_gated = b.gated
	_gates = b.gates
	_links = b.links
	_alias = b.alias
	_covered = b.covered
	_extra.resize(_n)
	_extra.fill(0.0)
	refresh()

## Doors or blockers changed.
func refresh() -> void:
	for s: int in _covered:
		var entry: Array = _covered[s]
		_alias[s] = s if grid.open.has(grid.block_ids[entry[0]]) else entry[1]
	for k: int in range(0, _gated.size(), 3):
		var all_open: bool = true
		for j: int in range(_gated[k + 1], _gated[k + 2]):
			if not grid.open.has(grid.block_ids[_gates[j]]):
				all_open = false
		_cost[_gated[k]] = _open_cost[_gated[k]] + _walls.get(_gated[k], 0.0) if all_open else INF
	_drop_fields()

func _drop_fields() -> void:
	_cache.clear()
	_spawn = null
	version += 1

## Makes a node dearer (fire, a hole) or normal again with 0. Call costs_changed() after a batch, not more than about twice a second.
func set_cost(node: int, extra: float) -> void:
	_extra[node] = maxf(extra, 0.0)

func costs_changed() -> void:
	_drop_fields()

## Ways that cross something which can be broken: list = [middle, yaw, width, thickness, height] per piece. Everything handed over before is forgotten.
func set_walls(list: Array, extra: float) -> void:
	for e: int in _walls:
		_cost[e] -= _walls[e] # INF stays INF
	_walls.clear()
	for q: Array in list:
		var mid: Vector3 = q[0]
		var r: int = ceili(float(q[2]) / 4.0) + 1
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var c: int = grid.node_at(Vector3(mid.x + dx * 2.0, mid.y + 0.3, mid.z + dz * 2.0))
				if c < 0 or absf(grid.node_center(c).y - mid.y) > float(q[4]):
					continue
				var to: Vector3 = grid.node_center(c)
				for e: int in range(_first[c], _first[c + 1]):
					var from: Vector3 = grid.node_center(_from[e])
					if not _walls.has(e) and absf(from.y - mid.y) < float(q[4]) and from.distance_squared_to(to) < 16.0 and IceWallRules.crosses(mid, q[1], q[2], q[3], from, to):
						_walls[e] = extra
						_cost[e] += extra
	_drop_fields()

## Can this node reach the player spawn with the current doors?
func reachable(node: int) -> bool:
	if node < 0 or node >= _n or _alias[node] != node:
		return false
	if _spawn == null:
		_spawn = _compute(grid.spawn_node)
	return _spawn.dist[node] < INF

## The node itself, or the one next to it when a machine or another solid thing fills it.
func standing(node: int) -> int:
	return _alias[node] if node >= 0 else node

## Path length in cells from node to goal.
func dist(goal: int, node: int) -> float:
	if goal < 0 or node < 0:
		return INF
	return field(goal).dist[node]

## Next node on the way to goal, -1 when there is no way.
func next(goal: int, node: int) -> int:
	if goal < 0 or node < 0:
		return -1
	return field(goal).next[node]

func has_field(goal: int) -> bool:
	return _cache.has(goal)

func field(goal: int) -> FlowField:
	var f: FlowField = _cache.get(goal)
	if f != null:
		if _cache.size() > KEEP / 2:           # recency only matters when we are about to throw something out
			_cache.erase(goal)
			_cache[goal] = f
		return f
	f = _compute(goal)
	_cache[goal] = f
	if _cache.size() > KEEP:
		_cache.erase(_cache.keys()[0])
	return f

## The map link between two neighbouring nodes {kind, from, to, secs, ...}, {} for ordinary walking.
func link(a: int, b: int) -> Dictionary:
	return _links.get(a * _n + b, {})

func _compute(goal: int) -> FlowField:
	var dist: PackedFloat32Array = []
	var next: PackedInt32Array = []
	dist.resize(_n)
	dist.fill(INF)
	next.resize(_n)
	next.fill(-1)
	var f := FlowField.new()
	f.goal = goal
	f.dist = dist
	f.next = next
	if goal < 0:
		return f
	var first: PackedInt32Array = _first
	var from: PackedInt32Array = _from
	var cost: PackedFloat32Array = _cost
	var extra: PackedFloat32Array = _extra
	var start: int = _alias[goal]
	dist[start] = 0.0
	next[start] = start
	if start != goal:
		dist[goal] = 0.0
		next[goal] = goal
		next[start] = goal
	var buckets: Array[PackedInt32Array] = [PackedInt32Array([start])]
	var b: int = 0
	var last: int = 0
	while b <= last:
		var bucket: PackedInt32Array = buckets[b]
		for c: int in bucket:
			var d: float = dist[c]
			if d < b:                          # was improved after it was put here
				continue
			d += extra[c]
			for e: int in range(first[c], first[c + 1]):
				var nd: float = d + cost[e]
				var n: int = from[e]
				var old: float = dist[n]
				if nd < old:
					dist[n] = nd
					next[n] = c
					var at: int = int(nd)
					if old < at + 1:           # it already waits in this bucket
						continue
					while at > last:
						buckets.append(PackedInt32Array())
						last += 1
					buckets[at].append(n)
		b += 1
	# A zombie beside a removable prop can leave its cell, as at a machine.
	for s: int in _covered:
		if _alias[s] != s and is_inf(dist[s]) and is_finite(dist[_alias[s]]):
			dist[s] = dist[_alias[s]] + 1.0
			next[s] = _alias[s]
	return f

## Can a body walk straight from one point to another: nothing in the way, no ledge up or down?
func clear(from: Vector3, to: Vector3, radius: float) -> bool:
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
	return absf(p.y - to.y) < 2.0   # else the walk ended on another floor, above or below the goal
