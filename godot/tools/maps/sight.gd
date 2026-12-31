extends Node
## Works out which rooms can be seen from which, thoroughly, and writes data/sight.json (world/view/room_sight.gd reads it).
## Run after every change of a map: tools/maps/sight.sh. Many points in every room, several layouts of the map, all doors open. A single free line is enough.
const POINTS := 40
const LAYOUTS := 6              # together they show every option of every group, sight grows only
# The lift shaft and doors looking through the glazed gallery need oblique
# views which the centre-to-centre rays miss. See tools/maps/door_views.sh.
const BY_HAND := {"resort": ["pump spa", "hall spa", "kitchen mezz", "mezz staff", "mezz roof", "lobby roof", "kitchen lobby", "lobby staff", "ball skybridge", "balcony lobby",
	"arcade balcony", "arcade mezz", "arcade laundry", "hall stairs_e", "lobby spa", "pump roof"]}
var g: MapGrid
var _points: Array[PackedVector3Array] = []
var _pairs: Array[Vector2i] = []
var _hits: PackedByteArray

func _ready() -> void:
	var all: Dictionary = {}
	for id: String in ["classic", "big", "resort"]:
		var file: String = "res://data/maps/%s.json" % id
		if not FileAccess.file_exists(file):
			continue
		var source: Dictionary = MapLoader.read(id)
		var known: Dictionary[String, bool] = {}
		var old: Dictionary = Data.t("sight").get(id, {})
		if old.get("map", "") == FileAccess.get_md5(file): # the same map: what was found before stays, every run finds a little more
			for k: String in old["sees"]:
				known[k] = true
		for k: String in BY_HAND.get(id, []):
			known[k] = true
		var groups: Array = source.get("variants", [])
		for s: int in (LAYOUTS if not groups.is_empty() else 1):
			var picks: Dictionary = {}
			for i: int in groups.size():
				var options: Array = groups[i]["options"]
				picks[groups[i]["id"]] = options[(s + (i if s >= 3 else 0)) % options.size()]["id"]
			_layout(MapGrid.compile(Layout.roll(source, s + 1, picks).patched()), known, s)
		var rows: Array = known.keys()
		rows.sort()
		all[id] = {"map": FileAccess.get_md5(file), "sees": rows}
		print("sight %s: %d pairs of rooms see each other" % [id, rows.size()])
	var f := FileAccess.open("res://data/sight.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(all, "\t") + "\n")
	f.close()
	get_tree().quit()

func _layout(grid: MapGrid, known: Dictionary[String, bool], s: int) -> void:
	g = grid
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for id: String in g.block_ids:
		g.set_open(id, true)
	_points.clear()
	_pairs.clear()
	var rooms: Dictionary[int, Dictionary] = {}       # cell -> rooms with a floor in it
	for q: int in g.node_count():
		(rooms.get_or_add(g.span_cell[q], {}) as Dictionary)[g.span_room[q]] = true
	for r: int in g.room_ids.size():
		var nodes: PackedInt32Array = []
		var edge: PackedInt32Array = []               # beside another room: whoever looks through an opening stands here
		for q: int in g.node_count():
			if g.span_room[q] != r:
				continue
			nodes.append(q)
			for d: int in [0, 1, -1, g.width, -g.width]:
				var there: Dictionary = rooms.get(g.span_cell[q] + d, {})
				if there.size() > (1 if there.has(r) else 0):
					edge.append(q)
					break
		var out: PackedVector3Array = []
		_spread(nodes, POINTS, rng, out)
		_spread(edge, POINTS, rng, out)
		_points.append(out)
	for a: int in _points.size():
		for b: int in range(a + 1, _points.size()):
			if not known.has(RoomSight.key(g.room_ids[a], g.room_ids[b])) and not bool(g.rooms[g.room_ids[a]].get("apart", false)) and not bool(g.rooms[g.room_ids[b]].get("apart", false)):
				_pairs.append(Vector2i(a, b))
	_hits.resize(_pairs.size())
	_hits.fill(0)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_test, _pairs.size(), 10, true))
	var fresh: Array = []
	for i: int in _pairs.size():
		if _hits[i]:
			fresh.append(RoomSight.key(g.room_ids[_pairs[i].x], g.room_ids[_pairs[i].y]))
			known[fresh[-1]] = true
	print("  layout %d: %d new" % [s, fresh.size()])

func _spread(nodes: PackedInt32Array, most: int, rng: RandomNumberGenerator, out: PackedVector3Array) -> void:
	var n: int = 0 if nodes.is_empty() else clampi(nodes.size() * 2, 16, most)
	for k: int in n:
		var q: int = nodes[(k * nodes.size() + rng.randi() % nodes.size()) / n % nodes.size()]
		var c: Vector3 = g.node_center(q)
		var top: float = minf(g.span_ceil[q], c.y + 6.0) - 0.25
		var side: float = MapGrid.CELL * 0.48
		out.append(Vector3(c.x + rng.randf_range(-side, side), c.y + 1.65 if k % 2 else rng.randf_range(c.y + 0.1, maxf(c.y + 0.4, top)), c.z + rng.randf_range(-side, side)))

func _test(i: int) -> void:
	for from: Vector3 in _points[_pairs[i].x]:
		for to: Vector3 in _points[_pairs[i].y]:
			var d: Vector3 = to - from
			var l: float = d.length()
			if l < 0.05 or g.trace_ray(from, d / l, l, false) >= l - 0.05:
				_hits[i] = 1
				return
