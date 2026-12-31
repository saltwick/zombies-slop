class_name SlideMesh
extends RefCounted
## Builds what you see of a water slide from its curve (world/slide_path.gd): coloured tube sections with bolted flanges, clear sections in between, light rings
## and running water inside, posts, the mast with its arms, the ring round the entry and a plate where it goes through a wall. Plain arrays, no nodes.
## Colours and rhythm: `look` of the map row, else data/slides.json "look".

const STEP := 2                          # samples per ring of vertices
const STEEL := Color("#dfe7ea")
const DARK := Color("#5b6b78")

class Part:
	extends RefCounted
	var v: PackedVector3Array = []
	var n: PackedVector3Array = []
	var c: PackedColorArray = []
	var uv: PackedVector2Array = []
	var uv2: PackedVector2Array = []
	var ix: PackedInt32Array = []

	func add(p: Vector3, nrm: Vector3, col: Color, u: Vector2, w: Vector2) -> int:
		v.append(p)
		n.append(nrm)
		c.append(col)
		uv.append(u)
		uv2.append(w)
		return v.size() - 1

	func quad(a: int, b: int, d: int, e: int) -> void:
		ix.append_array(PackedInt32Array([a, b, d, a, d, e]))

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		if v.is_empty():
			return out
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out

var q: SlidePath
var g: MapGrid
var solid := Part.new()
var glass := Part.new()
var flow := Part.new()
var sides: int
var board: Transform3D                  # front of the sign over the way in, for the lettering
var _colors: PackedColorArray = []       # linear; alpha 0 = clear section
var _look: Dictionary

static func lin(c: Color) -> Color:
	return c.srgb_to_linear()

func build(path: SlidePath, grid: MapGrid, holes: Array[Dictionary]) -> SlideMesh:
	q = path
	g = grid
	_look = (SlideBuild.table()["look"] as Dictionary).merged(q.row.get("look", {}), true)
	sides = int(_look["sides"])
	for c: String in _look["colors"]:
		_colors.append(Color(0.30, 0.80, 0.95, 0.0) if c == "clear" else lin(Color(c)))
	var per: int = roundi(float(_look["section"]) / SlidePath.DS)
	var count: int = ceili(float(q.spots.size() - 1) / per)
	for k: int in count:
		_section(k, k * per, mini((k + 1) * per, q.spots.size() - 1), k == count - 1)
	for k: int in range(1, count):
		_flange(k * per * SlidePath.DS, lin(STEEL), k)
	_water()
	_entry()
	_flange(q.length, lin(STEEL), 0, 1.35)
	for p: Dictionary in SlideBuild.posts(g, q):
		if p["mast"]:
			_mast(p)
		else:
			_post(p)
	for h: Dictionary in holes:
		if h["slide"] == q.id:
			_plate(h)
	return self

func _clear(k: int) -> bool:
	return _colors[posmod(k, _colors.size())].a < 0.5

func _ring(s: float, rad: float) -> PackedVector3Array:
	var out: PackedVector3Array = []
	var at: Vector3 = q.at(s)
	for j: int in sides + 1:
		out.append(at - q.up(s, TAU * j / sides) * rad)
	return out

