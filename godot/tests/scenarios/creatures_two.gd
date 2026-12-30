extends Scenario
## Two real clients. The host acts (--port=N), the guest films (--to=localhost:N). The host also takes pictures of its own body.
## Guest frames: .shots/creatures_two/NNN.jpg, 4 a second.

var _t0: int
var _down_t: float = 0.0
var _last: int = 0

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func needs_game() -> bool:
	return not Args.has("to")

func run(_c: Ctx) -> void:
	if Args.has("to"):
		await _watch()
	else:
		await _act()

func _act() -> void:
	dev("god")
	dev("power")
	dev("freeze", {"on": true})
	await wait(0.5)
	check(await until(func() -> bool: return ctx.players.size() >= 1, 45.0), "a guest came")
	await wait(9.0) # it still has to build the map
	hold("move_forward", true)
	await wait(0.7)
	hold("move_forward", false)
	await press("jump")
	await wait(0.8)
	await press("fire")
	await wait(0.4)
	await press("reload")
	await wait(1.2)
	hold("move_forward", true)
	hold("sprint", true)
	await wait(0.5)
	await press("slide", 0.5)
	hold("sprint", false)
	hold("move_forward", false)
	await wait(0.5)
	await press("melee")
	await wait(0.6)
	await press("grenade")
	await wait(0.8)
	await press("blip")
	await wait(0.8)
	await press("dance")
	await wait(1.0)
	await shot("own_dance_a")
	await wait(1.2)
	await shot("own_dance_b")
	await wait(2.2)
	for it: Dictionary in ctx.grid.items.values():
		if it.get("kind") == "chair" or it.get("kind") == "toilet":
			await tp(ctx.grid.free_spot((it["pos"] as Vector3) + Player.facing_of(it) * 1.1, 0.4))
			look_at((it["pos"] as Vector3) + Vector3.UP * 0.6)
			await wait(0.8)
			ctx.send({"t": "use", "id": it["id"]})
			await wait(2.0)
			await shot("own_" + str(it["kind"]))
			ctx.send({"t": "use", "id": it["id"]})
			await wait(1.0)
	dev("god")
	dev("freeze", {"on": false})
	dev("spawn", {"n": 12, "ty": "runner"})
	check(await until(func() -> bool: return ctx.player.down, 25.0), "I went down")
	await wait(1.0)
	await shot("own_down")
	dev("killall") # not frozen: the clock of the wounded would stand still too
	check(await until(func() -> bool: return ctx.player.dead, 55.0), "I died")
	for i: int in 5:
		await shot("own_dead_%d" % i)
		await wait(0.7)

func _watch() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game")
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	dev("god")
	check(await until(func() -> bool: return ctx.players.size() >= 1, 5.0), "I see the host")
	ctx.hud.visible = false
	ctx.weapons.view.visible = false
	var pics: Array[PackedByteArray] = []
	_t0 = Time.get_ticks_msec()
	var t0: int = _t0
	while App.state == "game" and Time.get_ticks_msec() - t0 < 100000:
		if ctx.players.is_empty():
			break
		var q: PView = ctx.players.values()[0]
		if not q.has("DOWN"):
			_down_t = _time()
		var f := Vector3(-sin(q.yaw), 0.0, -cos(q.yaw))
		var r := Vector3(cos(q.yaw), 0.0, -sin(q.yaw))
		if ctx.player.pos.distance_to(q.pos) > 9.0:
			ctx.player.teleport(q.pos - f * 2.0, q.yaw, 0.0)
		var head: Vector3 = q.pos + Vector3(0, 1.4, 0)
		var way: Vector3 = (f * 2.6 + r * 1.6 + Vector3.UP * 0.3).normalized()
		var reach: float = ctx.grid.ray(head, way, 3.6)
		if reach < 1.6:
			way = (-f * 2.6 + r * 1.6 + Vector3.UP * 0.3).normalized()
			reach = ctx.grid.ray(head, way, 3.6)
		camera(head + way * (minf(reach, 3.3) - 0.25), q.pos + Vector3(0, 0.95, 0), 70.0)
		await RenderingServer.frame_post_draw
		if Time.get_ticks_msec() - _last >= 250 and _time() - _down_t < 3.0:
			_last = Time.get_ticks_msec()
			var img: Image = get_viewport().get_texture().get_image()
			img.resize(640, 360)
			pics.append(img.save_jpg_to_buffer(0.88))
	var dir: String = ProjectSettings.globalize_path("res://.shots/creatures_two")
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in pics.size():
		FileAccess.open(dir.path_join("%03d.jpg" % i), FileAccess.WRITE).store_buffer(pics[i])
	print("[scenario] %d frames" % pics.size())

func _time() -> float:
	return (Time.get_ticks_msec() - _t0) * 0.001
