class_name MapCells
extends RefCounted
## The data of a MapGrid and the questions about one point: which span, room, floor, ceiling, water. Use it through MapGrid.

const CELL := 2.0
const STEP := 0.6
const WALL_HALF := 0.15          # thin walls are 0.3 m thick
enum { FLAT, RAMP, SOLID, MULTI }                  # cell_mode: the first three have fast paths
enum { SPAN_SKY = 1, SPAN_WATER = 2, SPAN_STAIRS = 4, SPAN_PROP = 8 }
enum { P_BOX, P_CYL, P_OBB }
enum { PF_BODY = 1, PF_SHOT = 2, PF_FREE = 4 }     # FREE: a collider the map author placed, not a wall
enum { K_WALL, K_FLOOR, K_CEIL, K_DOOR, K_RAIL, K_WINDOW, K_PROP }

var map: Dictionary = {}
var width: int
var depth: int
var doors: Dictionary = {}       # id -> row
var windows: Dictionary = {}
var items: Dictionary = {}       # interactables: id -> {id, kind, pos, facing, ...}
var open: Dictionary = {}        # door and blocker ids that are open. Change it with set_open only
var spawns: Dictionary = {}
var quest: Dictionary = {}
var links: Array[Dictionary] = []
var carousel: Carousel
var slides: Array[SlidePath] = []    # water slides
var props: Array[Dictionary] = []     # one-cell blocks that raise the floor: {kind, h, base, pos (floor under it)}
var blockers: Dictionary = {}    # closed by the layout: id -> {id, look, pos, size, dir}. set_open(id) clears one
var decor: Array[Dictionary] = []     # looks only, {kind, pos, yaw, ...}
var lights: Array[Dictionary] = []    # {pos, color, energy, range, room}
var surfaces: Array[Dictionary] = []  # patches that lie there from the start: {kind, pos, r}
var rooms: Dictionary = {}       # id -> row of the map
var waters: Array[Dictionary] = []
var flags: Dictionary = {}       # from the layout: fog, low_gravity, price_mul ...
var spawn_node: int = -1
var paid: PaidArea = null         # made when somebody first asks, see PaidArea.of

# per cell
var cell_mode: PackedByteArray
var cell_h: PackedFloat32Array   # floor of the only span
var cell_rise: PackedFloat32Array
var cell_dir: PackedByteArray    # ramp: 1 rises to +x, 2 to -x, 3 to +z, 4 to -z
var cell_lid: PackedFloat32Array # ceiling as bodies feel it (INF: sky, or a map with loose ceilings)
var cell_lim: PackedFloat32Array # ceiling as bullets feel it (INF: sky)
var cell_top: PackedFloat32Array # room floor + room ceiling, also under open sky
var cell_room: PackedInt32Array  # index in room_ids, -1 none
var cell_first: PackedInt32Array # first span
var cell_count: PackedByteArray
var cell_holes: Dictionary = {}  # cell -> Array[AABB]: the hole behind window boards
# per span (= nav node)
var span_cell: PackedInt32Array
var span_floor: PackedFloat32Array
var span_ceil: PackedFloat32Array
var span_rise: PackedFloat32Array
var span_dir: PackedByteArray
var span_room: PackedInt32Array
var span_flags: PackedByteArray
var span_block: PackedInt32Array # door or blocker index, -1 none
var span_shut: PackedByteArray
# prims: 8 floats each. BOX x0 z0 x1 z1 - - y0 y1, CYL x z r - - - y0 y1, OBB x z hx hz cos sin y0 y1
var prim_f: PackedFloat32Array
var prim_type: PackedByteArray
var prim_flags: PackedByteArray
var prim_kind: PackedByteArray
var prim_block: PackedInt32Array
var prim_on: PackedByteArray
var cell_prim: PackedInt32Array  # width*depth+1 offsets into prim_ix
var prim_ix: PackedInt32Array
# neighbours that are not simply open: node pair a * node_count + b -> [K_*, block index]
var pair_edge: Dictionary = {}
var room_ids: Array[String] = []
var block_ids: Array[String] = []
var block_ix: Dictionary = {}
var _block_spans: Array[PackedInt32Array] = []
var _block_prims: Array[PackedInt32Array] = []
var _spare_prims: Array[int] = []

# ---- doors and blockers

func set_open(id: String, on: bool = true) -> void:
	if on:
		open[id] = true
	else:
		open.erase(id)
	if not block_ix.has(id):
		return
	var b: int = block_ix[id]
	for s: int in _block_spans[b]:
		span_shut[s] = 0 if on else 1
		_set_mode(span_cell[s])
	for p: int in _block_prims[b]:
		prim_on[p] = 0 if on else 1

