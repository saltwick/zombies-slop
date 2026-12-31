extends Scenario
## tools/run.sh --dev --scenario=slide_restart --port=8407 [--guest] [--tag=after]

const DevPanel := preload("res://ui/dev/dev_host.gd")

var host: NetClient

func needs_game() -> bool:
	return not Args.has("guest")

func _process(dt: float) -> void:
	if host:
		host.poll(dt)

func options() -> Dictionary:
	return {"map": "resort", "seed": 5, "dev": true}

func run(_c: Ctx) -> void:
	if Args.has("guest"):
		var server := GameServer.new()
		add_child(server)
		host = NetClient.new()
		host.start_local(server.host_private(options()), {"name": "Host"})
		check(server.listen(Args.num("port", 8407)), "listen")
		check(await until(func() -> bool: return host.in_game), "local host ready")
		App.join("ws://127.0.0.1:%d" % server.port, {"lan": true, "name": "Guest"})
		check(await until(func() -> bool: return App.state == "lobby" and not App.is_leader), "guest in lobby")
		host.send({"t": "start"})
		if await until(func() -> bool: return App.ctx != null and App.state == "game", 60.0):
			ctx = App.ctx
			await _switch()
		else:
			check(false, "guest loaded")
		App.leave()
		host.quit()
		host = null
		server.shutdown()
		return
	ctx.player.auto = true
	dev("god")
	var q: SlidePath = ctx.grid.slides[0]
	check(q.is_jammed(ctx.grid), "duck in place")
	await tp(Vector3(17, 8, 24.2), 0.0)
	ctx.player.pitch = -0.18
	await wait(0.4)
	await shot(Args.text("tag") + "_approach")
	hold("move_forward", true)
	await wait(0.64)
	await shot(Args.text("tag") + "_walk")
	await wait(1.0)
	hold("move_forward", false)
	await wait(0.35)
	check(ctx.player.pos.z > 22.0, "stops outside duck at %s" % ctx.player.pos)
	await shot(Args.text("tag") + "_stop")
	await _switch()

func _switch() -> void:
	await _restart("waxed")
	check(ctx.layout.picks.slide == "waxed", "waxed slide selected")
	await tp(Vector3(17, 8, 24.2), 0.0)
	hold("move_forward", true)
	check(await until(func() -> bool: return ctx.player.mover.tube.riding(), 3.0), "enter the cleared slide")
	hold("move_forward", false)
	(host if host else App.net).send({"t": "dev", "cmd": "over"})
	check(await until(func() -> bool: return App.state == "over"), "game over")
	(host if host else App.net).send({"t": "restart"})
	await _restart("again")

func _restart(option: String) -> void:
	var old := ctx.get_instance_id()
	var panel: CanvasLayer
	if option != "again" and not host and Args.panel():
		panel = DevPanel.ensure(get_tree())
		panel.open("maps")
		var win: Control = panel.window
		win.select("resort")
		win.page().fixed = ctx.layout.picks.duplicate(true)
		win.page().fixed.slide = option
		win.refresh_detail()
		await frames(4)
		var pressed := false
		for button: Button in win._detail.find_children("*", "Button", true, false):
			if button.text == "Restart with this option" and not button.disabled:
				win._detail.ensure_control_visible(button)
				await frames(3)
				await shot(Args.text("tag") + "_panel")
				button.pressed.emit()
				pressed = true
				break
		check(pressed, "restart button on Maps page")
	elif option != "again":
		(host if host else App.net).send({"t": "dev", "cmd": "layout", "panel": true, "group": "slide", "option": option})
	if not await until(func() -> bool: return App.state == "game" and App.ctx != null and App.ctx.get_instance_id() != old, 50.0):
		check(false, "restart " + option)
		return
	ctx = App.ctx
	if panel:
		panel.close()
	ctx.player.auto = true
	await wait(0.6)
	check(not ctx.player.mover.tube.riding() and ctx.player.mover.grid == ctx.grid, "fresh mover on the new grid")
	var spawn: Vector3 = ctx.grid.spawns.players[1 if host else 0]
	spawn.y = ctx.grid.floor_at(spawn)
	check(not ctx.me.down and not ctx.me.dead, "alive at spawn")
	check(ctx.player.pos.distance_to(spawn) < 1.0, "%s starts at %s, expected %s" % [option, ctx.player.pos, spawn])
	await shot(Args.text("tag") + "_" + option)
