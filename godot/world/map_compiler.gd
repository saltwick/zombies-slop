class_name MapCompiler
extends RefCounted
## Turns a map dictionary (docs/MAPS.md) into the arrays of a MapGrid. Runs once per game, never in a hot path.
## Order matters and mirrors the browser game: rooms, door cells, plats, ramps, props, pillars, windows, then thin edges and colliders.

const SLAB := 0.3                # thickness of a floor that has a room under it
const HEADROOM := 1.8
const WINDOW := {"half": 0.95, "sill": 0.06, "head": 2.48, "deep": 3.4}

var g: MapGrid
var m: Dictionary
var loose: bool                  # browser maps: ceilings do not stop sideways movement, no automatic walls
# raw spans before sorting: linked list per cell
var _head: PackedInt32Array
var _next: PackedInt32Array
var _cell: PackedInt32Array
var _floor: PackedFloat32Array
var _ceil: PackedFloat32Array
var _rise: PackedFloat32Array
var _dir: PackedByteArray
var _room: PackedInt32Array
var _flag: PackedByteArray
var _block: PackedInt32Array
var _solid: Dictionary = {}      # cell -> raw span a pillar replaced: it still belongs to its room
var _prims: Array[Array] = []    # [type, flags, kind, block, floats[8], cells]

func build(grid: MapGrid, source: Dictionary) -> void:
	g = grid
	m = source
	loose = bool(m.get("loose_ceilings", false))
	g.map = m
	g.width = int(m["size"][0])
	g.depth = int(m["size"][1])
	g.rooms = m["rooms"]
	g.flags = m.get("flags", {})
	g.room_ids.clear()
	g.block_ids.clear()
	g.block_ix.clear()
	g._block_spans.clear()
	g._block_prims.clear()
	g.pair_edge.clear()
	g.cell_holes.clear()
	g.doors = {}
	g.windows = {}
	g.blockers = {}
	g.items = {}
	g.open = {}
	g.links.clear()
	g.slides.clear()
	g.props.clear()
	g.waters.clear()
	_head.resize(g.width * g.depth)
	_head.fill(-1)
	_spans()
	_sort_spans()
	_cells()
	var edges := MapEdges.new()
	edges.build(self)
	_colliders()
	_bodies()
	SlideBuild.solids(self)
	_store_prims()
	for i: int in g.width * g.depth:
		g._set_mode(i)
	MapRows.new().build(g, m)
	SlideBuild.ways(g)
	for id: String in g.block_ids:
		g.set_open(id, bool(g.doors.get(id, {}).get("open", false)))

func block(id: String) -> int:
	if not g.block_ix.has(id):
		g.block_ix[id] = g.block_ids.size()
		g.block_ids.append(id)
		g._block_spans.append(PackedInt32Array())
		g._block_prims.append(PackedInt32Array())
	return g.block_ix[id]

# ---- spans

func _add(i: int, h: float, top: float, room: int, flag: int, blk: int = -1) -> int:
	var s: int = _cell.size()
	_cell.append(i)
	_floor.append(h)
	_ceil.append(top)
	_rise.append(0.0)
	_dir.append(0)
	_room.append(room)
	_flag.append(flag)
	_block.append(blk)
	_next.append(_head[i])
	_head[i] = s
	return s

func _remove(i: int, s: int) -> void:
	_cell[s] = -1
	if _head[i] == s:
		_head[i] = _next[s]
		return
	var k: int = _head[i]
	while _next[k] != s:
		k = _next[k]
	_next[k] = _next[s]

## The raw span a row talks about: by its room, by its level `y`, else the first one.
func _pick(i: int, row: Dictionary) -> int:
	var s: int = _head[i]
	if row.has("room"):
		var r: int = g.room_ids.find(str(row["room"]))
		while s >= 0 and _room[s] != r:
			s = _next[s]
	elif row.has("y") and s >= 0 and _next[s] >= 0:
		var best: int = s
		while s >= 0:
			if absf(_floor[s] - float(row["y"])) < absf(_floor[best] - float(row["y"])):
				best = s
			s = _next[s]
		return best
	return s

func each_cell(r: Dictionary, f: Callable) -> void:
	for z: int in range(maxi(int(r["z0"]), 0), mini(int(r["z1"]), g.depth - 1) + 1):
		for x: int in range(maxi(int(r["x0"]), 0), mini(int(r["x1"]), g.width - 1) + 1):
			f.call(z * g.width + x, x, z)

