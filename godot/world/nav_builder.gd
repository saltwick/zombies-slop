class_name NavBuilder
extends RefCounted
## Builds the edge lists of Nav once per map: 8 neighbours per span, map links, and which doors each edge needs.

const DX: PackedInt32Array = Nav.DX
const DZ: PackedInt32Array = Nav.DZ
const EPS := Nav.EPS
const STEP := Nav.STEP
const HEADROOM := 1.7

var grid: MapGrid
var first: PackedInt32Array
var from: PackedInt32Array
var cost: PackedFloat32Array
var gated: PackedInt32Array
var gates: PackedInt32Array
var links: Dictionary = {}
var alias: PackedInt32Array
var covered: Dictionary = {}           # node -> [block, neighbour to aim for while shut]

var _n: int
var _a: PackedInt32Array               # raw edges a -> c
var _c: PackedInt32Array
var _w: PackedFloat32Array
var _need: Dictionary = {}             # raw edge -> PackedInt32Array of blocks
var _side: PackedInt32Array            # node * 4 + d -> best neighbour, -1
var _more: Dictionary = {}             # same key -> further neighbours (upper and lower floor at one edge)
var _full: PackedByteArray             # 1: a collider stands on the node's centre
var _loose: bool
var _no_climb: PackedByteArray          # room index -> 1: only on foot, never up a ledge

func build(from_grid: MapGrid) -> void:
	grid = from_grid
	_n = grid.node_count()
	_loose = bool(grid.map.get("loose_ceilings", false))
	var were: Dictionary = grid.open.duplicate()
	for id: String in grid.block_ids:      # a shut door is a gate, not a wall next to a machine. A box may stand on every box spot
		grid.set_open(id, not id.begins_with("body:"))
	_mark_full()
	_no_climb.resize(grid.room_ids.size())
	for i: int in _no_climb.size():
		_no_climb[i] = 1 if (grid.rooms[grid.room_ids[i]] as Dictionary).get("no_climb", false) else 0
	_straight()
	_diagonal()
	for l: Dictionary in grid.links:
		if int(l["a"]) < 0 or int(l["b"]) < 0 or l.get("who", "all") == "players":
			continue
		_link(l, l["a"], l["b"])
		if l["both"]:
			var back: Dictionary = l.duplicate()
			back["from"] = l["to"]
			back["to"] = l["from"]
			_link(back, l["b"], l["a"])
	_make_alias()
	for s: int in _n:                      # squeezed in next to a machine: there is always a way out, never one in
		if alias[s] != s:
			_add(s, alias[s], 1.0, [])
	for id: String in grid.block_ids:
		grid.set_open(id, were.has(id))
	_store()

func _link(l: Dictionary, a: int, b: int) -> void:
	links[a * _n + b] = l
	# a zombie walks about 1.2 cells a second, so a link costs what it takes in time
	_add(a, b, maxf(1.0, float(l.get("cost", float(l["secs"]) * 1.2))), [grid.block_ix[l["needs"]]] if l.has("needs") and grid.block_ix.has(l["needs"]) else [])

func _mark_full() -> void:
	_full.resize(_n)
	_full.fill(0)
	for i: int in grid.width * grid.depth:
		if grid.cell_prim[i + 1] == grid.cell_prim[i]:
			continue
		if not _collider_at(i):
			continue
		for s: int in range(grid.cell_first[i], grid.cell_first[i] + grid.cell_count[i]):
			var at := grid.node_center(s)
			if grid.blocked(at, 0.3):
				_full[s] = 1
				continue
			# Removable props are open during construction. They can cover
			# neighbours beyond their door line, e.g. the duck's beak.
			for k: int in range(grid.cell_prim[i], grid.cell_prim[i + 1]):
				var p: int = grid.prim_ix[k]
				if grid.prim_on[p] or grid.prim_block[p] < 0 or not (grid.prim_flags[p] & MapGrid.PF_FREE and grid.prim_flags[p] & MapGrid.PF_BODY):
					continue
				if at.y + STEP < grid.prim_f[p * 8 + 7] and at.y + HEADROOM > grid.prim_f[p * 8 + 6] and grid._prim_gap2(p, at.x, at.z) < 0.4 * 0.4:
					covered[s] = [grid.prim_block[p], s]
					break

