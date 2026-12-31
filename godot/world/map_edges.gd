class_name MapEdges
extends RefCounted
## Compile step for thin things between two cells: walls, doors, windows, rails, arches. Used by MapCompiler only.
## Rules for a pair of neighbouring spans: a row in `edges`, `doors` (with `line`) or `windows` wins; else rooms that differ
## get what their `edge` says (open beats rail beats wall); same room = open. Browser maps (loose) get no automatic walls.

const N := 1                     # which way a wall leaves a grid corner
const E_ := 2
const S := 4
const W := 8

var c: MapCompiler
var g: MapGrid
var rows: Dictionary = {}        # Vector3i(axis, x, z) -> Array[Dictionary]
var posts: Dictionary = {}       # Vector4i(x, z, level, rail) -> [mask, y0, y1]

func build(compiler: MapCompiler) -> void:
	c = compiler
	g = c.g
	for e: Dictionary in c.m.get("edges", []):
		_line(e, str(e.get("kind", "wall")))
	for d: Dictionary in c.m.get("doors", []):
		if d.has("line"):
			c.block(d["id"])
			_line(d, "door")
	for b: Dictionary in c.m.get("blockers", []):
		if b.has("line"):
			c.block(b["id"])
			_line(b, "blocker")
	for w: Dictionary in c.m.get("windows", []):
		_window(w)
	if c.loose and rows.is_empty():
		return
	for z: int in g.depth:
		for x: int in g.width:
			var i: int = z * g.width + x
			if g.cell_count[i] == 0:
				continue
			if x + 1 < g.width and g.cell_count[i + 1] > 0:
				_pairs(i, i + 1, Vector3i(0, x + 1, z))
			if z + 1 < g.depth and g.cell_count[i + g.width] > 0:
				_pairs(i, i + g.width, Vector3i(1, x, z + 1))
	_posts()

## `line` = [x0, z0, x1, z1] in grid corners, straight. axis 0 runs along z, axis 1 along x.
func _line(row: Dictionary, kind: String) -> void:
	var l: Array = row["line"]
	var r: Dictionary = row.duplicate()
	r["kind"] = kind
	if int(l[0]) == int(l[2]):
		for z: int in range(mini(int(l[1]), int(l[3])), maxi(int(l[1]), int(l[3]))):
			_put(Vector3i(0, int(l[0]), z), r)
	else:
		for x: int in range(mini(int(l[0]), int(l[2])), maxi(int(l[0]), int(l[2]))):
			_put(Vector3i(1, x, int(l[1])), r)

func _put(key: Vector3i, row: Dictionary) -> void:
	if not rows.has(key):
		rows[key] = []
	rows[key].append(row)

## x,z is the cell outside, dx,dz points into the room. Solid outside: a hole in it. Open outside: a thin wall with a hole.
func _window(w: Dictionary) -> void:
	var x: int = int(w["x"])
	var z: int = int(w["z"])
	var dx: int = int(w["dx"])
	var dz: int = int(w["dz"])
	var y: float = w.get("y", g.rooms[w["room"]]["h"])
	if g.cell_count[z * g.width + x] > 0 and _has_level(z * g.width + x, y):
		var r: Dictionary = w.duplicate()
		r["kind"] = "window"
		r["y"] = y
		_put(Vector3i(0, x + maxi(dx, 0), z) if dx else Vector3i(1, x, z + maxi(dz, 0)), r)
		return
	var k: Dictionary = MapCompiler.WINDOW
	var face := Vector3(x * 2.0 + 1.0 + dx, y, z * 2.0 + 1.0 + dz)      # middle of the hole on the room side
	var far: Vector3 = face - Vector3(dx, 0, dz) * float(k["deep"])
	var side: Vector3 = Vector3(absf(dz), 0, absf(dx)) * float(k["half"])
	var box := AABB(face - side + Vector3(0, k["sill"], 0), Vector3.ZERO).expand(far + side + Vector3(0, k["head"], 0))
	# a hair past the wall face, so a ray that enters exactly there counts as inside
	box = box.grow(0.0005)
	for i: int in [z * g.width + x, (z - dz) * g.width + x - dx]:
		if not g.cell_holes.has(i):
			g.cell_holes[i] = []
		g.cell_holes[i].append(box)
	if g.cell_count[z * g.width + x] == 0:       # rooms and heights as the browser game reports them
		g.cell_room[z * g.width + x] = g.room_ids.find(str(w["room"]))
		g.cell_h[z * g.width + x] = y
		var room: Dictionary = g.rooms[w["room"]]
		g.cell_top[z * g.width + x] = float(room["h"]) + float(room["ceil"])

