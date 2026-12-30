extends Scenario
## The Big Slide with a real guest. The host rides (--port=8287), the guest films it from the hall and from inside (--to=localhost:8287), then rides too.
## Guest frames: .shots/slide_two/NN.png

func options() -> Dictionary:
	return {"map": "resort", "seed": 19}

func needs_game() -> bool:
	return not Args.has("to")

func run(_c: Ctx) -> void:
	if Args.has("to"):
		await _watch()
	else:
		await _act()

func _ride() -> float:
	await tp(Vector3(17, 8, 24.0), 0.0)
	hold("move_forward", true)
	await until(func() -> bool: return ctx.player.mover.tube.riding(), 4.0)
	hold("move_forward", false)
	var t0: float = ctx.time
	await until(func() -> bool: return not ctx.player.mover.tube.riding(), 12.0)
	return ctx.time - t0

func _act() -> void:
	ctx.player.auto = true
	dev("god")
	dev("power")
	dev("freeze", {"on": true})
	check(await until(func() -> bool: return ctx.players.size() >= 1, 60.0), "a guest came")
	await wait(26.0) # it still has to build the map
	for k: int in 2:
		print("[scenario] host ride %.2f s" % await _ride())
		await wait(1.5)
	# now the guest rides: where do I see it?
	var worst: float = 0.0
	var seen: int = 0
	var said: float = 0.0
	var end: float = ctx.time + 22.0
	var q: SlidePath = ctx.grid.slides[0]
	while ctx.time < end and not ctx.players.is_empty():
		var p: PView = ctx.players.values()[0]
		var n: Vector2 = q.nearest(p.pos)
		if ctx.time > said:
			said = ctx.time + 1.0
			print("[scenario] t %.0f guest at %s flags %d, %.1f m along" % [ctx.time, p.pos, p.flags, n.x])
		if p.has("SLIDE") and n.x > 1.0 and n.x < q.length - 1.0 and p.pos.y > 0.4:
			seen += 1
			worst = maxf(worst, n.y - q.r)
		await get_tree().process_frame
	check(seen > 60 and worst < 0.15, "the host saw the guest in the tube in %d frames, at most %.2f m outside the wall line" % [seen, worst])

func _watch() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 60.0), "in the running game")
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	dev("god")
	check(await until(func() -> bool: return ctx.players.size() >= 1, 5.0), "I see the host")
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	await tp(Vector3(41, 0, 33))
	var q: SlidePath = ctx.grid.slides[0]
	var n: int = 0
	var last: int = 0
	var far: float = 0.0
	var start: int = Time.get_ticks_msec()
	while n < 9 and Time.get_ticks_msec() - start < 34000 and not ctx.players.is_empty():
		var p: PView = ctx.players.values()[0]
		var s: float = q.nearest(p.pos).x
		if p.has("SLIDE") and q.nearest(p.pos).y < q.r + 0.3:
			if s > 1.0 and s < q.length - 1.0:
				far = maxf(far, q.nearest(p.pos).y - q.r)
			ctx.player.free_cam = true
			if n % 3 == 2:
				ctx.camera.look_at_from_position(Vector3(44, 2.0, 15), Vector3(34, 3.4, 20))
			else:
				var by: float = clampf(s + (3.2 if n % 3 == 0 else -2.8), 0.4, q.length)
				ctx.camera.look_at_from_position(q.at(by) + q.up(by) * 0.5, p.pos + q.up(s) * 0.7)
			ctx.camera.fov = 75.0
			if Time.get_ticks_msec() - last > 420:
				last = Time.get_ticks_msec()
				await shot("%02d" % n)
				n += 1
		await get_tree().process_frame
	check(n >= 9 and far < 0.15, "%d pictures of the host in the tube, at most %.2f m outside the wall line" % [n, far])
	ctx.player.free_cam = false
	await wait(12.0) # the host rides twice
	print("[scenario] guest rides at %.0f" % ctx.time)
	print("[scenario] guest ride %.2f s" % await _ride())
	await wait(0.6)
	check(ctx.player.pos.y < 1.0 and ctx.player.pos.x > 34.0, "the server lets the guest out in the hall: %s" % ctx.player.pos)
	await wait(1.0)