func _collider_at(i: int) -> bool:
	for k: int in range(grid.cell_prim[i], grid.cell_prim[i + 1]):
		if grid.prim_flags[grid.prim_ix[k]] & MapGrid.PF_FREE:
			return true
	return false

func _add(a: int, c: int, w: float, need: Array) -> void:
	if not need.is_empty():
		_need[_a.size()] = PackedInt32Array(need)
	_a.append(a)
	_c.append(c)
	_w.append(w)

func _height(s: int, x: float, z: float) -> float:
	return grid.span_floor[s] if grid.span_dir[s] == 0 else grid.node_floor(s, x, z)

func _needs(nodes: PackedInt32Array) -> Array:
	var out: Array = []
	for i: int in nodes.size():
		var b: int = grid.span_block[nodes[i]]
		if b >= 0 and not out.has(b):
			out.append(b)
		if covered.has(nodes[i]) and not out.has(covered[nodes[i]][0]):
			out.append(covered[nodes[i]][0])
		for j: int in i:
			var e: Variant = grid.pair_edge.get(nodes[i] * _n + nodes[j])
			if e != null and e[1] >= 0 and not out.has(e[1]):
				out.append(e[1])
	return out

func _straight() -> void:
	_side.resize(_n * 4)
	_side.fill(-1)
	var edges: bool = not grid.pair_edge.is_empty()
	for a: int in _n:
		if _full[a]:
			continue
		var i: int = grid.span_cell[a]
		var x: int = i % grid.width
		var z: int = i / grid.width
		var mx: float = x * 2.0 + 1.0
		var mz: float = z * 2.0 + 1.0
		for d: int in 4:
			var ax: int = x + DX[d]
			var az: int = z + DZ[d]
			if ax < 0 or az < 0 or ax >= grid.width or az >= grid.depth:
				continue
			var j: int = az * grid.width + ax
			var h0: float = _height(a, mx + DX[d] * (1.0 - EPS), mz + DZ[d] * (1.0 - EPS))
			var best: float = INF
			for b: int in range(grid.cell_first[j], grid.cell_first[j] + grid.cell_count[j]):
				if _full[b]:
					continue
				var need: Array = []
				if edges:
					var e: Variant = grid.pair_edge.get(a * _n + b)
					if e != null and e[0] != MapGrid.K_DOOR:
						continue
				var h1: float = _height(b, mx + DX[d] * (1.0 + EPS), mz + DZ[d] * (1.0 + EPS))
				if not _loose and minf(grid.span_ceil[a], grid.span_ceil[b]) - maxf(h0, h1) < HEADROOM:
					continue
				var up: float = h1 - h0
				if absf(up) <= STEP and _collides(a, b):
					continue
				# A solid tube can occupy the lip of an open ledge. Use its slide
				# link instead of dropping through the plastic to the deck below.
				if absf(up) > STEP and (_collider_at(i) or _collider_at(j)):
					var lip := Vector3(mx + DX[d], maxf(h0, h1), mz + DZ[d])
					if grid.blocked(lip, 0.45):
						continue
				if up > STEP and _no_climb[grid.span_room[b]] == 1: # nothing under it to climb on: a springboard
					continue
				if edges or not covered.is_empty() or grid.span_block[a] >= 0 or grid.span_block[b] >= 0:
					need = _needs(PackedInt32Array([a, b]))
				_add(a, b, 5.0 + up * 2.5 if up > STEP else (1.6 if up < -STEP else 1.0), need)
				if _side[a * 4 + d] < 0:
					_side[a * 4 + d] = b
				else:
					_more[a * 4 + d] = true
					if absf(up) < best:
						_side[a * 4 + d] = b
				best = minf(best, absf(up))

## Free colliders make a step impossible when a slim body cannot get through on the straight line.
func _collides(a: int, b: int) -> bool:
	var ia: int = grid.span_cell[a]
	var ib: int = grid.span_cell[b]
	if grid.cell_mode[ia] != MapGrid.MULTI and grid.cell_mode[ib] != MapGrid.MULTI:
		return false
	if not _collider_at(ia) and not _collider_at(ib):
		return false
	var p: Vector3 = grid.node_center(a)
	var q: Vector3 = grid.node_center(b)
	for k: int in range(1, 6):
		var at: Vector3 = p.lerp(q, k / 6.0)
		at.y = _height(a if k < 3 else b, at.x, at.z)
		if grid.blocked(at, 0.3):
			return true
	return false