## Claw machines are solid only where one stands. state = Sim.G; the sim and every client call this when `box` or `sale` changes.
## Ids of the spots that became solid just now.
func show_boxes(state: Dictionary) -> Array[String]:
	var fresh: Array[String] = []
	for it: Dictionary in items.values():
		var id: String = "body:" + str(it["id"])
		if not block_ix.has(id):
			continue
		var solid: bool = str((state.get("box", {}) as Dictionary).get("at", "")) == str(it["id"]) or (state.get("sale", {}) as Dictionary).has(it["id"])
		if solid == open.has(id):
			set_open(id, not solid)
			if solid:
				fresh.append(str(it["id"]))
	return fresh

func is_open(id: String) -> bool:
	return open.has(id)

func door(id: String) -> Dictionary:
	return doors.get(id, {})

## The source order a/b does not say which side of the plane faces the player.
## Read the opposite floor, including on a stair landing or under another room.
func door_destination(d: Dictionary, viewer: Vector3) -> String:
	var center: Vector3 = d.pos
	var normal: Vector3 = d.dir
	var size: Vector3 = d.size
	var sign_from := 1.0 if normal.dot(viewer - center) >= 0.0 else -1.0
	var far := center - normal * sign_from * (absf(size.dot(normal)) * 0.5 + 0.6)
	var room := room_at(far + Vector3.UP * 0.3)
	return str(rooms.get(room, {}).get("name", d.get("label", "")))

func item(id: String) -> Dictionary:
	return items.get(id, {})

