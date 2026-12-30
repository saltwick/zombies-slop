extends "res://tests/scenarios/creatures_crowd.gd"
## Every weapon tier in the hands (--guns=pistol,ak,pump), then Smite aimed at the chest of a zombie: it has to land at its feet.

func run(_c: Ctx) -> void:
	dev("god")
	dev("power")
	dev("freeze", {"on": true})
	await wait(1.6)
	ctx.player.auto = true
	for w: String in Args.text("guns", "pistol,smg,deagle").split(","):
		for t: int in 6:
			dev("give", {"w": w, "tier": t})
			await wait(1.0)
			await shot("%s_%d" % [w, t])
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	var o: Vector3 = ctx.player.pos
	var most: float = 0.0
	for i: int in 36: # the longest free line from here
		var way := Vector3(-sin(i * TAU / 36.0), 0, -cos(i * TAU / 36.0))
		var free: float = ctx.grid.ray(o + Vector3.UP * 0.9, way, 30.0)
		if free > most:
			most = free
			ctx.player.yaw = i * TAU / 36.0
	print("[tier_look] free line: %.1f m" % most)
	for far: float in [most * 0.35, most * 0.75]:
		clear()
		var at: Vector3 = o + Vector3(-sin(ctx.player.yaw), 0, -cos(ctx.player.yaw)) * far
		at.y = ctx.grid.floor_at(at + Vector3.UP * 0.5)
		add("walker", at, 900)
		await wait(0.3)
		look_at(at + Vector3.UP * 1.1)
		await frames(2)
		var plain: Dictionary = AbilityRules.aim_spot(ctx.grid, ctx.abilities.eye(), ctx.abilities.look(), 25.0)
		ctx.abilities._look_for("smite")
		var got: Vector3 = ctx.abilities.spot["pos"]
		check(got.distance_to(at) < 0.3, "smite at the chest of a zombie %.0f m away lands %.2f m from it (before: %.2f m)" % [far, got.distance_to(at), plain["pos"].distance_to(at)])
