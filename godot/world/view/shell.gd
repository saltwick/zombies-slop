class_name WorldShell
extends RefCounted
## Floors, ceilings and walls of a MapGrid as flat painted faces, plus the list of wall fields that trims and dressing decorate.
## Works from spans: whatever part of a cell side has no open neighbour is wall. That covers steps, slabs of bridges, lintels and rooms over rooms.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DOOR_TOP := 3.0                     # height you see of a doorway cut through solid cells
enum { FULL, RISER, HEADER }

var g: MapGrid
var bin: MeshBin
var themes: Dictionary
var base: PackedFloat32Array              # floor without the furniture on it
var prop_cells: Dictionary = {}           # cell -> prop row
var under_prop: Dictionary = {}           # span -> true: the floor below a prop, in its own storey only
var pillars: Dictionary = {}              # cell -> true
var machines: Dictionary = {}             # room -> {cell: true}: pillars that rooms.json puts a whole machine in front of ("own_pillars"), no wall there
var windows: Dictionary = {}              # Vector3i(cell, dir, room) -> window id, even when stacked
var edge_prims: Dictionary = {}           # Vector3i(axis, x, z) -> Array[[y0, y1, kind, block]]
## {pos: foot of the wall face in the middle of the cell side, n: into the room, yaw, lo, hi, top (ceiling), floor, room, cell, span, dir, kind, level, thin, window, sea}
var walls: Array[Dictionary] = []
var storeys: bool = false                 # rooms above rooms
var sea: Dictionary = {}                  # room -> side (0..3) that is open water instead of a wall. Bodies still stop there
var _quay: Dictionary[String, PackedInt32Array] = {}  # only cells on the chosen edge, never a passage extending from the room
var _door_top: Dictionary[String, float] = {}
var wall_at: Dictionary = {}              # Vector2i(span, dir) -> true when that side is closed at body height

# Art that needs a clear wall or ceiling, including the fields next to its centre.
var reserved: Array[AABB] = []

func reserve(at: Vector3, size: Vector3, yaw: float) -> void:
	reserved.append(Transform3D(Basis(Vector3.UP, yaw), at) * AABB(-size * 0.5, size))

func clear_at(at: Vector3, size: Vector3) -> bool:
	var box := AABB(at - size * 0.5, size)
	for occupied: AABB in reserved:
		if box.intersects(occupied):
			return false
	return true

func build(grid: MapGrid, mesh_bin: MeshBin, theme_table: Dictionary) -> void:
	g = grid
	bin = mesh_bin
	themes = theme_table
	# A detached build owns its lookups. Read the optional room overrides once,
	# including when a map only uses the base themes.
	_own = Data.read_json(ROOMS) if FileAccess.file_exists(ROOMS) and not Args.has("plain") else {}        # --plain: to see what the looks of the rooms cost
	_prepare()
	_find_sea()
	for s: int in g.node_count():
		_scan_sides(s)
	SlideHoles.cut(self)
	for s: int in g.node_count():
		bin.room = g.span_room[s]
		_floor(s)
		_ceiling(s)
	for w: Dictionary in walls:
		bin.room = room_ix(w["room"])
		_wall(w)
	_posts()

func room_ix(room: String) -> int:
	return g.room_ids.find(room)

static func hash01(a: int, b: int = 0) -> float:
	return float(hash(Vector2i(a, b)) % 10007) / 10007.0

const ROOMS := "res://world/view/rooms.json"
var _own: Dictionary = {}          # rooms.json: map -> room -> what differs from the theme
var _looks: Dictionary = {}               # room -> theme and own look in one

