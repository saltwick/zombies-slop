extends Scenario
## Everything the F key does: door, chair, helping a friend up. Then going down myself and watching the others.
## --part=shop or --part=friend runs one half.

func options() -> Dictionary:
	return {"map": "classic", "seed": 5, "bots": 2}

## Stands in front of a thing with a free spot and looks at it.
func _go_to(at: Vector3, height: float = 1.0) -> bool:
	for r: float in [1.3, 1.7, 2.1, 3.0, 3.6]:
		for i: int in 16:
			var p: Vector3 = at + Vector3(sin(i * TAU / 16.0), 0.0, cos(i * TAU / 16.0)) * r
			p.y = ctx.grid.floor_at(at + Vector3(0, 0.6, 0))
			if is_finite(p.y) and not ctx.grid.blocked(p, 0.45) and ctx.grid.node_at(p + Vector3(0, 0.5, 0)) >= 0:
				await tp(p)
				look_at(at + Vector3(0, height, 0))
				await wait(0.25)
				return true
	return false

func _target() -> String:
	return str(ctx.interact.target.get("type", ""))

func run(_c: Ctx) -> void:
	dev("god")
	dev("points", {"n": 20000})
	await wait(0.5)
	if Args.text("part", "shop") == "shop":
		await _shop()
	if Args.text("part", "friend") == "friend":
		await _friend()

func _shop() -> void:
	dev("freeze")
	await wait(0.3)
	# a door
	var door: Dictionary = ctx.grid.doors.values()[0]
	print("[scenario] door ", door["id"], " at ", door["pos"], " size ", door.get("size"), " found a place: ", await _go_to(door["pos"]), " me ", ctx.player.pos)
	check(_target() == "door", "door offered: %s" % ctx.interact.target.get("prompt", {}))
	await shot("1_door")
	await press("interact")
	check(await until(func() -> bool: return ctx.grid.open.has(door["id"]), 2.0), "door opens")
	# the chair
	for it: Dictionary in ctx.grid.items.values():
		if it["kind"] == "chair":
			await _go_to(it["pos"], 0.6)
	check(ctx.interact.target.get("prompt", {}).get("key") == "prompt_chair", "chair offered: %s" % ctx.interact.target.get("prompt", {}))
	await press("interact")
	check(await until(func() -> bool: return ctx.player.seated, 2.0), "I sit")
	await wait(0.6)
	await shot("2_chair")
	await press("jump", 0.2)
	check(await until(func() -> bool: return not ctx.player.seated, 2.0), "and stand up again")
	check(not ctx.grid.blocked(ctx.player.pos, 0.35), "in a free place")
	dev("freeze")

func _friend() -> void:
	dev("round", {"n": 22})
	dev("spawn", {"n": 20})
	var lying: Callable = func() -> PView:
		for v: PView in ctx.players.values():
			if ctx.row(v.id).get("down", false):
				return v
		return null
	check(await until(func() -> bool: return lying.call() != null, 30.0), "somebody goes down")
	dev("freeze")
	var q: PView = lying.call()
	if q == null:
		return
	await _go_to(q.pos, 0.3)
	check(_target() == "revive", "revive offered")
	hold("interact", true)
	await wait(1.2)
	await shot("3_revive")
	print("[scenario] reviving ", ctx.interact.reviving, " target ", ctx.interact.target, " row ", ctx.row(q.id).get("rev"), " bleed ", ctx.row(q.id).get("bleed"), " my flags ", ctx.me.get("down"))
	check(await until(func() -> bool: return not ctx.row(q.id).get("down", true), 4.0), "friend is up")
	hold("interact", false)
	# and now me
	dev("freeze")
	dev("god")
	check(await until(func() -> bool: return ctx.player.down, 30.0), "I go down")
	await wait(0.5)
	await shot("4_down")
	dev("freeze") # the bots stay alive while I run out of time
	check(ctx.players.values().any(func(v: PView) -> bool: return not ctx.row(v.id).get("down", false)), "a bot still stands")
	if await until(func() -> bool: return ctx.player.dead or App.state == "over", 60.0) and App.state != "over":
		await wait(0.5)
		check(ctx.player.spectating >= 0, "I watch the others")
		await shot("5_spectate")