func _has_level(i: int, y: float) -> bool:
	for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
		if absf(g.span_floor[s] - y) < 1.0:
			return true
	return false

func _pairs(ia: int, ib: int, key: Vector3i) -> void:
	var mid := Vector2(key.y * 2.0 + (0.0 if key.x == 0 else 1.0), key.z * 2.0 + (1.0 if key.x == 0 else 0.0))
	for a: int in range(g.cell_first[ia], g.cell_first[ia] + g.cell_count[ia]):
		for b: int in range(g.cell_first[ib], g.cell_first[ib] + g.cell_count[ib]):
			var ha: float = g.node_floor(a, mid.x, mid.y)
			var hb: float = g.node_floor(b, mid.x, mid.y)
			var top: float = minf(_ceil(a), _ceil(b))
			if top - maxf(ha, hb) < 0.5:
				if not c.loose and g.span_room[a] != g.span_room[b] and top - maxf(ha, hb) > 0.01: # a sunken floor below the ceiling next door
					_prim(key, maxf(ha, hb), top, MapGrid.K_WALL, MapGrid.PF_BODY | MapGrid.PF_SHOT)
				continue
			var row: Dictionary = _rule(key, a, b, maxf(ha, hb))
			if not row.is_empty():
				# an upper room's wall ends with its floor slab: what is below belongs to the pair of rooms down there.
				# Next to a ramp with the lower end of the slab, or a slit stays open that a Blip fits through
				var slope: float = maxf(g.span_rise[a], g.span_rise[b]) * 0.5
				_apply(row, key, a, b, maxf(minf(ha, hb), maxf(ha, hb) - slope - MapCompiler.SLAB), maxf(ha, hb), top)

## Under open sky walls end at the room's nominal height, so you can shoot and fling yourself over them.
func _ceil(s: int) -> float:
	if g.span_ceil[s] < INF:
		return g.span_ceil[s]
	var r: Dictionary = g.rooms[g.room_ids[g.span_room[s]]]
	return maxf(float(r["h"]) + float(r["ceil"]), g.span_floor[s] + 3.0)

func _rule(key: Vector3i, a: int, b: int, y: float) -> Dictionary:
	for r: Dictionary in rows.get(key, []):
		if not r.has("y") or absf(float(r["y"]) - y) < 1.2:
			return r
	if c.loose or g.span_room[a] == g.span_room[b] or g.span_block[a] >= 0 or g.span_block[b] >= 0:
		return {}
	var ea: String = g.rooms[g.room_ids[g.span_room[a]]].get("edge", "wall")
	var eb: String = g.rooms[g.room_ids[g.span_room[b]]].get("edge", "wall")
	if ea == "open" or eb == "open":
		return {}
	if ea == "rail" or eb == "rail":
		# on the upper floor of the two; next to a ramp high enough for its upper end
		return {"kind": "rail", "h": 1.0 + maxf(g.span_rise[a], g.span_rise[b]) * 0.5}
	return {"kind": "wall"}

