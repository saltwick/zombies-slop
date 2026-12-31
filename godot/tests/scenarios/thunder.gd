extends "res://tests/scenarios/spells_play.gd"
## Thunder over fire and water on the floor, then all round, from my eyes or --view=side. --only=plain,thunder,surround (plain = nothing on the floor). Frames as in spells_reel.

func run(c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	at = _fwd(5.0, 2.6)
	await tp(at, yaw)
	dev("calm", {"on": true})
	await wait(5.0) # until the round's banner is gone
	for n: String in Args.text("only", "thunder,surround").split(","):
		await _crowd(12, "walker")
		dev("forget")
		await wait(0.1)
		dev("spell", {"id": "thunder", "slot": 0, "with": PLAYS.get(n, ["", []])[1]})
		check(await until(func() -> bool: return c.abilities.carries("thunder"), 3.0), "carries it")
		await _fresh("thunder")
		if n != "plain":
			_aim(3.4, -1.7, 0.0)
			dev("surf", {"kind": "fire", "r": 1.1})
			await wait(0.1)
			_aim(3.4, 1.7, 0.0)
			dev("surf", {"kind": "water", "r": 1.3})
		await wait(0.3)
		_aim(7.0, 0.0, 0.2)
		dev("freeze", {"on": false})
		if Args.text("view", "me") == "side":
			c.player.free_cam = true
			camera(_fwd(-1.5, 2.2) + Vector3(0, 2.8, 0), _fwd(5.0) + Vector3(0, 0.6, 0), 80.0)
		var got: Array = []
		var on: Callable = func(e: Dictionary) -> void: got.append(e.get("kind"))
		c.on("react", on)
		await film("thunder_" + n, 2.6, [[0.25, func() -> void: _press("thunder", 0.08)]])
		check(n == "plain" or got.has("fanned_flames") and got.has("splash"), "fire and water: %s" % [got])
		camera(Vector3.INF)
		c.player.free_cam = false
		await wait(0.4)