## The theme of the room with its own entry of rooms.json on top. "sets" there are added to those of the theme, everything else replaces.
func theme_of(room: String) -> Dictionary:
	if not _looks.has(room):
		var look: Dictionary = _theme(room).duplicate()
		var all: Dictionary = _own.get(str(g.map.get("id", "")), {})
		var own: Dictionary = all.get(room, (_own.get("any", {}) as Dictionary).get(room, {}))      # the arena looks the same on every map
		if own.has("like"):                               # the colours of another room, without its things
			own = (all[own["like"]] as Dictionary).merged(own, true)
			own["sets"] = (all[room] as Dictionary).get("sets", [])
		var sets: Array = ([] if own.get("bare", false) else look.get("sets", [])) + own.get("sets", [])
		look.merge(own, true)
		look["sets"] = sets
		_looks[room] = look
	return _looks[room]

func _theme(room: String) -> Dictionary:
	var id: String = str(g.rooms.get(room, {}).get("theme", "tavern"))
	if room == "forge" and id == "void":              # the browser maps give both rooms of the trip one theme
		id = "boiler"
	return themes.get(id, themes["tavern"])

func top_of(s: int) -> float:
	var room: Dictionary = g.rooms[g.room_ids[g.span_room[s]]]
	var c: float = g.span_ceil[s] if g.span_ceil[s] < 900.0 else float(room["h"]) + minf(float(room["ceil"]), 5.2 if _indoors(s) else 999.0)
	c = maxf(c, base[s] + 2.2)
	return minf(c, _door_top[g.block_ids[g.span_block[s]]]) if is_door(s) else c

func is_door(s: int) -> bool:
	return g.span_block[s] >= 0 and g.doors.has(g.block_ids[g.span_block[s]])

func is_sky(s: int) -> bool:
	return g.span_flags[s] & MapGrid.SPAN_SKY != 0 and not is_door(s) and not _indoors(s)

func _indoors(s: int) -> bool:
	return g.room_ids[g.span_room[s]] == "forge"

func floor_y(s: int, u: float, v: float) -> float:
	return base[s] + (g.span_rise[s] * MapGrid._along(g.span_dir[s], u, v) if g.span_dir[s] else 0.0)

func _prepare() -> void:
	base = g.span_floor.duplicate()
	# A stair can end partway up a doorway. Leave headroom at both jambs when stepping off it.
	for door: Dictionary in g.doors.values():
		if door["thin"]:
			continue
		var pos: Vector3 = door["pos"]
		var d: Vector3 = door["dir"]
		var side := Vector3(d.z, 0, d.x)
		var half: Vector3 = door["size"] * 0.5
		var top := pos.y + DOOR_TOP
		for end: int in [-1, 1]:
			for jamb: int in [-1, 1]:
				var p := pos + d * end * (half.dot(d) + 0.01) + side * jamb * (half.dot(side) - 0.01)
				top = maxf(top, g.floor_at(p) + 2.2)
		_door_top[door["id"]] = top
	for p: Dictionary in g.props:
		var i: int = floori(p["pos"].z * 0.5) * g.width + floori(p["pos"].x * 0.5)
		for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
			if g.span_flags[s] & MapGrid.SPAN_PROP and absf(g.span_floor[s] - float(p.get("base", 0.0)) - float(p["h"])) < 0.05:
				base[s] = float(p["base"])
				prop_cells[i] = p
				under_prop[s] = true
	for p: Dictionary in g.map.get("pillars", []):
		for z: int in range(int(p.get("z0", p.get("z", 0))), int(p.get("z1", p.get("z", 0))) + 1):
			for x: int in range(int(p.get("x0", p.get("x", 0))), int(p.get("x1", p.get("x", 0))) + 1):
				if theme_of(str(p.get("room", ""))).get("own_pillars", false):
					(machines.get_or_add(str(p["room"]), {}) as Dictionary)[z * g.width + x] = true
				if g.cell_count[z * g.width + x] == 0:
					pillars[z * g.width + x] = true
	for id: String in g.windows:
		var w: Dictionary = g.windows[id]
		var cell: int = (int(w["z"]) + int(w["dz"])) * g.width + int(w["x"]) + int(w["dx"])
		windows[Vector3i(cell, DIRS.find(Vector2i(-int(w["dx"]), -int(w["dz"]))), room_ix(w["room"]))] = id
	for p: int in g.prim_type.size():
		if g.prim_type[p] != MapGrid.P_BOX or g.prim_flags[p] & MapGrid.PF_FREE:
			continue
		var o: int = p * 8
		var f: PackedFloat32Array = g.prim_f
		var dx: float = f[o + 2] - f[o]
		var dz: float = f[o + 3] - f[o + 1]
		if maxf(dx, dz) < 1.5:
			continue
		var key: Vector3i = Vector3i(0, roundi((f[o] + f[o + 2]) * 0.25), roundi(f[o + 1] * 0.5)) if dx < dz else Vector3i(1, roundi(f[o] * 0.5), roundi((f[o + 1] + f[o + 3]) * 0.25))
		(edge_prims.get_or_add(key, []) as Array).append([f[o + 6], f[o + 7], g.prim_kind[p], g.prim_block[p]])

