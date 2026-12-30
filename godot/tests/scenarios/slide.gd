extends "res://tests/scenarios/creatures_mates.gd"
## The Big Slide in the real game: tools/run.sh --scenario=slide --port=8287 --only=outside|ride|down|up|mate [--picks=slide:waxed]

const VIEWS: Array[Array] = [
	["hall", Vector3(47, 1.65, 31), Vector3(34, 3.4, 20)],
	["hall_deep_end", Vector3(45, 0.05, 14), Vector3(34, 3.6, 20)],
	["hall_gallery", Vector3(43, 5.65, 34), Vector3(33.5, 3.6, 20)],
	["hall_exit", Vector3(40.5, -0.2, 16.0), Vector3(33, 1.2, 19)],
	["river", Vector3(25, 1.65, 4.6), Vector3(19.5, 8.0, 14.5)],
	["river_far", Vector3(9, 1.65, 4.6), Vector3(21, 7.6, 14.5)],
	["roof", Vector3(16.5, 9.65, 27.5), Vector3(17.4, 9.0, 20)],
	["roof_entry", Vector3(17, 9.65, 23.4), Vector3(17, 9.2, 18)],
	["wall_yard", Vector3(20.4, 10.4, 21.4), Vector3(26, 8.6, 16)],
	["wall_hall", Vector3(33.4, 8.6, 11.2), Vector3(26, 8.4, 16)],
	["skybridge", Vector3(27, 9.65, 30), Vector3(22, 7.5, 14)],
]

func options() -> Dictionary:
	return {"map": "resort", "seed": 19}                 # runs, pool drained. --seed=16 pool frozen, 1 waxed, 5 jammed

## Several at once: --only=ride,down
func part(id: String) -> bool:
	return not Args.has("only") or Args.text("only").split(",").has(id)

func _q() -> SlidePath:
	return ctx.grid.slides[0]

func run(_c: Ctx) -> void:
	ctx.player.auto = true
	if Args.has("lamps"):
		for l: Dictionary in ctx.world.lights.lamps:
			print("LAMP ", l["room"], " ", l["pos"], " ", l["power"], " ", l["energy"], " ", l["range"], " ", l.get("bare", false), " ", l["tint"].to_html(false))
	dev("god")
	dev("power")
	await wait(1.2)
	if ctx.hud:
		ctx.hud.visible = false
	for id: String in ["ride", "down", "up", "mate", "outside", "cost"]:
		if part(id):
			if ctx.weapons and id != "ride":
				ctx.weapons.set_process(false)
				ctx.weapons.view.visible = false
				ctx.weapons.view.set_process(false)
			await call("_part_" + id)

func _tag(n: String) -> String:
	return n + Args.text("tag")

func _part_outside() -> void:
	ctx.player.free_cam = true
	for v: Array in VIEWS:
		if Args.has("view") and not str(v[0]).begins_with(Args.text("view")):
			continue
		await tp(v[1] - Vector3(0, 1.6, 0))
		ctx.camera.look_at_from_position(v[1], v[2])
		await wait(0.9)
		ctx.camera.look_at_from_position(v[1], v[2])
		await frames(3)
		await shot(_tag("out_" + str(v[0])))

## First person, walking in with the key held down, a picture every few metres.
func _part_ride() -> void:
	var q: SlidePath = _q()
	ctx.player.free_cam = false
	await tp(Vector3(17, 8, 24.2), 0.0)
	ctx.player.pitch = -0.05
	await wait(0.6)
	await shot(_tag("ride_00_entry"))
	hold("move_forward", true)
	ok_(await until(func() -> bool: return ctx.player.mover.tube.riding(), 4.0), "walks in (can %s, forward %.1f, pos %s, phase %s, free %s, seated %s)" % [ctx.player.mover.can, ctx.player.mover.fwd, ctx.player.pos, ctx.G.get("phase"), ctx.player.free_cam, ctx.player.seated])
	hold("move_forward", false)
	var t0: float = ctx.time
	var next: float = 1.0
	var n: int = 1
	var top: float = 0.0
	while ctx.player.mover.tube.riding() and ctx.time - t0 < 12.0:
		top = maxf(top, ctx.player.mover.tube.v)
		if ctx.player.mover.tube.s > next:
			next = ctx.player.mover.tube.s + 5.0
			await shot(_tag("ride_%02d_at_%02dm" % [n, int(ctx.player.mover.tube.s)]))
			n += 1
		await get_tree().process_frame
	print("[scenario] ride %.2f s, top speed %.1f m/s" % [ctx.time - t0, top])
	for k: int in 3:
		await shot(_tag("ride_%02d_splash" % n))
		n += 1
		await wait(0.18)
	await wait(1.0)
	ok_(ctx.player.pos.distance_to(q.foot_at) < 22.0 and not ctx.grid.blocked(ctx.player.pos, 0.3), "stands in the hall: %s" % ctx.player.pos)
	await shot(_tag("ride_%02d_after" % n))

