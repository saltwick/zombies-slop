extends Scenario
## Somebody who joins in the middle of a round buys over the wire: tools/run.sh --dev --quick --map=resort --port=8313 in one window,
## --scenario=buy_guest --to=localhost:8313 in another. Real key, real network: do the ids fit, and how long until the host has answered?

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	App.join(Args.text("to", "localhost:8313"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game")
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	var keys := PlayKeys.new()
	add_child(keys)
	dev("god")
	dev("power")
	dev("points", {"n": 60000})
	dev("round", {"n": 5})
	await wait(1.5)
	check(not Rules.quiet(ctx.G), "a round is on")
	for job: Array in [["altar", 1], ["bench", 1], ["bench", 2], ["tutor", 0]]:
		var it: Dictionary = ctx.grid.items_of(job[0])[0]
		await tp(it["pos"] + it["facing"] * 2.0)
		await wait(0.3)
		var at: Vector3 = Spots.places(it, Spots.of(it, ctx.G, SpotAim.me_of(ctx), ctx.stats).size())[job[1]]
		look_at(at)
		await wait(0.3)
		var want: String = str((ctx.interact.target.get("offer", {}) as Dictionary).get("id", "nothing"))
		var had: int = int(ctx.me["points"])
		var view: SpotsView = null
		for n: Node in ctx.scene.find_children("*", "SpotsView", true, false):
			view = n
		if view:
			view.answer = -1.0
		await keys.tap("interact")
		var ok: bool = await until(func() -> bool: return int(ctx.me["points"]) < had, 2.0)
		check(ok and not ctx.menu_open(), "%s %d: %s for %d, the host answered after %.3f s" % [it["id"], job[1], want, had - int(ctx.me["points"]), view.answer if view else -1.0])
		await wait(0.3)
	await shot("guest")