## The side of a harbour room that has nothing but rock behind it up to the edge of the map, and the fewest windows.
func _find_sea() -> void:
	for room: String in g.rooms:
		if not theme_of(room).get("sea", false):
			continue
		var r: Dictionary = MapCompiler.rect((g.rooms[room]["rects"] as Array)[0]) if g.rooms[room].has("rects") else g.rooms[room]
		var best: int = 99
		for d: int in 4:
			var score: int = 0
			var cells: PackedInt32Array = []
			for k: int in range(int(r["z0"] if d < 2 else r["x0"]), int(r["z1"] if d < 2 else r["x1"]) + 1):
				var c := Vector2i([int(r["x1"]), int(r["x0"]), k, k][d], [k, k, int(r["z1"]), int(r["z0"])][d])
				cells.append(c.y * g.width + c.x)
				score += 1 if windows.has(Vector3i(c.y * g.width + c.x, d, room_ix(room))) else 0
				c += DIRS[d]
				while c.x >= 0 and c.y >= 0 and c.x < g.width and c.y < g.depth:
					score += 9 if g.cell_count[c.y * g.width + c.x] > 0 else 0
					c += DIRS[d]
			if score < best and score < 9:
				best = score
				sea[room] = d
				_quay[room] = cells

static func edge_key(x: int, z: int, d: int) -> Vector3i:
	return [Vector3i(0, x + 1, z), Vector3i(0, x, z), Vector3i(1, x, z + 1), Vector3i(1, x, z)][d]

