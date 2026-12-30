extends Scenario
## A second client for resort_rides: jumps off the board for the camera of the host, or stands in the steam and needs help.
## tools/run.sh --scenario=resort_rides_guest --to=localhost:8285 --part=friend|rescue

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	App.join(Args.text("to", "localhost:8285"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game (%s)" % App.state)
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	check(await until(func() -> bool: return ctx.G["pumps"]["pump_blue"] == true and ctx.G["pumps"]["boiler"] == true, 20.0), "I got the pumps that run")
	await wait(1.0)
	for one: String in Args.text("part", "friend").split("+"):
		await call("_" + one)

func _friend() -> void:
	var pulls: Array = [0]
	ctx.on("tp", func(_e: Dictionary) -> void: pulls[0] += 1)
	for i: int in 3:
		await tp(Vector3(30.2, 4, 9), -PI * 0.5)
		await wait(1.0)
		hold("move_forward", true)
		await until(func() -> bool: return ctx.player.pos.x > 34.8, 3.0)
		press("jump")
		await wait(2.2)
		hold("move_forward", false)
		check(pulls[0] == 0 and ctx.player.pos.x > 41.0, "jump %d: landed at %s, pulled back %d times" % [i, ctx.player.pos, pulls[0]])
		await wait(1.5)

func _rescue() -> void:
	await tp(Vector3(8, 4, 53), -PI * 0.5)
	look_at(Vector3(11, 5.4, 51))
	check(await until(func() -> bool: return ctx.G["surges"]["steam"]["s"] == "run", 40.0), "steam")
	await wait(2.0)
	await shot("guest_in_steam")
	check(await until(func() -> bool: return ctx.player.down, 9.0), "I went down")
	await shot("guest_down")
	check(await until(func() -> bool: return not ctx.player.down, 25.0), "somebody picked me up")
	await wait(1.0)
