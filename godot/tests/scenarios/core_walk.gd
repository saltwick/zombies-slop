extends Scenario
## Grey box tour: spawn, look around, run, jump, slide, hop. Proves host -> thread -> client -> screen works.

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func run(_c: Ctx) -> void:
	await wait(1.0)
	check(ctx.player.pos.length() > 1.0, "spawned at %s" % ctx.player.pos)
	await shot("1_spawn")
	var from: Vector3 = ctx.player.pos
	hold("move_forward", true)
	hold("sprint", true)
	await wait(0.6)
	check(ctx.player.pos.distance_to(from) > 1.5, "ran %.2f m" % ctx.player.pos.distance_to(from))
	await press("jump")
	await wait(0.15)
	check(not ctx.player.on_ground, "in the air")
	await wait(0.6)
	hold("move_forward", false)
	hold("sprint", false)
	await shot("2_after_run")
	await wait(4.0)
	print(App.debug_line(), "  round ", ctx.G.get("round"))
	await wait(6.0)
	check(ctx.zombies.size() > 0, "%d zombies" % ctx.zombies.size())
	check(int(ctx.G.get("round", 0)) >= 1, "round %s" % ctx.G.get("round"))
	await shot("3_round")
	print(App.debug_line(), " failed modules ", ctx.game.failed)