## Finds the closed parts of the four sides of a span.
func _scan_sides(s: int) -> void:
	var i: int = g.span_cell[s]
	var x: int = i % g.width
	var z: int = i / g.width
	var top: float = top_of(s)
	var room: String = g.room_ids[g.span_room[s]]
	for d: int in 4:
		var n := DIRS[d]
		# a, b: the two ends of the side, left to right as seen from inside
		var ends: Array[Vector2] = _ends(d)
		var fa: float = floor_y(s, ends[0].x, ends[0].y)
		var fb: float = floor_y(s, ends[1].x, ends[1].y)
		var level: bool = absf(fa - fb) < 0.01
		var row := {"n": Vector3(-n.x, 0, -n.y), "yaw": atan2(-n.x, -n.y), "pos": Vector3(x * 2.0 + 1.0 + n.x, minf(fa, fb), z * 2.0 + 1.0 + n.y), "room": room, "cell": i, "span": s, "dir": d, "top": top, "floor": minf(fa, fb), "level": level, "thin": false, "window": windows.get(Vector3i(i, d, g.span_room[s]), ""), "sea": sea.get(room, -1) == d and _quay[room].has(i)}
		var nx: int = x + n.x
		var nz: int = z + n.y
		var j: int = nz * g.width + nx if nx >= 0 and nz >= 0 and nx < g.width and nz < g.depth else -1
		var ca: float = fa
		var cb: float = fb
		var roof: bool = false
		var open_above: bool = false                      # sky next to sky: nothing in between, whatever height the two rooms claim
		if j >= 0 and (pillars.has(j) or (machines.get(room, {}) as Dictionary).has(j)):
			wall_at[Vector2i(s, d)] = true
			continue
		if j >= 0:
			for t: int in range(g.cell_first[j], g.cell_first[j] + g.cell_count[j]):
				var na: float = floor_y(t, ends[0].x - n.x, ends[0].y - n.y)
				var nb: float = floor_y(t, ends[1].x - n.x, ends[1].y - n.y)
				var nt: float = top_of(t)
				if nt <= minf(ca, cb) + 0.01 or minf(na, nb) >= top - 0.01:
					continue
				if maxf(na - ca, nb - cb) > 0.01 and not (bare(t) and ca > fa): # no edge of a slab that is not drawn
					_piece(row, ca, cb, maxf(na, ca), maxf(nb, cb), top, fa, fb)
				ca = maxf(nt, ca)
				cb = maxf(nt, cb)
				open_above = is_sky(s) and is_sky(t)
				roof = storeys and is_sky(s) and not is_sky(t) and not is_door(t)
		if minf(ca, cb) < top - 0.01 and not open_above:
			row["roof"] = roof
			_piece(row, ca, cb, top, top, top, fa, fb)
			row.erase("roof")
		for p: Array in edge_prims.get(edge_key(x, z, d), []):
			if p[2] == MapGrid.K_WALL and p[1] > fa + 0.02 and p[0] < top - 0.02:
				var thin: Dictionary = row.duplicate()
				thin["thin"] = true
				thin["pos"] += row["n"] * MapGrid.WALL_HALF
				_piece(thin, maxf(p[0], fa), maxf(p[0], fb), minf(p[1], top), minf(p[1], top), top, fa, fb)

static func _ends(d: int) -> Array[Vector2]:
	match d:
		0: return [Vector2(1, 0), Vector2(1, 1)]
		1: return [Vector2(0, 1), Vector2(0, 0)]
		2: return [Vector2(1, 1), Vector2(0, 1)]
	return [Vector2(0, 0), Vector2(1, 0)]

func _piece(row: Dictionary, a0: float, b0: float, a1: float, b1: float, top: float, fa: float, fb: float) -> void:
	var w: Dictionary = row.duplicate()
	w["y"] = [a0, b0, a1, b1]
	w["lo"] = minf(a0, b0)
	w["hi"] = maxf(a1, b1)
	if w.get("roof", false):                                    # an indoor room below that sticks out into the open: a parapet, not a tower
		w["y"] = [a0, b0, minf(a1, a0 + 0.9), minf(b1, b0 + 0.9)]
		w["hi"] = minf(w["hi"], w["lo"] + 0.9)
	if w["sea"] and w["window"] != "":                          # a hut on the quay, no taller than it needs to be
		var low: float = w["floor"] + 3.05
		w["y"] = [a0, b0, minf(a1, low), minf(b1, low)]
		w["hi"] = minf(w["hi"], low)
		w["top"] = w["hi"]
		top = w["hi"]
	var at_floor: bool = absf(a0 - fa) < 0.02 and absf(b0 - fb) < 0.02
	w["kind"] = HEADER if not at_floor else (FULL if w["hi"] > top - 0.05 else RISER)
	walls.append(w)
	if at_floor and w["hi"] - w["lo"] > 0.7:
		wall_at[Vector2i(w["span"], w["dir"])] = true

# ---- faces

func _color(entry: Array, seed_a: int, amount: float = 0.05) -> Color:
	var c := Color(str(entry[1]))
	var k: float = 1.0 + (hash01(seed_a, 5) - 0.5) * 2.0 * amount
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0))