func _apply(row: Dictionary, key: Vector3i, a: int, b: int, low: float, high: float, top: float) -> void:
	var kind: String = row["kind"]
	var all: int = MapGrid.PF_BODY | MapGrid.PF_SHOT
	match kind:
		"wall":
			_prim(key, low, minf(top, high + float(row["h"])) if row.has("h") else top, MapGrid.K_WALL, all)
			_corner(key, low, top, false)
			_link(a, b, MapGrid.K_WALL)
		"rail":
			var y: float = row.get("y", high)
			var h: float = row.get("h", 1.0)
			_prim(key, y, y + h, MapGrid.K_RAIL, MapGrid.PF_BODY if row.get("shots_pass", false) else all)
			_corner(key, y, y + h, true)
			_link(a, b, MapGrid.K_RAIL)
		"door", "blocker":
			var blk: int = c.block(row["id"])
			var head: float = high + float(row.get("h", 2.8))
			_prim(key, low, minf(head, top), MapGrid.K_DOOR if kind == "door" else MapGrid.K_PROP, all, blk)
			if head < top:
				_prim(key, head, top, MapGrid.K_WALL, all)
			_link(a, b, MapGrid.K_DOOR, blk)
		"window":
			var k: Dictionary = MapCompiler.WINDOW
			var y: float = row["y"]
			_prim(key, low, y + float(k["sill"]), MapGrid.K_WALL, all)
			_prim(key, y + float(k["head"]), top, MapGrid.K_WALL, all)
			_prim(key, y, y + float(k["head"]), MapGrid.K_WINDOW, MapGrid.PF_BODY)
			_corner(key, low, top, false, true)
			_link(a, b, MapGrid.K_WINDOW)
		"open":
			if row.has("h") and high + float(row["h"]) < top:
				_prim(key, high + float(row["h"]), top, MapGrid.K_WALL, all)

func _link(a: int, b: int, kind: int, blk: int = -1) -> void:
	var n: int = g.node_count()
	g.pair_edge[a * n + b] = [kind, blk]
	g.pair_edge[b * n + a] = [kind, blk]

func _prim(key: Vector3i, y0: float, y1: float, kind: int, bits: int, blk: int = -1) -> void:
	if y1 - y0 < 0.01:
		return
	var x: float = key.y * 2.0
	var z: float = key.z * 2.0
	var t: float = MapGrid.WALL_HALF
	var i: int = key.z * g.width + key.y
	if key.x == 0:
		c.add_prim(MapGrid.P_BOX, bits, kind, blk, [x - t, z, x + t, z + 2.0, 0, 0, y0, y1], [i - 1, i])
	else:
		c.add_prim(MapGrid.P_BOX, bits, kind, blk, [x, z - t, x + 2.0, z + t, 0, 0, y0, y1], [i - g.width, i])

## Remembers a wall at both its grid corners. A window counts as an end on both sides, which makes its jambs.
func _corner(key: Vector3i, y0: float, y1: float, rail: bool, ends: bool = false) -> void:
	for k: int in 2:
		var at := Vector4i(key.y + (k if key.x == 1 else 0), key.z + (k if key.x == 0 else 0), roundi(y0), 1 if rail else 0)
		var bit: int = 0 if ends else ((E_ if k == 0 else W) if key.x == 1 else (S if k == 0 else N))
		if not posts.has(at):
			posts[at] = [bit, y0, y1]
		else:
			posts[at] = [posts[at][0] | bit, minf(posts[at][1], y0), maxf(posts[at][2], y1)]

func _posts() -> void:
	var t: float = MapGrid.WALL_HALF
	for at: Vector4i in posts:
		var p: Array = posts[at]
		if p[0] & (N | S) == (N | S) or p[0] & (E_ | W) == (E_ | W):
			continue                                    # a wall runs straight through
		var x: float = at.x * 2.0
		var z: float = at.y * 2.0
		c.add_prim(MapGrid.P_BOX, MapGrid.PF_BODY | MapGrid.PF_SHOT, MapGrid.K_RAIL if at.w else MapGrid.K_WALL, -1, [x - t, z - t, x + t, z + t, 0, 0, p[1], p[2]], c.cells_in(x - t, z - t, x + t, z + t))
