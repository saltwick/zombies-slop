class_name MapGrid
extends MapBodies
## The solid world as data: 2 m cells holding zero or more open spans, thin prims on cell edges, free colliders.
## Filled by world/map_compiler.gd from a map dictionary (schema: docs/MAPS.md). Reference: ../shared/map.js
## No nodes, no engine physics. Sim and client each own an instance; one instance belongs to one thread.
##
## Rows after compile (Vector3 everywhere, y = floor):
##   doors[id]   {id,a,b,cost,label, pos, size, dir (through it), thin, open?}
##   windows[id] {id,room, pos, dir (into the room), out (zombie waits here), into (lands here), y, node}
##   items[id]   {id,kind,room, pos, facing, yaw, node, stand (where a person stands), ...extras from the map}
##   spawns      {players:[pos], ground:[{pos,room,node}], arena:[pos], forge:[pos], boss:pos}
##   quest       {runes:[{id,pos,node}], ducks:[..], clues:[{id,pos,dir,room}]}
##   links       [{kind,from,to,secs,a,b,both,...}]   ladders, vaults, pipes, slides, drops
##
## Split by job: map_cells.gd (data, one point) <- map_bodies.gd (walking) <- this file (compile, bullets).

const KIND_NAMES: Array[String] = ["wall", "floor", "ceil", "door", "rail", "window", "prop"]
var _hit_kind: int
var _hit_normal: Vector3
var _hit_block: int
var _hit_cell: int = -1
var _hit_prim: int = -1

static func compile(source: Dictionary) -> MapGrid:
	var g := MapGrid.new()
	g.load_map(source)
	return g

## Replaces everything in place (the layout does this), so references to the grid stay valid.
func load_map(source: Dictionary) -> void:
	MapCompiler.new().build(self, source)

# ---- bullets