## Boards run along the longer side of a room.
func turned(s: int) -> bool:
	var r: Dictionary = g.rooms[g.room_ids[g.span_room[s]]]
	var part: Dictionary = MapCompiler.rect((r["rects"] as Array)[0]) if r.has("rects") else r
	return int(part["z1"]) - int(part["z0"]) > int(part["x1"]) - int(part["x0"])

## Rooms with "no_floor" in rooms.json: something else is drawn there, a springboard for one.
func bare(s: int) -> bool:
	return theme_of(g.room_ids[g.span_room[s]]).get("no_floor", false)

func _floor(s: int) -> void:
	if bare(s):
		return
	var i: int = g.span_cell[s]
	var x: float = (i % g.width) * 2.0
	var z: float = (i / g.width) * 2.0
	var th: Dictionary = theme_of(g.room_ids[g.span_room[s]])
	var entry: Array = th["floor"]
	var layer: int = WorldMats.layer(entry[0])
	var color: Color = _color(entry, i, 0.07)
	var turn: bool = turned(s)
	if g.span_dir[s] and absf(g.span_rise[s]) > 0.3:
		_steps(s, x, z, th, color, layer)
		return
	var shade: Array[float] = []
	for k: int in 9:
		var u: int = k % 3
		var v: int = k / 3
		var near: bool = (u == 0 and wall_at.has(Vector2i(s, 1))) or (u == 2 and wall_at.has(Vector2i(s, 0))) or (v == 0 and wall_at.has(Vector2i(s, 3))) or (v == 2 and wall_at.has(Vector2i(s, 2)))
		if u != 1 and v != 1 and not near:
			var j: int = i + (u - 1) + (v - 1) * g.width
			near = j < 0 or j >= g.cell_count.size() or g.cell_count[j] == 0
		shade.append(0.5 if near else 1.0)
	if under_prop.has(s):
		shade.fill(0.45)
	var nrm := Vector3.UP
	for v: int in 2:
		for u: int in 2:
			var p: Array[Vector3] = []
			var uv: Array[Vector2] = []
			var sh: Array[float] = []
			for c: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0)]:
				var cu: int = u + c.x
				var cv: int = v + c.y
				var q := Vector3(x + cu, floor_y(s, cu * 0.5, cv * 0.5), z + cv)
				p.append(q)
				uv.append(Vector2(q.z, q.x) if turn else Vector2(q.x, q.z))
				sh.append(shade[cv * 3 + cu])
			nrm = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
			bin.quad(p, nrm, color, layer, sh, uv)

func _steps(s: int, x: float, z: float, th: Dictionary, color: Color, layer: int) -> void:
	var rise: float = g.span_rise[s]
	var n: int = maxi(2, roundi(absf(rise) / 0.2))
	var yaw: float = [0.0, -PI * 0.5, PI * 0.5, PI, 0.0][g.span_dir[s]]      # the open side of a step looks to +z of the module = down the stairs
	var b := Basis(Vector3.UP, yaw)
	var mid := Vector3(x + 1.0, 0, z + 1.0)
	var dep: float = 2.0 / n
	for k: int in n:
		var y: float = base[s] + rise * (k + 0.5) / n + 0.05
		var at: Vector3 = mid + b * Vector3(0, 0, 1.0 - (k + 0.5) * dep)
		at.y = y
		bin.put(th["kit"], "step", at, yaw, Vector3(1, 1, dep * 1.06))
		var h: float = rise / n + 0.06
		var f: Vector3 = b * Vector3(0, 0, dep * 0.5 - 0.02)
		var r: Vector3 = b * Vector3(1, 0, 0)
		var p: Array[Vector3] = [at + f - r - Vector3(0, h, 0), at + f + r - Vector3(0, h, 0), at + f + r, at + f - r]
		bin.quad(p, b * Vector3.BACK, color * 0.85, layer, [0.45, 0.45, 0.9, 0.9], [Vector2(0, k), Vector2(2, k), Vector2(2, k - h), Vector2(0, k - h)])
		# The treads have no outer cheeks. Fill the exposed sawtooth above the ramp wall.
		var down := Vector3.UP * (h + 0.14)
		for sign_: int in [-1, 1]:
			bin.panel(at + r * (0.997 * sign_) - down * 0.51, b.z * dep * sign_, down, color * 0.82, layer)
		bin.panel(at - down, r * 2, b.z * dep, color * 0.75, layer)
		bin.panel(at - f - down * 0.5 - b.z * 0.02, -r * 2, down * -1.0, color * 0.75, layer)