func _section(k: int, a: int, b: int, last: bool) -> void:
	var clear: bool = _clear(k)
	var col: Color = _colors[posmod(k, _colors.size())]
	var part: Part = glass if clear else solid
	var before: float = 1.0 if _clear(k - 1) and k > 0 else (0.9 if k == 0 else 0.0)
	var after: float = 1.0 if _clear(k + 1) else (0.9 if last else 0.0)
	var i: int = a
	var rows: Array[PackedInt32Array] = [[], []]
	while true:
		var s: float = i * SlidePath.DS
		var u: float = float(i - a) / maxf(1.0, b - a)
		var leak: float = maxf(before * pow(1.0 - u, 2.0), after * u * u)
		var ids: Array[PackedInt32Array] = [[], []]
		for j: int in sides + 1:
			var n: Vector3 = q.up(s, TAU * j / sides)
			var uv := Vector2(float(j) / sides, s)
			if clear:
				ids[0].append(part.add(q.at(s) - n * (q.r + 0.04), -n, col, uv, Vector2.ZERO))
			else:
				ids[0].append(part.add(q.at(s) - n * (q.r + SlidePath.WALL), -n, col, uv, Vector2(0, 0)))
				ids[1].append(part.add(q.at(s) - n * q.r, n, col, uv, Vector2(1, leak)))
		if not rows[0].is_empty():
			for j: int in sides:
				# the last bit of the exit is open on top
				if last and s > q.length - 1.05 and absf(float(j) + 0.5 - sides * 0.5) < sides * 0.27:
					continue
				part.quad(rows[0][j], rows[0][j + 1], ids[0][j + 1], ids[0][j])
				if not clear:
					part.quad(rows[1][j + 1], rows[1][j], ids[1][j], ids[1][j + 1])
		rows = ids
		if i >= b:
			break
		i = mini(i + STEP, b)

## A ring round the tube where two sections meet: outside a collar with bolts, inside a thin band of light.
func _flange(s: float, col: Color, k: int, grow: float = 1.0) -> void:
	var r0: float = q.r + SlidePath.WALL * 0.5
	var r1: float = q.r + SlidePath.WALL + float(_look["flange"]) * grow
	var half: float = 0.075 * grow
	var d: Vector3 = q.dir(s)
	var mid: Vector3 = q.at(s)
	var rows: Array[PackedInt32Array] = [[], [], [], [], [], []]
	for j: int in sides + 1:
		var n: Vector3 = -q.up(s, TAU * j / sides)
		var uv := Vector2(float(j) / sides, s)
		var w := Vector2(2, 0)
		rows[0].append(solid.add(mid + n * r0 - d * half, -d, col, uv, w))
		rows[1].append(solid.add(mid + n * r1 - d * half, -d, col, uv, w))
		rows[2].append(solid.add(mid + n * r1 - d * half, n, col, uv, w))
		rows[3].append(solid.add(mid + n * r1 + d * half, n, col, uv, w))
		rows[4].append(solid.add(mid + n * r1 + d * half, d, col, uv, w))
		rows[5].append(solid.add(mid + n * r0 + d * half, d, col, uv, w))
	for j: int in sides:
		for e: int in [0, 2, 4]:
			solid.quad(rows[e][j], rows[e][j + 1], rows[e + 1][j + 1], rows[e + 1][j])
	if k > 0:
		var glow: Color = lin(Color(str(_look["lights"][k % (_look["lights"] as Array).size()])))
		var band: Array[PackedInt32Array] = [[], []]
		for j: int in sides + 1:
			var n: Vector3 = -q.up(s, TAU * j / sides)
			for e: int in 2:
				band[e].append(solid.add(mid + n * (q.r - 0.012) + d * (e - 0.5) * 0.07, -n, glow, Vector2(float(j) / sides, s), Vector2(3, 0)))
		for j: int in sides:
			solid.quad(band[0][j + 1], band[0][j], band[1][j], band[1][j + 1])
	var bolts: int = int(_look["bolts"])
	for j: int in bolts:
		var n: Vector3 = -q.up(s, TAU * (j + 0.5) / bolts)
		var side: Vector3 = d.cross(n)
		_box(solid, Transform3D(Basis(side, n, d), mid + n * (r1 - 0.045)), Vector3(0.05, 0.05, half * 2.0 + 0.06), lin(DARK))

func _box(part: Part, at: Transform3D, size: Vector3, col: Color, kind: float = 2.0) -> void:
	for axis: int in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sg
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w: Vector3 = n.cross(u)
			var ids: PackedInt32Array = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = (n + u * c.x + w * c.y) * size * 0.5
				ids.append(part.add(at * p, (at.basis * n).normalized(), col, Vector2(c.x, c.y) * 0.5, Vector2(kind, 0)))
			part.quad(ids[0], ids[3], ids[2], ids[1])

