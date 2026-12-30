extends "res://tests/scenarios/env_tour.gd"
## What the looks of the rooms (world/view/rooms.json) cost. Both worlds, with and without them, stand in one process and take turns at every viewpoint, so a
## graphics card that changes its clock or has other work hits both alike. The third turn hides the world: that gives the cost of everything static.
## godot --path . --disable-vsync res://tests/env_view.tscn -- --view=art_cost --maps=resort --quality=high --res=1920x1080 [--rooms=lobby,ball]

const TURNS := 6
const SETTLE := 4
const TAKE := 7

var _both: Array[Dictionary] = []                          # 0 = plain, 1 = with looks: {hold, world, ctx, sky, env}

func run(_ctx: Ctx) -> void:
	var only: PackedStringArray = Args.text("rooms", "").split(",", false)
	for m: String in Args.text("maps", "resort").split(","):
		for old: Dictionary in _both:
			old["hold"].free()
		_both.clear()
		for plain: bool in [true, false]:
			if plain:
				Args.all["plain"] = true
			else:
				Args.all.erase("plain")
			_hold = null
			_open(m)
			ctx.G["power"] = true
			ctx.emit("g", ctx.G)
			world.lights.set_power(true, true)
			world.mats.set_power(1.0)
			var sky: WorldEnvironment = _hold.find_children("*", "WorldEnvironment", true, false)[0]
			_both.append({"hold": _hold, "world": world, "ctx": ctx, "sky": sky, "env": sky.environment})
			await wait(0.6)
		var rows: Dictionary[String, Array] = {}
		for room: String in ctx.grid.rooms:
			if only.is_empty() or only.has(room):
				for stop: Array in _stops(room):
					rows.get_or_add(room, []).append(await _compare(room, stop))
		_print(m, rows)
	for b: Dictionary in _both:
		b["hold"].queue_free()

func _turn(i: int, seen: bool = true) -> void:
	for k: int in 2:
		var b: Dictionary = _both[k]
		b["hold"].visible = k == i and seen
		b["hold"].process_mode = Node.PROCESS_MODE_INHERIT if k == i else Node.PROCESS_MODE_DISABLED
		b["sky"].environment = b["env"] if k == i else null
	world = _both[i]["world"]
	ctx = _both[i]["ctx"]

func _compare(room: String, stop: Array) -> Array:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_cam.current = true
	_cam.look_at_from_position(stop[0], stop[1])
	for i: int in 2:
		_turn(i)
		ctx.camera.global_transform = _cam.global_transform
		world._enter(room, true)
		await frames(3)
		world.lights.tick(9.0, _cam.global_position)
		world.lights.tick(9.0, _cam.global_position)
		await frames(3)
	var ms: Array = [[], [], []]
	var draws: Array[int] = [0, 0, 0]
	for t: int in TURNS:
		for i: int in 3:
			_turn(mini(i, 1), i < 2)
			await frames(SETTLE)
			var got: Array[float] = []
			for f: int in TAKE:
				await get_tree().process_frame
				got.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			got.sort()
			ms[i].append(got[1])
			draws[i] = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var more: Array = range(TURNS).map(func(t: int) -> float: return ms[1][t] - ms[0][t])
	var all: Array = range(TURNS).map(func(t: int) -> float: return ms[1][t] - ms[2][t])
	return [_mid(ms[0]), _mid(ms[1]), _mid(more), _mid(all), draws[0], draws[1]]

func _mid(a: Array) -> float:
	var s: Array = a.duplicate()
	s.sort()
	return (s[(s.size() - 1) / 2] + s[s.size() / 2]) * 0.5

func _print(m: String, rows: Dictionary[String, Array]) -> void:
	var out: Array = []
	for room: String in rows:
		var sum: Array = [0.0, 0.0, 0.0, 0.0, 0, 0]
		for r: Array in rows[room]:
			for k: int in 6:
				sum[k] = maxi(sum[k], r[k]) if k > 3 else sum[k] + r[k] / rows[room].size()
		out.append([room] + sum)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
	for r: Array in out:
		print("[cost] %s %-11s %.2f -> %.2f ms  looks %+.2f  whole static world %.2f  draws %d -> %d" % ([m] + r))
	print("[cost] %s mean: looks %+.3f ms, static world %.2f ms" % [m, out.reduce(func(s: float, r: Array) -> float: return s + r[3], 0.0) / out.size(), out.reduce(func(s: float, r: Array) -> float: return s + r[4], 0.0) / out.size()])