static func rect(a: Variant) -> Dictionary:
	return a if a is Dictionary else {"x0": a[0], "z0": a[1], "x1": a[2], "z1": a[3]}

func _spans() -> void:
	for id: String in g.rooms:
		g.room_ids.append(id)
	for id: String in g.rooms:
		var r: Dictionary = g.rooms[id]
		var ix: int = g.room_ids.find(id)
		var h: float = r["h"]
		var top: float = INF if r.get("sky", false) else h + float(r["ceil"])
		var flag: int = MapGrid.SPAN_SKY if r.get("sky", false) else 0
		var oval: Dictionary = r.get("oval", {})
		for part: Variant in (r["rects"] if r.has("rects") else [r]):
			each_cell(rect(part), func(i: int, x: int, z: int) -> void:
				if not oval.is_empty():
					var dx: float = (x - oval["cx"]) / oval["rx"]
					var dz: float = (z - oval["cz"]) / oval["rz"]
					if dx * dx + dz * dz > 1.02:
						return
				if _pick(i, {"room": id}) < 0:
					_add(i, h, top, ix, flag))
	for d: Dictionary in m.get("doors", []) + m.get("blockers", []).filter(func(b: Dictionary) -> bool: return b.has("door")):
		if d.has("x0"):
			var b: int = block(d["id"])
			var h: float = d.get("h", 0.0)
			var a: Dictionary = g.rooms[d["a"]]
			each_cell(d, func(i: int, _x: int, _z: int) -> void:
				_add(i, h, INF if a.get("sky", false) else float(a["h"]) + float(a["ceil"]), g.room_ids.find(d["a"]), MapGrid.SPAN_SKY if a.get("sky", false) else 0, b))
	for p: Dictionary in m.get("plats", []):
		each_cell(p, func(i: int, _x: int, _z: int) -> void:
			var s: int = _pick(i, p)
			if s >= 0:
				_floor[s] = p["h"])
	for r: Dictionary in m.get("ramps", []):
		var dir: int = r["dir"]
		var n: int = int(r["x1"] - r["x0"]) + 1 if dir <= 2 else int(r["z1"] - r["z0"]) + 1
		var rise: float = (float(r["hi"]) - float(r["lo"])) / n
		each_cell(r, func(i: int, x: int, z: int) -> void:
			var s: int = _pick(i, r)
			if s < 0:
				return
			var k: int = [x - int(r["x0"]), int(r["x1"]) - x, z - int(r["z0"]), int(r["z1"]) - z][dir - 1]
			_floor[s] = float(r["lo"]) + k * rise
			_dir[s] = dir
			_rise[s] = rise
			if r.get("stairs", false):
				_flag[s] |= MapGrid.SPAN_STAIRS)
	for p: Dictionary in m.get("props", []):
		var i: int = int(p["z"]) * g.width + int(p["x"])
		var s: int = _pick(i, p)
		if s >= 0:
			var row: Dictionary = p.duplicate()          # the map itself is shared, never write into it
			row["base"] = _floor[s]
			row["pos"] = Vector3(float(p["x"]) * 2.0 + 1.0, _floor[s], float(p["z"]) * 2.0 + 1.0)
			g.props.append(row)
			_floor[s] += float(p["h"])
			_flag[s] |= MapGrid.SPAN_PROP
	for p: Dictionary in m.get("pillars", []) + m.get("holes", []):
		each_cell(p if p.has("x0") else {"x0": p["x"], "z0": p["z"], "x1": p["x"], "z1": p["z"]}, func(i: int, _x: int, _z: int) -> void:
			var s: int = _pick(i, p)
			if s >= 0:
				_solid[i] = s
				_remove(i, s))
	for w: Dictionary in m.get("waters", []):
		var row: Dictionary = w.duplicate()
		each_cell(w, func(i: int, _x: int, _z: int) -> void:
			var s: int = _pick(i, w)
			if s >= 0:
				_flag[s] |= MapGrid.SPAN_WATER
				if not row.has("level"):
					row["level"] = _floor[s] + float(w.get("deep", 0.3)))
		if row.has("level"):
			row["level"] = Vector3(0, row["level"], 0).y     # as a Vector3 stores it, so sim/ may compare it with a position
			g.waters.append(row)
	for b: Dictionary in m.get("blockers", []):
		if b.has("x0"):
			var ix: int = block(b["id"])
			each_cell(b, func(i: int, _x: int, _z: int) -> void:
				var s: int = _pick(i, b)
				if s >= 0 and _block[s] < 0:
					_block[s] = ix)