## A round bar from a to b.
func _bar(a: Vector3, b: Vector3, rad: float, col: Color, n_sides: int = 10) -> void:
	var d: Vector3 = (b - a).normalized()
	var x: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(d)
	var was := Vector2i(-1, -1)
	for j: int in n_sides + 1:
		var n: Vector3 = x * cos(TAU * j / n_sides) + z * sin(TAU * j / n_sides)
		var uv := Vector2(float(j) / n_sides, 0)
		var now := Vector2i(solid.add(a + n * rad, n, col, uv, Vector2(2, 0)), solid.add(b + n * rad, n, col, uv + Vector2(0, a.distance_to(b)), Vector2(2, 0)))
		if was.x >= 0:
			solid.quad(was.x, was.y, now.y, now.x)
		was = now

## A film of water on the lowest third, and the sheet that falls out at the end.
func _water() -> void:
	var across: int = 10
	var open: float = deg_to_rad(float(_look["film"]))
	var was: PackedInt32Array = []
	var i: int = 0
	while i < q.spots.size():
		var s: float = i * SlidePath.DS
		var bend: float = 0.0
		for k: int in range(-6, 7):
			bend += q.bend(clampf(s + k * 0.5, 0.0, q.length)) / 13.0      # no kink where a bend begins
		var lean: float = -atan(130.0 * bend * 0.36 / 18.0) * 0.55      # it climbs the outer wall in a bend, like everybody else
		var now: PackedInt32Array = []
		for j: int in across + 1:
			var a: float = lean + open * (float(j) / across * 2.0 - 1.0)
			now.append(flow.add(q.floor_at(s, a, 0.02), q.up(s, a), Color(1, 1, 1, clampf(s * 0.8, 0.25, 1.0)), Vector2(float(j) / across, s), Vector2.ZERO))
		_strip(was, now)
		was = now
		i += STEP
	var d: Vector3 = q.flat_dir(q.length)
	var ground: float = pool_y()
	var fall: float = q.floor_at(q.length).y - ground
	var t_end: float = sqrt(maxf(0.05, fall) * 2.0 / 18.0)
	was = []
	for k: int in 9:
		var t: float = t_end * k / 8.0
		var now: PackedInt32Array = []
		for j: int in across + 1:
			var u: float = float(j) / across * 2.0 - 1.0
			var p: Vector3 = q.floor_at(q.length, open * u, 0.02) + d * 5.5 * t + Vector3.DOWN * 9.0 * t * t
			p += d.cross(Vector3.UP) * u * t * 1.4
			p.y = maxf(p.y, ground + 0.03)
			now.append(flow.add(p, d, Color(1, 1, 1, 1.0), Vector2(0.5 + u * 0.46, q.length + t * 9.0), Vector2(minf(1.0, k / 3.0), 0)))
		_strip(was, now)
		was = now

func _strip(a: PackedInt32Array, b: PackedInt32Array) -> void:
	for j: int in a.size() - 1:
		flow.quad(a[j], a[j + 1], b[j + 1], b[j])

## Where the water lands: on the pool, or on its floor when that is dry.
func pool_y() -> float:
	var p: Vector3 = q.foot_at + q.flat_dir(q.length) * 0.8
	return maxf(g.floor_at(p), g.water_at(Vector3(p.x, g.floor_at(p), p.z)))

func spill_at() -> Vector3:
	var fall: float = maxf(0.05, q.floor_at(q.length).y - pool_y())
	var p: Vector3 = q.floor_at(q.length) + q.flat_dir(q.length) * 5.5 * sqrt(fall * 2.0 / 18.0)
	return Vector3(p.x, pool_y(), p.z)