func _ceiling(s: int) -> void:
	if is_sky(s) or s + 1 < g.node_count() and g.span_cell[s + 1] == g.span_cell[s] and bare(s + 1):
		return
	var i: int = g.span_cell[s]
	var x: float = (i % g.width) * 2.0
	var z: float = (i / g.width) * 2.0
	var y: float = top_of(s)
	var th: Dictionary = theme_of(g.room_ids[g.span_room[s]])
	var sh: Array[float] = []
	var p: Array[Vector3] = [Vector3(x, y, z), Vector3(x + 2, y, z), Vector3(x + 2, y, z + 2), Vector3(x, y, z + 2)]
	for c: Vector2i in [Vector2i(1, 3), Vector2i(0, 3), Vector2i(0, 2), Vector2i(1, 2)]:
		sh.append(0.5 if wall_at.has(Vector2i(s, c.x)) or wall_at.has(Vector2i(s, c.y)) else 0.92)
	var uv: Array[Vector2] = []
	for q: Vector3 in p:
		uv.append(Vector2(q.z, q.x) if not turned(s) else Vector2(q.x, q.z))
	bin.quad(p, Vector3.DOWN, _color(th["ceil"], i, 0.06), WorldMats.layer(th["ceil"][0]), sh, uv)

func _wall(w: Dictionary) -> void:
	if w["sea"] and w["window"] == "" and w["kind"] != RISER:
		return
	var th: Dictionary = theme_of(w["room"])
	var entry: Array = th["wall"]
	var layer: int = WorldMats.layer(entry[0])
	var y: Array = w["y"]
	var n: Vector3 = w["n"]
	var side := Vector3(-n.z, 0, n.x) * -1.0                    # to the right as seen from inside the room
	var foot := Vector3(w["pos"].x, 0, w["pos"].z)
	var color: Color = _color(entry, int(w["cell"]) * 4 + int(w["dir"]), 0.035)
	if w["window"] != "":
		var wy: float = g.windows[w["window"]]["y"]
		if float(w["hi"]) > wy + 2.48:
			_strip(foot, side, n, [wy + 2.48, wy + 2.48, y[2], y[3]], color, layer, w, 0.62, 0.62)
		if float(w["lo"]) < wy - 0.01:
			_strip(foot, side, n, [y[0], y[1], wy, wy], color, layer, w, 0.6, 0.8)
		return
	_strip(foot, side, n, y, color, layer, w, 0.42, 0.55 if w["kind"] != RISER else 0.95)
	if w.thin and w.kind == HEADER:
		# A lintel is two wall faces. Give each its half of the soffit and reveals.
		var middle := foot - n * (MapGrid.WALL_HALF * 0.5)
		bin.panel(middle + Vector3.UP * w.lo, side * 2, n * MapGrid.WALL_HALF, color, layer)
		for hand: int in [-1, 1]:
			bin.panel(middle + side * hand + Vector3.UP * ((w.lo + w.hi) * 0.5), -n * hand * MapGrid.WALL_HALF, Vector3.UP * (w.hi - w.lo), color, layer)
	if w["thin"] and float(w["hi"]) < float(w["top"]) - 0.02:   # top of a free standing wall
		var a: Vector3 = foot - side + Vector3(0, w["hi"], 0)
		var b: Vector3 = foot + side + Vector3(0, w["hi"], 0)
		bin.quad([a, b, b - n * 0.15, a - n * 0.15], Vector3.UP, color, layer, [1.0, 1.0, 1.0, 1.0], [Vector2(0, 0), Vector2(2, 0), Vector2(2, 0.15), Vector2(0, 0.15)])

