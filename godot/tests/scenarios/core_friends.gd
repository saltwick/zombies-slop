extends Scenario
## Other players as I see them: standing, running, downed with the cross, chair, dance, name tags. Uses bots from the sim.

func options() -> Dictionary:
	return {"map": "classic", "seed": 5, "bots": 3}

func run(_c: Ctx) -> void:
	await wait(2.0)
	check(ctx.players.size() >= 3, "%d friends" % ctx.players.size())
	var q: PView = ctx.players.values()[0]
	for i: int in 3:
		q = ctx.players.values()[mini(i, ctx.players.size() - 1)]
		var f := Vector3(-sin(q.yaw), 0.0, -cos(q.yaw))
		camera(q.pos + f * 2.6 + Vector3(0.6, 1.5, 0.4), q.pos + Vector3(0, 1.0, 0))
		await frames(3)
		await shot("friend_%d" % i)
	# poses, forced on the views so that no rule is in the way
	var poses: Array = [["down", int(E.F["DOWN"])], ["slide", int(E.F["SLIDE"])], ["aim", int(E.F["ADS"])]]
	var force: Array[int] = [0]
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		if force[0] != 0:
			q.flags = force[0])
	for pose: Array in poses:
		force[0] = pose[1]
		var end: int = Time.get_ticks_msec() + 700
		while Time.get_ticks_msec() < end:
			(q.body as RemotePlayer)._row = ctx.row(q.id).merged({"rev": 0.6, "bleed": 30.0}, true)
			(q.body as RemotePlayer)._row_t = 1.0
			camera(q.pos + Vector3(2.4, 1.6, 2.4), q.pos + Vector3(0, 0.8, 0))
			await frames(1)
		await shot("pose_" + pose[0])
	force[0] = 0
	ctx.emit("emote", {"pid": q.id, "e": "dance"})
	await wait(0.6)
	camera(q.pos + Vector3(2.4, 1.6, 2.4), q.pos + Vector3(0, 0.8, 0))
	await frames(2)
	await shot("pose_dance")
	camera(Vector3.INF)
	await press("dance")
	await wait(0.8)
	check(ctx.player.dancing, "I dance")
	await shot("me_dancing")