func _sort_spans() -> void:
	var cells: int = g.width * g.depth
	g.cell_first.resize(cells)
	g.cell_first.fill(-1)
	g.cell_count.resize(cells)
	g.cell_count.fill(0)
	var order: PackedInt32Array = []
	for i: int in cells:
		var s: int = _head[i]
		if s < 0:
			continue
		var at: int = order.size()
		g.cell_first[i] = at
		while s >= 0:
			var k: int = order.size()
			order.append(s)
			while k > at and _floor[order[k - 1]] > _floor[s]:
				order[k] = order[k - 1]
				k -= 1
			order[k] = s
			s = _next[s]
		g.cell_count[i] = order.size() - at
		for k: int in range(at, order.size() - 1):       # the room above ends the one below
			var up: int = order[k + 1]
			_ceil[order[k]] = minf(_ceil[order[k]], minf(_floor[up], _floor[up] + _rise[up]) - SLAB)
			if _flag[order[k]] & MapGrid.SPAN_SKY:
				_flag[order[k]] &= ~MapGrid.SPAN_SKY
	var n: int = order.size()
	for a: Variant in [g.span_cell, g.span_floor, g.span_ceil, g.span_rise, g.span_dir, g.span_room, g.span_flags, g.span_block, g.span_shut]:
		a.resize(n)
	for k: int in n:
		var s: int = order[k]
		g.span_cell[k] = _cell[s]
		g.span_floor[k] = _floor[s]
		g.span_ceil[k] = _ceil[s]
		g.span_rise[k] = _rise[s]
		g.span_dir[k] = _dir[s]
		g.span_room[k] = _room[s]
		g.span_flags[k] = _flag[s]
		g.span_block[k] = _block[s]
		if _block[s] >= 0:
			g._block_spans[_block[s]].append(k)
	g.span_shut.fill(0)

func _cells() -> void:
	var cells: int = g.width * g.depth
	for a: Variant in [g.cell_mode, g.cell_h, g.cell_rise, g.cell_dir, g.cell_lid, g.cell_lim, g.cell_top, g.cell_room]:
		a.resize(cells)
	g.cell_h.fill(0.0)
	g.cell_rise.fill(0.0)
	g.cell_dir.fill(0)
	g.cell_lid.fill(INF if loose else 0.0)
	g.cell_lim.fill(INF)
	g.cell_top.fill(5.0)
	g.cell_room.fill(-1)
	for i: int in _solid:
		if g.cell_count[i] == 0:
			g.cell_h[i] = _floor[_solid[i]]
			g.cell_room[i] = _room[_solid[i]]
	for i: int in cells:
		if g.cell_count[i] == 0:
			continue
		var s: int = g.cell_first[i]
		var room: Dictionary = g.rooms[g.room_ids[g.span_room[s]]]
		g.cell_h[i] = g.span_floor[s]
		g.cell_rise[i] = g.span_rise[s]
		g.cell_dir[i] = g.span_dir[s]
		g.cell_room[i] = g.span_room[s]
		g.cell_lim[i] = g.span_ceil[s]
		g.cell_top[i] = float(room["h"]) + float(room["ceil"])
		if g.cell_count[i] == 1 and not loose:
			g.cell_lid[i] = g.span_ceil[s]

# ---- prims

func add_prim(type: int, bits: int, kind: int, blk: int, f: Array, cells: Array) -> void:
	_prims.append([type, bits, kind, blk, f, cells])

