class_name WaterFlow
extends RefCounted
## Currents of a map: `currents` rows {id, waters: [ids of `waters` rows], path: [[x, z], ...] in metres, loop, speed, width, floats}.
## The water moves along the path and a little towards its middle, so nothing rubs along the bank. Every square metre has its direction worked out
## beforehand: asking costs one array read. Pure, one instance per grid and thread.

class Stream:
	extends RefCounted
	var id: String
	var path: PackedVector2Array
	var at: PackedFloat32Array          # metres along the path at each point
	var long: float
	var loop: bool
	var speed: float
	var width: float
	var level: float
	var row: Dictionary

	## Point s metres down the stream.
	func point(s: float) -> Vector2:
		s = fposmod(s, long) if loop else clampf(s, 0.0, long)
		for i: int in range(1, path.size()):
			if s <= at[i]:
				return path[i - 1].lerp(path[i], (s - at[i - 1]) / maxf(at[i] - at[i - 1], 0.001))
		return path[path.size() - 1]

	## How far down the stream the closest point of its middle line is.
	func place(p: Vector2) -> float:
		var best: float = INF
		var s: float = 0.0
		for i: int in range(1, path.size()):
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, path[i - 1], path[i])
			var d: float = q.distance_squared_to(p)
			if d < best:
				best = d
				s = at[i - 1] + q.distance_to(path[i - 1])
		return s

var streams: Array[Stream] = []
var wet: PackedByteArray = []            # node -> 1 + number of its stream, 0 = still
var _v: PackedVector2Array = []          # node * 4 + quarter -> m/s
var _level: PackedFloat32Array = []

static func read(g: MapGrid) -> WaterFlow:
	var f := WaterFlow.new()
	f._read(g)
	return f

func empty() -> bool:
	return streams.is_empty()

func _read(g: MapGrid) -> void:
	var rows: Array = g.map.get("currents", [])
	if rows.is_empty():
		return
	var ahead: float = float(Data.row("attractions", "current").get("ahead", 3.5))
	var bank: float = float(Data.row("attractions", "current").get("bank", 0.4))
	wet.resize(g.node_count())
	wet.fill(0)
	_v.resize(g.node_count() * 4)
	_level.resize(g.node_count())
	for r: Dictionary in rows:
		var s := _stream(r)
		var ids: Array = r.get("waters", [])
		for w: Dictionary in g.waters:
			if not ids.has(w.get("id")):
				continue
			s.level = float(w["level"])
			for z: int in range(int(w["z0"]), int(w["z1"]) + 1):
				for x: int in range(int(w["x0"]), int(w["x1"]) + 1):
					var i: int = z * g.width + x
					for n: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
						if g.span_flags[n] & MapGrid.SPAN_WATER == 0 or absf(g.span_floor[n] - s.level) > 3.0:
							continue
						wet[n] = streams.size() + 1
						_level[n] = s.level
						for k: int in 4:
							var p := Vector2(x * 2.0 + 0.5 + k % 2, z * 2.0 + 0.5 + k / 2)
							var down: float = s.place(p)
							var off: float = p.distance_to(s.point(down)) / (s.width * 0.5) # 0 in the middle, 1 at the bank: slow there, so getting out is easy
							_v[n * 4 + k] = (s.point(down + ahead) - p).normalized() * s.speed * lerpf(1.0, bank, clampf(off * 2.0 - 0.6, 0.0, 1.0))
		streams.append(s)

static func _stream(r: Dictionary) -> Stream:
	var s := Stream.new()
	s.id = str(r.get("id", ""))
	s.row = r
	s.loop = bool(r.get("loop", true))
	s.speed = float(r.get("speed", 1.1))
	s.width = float(r.get("width", 4.0))
	for p: Array in r["path"]:
		s.path.append(Vector2(p[0], p[1]))
	if s.loop:
		s.path.append(s.path[0])
	s.at.append(0.0)
	for i: int in range(1, s.path.size()):
		s.long += s.path[i].distance_to(s.path[i - 1])
		s.at.append(s.long)
	return s

## The current at these feet in m/s (x, z), nothing on dry land or above the surface.
func push(node: int, p: Vector3) -> Vector2:
	if node < 0 or node >= wet.size() or wet[node] == 0 or p.y > _level[node]:
		return Vector2.ZERO
	return _v[node * 4 + (floori(p.x) & 1) + (floori(p.z) & 1) * 2]
