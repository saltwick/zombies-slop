extends SceneTree
## Timings of grid and nav: godot --headless --path . -s tools/maps/bench.gd -- [map ...]

func _init() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in (ids if not ids.is_empty() else PackedStringArray(MapLoader.ids())):
		_map(id)
	_hall()
	quit()

func _ms(t0: int, n: int = 1) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0 / n

func _map(id: String) -> void:
	var m: Dictionary = MapLoader.read(id)
	var t: int = Time.get_ticks_usec()
	var g := MapGrid.compile(m)
	var compile: float = _ms(t)
	t = Time.get_ticks_usec()
	var nav := Nav.new()
	nav.setup(g)
	print("%s: %d nodes, compile %.1f ms, nav setup %.1f ms" % [id, g.node_count(), compile, _ms(t)])
	for d: String in g.doors:
		g.set_open(d)
	t = Time.get_ticks_usec()
	nav.refresh()
	print("  refresh %.2f ms" % _ms(t))
	_fields(g, nav)
	_queries(g)

func _fields(g: MapGrid, nav: Nav) -> void:
	var goals: Array[int] = []
	for i: int in range(3, g.node_count(), maxi(1, g.node_count() / 20)):
		goals.append(i)
	var t: int = Time.get_ticks_usec()
	for i: int in goals:
		nav.field(i)
	print("  field %.2f ms" % _ms(t, goals.size()))

func _queries(g: MapGrid) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at: Array[Vector3] = []
	var dirs: Array[Vector3] = []
	while at.size() < 4000:
		var n: int = rng.randi() % g.node_count()
		at.append(g.node_center(n) + Vector3(rng.randf_range(-0.9, 0.9), 0.0, rng.randf_range(-0.9, 0.9)))
		dirs.append(Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU))
	var t: int = Time.get_ticks_usec()
	for p: Vector3 in at:
		g.blocked(p, 0.4)
	var a: float = _ms(t) / 4.0
	t = Time.get_ticks_usec()
	for p: Vector3 in at:
		g.ground_at(p, 0.4)
	var b: float = _ms(t) / 4.0
	t = Time.get_ticks_usec()
	for p: Vector3 in at:
		g.floor_at(p)
	var c: float = _ms(t) / 4.0
	t = Time.get_ticks_usec()
	for p: Vector3 in at:
		g.push_out(p, 0.4)
	var d: float = _ms(t) / 4.0
	t = Time.get_ticks_usec()
	for i: int in at.size():
		g.ray(at[i] + Vector3(0, 1.5, 0), dirs[i], 60.0)
	print("  us per call: blocked %.2f  ground_at %.2f  floor_at %.2f  push_out %.2f  ray %.2f" % [a, b, c, d, _ms(t) / 4.0])

## One open hall of 72 x 70 cells: the worst case for a flow field.
func _hall() -> void:
	var g := MapGrid.compile({"size": [74, 72], "rooms": {"a": {"h": 0, "ceil": 5, "rects": [[1, 1, 72, 70]]}}, "spawns": {"players": [[2, 2]]}})
	var nav := Nav.new()
	nav.setup(g)
	print("open hall: %d nodes, %d edges" % [g.node_count(), nav._from.size()])
	_fields(g, nav)