func items_of(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in items.values():
		if it["kind"] == kind:
			out.append(it)
	return out

func _set_mode(i: int) -> void:
	var n: int = cell_count[i]
	if n == 0:
		cell_mode[i] = SOLID
	elif n > 1 or cell_prim[i + 1] > cell_prim[i]:
		cell_mode[i] = MULTI
	else:
		var s: int = cell_first[i]
		cell_mode[i] = SOLID if span_shut[s] else (RAMP if span_dir[s] else FLAT)

# ---- solid things that come and go (walls of ice)

## A turned box: x z hx hz cos sin y0 y1. Solid for bodies and bullets once link_prims() put it into its cells. Slots of old ones are used again.
func add_prim(box: PackedFloat32Array) -> int:
	var p: int = _spare_prims.pop_back() if not _spare_prims.is_empty() else -1
	if p < 0:
		p = prim_type.size()
		prim_f.resize((p + 1) * 8)
		prim_type.resize(p + 1)
		prim_flags.resize(p + 1)
		prim_kind.resize(p + 1)
		prim_on.resize(p + 1)
		prim_block.resize(p + 1)
	for k: int in 8:
		prim_f[p * 8 + k] = box[k]
	prim_type[p] = P_OBB
	prim_flags[p] = PF_BODY | PF_SHOT
	prim_kind[p] = K_PROP
	prim_block[p] = -1
	prim_on[p] = 1
	return p

## where: cell -> prims to add to it.
func link_prims(where: Dictionary) -> void:
	_relink(where, {})
	for i: int in where:
		_set_mode(i)

## Takes them out of the world again.
func free_prims(list: PackedInt32Array) -> void:
	if list.is_empty():
		return
	var gone: Dictionary = {}
	for p: int in list:
		gone[p] = true
		prim_on[p] = 0
		_spare_prims.append(p)
	for i: int in _relink({}, gone):
		_set_mode(i)

## New lists of prims per cell. Returns the cells that lost one.
func _relink(more: Dictionary, gone: Dictionary) -> Array[int]:
	var cells: Array[int] = []
	var ix: PackedInt32Array = []
	var last: int = 0
	var shift: int = 0
	var n: int = cell_prim.size() - 1
	for i: int in n:
		var a: int = last
		var b: int = cell_prim[i + 1]
		last = b
		if b > a:
			if gone.is_empty():
				ix.append_array(prim_ix.slice(a, b))
			else:
				for k: int in range(a, b):
					if gone.has(prim_ix[k]):
						shift -= 1
						if cells.is_empty() or cells[-1] != i:
							cells.append(i)
					else:
						ix.append(prim_ix[k])
		if more.has(i):
			for p: int in more[i]:
				ix.append(p)
				shift += 1
		cell_prim[i + 1] = b + shift
	prim_ix = ix
	return cells

# ---- nodes

func node_count() -> int:
	return span_cell.size()

## The span whose floor is at or below the feet (one step allowed). -1 inside solid cells and closed doors.
func node_at(pos: Vector3) -> int:
	var cx: int = floori(pos.x * 0.5)
	var cz: int = floori(pos.z * 0.5)
	if cx < 0 or cz < 0 or cx >= width or cz >= depth:
		return -1
	var i: int = cz * width + cx
	var m: int = cell_mode[i]
	if m == SOLID:
		return -1
	if m != MULTI:
		return cell_first[i]
	var s: int = _span_under(i, pos.x, pos.z, pos.y + STEP)
	return -1 if span_shut[s] else s

func node_center(node: int) -> Vector3:
	if node < 0:
		return Vector3.ZERO
	var i: int = span_cell[node]
	var x: int = i % width
	return Vector3(x * CELL + 1.0, span_floor[node] + span_rise[node] * 0.5, (i / width) * CELL + 1.0)

## Floor height of one span at x,z (clamped into its cell).
func node_floor(node: int, x: float, z: float) -> float:
	var d: int = span_dir[node]
	if d == 0:
		return span_floor[node]
	var i: int = span_cell[node]
	return span_floor[node] + span_rise[node] * _along(d, x * 0.5 - i % width, z * 0.5 - i / width)

static func _along(d: int, u: float, v: float) -> float:
	var k: float = u if d == 1 else (1.0 - u if d == 2 else (v if d == 3 else 1.0 - v))
	return clampf(k, 0.0, 1.0)

## Highest span of a cell with its floor at or below `top`, else the lowest one.
func _span_under(i: int, x: float, z: float, top: float) -> int:
	var first: int = cell_first[i]
	for s: int in range(first + cell_count[i] - 1, first, -1):
		if (span_floor[s] if span_dir[s] == 0 else node_floor(s, x, z)) <= top:
			return s
	return first

func room_at(pos: Vector3) -> String:
	var cx: int = floori(pos.x * 0.5)
	var cz: int = floori(pos.z * 0.5)
	if cx < 0 or cz < 0 or cx >= width or cz >= depth:
		return ""
	var i: int = cz * width + cx
	var r: int = cell_room[i]
	if cell_count[i] > 1:
		r = span_room[_span_under(i, pos.x, pos.z, pos.y + STEP)]
	return room_ids[r] if r >= 0 else ""

func node_room(node: int) -> String:
	return room_ids[span_room[node]] if node >= 0 and span_room[node] >= 0 else ""

## Floor under a point. Cells with one span answer the same at any height, like the browser game.
func floor_at(pos: Vector3, step: float = 0.6) -> float:
	if carousel and carousel.over(pos):
		return carousel.center.y
	var cx: int = floori(pos.x * 0.5)
	var cz: int = floori(pos.z * 0.5)
	if cx < 0 or cz < 0 or cx >= width or cz >= depth:
		return 0.0
	var i: int = cz * width + cx
	if cell_count[i] > 1:
		return node_floor(_span_under(i, pos.x, pos.z, pos.y + step), pos.x, pos.z)
	var d: int = cell_dir[i]
	if d == 0:
		return cell_h[i]
	return cell_h[i] + cell_rise[i] * _along(d, pos.x * 0.5 - cx, pos.z * 0.5 - cz)

## Ceiling over a point, also a number under open sky (see is_sky).
func ceil_at(pos: Vector3) -> float:
	var cx: int = floori(pos.x * 0.5)
	var cz: int = floori(pos.z * 0.5)
	if cx < 0 or cz < 0 or cx >= width or cz >= depth:
		return 5.0
	var i: int = cz * width + cx
	if cell_count[i] > 1:
		return minf(span_ceil[_span_under(i, pos.x, pos.z, pos.y + STEP)], 1000.0)
	return cell_top[i]

func _span_flag(pos: Vector3, bit: int) -> bool:
	var cx: int = floori(pos.x * 0.5)
	var cz: int = floori(pos.z * 0.5)
	if cx < 0 or cz < 0 or cx >= width or cz >= depth:
		return false
	var i: int = cz * width + cx
	return cell_count[i] > 0 and span_flags[_span_under(i, pos.x, pos.z, pos.y + STEP)] & bit != 0

func is_sky(pos: Vector3) -> bool:
	return _span_flag(pos, SPAN_SKY)

## Water surface height over this place, -INF when dry. The feet are wet when pos.y is below it.
func water_at(pos: Vector3) -> float:
	if waters.is_empty() or not _span_flag(pos, SPAN_WATER):
		return -INF
	for w: Dictionary in waters:
		if pos.x >= w["x0"] * CELL and pos.x <= (w["x1"] + 1) * CELL and pos.z >= w["z0"] * CELL and pos.z <= (w["z1"] + 1) * CELL and absf(floor_at(pos) - w["level"]) < 3.0:
			return w["level"]
	return -INF

func in_arena(pos: Vector3) -> bool:
	var a: Dictionary = map.get("arena", {})
	return not a.is_empty() and pos.z >= float(a["z0"]) * CELL
