class_name FireRules
extends RefCounted
## Fire Wall, the maths both sides share: where the stream from the hand lands (any surface, with its normal), how the burning end follows
## the aim, and which doorway a burning frame belongs to. Pure; `grid` is only asked. Used by sim/abilities_fire.gd and client/abilities/firewall.gd.

const PIECE := 0.3               # metres between two looks along the way
const JUMP := 0.95               # further apart than this it is another place: the line starts again there
const TURNS := 48                # looks in one step, at most
const DOOR_WIDE := 4.7           # an opening wider than this is no doorway
const FRAME := 0.85              # so far from the opening a wall still counts as its frame
const DOOR_TOP := 3.0            # the wall over a door that is as deep as a cell: bullets do not know it (WorldShell.DOOR_TOP), fire sticks to it

## Where fire along this look ends: {ok, pos, n (normal), id (closed door it sticks to), far}. What reaches nothing falls to the floor below its end.
static func land(grid: MapGrid, o: Vector3, d: Vector3, reach: float) -> Dictionary:
	if not o.is_finite() or not d.is_finite() or d.length_squared() < 0.5:
		return {"ok": false, "pos": o, "n": Vector3.UP, "id": ""}
	d = d.normalized()
	var hit: Dictionary = grid.ray_hit(o, d, reach)
	hit = _lintel(grid, o, d, float(hit.get("dist", reach)), hit)
	if hit.is_empty():
		var end: Vector3 = o + d * (reach - 0.05)
		if d.y > 0.35 or grid.node_at(end) < 0:
			return {"ok": false, "pos": end, "n": Vector3.UP, "id": ""}
		hit = grid.ray_hit(end, Vector3.DOWN, 9.0)
		if hit.is_empty():
			return {"ok": false, "pos": end, "n": Vector3.UP, "id": ""}
	var n: Vector3 = hit["normal"]
	return {"ok": true, "pos": hit["pos"], "n": n.normalized() if n.length_squared() > 0.1 else -d, "id": str(hit["id"]) if hit["kind"] == "door" else ""}

static func _lintel(grid: MapGrid, o: Vector3, d: Vector3, far: float, hit: Dictionary) -> Dictionary:
	for id: String in grid.doors:
		var row: Dictionary = grid.doors[id]
		var p: Vector3 = row["pos"]
		var s: Vector3 = row["size"]
		if row.get("thin", false) or absf(p.x - o.x) > far + 4.0 or absf(p.z - o.z) > far + 4.0:
			continue
		var y: float = p.y + DOOR_TOP
		if o.y + d.y * far < y and o.y < y:
			continue
		var a := Vector3(p.x - s.x * 0.5, y, p.z - s.z * 0.5)
		var b := Vector3(p.x + s.x * 0.5, y + 30.0, p.z + s.z * 0.5)
		var near: float = 0.0
		var out: float = far
		var n := Vector3.ZERO
		for i: int in 3:
			if absf(d[i]) < 0.00001:
				if o[i] < a[i] or o[i] > b[i]:
					out = -1.0
				continue
			var t0: float = (a[i] - o[i]) / d[i]
			var t1: float = (b[i] - o[i]) / d[i]
			if minf(t0, t1) > near:
				near = minf(t0, t1)
				n = Vector3.ZERO
				n[i] = -signf(d[i])
			out = minf(out, maxf(t0, t1))
		if n != Vector3.ZERO and near < out:
			far = near
			hit = {"dist": near, "pos": o + d * near, "normal": n, "kind": "wall", "id": ""}
	return hit

static func flat(n: Vector3) -> bool:
	return n.y > 0.7

## The burning end while the button is held. It runs after the aim at `speed`, over whatever is there.
class Stroke:
	var grid: MapGrid
	var reach: float
	var o: Vector3
	var d: Vector3
	var pos: Vector3
	var n: Vector3
	var id: String = ""
	var on: bool = false         # it touches something
	var fresh: bool = true       # the next spot starts a new line

	func _init(g: MapGrid, o_: Vector3, d_: Vector3, reach_: float) -> void:
		grid = g
		o = o_
		d = d_.normalized()
		reach = reach_
		_put(FireRules.land(grid, o, d, reach))

	func _put(q: Dictionary) -> void:
		on = q["ok"]
		if on:
			pos = q["pos"]
			n = q["n"]
			id = q["id"]

	## Follows the aim, at most `way` metres. Returns the spots it burnt in between, in order: [pos, n, metres, new line, door id].
	func run(o_: Vector3, d_: Vector3, way: float) -> Array:
		var out: Array = []
		var from_o: Vector3 = o
		var from_d: Vector3 = d
		var to_d: Vector3 = d_.normalized()
		var turn: float = from_d.angle_to(to_d)
		var steps: int = clampi(ceili(maxf(turn / 0.03, from_o.distance_to(o_) / 0.15)), 1, TURNS)
		for i: int in range(1, steps + 1):
			var k: float = float(i) / steps
			var o2: Vector3 = from_o.lerp(o_, k)
			var d2: Vector3 = from_d.slerp(to_d, k) if turn > 0.0005 and turn < 3.0 else to_d
			var q: Dictionary = FireRules.land(grid, o2, d2, reach)
			if not q["ok"]:
				on = false
				fresh = true
				o = o2
				d = d2
				continue
			var was: Vector3 = pos
			var l: float = was.distance_to(q["pos"]) if on else INF
			var gap: bool = l > JUMP + PIECE * 1.5 and not _joined(was, q["pos"])
			if not gap and l > way:
				# as far as it gets this time: look between the two aims for the spot
				var lo: float = float(i - 1) / steps
				k = lerpf(lo, k, way / l)
				o2 = from_o.lerp(o_, k)
				d2 = from_d.slerp(to_d, k) if turn > 0.0005 and turn < 3.0 else to_d
				q = FireRules.land(grid, o2, d2, reach)
				if not q["ok"]:
					return out
				l = was.distance_to(q["pos"])
				if l > JUMP + PIECE * 1.5 and not _joined(was, q["pos"]):
					return out
				way = 0.0
			elif not gap:
				way -= l
			o = o2
			d = d2
			_put(q)
			if gap or fresh:
				out.append([pos, n, 0.0, true, id])
				fresh = false
			elif l > 0.001:
				out.append([pos, n, l, false, id])
			if way <= 0.001:
				break
		return out

	## Far apart but the same surface (the aim runs flat over a long floor): still one line.
	func _joined(a: Vector3, b: Vector3) -> bool:
		if absf(b.y - a.y) > 0.5 or not FireRules.flat(n):
			return false
		var l: float = a.distance_to(b)
		return l < 14.0 and grid.ray(a + Vector3.UP * 0.45, (b - a) / l, l) >= l - 0.1

