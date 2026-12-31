extends Scenario
## Walks a camera through every room of the maps, power off and on, without a running game: the world view alone on a hand made ctx.
## tools/run.sh --scenario=env_tour --rooms=tavern,library --maps=classic --power=both --bench --port=8231 --res=1280x720
## Without the game (when some other script is broken): godot --path . res://tests/env_view.tscn -- --rooms=tavern

var world: Node
var _hold: Node3D

func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	var app: Node = get_node_or_null("/root/App")          # by path: this file must compile when the game does not
	if app and app.get("ui") and app.ui.has_method("hide"):
		app.ui.hide()
	var maps: PackedStringArray = Args.text("maps", "classic,big").split(",")
	var only: PackedStringArray = Args.text("rooms", "").split(",", false)
	var states: Array = {"on": [true], "off": [false]}.get(Args.text("power", "both"), [false, true])
	for m: String in maps:
		_open(m)
		await wait(0.4)
		check(world.stats.get("chunks", 0) > 0, "%s has a visible world" % m)
		var rows: Array = []
		for on: bool in states:
			ctx.G["power"] = on
			ctx.emit("g", ctx.G)
			world.lights.set_power(on, true)
			world.mats.set_power(1.0 if on else 0.0)
			await wait(0.6)
			if Args.has("views"):
				await _views(m)
				continue
			for room: String in ctx.grid.rooms:
				if not only.is_empty() and not only.has(room):
					continue
				var stops: Array = _stops(room)
				for k: int in stops.size():
					_cam.look_at_from_position(stops[k][0], stops[k][1] + Vector3(0, Args.num("lift"), 0))          # --lift=12 looks up
					ctx.camera.global_transform = _cam.global_transform
					world._enter(room, true)
					if Args.has("zombies"):
						_crowd(stops[k][0], stops[k][1])
					await frames(4)
					world.lights.tick(9.0, _cam.global_position)
					world.lights.tick(9.0, _cam.global_position)
					await frames(6)
					if Args.has("bench"):
						rows.append(await _measure("%s_%s%d" % [m, room, k]))
					else:
						await shot("%s_%s_%s%d" % [m, room, ("on" if on else "off") + ("_up" if Args.has("lift") else "") + Args.text("tag"), k])
		if not rows.is_empty():
			_report(m + " " + Args.text("cut"), rows)
	_hold.queue_free()

## --views=x,y,z/x,y,z+...: pictures from given places to given places (eye / target, metres).
func _views(m: String) -> void:
	var n: int = 0
	for v: String in Args.text("views").split("+", false):
		var p: Array = Array(v.split("/")).map(func(t: String) -> Vector3: return Vector3(float(t.get_slice(",", 0)), float(t.get_slice(",", 1)), float(t.get_slice(",", 2))))
		_cam.look_at_from_position(p[0], p[1])
		ctx.camera.global_transform = _cam.global_transform
		world._enter(ctx.grid.room_at(p[0] - Vector3(0, 0.8, 0)), true)
		if Args.has("zombies"):
			_crowd(p[0], p[1])
		await frames(4)
		world.lights.tick(9.0, _cam.global_position)
		world.lights.tick(9.0, _cam.global_position)
		await frames(6)
		await shot("%s_v%s%d" % [m, Args.text("tag"), n])
		n += 1

func _open(map_id: String, with_picks: String = Args.text("picks")) -> void:
	if _hold:
		_hold.free()
	_dummies.clear()
	_hold = Node3D.new()
	add_child(_hold)
	ctx = Ctx.new()
	ctx.scene = _hold
	var map: Dictionary = Data.map(map_id)
	ctx.grid = MapGrid.compile(map)
	if with_picks != "":                                # --picks=tunnels:west,yard:flooded
		var picks: Dictionary = {"rules": []}
		for p: String in with_picks.split(","):
			picks[p.get_slice(":", 0)] = p.get_slice(":", 1)
		Layout.roll(map, 1, picks).apply(ctx.grid)
	ctx.camera = Camera3D.new()
	_hold.add_child(ctx.camera)
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 260.0
		_cam.near = 0.05
		add_child(_cam)
	_cam.fov = 74.0
	_cam.current = true
	var boxes: Array = map.get("start_boxes", ctx.grid.items_of("box").map(func(b: Dictionary) -> String: return str(b["id"])))
	var boards: Dictionary = {}
	for id: String in ctx.grid.windows:
		boards[id] = [6, 4, 2, 5][absi(hash(id)) % 4]
	var doors: Dictionary = {}
	var n: int = 0
	for id: String in ctx.grid.doors:
		n += 1
		doors[id] = n % 2 == 0
	var at: Array = ctx.grid.spawns["players"]
	ctx.G = {"phase": "play", "round": 3, "power": false, "doors": doors, "boards": boards, "players": [], "box": {"at": boxes[0], "state": "ready", "weapon": "ak", "tier": 2}, "sale": {}, "ducks": [],
		"quest": {"step": 1, "dials": [0, 1, 2, 3], "clues": [1, 4, 2, 5], "placed": 2, "need": 5},
		"drops": [{"id": 1, "kind": "maxammo", "pos": at[0], "t": 99.0}, {"id": 2, "kind": "insta", "pos": at[1 % at.size()], "t": 99.0}],
		"runes": (ctx.grid.quest.get("runes", []) as Array).map(func(r: Dictionary) -> Dictionary: return {"id": r["id"], "pos": r["pos"]})}
	if Args.has("opening"):
		ctx.G["drops"] = []
		for id: String in doors:
			doors[id] = false
	world = (load("res://world/view/world_view.gd") as GDScript).new()
	_hold.add_child(world)
	world.setup(ctx)
	if Args.has("opening") and map_id == "resort":
		ctx.world = world
		ctx.player = Player.new()
		ctx.player.mover = Mover.new()
		ctx.player.mover.extra = MapMotion.of(ctx.grid)
		ctx.player.process_mode = Node.PROCESS_MODE_DISABLED
		_hold.add_child(ctx.player)
		var rides := (load("res://client/fun/attractions.gd") as GDScript).new() as Node3D
		_hold.add_child(rides)
		rides.call("setup", ctx)
	ctx.emit("g", ctx.G)
	_cut(Args.text("cut").split(",", false))