func ok_(good: bool, what: String) -> void:
	check(good, what)

func _tube_zombies(down: bool) -> Array[ZView]:
	var out: Array[ZView] = []
	for z: ZView in ctx.zombies.values():
		if z.state == E.ZS.CLIMB and SlidePath.of(ctx.grid, z.pos, 0.3) != null:
			if (z.p1.y < z.p0.y) == down:
				out.append(z)
	return out

## A camera in the tube, close to whoever is in there.
func _peek(at: float, look: float) -> void:
	var q: SlidePath = _q()
	_shoot(q.at(at) + q.up(at) * 0.55, q.at(look) - q.up(look) * 0.5, 80.0)

## With the camera of the game: the crowd leaves out whoever that one does not see.
func _shoot(from: Vector3, to: Vector3, fov: float) -> void:
	ctx.player.free_cam = true
	ctx.camera.look_at_from_position(from, to)
	ctx.camera.fov = fov

var _chase: ZView = null
var _chase_by: float = 0.0

func _process(dt: float) -> void:
	super(dt)
	if _chase:
		var s: float = _q().nearest(_chase.pos).x
		_peek(clampf(s + _chase_by, 0.5, _q().length), s)

func _part_down() -> void:
	await tp(Vector3(37, -1.6, 15))
	for k: int in 40:
		dev("spawn", {"ty": "walker", "pos": Vector3(15.5 + k % 4, 8, 23.5 + k / 4 * 0.7)})
	await _film("down", true)

func _part_up() -> void:
	await tp(Vector3(38, -1.6, 16))
	dev("spawn", {"n": 26, "ty": "runner"})
	await wait(2.5)
	await tp(Vector3(16, 8, 26))
	await _film("up", false)

func _film(what: String, down: bool) -> void:
	var q: SlidePath = _q()
	var n: int = 0
	var end: float = ctx.time + 40.0
	var most: int = 0
	while n < 8 and ctx.time < end:
		var them: Array[ZView] = _tube_zombies(down)
		most = maxi(most, them.size())
		if them.is_empty():
			await get_tree().process_frame
			continue
		var z: ZView = them[them.size() / 2]
		var s: float = q.nearest(z.pos).x
		if s < 6.0 or s > q.length - 5.0:
			await get_tree().process_frame
			continue
		_chase = z
		_chase_by = (3.4 if down else -3.0) if n % 2 == 0 else (-3.0 if down else 3.6)
		await frames(3)
		await shot(_tag("%s_%d" % [what, n]))
		n += 1
		await wait(0.5)
	_chase = null
	ok_(n > 3, "%d zombies in the tube at once, %d pictures" % [most, n])
	for k: int in 3:
		_shoot(Vector3(43, 1.5, 15), Vector3(35, 0.2, 18), 65.0)
		await wait(0.5)
		await shot(_tag(what + "_exit_%d" % k))

func _part_mate() -> void:
	process_priority = -100
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is EntitySync:
			_sync = n
	var f := Feed.new()
	f.fn = _feed
	_sync.add_sibling(f)
	ctx.player.free_cam = true
	var q: SlidePath = _q()
	var k: int = 0
	for s: float in [9.0, 24.0, 41.0, 57.0]:
		var ang: float = clampf(-atan(150.0 * q.bend(s) * 0.36 / 18.0), -0.87, 0.87)
		var m: PView = add(k, q.floor_at(s, ang), q.yaw(s))
		flag(m, ["SLIDE"])
		m.vel = q.dir(s) * 12.0
		await wait(0.4)
		_peek(s + 3.2, s)
		await wait(0.4)
		await shot(_tag("mate_%d_front" % k))
		_peek(s - 2.8, s)
		await wait(0.1)
		await shot(_tag("mate_%d_behind" % k))
		k += 1
	_shoot(Vector3(43, 2.5, 15), Vector3(34, 3.0, 20), 60.0)
	await wait(0.3)
	await shot(_tag("mate_from_the_hall"))
	clear()

## What the tubes cost to draw: the same view with and without them.
func _part_cost() -> void:
	ctx.player.free_cam = true
	var view: Node3D = get_tree().root.find_child("SlideView", true, false)
	var port: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for v: Array in [VIEWS[0], VIEWS[3], ["inside", _q().at(34.0), _q().at(36.0)], VIEWS[6]]:
		var line: String = ""
		for on: bool in [true, false, true, false]:
			view.visible = on
			ctx.camera.look_at_from_position(v[1], v[2])
			await wait(0.4)
			var gpu: float = 0.0
			var cpu: float = 0.0
			var n: int = 0
			var t0: int = Time.get_ticks_usec()
			while n < 150:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(port)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(port)
				n += 1
			line += "  %s: gpu %.2f ms, draw cpu %.2f ms, %.0f fps" % ["with" if on else "without", gpu / n, cpu / n, n * 1000000.0 / (Time.get_ticks_usec() - t0)]
		print("[scenario] cost %s%s" % [v[0], line])
	view.visible = true