func _diagonal() -> void:
	var eps: PackedFloat32Array = [-EPS, EPS]
	for a: int in _n:
		if _full[a]:
			continue
		var i: int = grid.span_cell[a]
		var mx: float = (i % grid.width) * 2.0 + 1.0
		var mz: float = (i / grid.width) * 2.0 + 1.0
		for d: int in range(4, 8):
			var b: int = _side[a * 4 + (0 if DX[d] > 0 else 1)]
			var e: int = _side[a * 4 + (2 if DZ[d] > 0 else 3)]
			if b < 0 or e < 0:
				continue
			var c: int = _side[b * 4 + (2 if DZ[d] > 0 else 3)]
			if c < 0 or c != _side[e * 4 + (0 if DX[d] > 0 else 1)]:
				continue
			var lo: float = INF
			var hi: float = -INF
			if grid.span_dir[a] | grid.span_dir[b] | grid.span_dir[c] | grid.span_dir[e]:
				for ex: float in eps:
					for ez: float in eps:
						var beyond_x: bool = ex * DX[d] > 0.0
						var beyond_z: bool = ez * DZ[d] > 0.0
						var s: int = (c if beyond_z else b) if beyond_x else (e if beyond_z else a)
						var h: float = _height(s, mx + DX[d] + ex, mz + DZ[d] + ez)
						lo = minf(lo, h)
						hi = maxf(hi, h)
			else:
				var ha: float = grid.span_floor[a]
				var hb: float = grid.span_floor[b]
				var hc: float = grid.span_floor[c]
				var he: float = grid.span_floor[e]
				lo = minf(minf(ha, hb), minf(hc, he))
				hi = maxf(maxf(ha, hb), maxf(hc, he))
			if hi - lo > STEP or _collides(a, c):
				continue
			_add(a, c, 1.42, _needs(PackedInt32Array([a, b, c, e])) if not grid.block_ids.is_empty() else [])

func _store() -> void:
	var m: int = _a.size()
	first.resize(_n + 1)
	first.fill(0)
	for k: int in m:
		first[_c[k] + 1] += 1
	for i: int in _n:
		first[i + 1] += first[i]
	from.resize(m)
	cost.resize(m)
	var at: PackedInt32Array = first.duplicate()
	for k: int in m:
		var e: int = at[_c[k]]
		at[_c[k]] = e + 1
		from[e] = _a[k]
		cost[e] = _w[k]
		if _need.has(k):
			var g0: int = gates.size()
			gates.append_array(_need[k])
			gated.append_array(PackedInt32Array([e, g0, gates.size()]))

func _make_alias() -> void:
	alias.resize(_n)
	for s: int in _n:
		alias[s] = s
		if not _full[s] and not covered.has(s):
			continue
		var i: int = grid.span_cell[s]
		for d: int in 8:
			var j: int = i + DZ[d] * grid.width + DX[d]
			if j < 0 or j >= grid.cell_count.size():
				continue
			for b: int in range(grid.cell_first[j], grid.cell_first[j] + grid.cell_count[j]):
				if alias[s] == s and not _full[b] and not covered.has(b) and absf(grid.span_floor[b] - grid.span_floor[s]) <= STEP and not grid.pair_edge.has(s * _n + b):
					alias[s] = b
		if covered.has(s):
			covered[s][1] = alias[s]
			alias[s] = s # Nav.refresh applies this neighbour only while shut
	for s: int in _n: # the middle of something three cells wide has only blocked neighbours: it goes where they go
		if not _full[s] or covered.has(s) or alias[s] != s:
			continue
		var i: int = grid.span_cell[s]
		for d: int in 8:
			var j: int = i + DZ[d] * grid.width + DX[d]
			if j < 0 or j >= grid.cell_count.size() or alias[s] != s:
				continue
			for b: int in range(grid.cell_first[j], grid.cell_first[j] + grid.cell_count[j]):
				if alias[b] != b and _full[alias[b]] == 0 and absf(grid.span_floor[b] - grid.span_floor[s]) <= STEP:
					alias[s] = alias[b]
					break