func _colliders() -> void:
	g.carousel = null
	for c: Dictionary in m.get("colliders", []):
		if c.get("carousel", false):
			g.carousel = Carousel.new(c)
		var at: Vector3 = vec(c["at"])
		var y0: float = at.y
		var y1: float = at.y + float(c.get("h", 1.0))
		var bits: int = MapGrid.PF_BODY | MapGrid.PF_FREE | (0 if c.get("shots_pass", false) else MapGrid.PF_SHOT)
		var blk: int = block(c["id"]) if c.has("id") else -1
		if c.has("r"):
			var r: float = c["r"]
			add_prim(MapGrid.P_CYL, bits, MapGrid.K_PROP, blk, [at.x, at.z, r, 0, 0, 0, y0, y1], cells_in(at.x - r, at.z - r, at.x + r, at.z + r))
		else:
			var hx: float = float(c["size"][0]) * 0.5
			var hz: float = float(c["size"][1]) * 0.5
			var yaw: float = deg_to_rad(float(c.get("yaw", 0.0)))
			var ex: float = absf(cos(yaw)) * hx + absf(sin(yaw)) * hz
			var ez: float = absf(sin(yaw)) * hx + absf(cos(yaw)) * hz
			add_prim(MapGrid.P_OBB, bits, MapGrid.K_PROP, blk, [at.x, at.z, hx, hz, cos(yaw), sin(yaw), y0, y1], cells_in(at.x - ex, at.z - ez, at.x + ex, at.z + ez))

## Solid bodies of machines, stalls and altars (data/bodies.json). Bodies stop at the ceiling, shots at the real height, so nobody can camp
## on top of a stall. Low ones with "stand" can be jumped on: zombies reach you there like on a crate. The claw machine's is a block "body:<id>", see MapGrid.show_boxes. `"bodies": false` in a map leaves them all out.
func _bodies() -> void:
	if not m.get("bodies", true):
		return
	var table: Dictionary = MapRows.bodies()
	var rows := MapRows.new()
	rows.g = g
	for it: Dictionary in m.get("items", []):
		if it.get("off", false) or not table.has(str(it["kind"])):
			continue
		var b: Dictionary = table[str(it["kind"])]
		var row: Dictionary = rows.item(it)
		var f: Vector3 = row["facing"]
		var half: float = (float(b["front"]) + float(b["back"])) * 0.5
		var at: Vector3 = row["pos"] + f * (float(b["front"]) - half)
		var hx: float = float(b["w"]) * 0.5
		var ex: float = absf(f.z) * hx + absf(f.x) * half
		var ez: float = absf(f.x) * hx + absf(f.z) * half
		var cells: Array = cells_in(at.x - ex, at.z - ez, at.x + ex, at.z + ez)
		var blk: int = block("body:" + str(it["id"])) if b.get("swap", false) else -1
		var top: float = at.y + (float(b["h"]) if b.get("stand", false) else maxf(float(b["h"]), 4.0))
		for part: Array in [[MapGrid.PF_BODY, top], [MapGrid.PF_SHOT, at.y + float(b["h"])]]:
			if part[0] == MapGrid.PF_BODY and b.get("shots_only", false):
				continue # leave the gallery lane past the wave button open
			add_prim(MapGrid.P_OBB, int(part[0]) | MapGrid.PF_FREE, MapGrid.K_PROP, blk, [at.x, at.z, hx, half, cos(row["yaw"]), sin(row["yaw"]), at.y, part[1]], cells)

func cells_in(x0: float, z0: float, x1: float, z1: float) -> Array:
	var out: Array = []
	for z: int in range(maxi(floori(z0 * 0.5), 0), mini(ceili(z1 * 0.5), g.depth)):
		for x: int in range(maxi(floori(x0 * 0.5), 0), mini(ceili(x1 * 0.5), g.width)):
			out.append(z * g.width + x)
	return out

static func vec(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])

func _store_prims() -> void:
	var n: int = _prims.size()
	var cells: int = g.width * g.depth
	g.prim_f.resize(n * 8)
	for a: Variant in [g.prim_type, g.prim_flags, g.prim_kind, g.prim_block, g.prim_on]:
		a.resize(n)
	g.cell_prim.resize(cells + 1)
	g.cell_prim.fill(0)
	for p: Array in _prims:
		for i: int in p[5]:
			g.cell_prim[i + 1] += 1
	for i: int in cells:
		g.cell_prim[i + 1] += g.cell_prim[i]
	g.prim_ix.resize(g.cell_prim[cells])
	var at: PackedInt32Array = g.cell_prim.duplicate()
	for k: int in n:
		var p: Array = _prims[k]
		g.prim_type[k] = p[0]
		g.prim_flags[k] = p[1]
		g.prim_kind[k] = p[2]
		g.prim_block[k] = p[3]
		g.prim_on[k] = 1
		for j: int in 8:
			g.prim_f[k * 8 + j] = p[4][j]
		for i: int in p[5]:
			g.prim_ix[at[i]] = k
			at[i] += 1
		if p[3] >= 0:
			g._block_prims[p[3]].append(k)