## A fat striped ring round the way in.
func _entry() -> void:
	var s: float = 0.0
	var d: Vector3 = q.dir(s)
	var mid: Vector3 = q.at(s) - d * 0.05
	var fat: float = 0.26
	var tube_: int = 10
	var a: Color = lin(Color(str(_look["entry"][0])))
	var b: Color = lin(Color(str(_look["entry"][1])))
	for j: int in 24:
		var col: Color = a if (j / 2) % 2 == 0 else b
		var was: PackedInt32Array = []
		for e: int in 4:
			var ang: float = TAU * (j + e / 3.0) / 24.0
			var out: Vector3 = -q.up(s, ang)
			var now: PackedInt32Array = []
			for t: int in tube_ + 1:
				var n: Vector3 = out * cos(TAU * t / tube_) + d * sin(TAU * t / tube_)
				# Keep the foot of the ring inside the deck, including on open towers.
				var point := mid + out * (q.r + 0.18) + n * fat
				point.y = maxf(point.y, q.top_at.y - 0.2)
				now.append(solid.add(point, n, col, Vector2(0, 0), Vector2(4, 0)))
			for t: int in was.size() - 1:
				solid.quad(was[t], now[t], now[t + 1], was[t + 1])
			was = now
	var at := Transform3D(Basis.looking_at(q.flat_dir(0.0)), mid + Vector3.UP * (q.r + 1.02))
	_box(solid, at, Vector3(4.3, 1.12, 0.12), a, 4.0)
	_box(solid, at.translated_local(Vector3(0, 0, 0.04)), Vector3(4.1, 0.94, 0.1), b, 4.0)
	board = at.translated_local(Vector3(0, 0.14, 0.11))

func _post(p: Dictionary) -> void:
	var foot: Vector3 = p["at"]
	var top := Vector3(foot.x, p["top"], foot.z)
	_bar(foot, top, p["r"], lin(STEEL))
	_bar(foot, foot + Vector3.UP * 0.12, float(p["r"]) * 2.4, lin(DARK), 12)
	_cap(foot + Vector3.UP * 0.12, float(p["r"]) * 2.4, lin(DARK))
	var s: float = q.nearest(top + Vector3.UP * q.r).x
	_saddle(s, lin(STEEL))
	_bar(top - Vector3.UP * 0.1, q.floor_at(s, 0.0, -SlidePath.WALL), float(p["r"]) * 1.3, lin(STEEL))

func _cap(at: Vector3, rad: float, col: Color) -> void:
	var mid: int = solid.add(at, Vector3.UP, col, Vector2.ZERO, Vector2(2, 0))
	var was: int = -1
	for j: int in 13:
		var now: int = solid.add(at + Vector3(cos(TAU * j / 12.0), 0, sin(TAU * j / 12.0)) * rad, Vector3.UP, col, Vector2.ZERO, Vector2(2, 0))
		if was >= 0:
			solid.ix.append_array(PackedInt32Array([mid, was, now]))
		was = now

## Half a steel band under the tube.
func _saddle(s: float, col: Color) -> void:
	var was: PackedInt32Array = []
	for j: int in 11:
		var n: Vector3 = -q.up(s, deg_to_rad(-65.0 + 13.0 * j))
		var now: PackedInt32Array = []
		for e: Array in [[0.02, -0.16], [0.07, -0.16], [0.07, 0.16], [0.02, 0.16]]:
			now.append(solid.add(q.at(s) + n * (q.r + SlidePath.WALL + float(e[0])) + q.dir(s) * float(e[1]), n, col, Vector2.ZERO, Vector2(2, 0)))
		for e: int in was.size() - 1:
			solid.quad(was[e], now[e], now[e + 1], was[e + 1])
		was = now

