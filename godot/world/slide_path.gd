class_name SlidePath
extends RefCounted
## One water slide of a map (`slides`, docs/MAPS.md): a round tube along a curve made of straight and bent pieces. The mesh, the solid outside, the ride
## and the way of the zombies all read this curve, so they can never disagree. Distances `s` run from the entry (0) to the exit (length).
## `ang` is where somebody is on the round wall: 0 = lowest line, + = up the right hand wall as seen when sliding down.

const DS := 0.25                      # metres between two samples
const WALL := 0.1                     # thickness of the shell, flanges stick out further
const SMOOTH := 6                     # samples to each side: kinks in the slope become curves
const LIP := 1.1                      # the last bit of the exit: open on top, and no body stops there

var id: String
var row: Dictionary
var r: float                          # inside
var length: float
var box: AABB                         # everything, with the shell
var spots: PackedVector3Array = []    # centre line
var dirs: PackedVector3Array = []
var bends: PackedFloat32Array = []    # 1 / radius on the flat, + = to the right
var top_node: int = -1                # where you stand before the entry
var foot_node: int = -1               # in front of the exit
var top_at: Vector3
var foot_at: Vector3
var axes: Array[Dictionary] = []      # {at, y0, y1}: the middles of its corkscrews, for the mast
var jam: String = ""                  # a block of the map: while it is shut nothing gets through

static func read(g: MapGrid) -> Array[SlidePath]:
	var out: Array[SlidePath] = []
	for q: Dictionary in g.map.get("slides", []):
		if not q.get("off", false):
			out.append(SlidePath.new().build(q))
	return out

func build(q: Dictionary) -> SlidePath:
	row = q
	id = str(q["id"])
	r = float(q.get("r", 1.3))
	jam = str(q.get("jam", ""))
	var at := Vector3(q["from"][0], q["from"][1], q["from"][2])
	var head: float = deg_to_rad(float(q["head"]))          # 0 = +x, 90 = +z, 180 = -x, 270 = -z
	var flat: PackedVector2Array = [Vector2(at.x, at.z)]
	var heights: PackedFloat32Array = [at.y]
	bends = [0.0]
	var over: float = 0.0                                   # of the last step, that the piece before could not use
	for p: Dictionary in q["path"]:
		var turn: float = deg_to_rad(float(p.get("turn", 0.0)))
		var len: float = float(p["len"]) if turn == 0.0 else absf(turn) * float(p["r"])
		var bend: float = turn / len
		var slope: float = float(p.get("drop", 0.0)) / len
		var p0 := Vector2(at.x, at.z)
		var side := Vector2(-sin(head), cos(head)) * signf(turn)   # to the middle of the bend
		if absf(turn) > TAU * 0.9:
			var mid: Vector2 = p0 + side * float(p["r"])
			axes.append({"at": mid, "y0": at.y - float(p["drop"]), "y1": at.y})
		var d: float = DS - over
		while d <= len + 0.0001:
			flat.append(_walk(p0, head, bend, d))
			heights.append(at.y - slope * d)
			bends.append(bend)
			d += DS
		over = len - (d - DS)
		var e: Vector2 = _walk(p0, head, bend, len)
		at = Vector3(e.x, at.y - slope * len, e.y)
		head += turn
	_finish(flat, heights)
	return self

static func _walk(p: Vector2, head: float, bend: float, d: float) -> Vector2:
	if absf(bend) < 0.00001:
		return p + Vector2.from_angle(head) * d
	return p + Vector2(sin(head + bend * d) - sin(head), cos(head) - cos(head + bend * d)) / bend

func _finish(flat: PackedVector2Array, heights: PackedFloat32Array) -> void:
	var n: int = flat.size()
	spots.resize(n)
	dirs.resize(n)
	for i: int in n:
		var w: int = mini(SMOOTH, mini(i, n - 1 - i))
		var sum: float = 0.0
		for k: int in range(i - w, i + w + 1):
			sum += heights[k]
		spots[i] = Vector3(flat[i].x, sum / (w * 2 + 1) + r, flat[i].y)
	length = (n - 1) * DS
	box = AABB(spots[0], Vector3.ZERO)
	for i: int in n:
		dirs[i] = (spots[mini(i + 1, n - 1)] - spots[maxi(i - 1, 0)]).normalized()
		box = box.expand(spots[i])
	box = box.grow(r + WALL + 0.2)
	top_at = floor_at(0.0) - flat_dir(0.0) * 0.9
	foot_at = floor_at(length) + flat_dir(length) * 0.75

# ---- the curve
func at(s: float) -> Vector3:
	var k: float = clampf(s, 0.0, length) / DS
	var i: int = mini(int(k), spots.size() - 2)
	return spots[i].lerp(spots[i + 1], k - i)

