extends Scenario
## A guest in its own process: tools/run.sh --quick --port=8437 in one window, --scenario=core_join --to=localhost:8437 in another.

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	var why: Array[String] = [""]
	App.join_failed.connect(func(text: String) -> void: why[0] = text)
	App.join(Args.text("to", "localhost:8437"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 25.0), "in the running game (state %s) %s" % [App.state, why[0]])
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	check(await until(func() -> bool: return ctx.players.size() >= 1, 3.0), "I see the host")
	await wait(1.5)
	if ctx.players.size() > 0:
		look_at((ctx.players.values()[0] as PView).pos + Vector3(0, 1.0, 0))
	await wait(0.4)
	await shot("guest_view")
	print(App.debug_line())
	check(ctx.player.pos.length() > 1.0, "at a spawn point %s" % ctx.player.pos)
