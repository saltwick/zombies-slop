extends Scenario
## A second client that joins the running resort_fun and watches the jackpot: --scenario=resort_fun_guest --to=localhost:8281

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	App.join(Args.text("to", "localhost:8281"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game (%s)" % App.state)
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	check(ctx.G.get("bar", {}).has("roof_bar") and ctx.G.get("reels", {}).size() == 3, "I got the bar and the machines")
	await tp(Vector3(20.4, 0, 43.6), 0.0)
	look_at(Vector3(24, 1.3, 39.5))
	var spit: Callable = func() -> bool: return (ctx.G["reels"] as Dictionary).values().any(func(m: Dictionary) -> bool: return m["s"] == "spit")
	check(await until(spit, 60.0), "a machine pays out")
	await wait(4.2)
	await shot("guest_sees_jackpot")
	var drops: Array = ctx.G["drops"]
	check(drops.size() > 2, "I see %d things on the floor" % drops.size())
	await wait(1.0)