## One wall field as horizontal bands: dark at the floor, clean at eye height, dark again under the ceiling.
func _strip(foot: Vector3, side: Vector3, n: Vector3, y: Array, color: Color, layer: int, w: Dictionary, low: float, high: float) -> void:
	var s: int = w["span"]
	var d: int = w["dir"]
	var left: int = [3, 2, 0, 1][d]
	var right: int = [2, 3, 1, 0][d]
	var ka: float = 0.72 if wall_at.has(Vector2i(s, left)) else 1.0
	var kb: float = 0.72 if wall_at.has(Vector2i(s, right)) else 1.0
	var h: float = maxf(float(y[2]) - float(y[0]), float(y[3]) - float(y[1]))
	var cuts: Array[float] = [0.0, 1.0]
	var tones: Array[float] = [low, high]
	if h > 1.5:
		cuts = [0.0, minf(0.4 / h, 0.25), minf(1.3 / h, 0.5), 1.0 - minf(0.7 / h, 0.3), 1.0]
		tones = [low, 0.74, 1.0, 0.98, high]
	for k: int in cuts.size() - 1:
		var p: Array[Vector3] = []
		var uv: Array[Vector2] = []
		var sh: Array[float] = []
		for c: Array in [[-1.0, k], [1.0, k], [1.0, k + 1], [-1.0, k + 1]]:
			var lo: float = y[0] if c[0] < 0.0 else y[1]
			var hi: float = y[2] if c[0] < 0.0 else y[3]
			var q: Vector3 = foot + side * c[0] + Vector3(0, lerpf(lo, hi, cuts[c[1]]), 0)
			p.append(q)
			uv.append(Vector2(q.dot(side), -q.y))
			sh.append(tones[c[1]] * (ka if c[0] < 0.0 else kb))
		bin.quad(p, n, color, layer, sh, uv)

## Corner posts of thin walls, so two sheets of wall never leave a gap.
func _posts() -> void:
	for p: int in g.prim_type.size():
		var o: int = p * 8
		var f: PackedFloat32Array = g.prim_f
		if g.prim_type[p] != MapGrid.P_BOX or g.prim_kind[p] != MapGrid.K_WALL or g.prim_flags[p] & MapGrid.PF_FREE or maxf(f[o + 2] - f[o], f[o + 3] - f[o + 1]) > 0.5:
			continue
		var c := Vector3((f[o] + f[o + 2]) * 0.5, 0, (f[o + 1] + f[o + 3]) * 0.5)
		var top: float = minf(f[o + 7], f[o + 6] + 14.0)
		for d: Vector2i in DIRS:
			var n := Vector3(d.x, 0, d.y)
			# At a stair corner one post can face two floors. Each piece must follow its own room.
			var lo: float = f[o + 6]
			var first := g.node_at(c + n * 0.6 + Vector3.UP * lo)
			if first < 0:
				continue
			var cell := g.span_cell[first]
			var end := g.cell_first[cell] + g.cell_count[cell]
			for s: int in range(first, end):
				var hi := minf(top, g.span_ceil[s]) if s + 1 < end else top
				if hi <= lo:
					continue
				bin.room = g.span_room[s]
				var th: Dictionary = theme_of(g.node_room(s))
				var side := Vector3(n.z, 0, -n.x) * 0.15
				var q: Vector3 = c + n * 0.151
				bin.quad([q - side + Vector3.UP * lo, q + side + Vector3.UP * lo, q + side + Vector3.UP * hi, q - side + Vector3.UP * hi], n, _color(th["wall"], p), WorldMats.layer(th["wall"][0]), [0.5, 0.5, 0.9, 0.9], [Vector2(0, -lo), Vector2(0.3, -lo), Vector2(0.3, -hi), Vector2(0, -hi)])
				lo = hi
