extends Scenario
## tools/restart_soak.sh. A real loopback guest, with no second renderer.
var guest: NetClient
var joins := 0
var drop_at := 0
var games := 0
var cancels := 0

# Start here so the runner's suspended run(ctx) call never holds the first world.
func needs_game() -> bool:
	return false

func options() -> Dictionary:
	return {"map": "resort", "seed": 16, "dev": true}

func _ready_game(c: Ctx) -> void:
	ctx = c
	ctx.dev = true
	ctx.player.auto = true

func _process(dt: float) -> void:
	if not App.server or not App.server.port:
		_drop()
		return
	if not guest:
		guest = NetClient.new()
		guest.joined.connect(_joined)
		guest.start_remote("ws://127.0.0.1:%d" % App.server.port, {"name": "Soak"})
		drop_at = Time.get_ticks_msec() + 3000
	guest.poll(dt)
	if Time.get_ticks_msec() > drop_at:
		_drop()

func _joined(_id: int) -> void:
	joins += 1
	drop_at = Time.get_ticks_msec() + 240

func _drop() -> void:
	if guest:
		guest.quit()
		guest = null

func _busy() -> void:
	dev("god")
	dev("round", {"n": 6})
	dev("power")
	dev("doors")
	dev("spawn", {"n": 24, "ty": "runner"})
	dev("spell", {"id": "fireball"})
	ctx.send({"t": "cast", "spell": "fireball", "o": ctx.player.eye_pos(), "d": Vector3.FORWARD})
	ctx.send({"t": "cast", "a": "release", "spell": "fireball", "o": ctx.player.eye_pos(), "d": Vector3.FORWARD})
	if ctx.G.map == "resort":
		dev("pumps", {"on": true})
		dev("surge", {"id": "wave", "go": true})
		await tp(Vector3(17, 8, 24.2), 0.0)
		hold("move_forward", true)
		await until(func() -> bool: return ctx.player.mover.tube.riding(), 0.9)
		hold("move_forward", false)
	elif ctx.G.map == "classic":
		dev("story", {"n": 51})
		dev("bossmove", {"w": "wave"})
	await wait(0.4)
	print("[soak] game %d %s, joins %d, cancels %d, %d MB, %d nodes (%d loose), %d resources, %d zombies, riding %s, boss %s" % [
		games, ctx.G.map, joins, cancels, int(Performance.get_monitor(Performance.MEMORY_STATIC)) >> 20,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), ctx.zombies.size(), ctx.player.mover.tube.riding(), ctx.G.get("boss") != null])

func _over() -> bool:
	dev("over")
	return await until(func() -> bool: return App.state == "over")

func _building() -> bool:
	return App._loading != null and App._loading.thread.is_alive()

func run(_unused: Ctx) -> void:
	App.game_ready.connect(_ready_game)
	App.quick_play(options())
	if not await until(func() -> bool: return ctx != null and App.state == "game", 60.0):
		check(false, "first load")
		return
	await wait(0.5)
	var end := 1000 * Args.num("seconds", 75)
	while true:
		games += 1
		await _busy()
		var old := ctx.get_instance_id()
		var previous: WeakRef = weakref(ctx)
		var step := games % 5
		if Time.get_ticks_msec() >= end:
			App.quick_play(options())
			check(await until(_building), "quit during a build")
			break
		if step == 1:
			dev("layout", {"group": "pool", "option": "frozen" if ctx.layout.picks.pool == "drained" else "drained"})
		elif step == 0:
			App.quick_play(options())
			check(await until(_building), "leave during a build")
			_drop()
			App.leave()
			cancels += 1
			App.quick_play(options())
		else:
			if not await _over():
				check(false, "game over")
				break
			if step != 2:
				App.to_lobby()
				if not await until(func() -> bool: return App.state == "lobby"):
					check(false, "back to lobby")
					break
				App.set_lobby("map", "classic" if step == 3 else "big")
			App.start()
		if not await until(func() -> bool: return App.state == "game" and App.ctx != null and App.ctx.get_instance_id() != old, 30.0):
			check(false, "start after step %d" % step)
			break
		check(previous.get_ref() == null, "released context %d" % games)
	set_process(false)
	_drop()
	check(joins > 0 and games >= 5 and cancels > 0, "%d restarts, %d guest welcomes, %d cancelled loads" % [games - 1, joins, cancels])
	if fails.is_empty():
		App.request_quit()