## --cut=ssao,glow,shadows,lamps,world: leaves parts of the picture out, to see what each one costs.
func _cut(what: PackedStringArray) -> void:
	if what.has("ssao"):
		world.env.ssao_enabled = false
	if what.has("glow"):
		world.env.glow_enabled = false
	if what.has("shadows"):
		world.lights._max_shadows = 0
		world.sky.moon.shadow_enabled = false
	if what.has("lamps"):
		world.lights._max_lights = 0
	if what.has("world"):
		world.scale = Vector3.ONE * 0.0001

func _process(dt: float) -> void:
	if ctx:
		ctx.dt = dt
		ctx.time += dt

## Two looks per room: from the corner with the longest free view, and back from the far end.
func _stops(room: String) -> Array:
	var g: MapGrid = ctx.grid
	var cells: Array[Vector3] = []
	var ix: int = g.room_ids.find(room)
	for s: int in g.node_count():
		if g.span_room[s] == ix and g.span_block[s] < 0 and g.span_flags[s] & MapGrid.SPAN_PROP == 0 and _free(g.node_center(s)):
			cells.append(g.node_center(s) + Vector3(0, 1.65, 0))
	if cells.is_empty():
		return []
	var mid := Vector3.ZERO
	for c: Vector3 in cells:
		mid += c
	mid /= cells.size()
	var best: Array = []
	var ends: Array[Vector3] = []
	for d: Vector2 in [Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1)]:
		var far: Vector3 = cells[0]
		var top: float = -INF
		for c: Vector3 in cells:
			var v: float = (c.x - mid.x) * d.x * 1.03 + (c.z - mid.z) * d.y
			if v > top:
				top = v
				far = c
		ends.append(far)
	for pair: Array in [[0, 1], [3, 2]] if Args.has("all") else [[0, 1]]:
		best.append([ends[pair[0]], ends[pair[1]] - Vector3(0, 0.45, 0)])
		best.append([ends[pair[1]], ends[pair[0]] - Vector3(0, 0.45, 0)])
	return best

## Not inside a machine: nothing to use within 2.4 m.
func _free(at: Vector3) -> bool:
	for it: Dictionary in ctx.grid.items.values():
		if it["pos"].distance_squared_to(at) < 5.8:
			return false
	return true

var _dummies: Array[Node3D] = []

## Zombies at 7, 13 and 20 m along the view, to see whether they stand out. --zombies
func _crowd(from: Vector3, to: Vector3) -> void:
	if _dummies.is_empty():
		for k: int in 3:
			var z: Node3D = (load("res://assets/models/chars/%s.glb" % ["zombie_walker", "zombie_runner", "zombie_walker"][k]) as PackedScene).instantiate()
			_hold.add_child(z)
			world.adopt(z)
			_dummies.append(z)
	var d: Vector3 = (to - from) * Vector3(1, 0, 1)
	for k: int in 3:
		var p: Vector3 = from + d.normalized().rotated(Vector3.UP, [0.22, -0.16, 0.05][k]) * minf([7.0, 13.0, 20.0][k], d.length() - 2.0)
		p.y = ctx.grid.floor_at(p, 2.0)
		_dummies[k].position = p
		_dummies[k].rotation.y = atan2(-d.x, -d.z)

func _measure(label: String) -> Array:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await frames(12)
	var gpu: Array[float] = []
	for i: int in 50:
		await get_tree().process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	gpu.sort()
	return [label, gpu[25], RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), gpu[3]]

func _report(m: String, rows: Array) -> void:
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var sum: float = 0.0
	var calls: int = 0
	for r: Array in rows:
		sum += r[1]
		calls = maxi(calls, int(r[2]))
	print("[bench] %s: mean %.2f ms gpu, worst %.2f ms, most draw calls %d, %s" % [m, sum / rows.size(), rows[0][1], calls, get_viewport().size])
	for r: Array in rows:
		print("[bench]   %s %.2f ms  draws %d  shadow draws %d  tris %d  undisturbed %.2f ms" % r)      # undisturbed: the fastest frames, for a machine that has other work on the GPU
	check(calls < 350, "%s stays under 350 draw calls (%d)" % [m, calls])
