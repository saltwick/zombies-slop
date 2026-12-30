class_name RoomSight
extends RefCounted
## Which rooms can be seen from which, all doors open. For the maps of the game it was worked out beforehand, thoroughly: data/sight.json, made by
## tools/maps/sight.sh. A map without a row there gets a quick look while loading: rays from some points to some points, which may miss a narrow view.
## Everything in a room nobody can see from here is switched off: walls, props, lamps. Works for maps with storeys too.

const SAMPLES := 26
var g: MapGrid
var seen: Array[PackedByteArray] = []     # [room][other] = 1
var _points: Array[PackedVector3Array] = []
var _pairs: Array[Vector2i] = []
var _hits: Array[bool] = []

func build(grid: MapGrid) -> void:
	g = grid
	var n: int = g.room_ids.size()
	for r: int in n:
		var row: PackedByteArray = []
		row.resize(n)
		row[r] = 1
		seen.append(row)
	var known: Array = (Data.t("sight").get(str(g.map.get("id", "")), {}) as Dictionary).get("sees", [])
	if known.is_empty():
		_look(n)
	for k: String in known:
		var two: PackedStringArray = k.split(" ")
		_link(g.room_ids.find(two[0]), g.room_ids.find(two[1]))
	for r: String in g.rooms:                    # down a stairwell the few rays miss what the eye sees: map rows "sees": [rooms]
		for o: String in g.rooms[r].get("sees", []):
			_link(g.room_ids.find(r), g.room_ids.find(o))
	for d: Dictionary in g.doors.values():
		_link(g.room_ids.find(str(d.get("a", ""))), g.room_ids.find(str(d.get("b", ""))))

static func key(a: String, b: String) -> String:
	return a + " " + b if a < b else b + " " + a

func _look(n: int) -> void:
	var shut: Array[String] = []
	for id: String in g.block_ids:
		if not g.open.get(id, false):
			shut.append(id)
			g.set_open(id, true)
	for r: int in n:
		_points.append(_spots(r))
	for a: int in n:
		for b: int in range(a + 1, n):
			if not _points[a].is_empty() and not _points[b].is_empty() and not _apart(a, b):
				_pairs.append(Vector2i(a, b))
	_hits.resize(_pairs.size())
	var task: int = WorkerThreadPool.add_group_task(_test, _pairs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for id: String in shut:
		g.set_open(id, false)
		g.open.erase(id)
	for i: int in _pairs.size():
		if _hits[i]:
			_link(_pairs[i].x, _pairs[i].y)

func _link(a: int, b: int) -> void:
	if a >= 0 and b >= 0:
		seen[a][b] = 1
		seen[b][a] = 1

## Rooms of a trip (arena, machine room) are only reached by teleport.
func _apart(a: int, b: int) -> bool:
	return bool(g.rooms[g.room_ids[a]].get("apart", false)) or bool(g.rooms[g.room_ids[b]].get("apart", false))

## Points spread over the room at eye height, and some higher up where the ceiling allows.
func _spots(r: int) -> PackedVector3Array:
	var all: PackedVector3Array = []
	for s: int in g.node_count():
		if g.span_room[s] == r:
			var c: Vector3 = g.node_center(s)
			var high: float = minf(g.span_ceil[s], c.y + 5.0) - c.y
			all.append(c + Vector3(0, 1.7 if all.size() % 3 else clampf(high - 0.5, 1.7, 4.2), 0))
	if all.size() <= SAMPLES:
		return all
	var out: PackedVector3Array = []
	for k: int in SAMPLES:                       # golden steps: even cover without rows and columns
		out.append(all[int(fposmod(k * 0.61803 + 0.21, 1.0) * all.size())])
	return out

func _test(i: int) -> void:
	for from: Vector3 in _points[_pairs[i].x]:
		for to: Vector3 in _points[_pairs[i].y]:
			var d: Vector3 = to - from
			var l: float = d.length()
			if g.trace_ray(from, d / l, l, false) >= l - 0.05:
				_hits[i] = true
				return

func sees(from: int, room: int) -> bool:
	return from < 0 or room < 0 or seen[from][room] == 1