# ---- doorways ----
static func _open(grid: MapGrid, p: Vector3) -> bool:
	return grid.node_at(p) >= 0 and grid.floor_at(p) < p.y and (grid.is_sky(p) or p.y < grid.ceil_at(p)) and not _inside(grid, p)

## Is this point inside something solid that stands in a cell (a thin wall)? A ray that starts in it stops at once.
static func _inside(grid: MapGrid, p: Vector3) -> bool:
	return grid.ray(p, Vector3.RIGHT, 0.02) < 0.001 or grid.ray(p, Vector3.FORWARD, 0.02) < 0.001

## The doorway whose frame this spot of a wall is part of: [one foot of it, other foot], [] = no doorway. n = normal of the wall.
static func doorway(grid: MapGrid, p: Vector3, n: Vector3) -> Array:
	if n.y > 0.7:
		return []
	var g: float = grid.floor_at(p + n * 0.3 - Vector3.UP * 0.05, 0.0)
	if p.y - g > 4.4:
		return []
	for id: String in grid.doors: # the map says where its doors are
		var row: Dictionary = grid.doors[id]
		var f: Vector3 = row["dir"]
		var to: Vector3 = p - (row["pos"] as Vector3)
		if absf(to.y) > 5.0 or absf(to.x) + absf(to.z) > 9.0:
			continue
		var t := Vector3(-f.z, 0.0, f.x)
		var s: Vector3 = row["size"]
		var half: float = absf(s.dot(t)) * 0.5
		var deep: float = absf(s.dot(f)) * 0.5
		var v: float = to.dot(f)
		if absf(to.dot(t)) > half + FRAME or absf(v) > deep + 0.4:
			continue
		var at: Vector3 = (row["pos"] as Vector3) + f * clampf(v, -deep, deep)
		at.y = grid.floor_at(at + Vector3.UP * 0.4)
		return [at + t * half, at - t * half]
	if n.y < -0.7: # the underside of a lintel: a way to either side of it
		for t: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var out: Array = _span(grid, Vector3(p.x, g + 1.0, p.z), t)
			if not out.is_empty():
				return out
		return []
	var f := Vector3(n.x, 0.0, n.z).normalized()
	var t := Vector3(-f.z, 0.0, f.x)
	# on the inner side of the frame: the other jamb is right across, and the passage is short
	var here := Vector3(p.x, g + 1.0, p.z) + f * 0.06
	var out: Array = _span(grid, here, f, true)
	if not out.is_empty():
		return out
	# on the wall round it: the opening begins a little further along, or right below
	for s: float in [0.0, 0.3, -0.3, 0.6, -0.6, FRAME, -FRAME]:
		for deep: float in [0.15, 1.0]: # a thin wall, or one as thick as a cell
			var at: Vector3 = Vector3(p.x, g + 1.0, p.z) - f * deep + t * s
			if _open(grid, at):
				out = _span(grid, at, t)
				if not out.is_empty():
					return out
	return []

## From a point in an opening to both sides of it along `t`: is it narrow, and is it wide open before and behind it?
static func _span(grid: MapGrid, at: Vector3, t: Vector3, one: bool = false) -> Array:
	var a: float = grid.ray(at, t, DOOR_WIDE)
	var b: float = 0.0 if one else grid.ray(at, -t, DOOR_WIDE)
	if a + b >= DOOR_WIDE or a + b < 0.7:
		return []
	var mid: Vector3 = at + t * (a - b) * 0.5
	var f := Vector3(-t.z, 0.0, t.x)
	# both sides must get wider within a few steps, else it is a corridor
	for side: float in [-1.0, 1.0]:
		var wider: bool = false
		for far: float in [0.7, 1.4, 2.2, 3.0]:
			if grid.ray(mid, f * side, far) < far - 0.01:
				break
			var q: Vector3 = mid + f * side * far
			var w: float = grid.ray(q, t, 9.0) + grid.ray(q, -t, 9.0)
			if w > a + b + 0.9:
				wider = true
				break
		if not wider:
			return []
	var foot: float = grid.floor_at(mid)
	return [Vector3(at.x + t.x * a, foot, at.z + t.z * a), Vector3(at.x - t.x * b, foot, at.z - t.z * b)]