## {dist, pos, normal, kind, id} of the first solid thing or {}. kind: wall floor ceil door rail window prop.
func ray_hit(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var d: float = ray(from, dir, max_dist)
	if d >= max_dist:
		return {}
	return {"dist": d, "pos": from + dir * d, "normal": _hit_normal, "kind": KIND_NAMES[_hit_kind], "id": block_ids[_hit_block] if _hit_block >= 0 else ""}

func _hit(record: bool, kind: int, normal: Vector3, t: float, block: int = -1) -> float:
	if not record:
		return t
	_hit_kind = kind
	_hit_normal = normal
	_hit_block = block
	return t

## Distance to the first solid thing, max_dist when free. `dir` must be normalised. Exact: walks the cells the ray crosses.
func ray(from: Vector3, dir: Vector3, max_dist: float) -> float:
	return trace_ray(from, dir, max_dist, true)

## RoomSight workers share a fixed grid. Distance alone must leave the last hit untouched.
func trace_ray(from: Vector3, dir: Vector3, max_dist: float, record: bool) -> float:
	if record:
		_hit_cell = -1
		_hit_prim = -1
	var ox: float = from.x
	var oy: float = from.y
	var oz: float = from.z
	var dx: float = dir.x
	var dy: float = dir.y
	var dz: float = dir.z
	var cx: int = floori(ox * 0.5)
	var cz: int = floori(oz * 0.5)
	var sx: int = 1 if dx > 0.0 else -1
	var sz: int = 1 if dz > 0.0 else -1
	var stepx: float = CELL / absf(dx) if dx != 0.0 else INF
	var stepz: float = CELL / absf(dz) if dz != 0.0 else INF
	var tx: float = ((cx + (1 if dx > 0.0 else 0)) * CELL - ox) / dx if dx != 0.0 else INF
	var tz: float = ((cz + (1 if dz > 0.0 else 0)) * CELL - oz) / dz if dz != 0.0 else INF
	var side: Vector3 = -dir
	var t: float = 0.0
	# from a yard under open sky you can shoot over the outer walls
	var over: float = INF
	if cx >= 0 and cz >= 0 and cx < width and cz < depth:
		var c0: int = cz * width + cx
		if cell_count[c0] > 0:
			var s0: int = _span_under(c0, ox, oz, oy + STEP)
			if span_flags[s0] & SPAN_SKY:
				var row: Dictionary = rooms[room_ids[span_room[s0]]]
				over = float(row["h"]) + float(row["ceil"])
	while true:
		var t1: float = minf(minf(tx, tz), max_dist)
		var y0: float = oy + dy * t
		var y1: float = oy + dy * t1
		var i: int = cz * width + cx
		var m: int = cell_mode[i] if cx >= 0 and cz >= 0 and cx < width and cz < depth else SOLID
		if m == FLAT:
			var h: float = cell_h[i]
			if y0 < h:
				return _hit(record, K_WALL, side, t)
			if y1 < h:
				return _hit(record, K_FLOOR, Vector3.UP, (h - oy) / dy)
			var c: float = cell_lim[i]
			if y0 > c:
				return _hit(record, K_WALL, side, t)
			if y1 > c:
				return _hit(record, K_CEIL, Vector3.DOWN, (c - oy) / dy)
		elif m == SOLID:
			var out: float = _through_solid(i, from, dir, t, t1, over)
			if out < t1:
				if record and over == INF and cx >= 0 and cz >= 0 and cx < width and cz < depth:
					_hit_cell = i
				var shut: int = _door_of(cx, cz)
				return _hit(record, K_WALL if shut < 0 else K_DOOR, side, out, shut)
		else:
			var got: float = _through_spans(record, i, from, dir, t, t1, over, side)
			if got < t1:
				if record and over == INF:
					_hit_cell = i
				return got
		if t1 >= max_dist:
			return max_dist
		t = t1
		if tx < tz:
			cx += sx
			tx += stepx
			side = Vector3(-sx, 0, 0)
		else:
			cz += sz
			tz += stepz
			side = Vector3(0, 0, -sz)
	return max_dist

## For a batch of sight lines from the same eye. A segment crossing this smaller
## box is blocked too, even allowing 1 cm at the target. Never assume this about
## windows, open sky, overlapping levels or a prop outside the cell just tested.
func last_occluder() -> AABB:
	var i: int = _hit_cell
	if i < 0 or cell_holes.has(i):
		return AABB()
	var cell := AABB(Vector3((i % width) * CELL, -32768, (i / width) * CELL), Vector3(CELL, 65536, CELL))
	if cell_mode[i] == SOLID:
		return cell.grow(-0.02)
	if _hit_prim < 0 or cell_count[i] != 1:
		return AABB()
	var o: int = _hit_prim * 8
	var lo := Vector3(prim_f[o], prim_f[o + 6], prim_f[o + 1])
	var hi := Vector3(prim_f[o + 2], prim_f[o + 7], prim_f[o + 3])
	if prim_type[_hit_prim] != P_BOX:
		# Inscribed square for round and rotated props.
		var half: float = prim_f[o + 2] / sqrt(2.0)
		if prim_type[_hit_prim] == P_OBB:
			half = minf(prim_f[o + 2], prim_f[o + 3]) / (absf(prim_f[o + 4]) + absf(prim_f[o + 5]))
		hi.x = lo.x + half
		hi.z = lo.z + half
		lo.x -= half
		lo.z -= half
	var box: AABB = cell.intersection(AABB(lo, hi - lo)).grow(-0.02)
	return box if box.has_volume() else AABB()

func _door_of(cx: int, cz: int) -> int:
	if cx < 0 or cz < 0 or cx >= width or cz >= depth or cell_count[cz * width + cx] == 0:
		return -1
	return span_block[cell_first[cz * width + cx]]

## How far a ray gets in the solid part of a cell: through a window hole, or above the walls of a yard. Returns t1 when it crosses.
func _through_solid(i: int, from: Vector3, dir: Vector3, t: float, t1: float, over: float) -> float:
	var y0: float = from.y + dir.y * t
	if y0 > over:
		return t1 if from.y + dir.y * t1 >= over else (over - from.y) / dir.y
	if cell_holes.is_empty() or not cell_holes.has(i):
		return t
	var at: Vector3 = from + dir * (t + 0.0001)
	for box: AABB in cell_holes[i]:
		if not box.has_point(at):
			continue
		var out: float = t1
		for a: int in 3:
			if dir[a] != 0.0:
				out = minf(out, ((box.end[a] if dir[a] > 0.0 else box.position[a]) - from[a]) / dir[a])
		return maxf(out, t)
	return t

func _through_spans(record: bool, i: int, from: Vector3, dir: Vector3, t: float, t1: float, over: float, side: Vector3) -> float:
	var y0: float = from.y + dir.y * t
	var x: float = from.x + dir.x * t
	var z: float = from.z + dir.z * t
	var best: float = t1
	var s: int = _span_under(i, x, z, y0 + 0.0005)
	if span_shut[s] or y0 < node_floor(s, x, z) - 0.0005 or y0 > span_ceil[s]:
		best = _through_solid(i, from, dir, t, t1, over)
		return best if best >= t1 else _hit(record, K_DOOR if span_shut[s] else K_WALL, side, best, span_block[s])
	var f0: float = y0 - node_floor(s, x, z)
	var f1: float = from.y + dir.y * t1 - node_floor(s, from.x + dir.x * t1, from.z + dir.z * t1)
	if f1 < 0.0:
		best = _hit(record, K_FLOOR, _floor_normal(s), t + (t1 - t) * maxf(f0, 0.0) / (maxf(f0, 0.0) - f1))
	elif from.y + dir.y * t1 > span_ceil[s]:
		best = _hit(record, K_CEIL, Vector3.DOWN, (span_ceil[s] - from.y) / dir.y)
	for k: int in range(cell_prim[i], cell_prim[i + 1]):
		var p: int = prim_ix[k]
		if prim_on[p] and prim_flags[p] & PF_SHOT:
			best = _ray_prim(record, p, from, dir, t, best)
	return best

func _floor_normal(s: int) -> Vector3:
	var r: float = span_rise[s] / CELL
	match int(span_dir[s]):
		1: return Vector3(-r, 1, 0).normalized()
		2: return Vector3(r, 1, 0).normalized()
		3: return Vector3(0, 1, -r).normalized()
		4: return Vector3(0, 1, r).normalized()
	return Vector3.UP

## Entry distance into a prim within [t0, t1), t1 when it misses.
func _ray_prim(record: bool, p: int, from: Vector3, dir: Vector3, t0: float, t1: float) -> float:
	var o: int = p * 8
	var t: int = prim_type[p]
	var near: float = -INF
	var far: float = INF
	var n := Vector3.ZERO
	# height first, it is shared
	if dir.y != 0.0:
		var a: float = (prim_f[o + 6] - from.y) / dir.y
		var b: float = (prim_f[o + 7] - from.y) / dir.y
		near = minf(a, b)
		far = maxf(a, b)
		n = Vector3(0, -signf(dir.y), 0)
	elif from.y < prim_f[o + 6] or from.y > prim_f[o + 7]:
		return t1
	if t == P_CYL:
		var px: float = from.x - prim_f[o]
		var pz: float = from.z - prim_f[o + 1]
		var a: float = dir.x * dir.x + dir.z * dir.z
		var c: float = px * px + pz * pz - prim_f[o + 2] * prim_f[o + 2]
		if a < 0.0000001:
			if c > 0.0:
				return t1
		else:
			var b: float = px * dir.x + pz * dir.z
			var disc: float = b * b - a * c
			if disc < 0.0:
				return t1
			disc = sqrt(disc)
			far = minf(far, (-b + disc) / a)
			var enter: float = (-b - disc) / a
			if enter > near:
				near = enter
				n = Vector3(px + dir.x * enter, 0, pz + dir.z * enter) / prim_f[o + 2]
	else:
		var c: float = 1.0
		var s: float = 0.0
		var fx: float = from.x
		var fz: float = from.z
		var ux: float = dir.x
		var uz: float = dir.z
		var x0: float = prim_f[o]
		var z0: float = prim_f[o + 1]
		var x1: float = prim_f[o + 2]
		var z1: float = prim_f[o + 3]
		if t == P_OBB:
			c = prim_f[o + 4]
			s = prim_f[o + 5]
			fx = (from.x - x0) * c - (from.z - z0) * s
			fz = (from.x - x0) * s + (from.z - z0) * c
			ux = dir.x * c - dir.z * s
			uz = dir.x * s + dir.z * c
			x0 = -x1
			z0 = -z1
		if ux != 0.0:
			var a: float = ((x0 if ux > 0.0 else x1) - fx) / ux
			far = minf(far, ((x1 if ux > 0.0 else x0) - fx) / ux)
			if a > near:
				near = a
				n = Vector3(-signf(ux) * c, 0, signf(ux) * s)
		elif fx < x0 or fx > x1:
			return t1
		if uz != 0.0:
			var a: float = ((z0 if uz > 0.0 else z1) - fz) / uz
			far = minf(far, ((z1 if uz > 0.0 else z0) - fz) / uz)
			if a > near:
				near = a
				n = Vector3(-signf(uz) * s, 0, -signf(uz) * c)
		elif fz < z0 or fz > z1:
			return t1
	near = maxf(near, t0)
	if near >= t1 or far <= near:
		return t1
	if record:
		_hit_prim = p
	return _hit(record, prim_kind[p], n, near, prim_block[p])