func dir(s: float) -> Vector3:
	var k: float = clampf(s, 0.0, length) / DS
	var i: int = mini(int(k), dirs.size() - 2)
	return dirs[i].lerp(dirs[i + 1], k - i).normalized()

func bend(s: float) -> float:
	return bends[clampi(roundi(s / DS), 0, bends.size() - 1)]

func flat_dir(s: float) -> Vector3:
	var d: Vector3 = dir(s)
	return Vector3(d.x, 0.0, d.z).normalized()

## From the wall to the middle of the tube: where the head of somebody points who sits there.
func up(s: float, ang: float = 0.0) -> Vector3:
	var d: Vector3 = dir(s)
	var right: Vector3 = d.cross(Vector3.UP).normalized()
	return right.cross(d) * cos(ang) - right * sin(ang)

## A place on the wall inside.
func floor_at(s: float, ang: float = 0.0, lift: float = 0.0) -> Vector3:
	return at(s) - up(s, ang) * (r - lift)

## Looking down the slide: yaw as players have it (forward = -sin, -cos).
func yaw(s: float) -> float:
	var d: Vector3 = dir(s)
	return atan2(-d.x, -d.z)

## The nearest point of the centre line, and how far away it is: (s, metres). Beyond the ends s stays 0 or length.
func nearest(p: Vector3) -> Vector2:
	var best: float = INF
	var k: int = 0
	for i: int in range(0, spots.size(), 8):
		var d: float = spots[i].distance_squared_to(p)
		if d < best:
			best = d
			k = i
	for i: int in range(maxi(k - 7, 0), mini(k + 8, spots.size())):
		var d: float = spots[i].distance_squared_to(p)
		if d < best:
			best = d
			k = i
	var s: float = clampf(k * DS + (p - spots[k]).dot(dirs[k]), 0.0, length)
	return Vector2(s, at(s).distance_to(p))

## Where these feet are inside the tube: s, or -1 when they are not in it.
func inside(p: Vector3, slack: float = 0.12) -> float:
	if not box.has_point(p):
		return -1.0
	var q: Vector2 = nearest(p)
	if q.y > r + slack:
		return -1.0
	var past: float = (p - at(q.x)).dot(dir(q.x))           # in front of an end, not in it
	return q.x if absf(past) < 0.3 else -1.0

## The angle on the wall of a point near the tube at s.
func angle(s: float, p: Vector3) -> float:
	var d: Vector3 = dir(s)
	var right: Vector3 = d.cross(Vector3.UP).normalized()
	var v: Vector3 = p - at(s)
	return atan2(v.dot(right), -v.dot(right.cross(d)))

# ---- questions about all slides of a map
static func of(g: MapGrid, p: Vector3, slack: float = 0.12) -> SlidePath:
	for q: SlidePath in g.slides:
		if q.inside(p, slack) >= 0.0:
			return q
	return null

static func find(g: MapGrid, want: String) -> SlidePath:
	for q: SlidePath in g.slides:
		if q.id == want:
			return q
	return null

func is_jammed(g: MapGrid) -> bool:
	return jam != "" and g.block_ix.has(jam) and not g.is_open(jam)

## Shared by the model and its body. The duck sticks out towards the tower.
func duck_center() -> Vector3:
	return at(0.0) - dir(0.0) * 0.25

## Keep a stranded body on its own side of the jam, clear of the beak and lip.
func outside(g: MapGrid, s: float) -> Vector3:
	var p := top_at - flat_dir(0.0) * (r + 0.8) if s < length * 0.5 else foot_at + flat_dir(length) * 0.5
	p.y = g.floor_at(p)
	return g.free_spot(p, 0.45)

## A Blip from inside stays inside: it goes along the tube, down when you look down it, else up. Empty when the eye is not in a slide.
## Up only when the way to the top is paid for, else a slide would be a free lift.
static func blip(g: MapGrid, eye: Vector3, look: Vector3, reach: float) -> Dictionary:
	for q: SlidePath in g.slides:
		var s: float = q.inside(eye, -0.05)
		for low: float in ([0.9, 1.3, 1.65] if s < 0.0 else []): # high up the wall in a bend the head pokes through the plastic, the feet do not
			s = maxf(s, q.inside(eye - Vector3.UP * low))
		if s < 0.0:
			continue
		var down: bool = look.dot(q.dir(s)) >= -0.2
		var to: float = clampf(s + reach * (1.0 if down else -1.0), 0.4, q.length - 0.6)
		var at: Vector3 = q.floor_at(to)
		return {"ok": not q.is_jammed(g) and absf(to - s) > 1.0 and (down or PaidArea.of(g).may_climb(q)), "pos": at, "climb": false, "hit": at}
	return {}