## The mast in the middle of a corkscrew, an arm to the tube every third of a turn.
func _mast(p: Dictionary) -> void:
	var foot: Vector3 = p["at"]
	var top := Vector3(foot.x, p["top"], foot.z)
	var col: Color = lin(Color(str(_look["mast"])))
	_bar(foot, top, p["r"], col, 14)
	_bar(foot, foot + Vector3.UP * 0.16, float(p["r"]) * 2.2, lin(DARK), 14)
	_cap(foot + Vector3.UP * 0.16, float(p["r"]) * 2.2, lin(DARK))
	_cap(top, p["r"], col)
	var from: float = -1.0
	var turned: float = 0.0
	for i: int in q.spots.size():
		var near: bool = Vector2(q.spots[i].x - foot.x, q.spots[i].z - foot.z).length() < 1.05 / maxf(0.05, absf(q.bends[i])) and absf(q.bends[i]) > 0.15
		if not near:
			continue
		turned += absf(q.bends[i]) * SlidePath.DS
		if from < 0.0 or turned - from > TAU / 3.0:
			from = turned
			var s: float = i * SlidePath.DS
			var c: Vector3 = q.at(s)
			var way: Vector3 = Vector3(c.x - foot.x, 0, c.z - foot.z).normalized()
			var hold: Vector3 = c - way * (q.r + SlidePath.WALL)
			_bar(Vector3(foot.x, c.y, foot.z), hold, 0.085, col, 8)
			_bar(Vector3(foot.x, maxf(foot.y + 0.3, c.y - 1.25), foot.z), hold - Vector3.UP * 0.12, 0.05, col, 6)
			_bar(Vector3(foot.x, c.y - 0.14, foot.z), Vector3(foot.x, c.y + 0.14, foot.z), float(p["r"]) * 1.5, lin(DARK), 12)

## Closes the square hole in a wall round the tube, on both sides.
func _plate(h: Dictionary) -> void:
	var c: Vector3 = h["at"]
	var n: Vector3 = h["n"]
	var side := Vector3(-n.z, 0, n.x)
	var half: Vector2 = h["half"]
	var off: Vector2 = h["off"]                          # middle of the hole from the middle of the tube: sideways, up
	var col: Color = lin(Color(str(_look["plate"])))
	# A sleeve through both faces, with a steel lip around the exposed cut.
	var middle := c + side * off.x + Vector3.UP * off.y
	var basis := Basis.looking_at(n)
	for hand: int in [-1, 1]:
		_box(solid, Transform3D(basis, middle + side * ((half.x - 0.06) * hand)), Vector3(0.12, half.y * 2, 0.48), lin(DARK))
		_box(solid, Transform3D(basis, middle + Vector3.UP * ((half.y - 0.06) * hand)), Vector3(half.x * 2 - 0.24, 0.12, 0.48), lin(DARK))
	for face: float in [-1.0, 1.0]:
		var out: Vector3 = n * face
		var was := Vector2i(-1, -1)
		for j: int in 65:
			var a: float = TAU * (j % 64) / 64.0
			var v := Vector2(cos(a), sin(a))
			var inner: Vector2 = v * (q.r + SlidePath.WALL * 0.6)
			# out to the rectangle: along the ray, then clamped, corners come with the steps of 45 degrees
			var k: float = INF
			for ax: int in 2:
				if absf(v[ax]) > 0.0001:
					k = minf(k, ((half[ax] if v[ax] > 0.0 else -half[ax]) + off[ax]) / v[ax])
			var outer: Vector2 = v * k
			var lift: Vector3 = out * 0.2
			var now := Vector2i(solid.add(c + side * inner.x + Vector3.UP * inner.y + lift, out, col, inner, Vector2(4, 0)), solid.add(c + side * outer.x + Vector3.UP * outer.y + lift, out, col, outer, Vector2(4, 0)))
			if was.x >= 0:
				if face > 0.0:
					solid.quad(was.x, now.x, now.y, was.y)
				else:
					solid.quad(was.x, was.y, now.y, now.x)
			was = now
