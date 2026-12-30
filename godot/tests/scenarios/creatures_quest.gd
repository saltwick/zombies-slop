extends Scenario
## The moments of the main quest: flip-flop, giving back, souls, dials, plughole, trip down, win. Pictures as the player sees them.

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func item(kind: String, n: int = 0) -> Dictionary:
	return ctx.grid.items.values().filter(func(i: Dictionary) -> bool: return i.get("kind") == kind)[n]

func stand(it: Dictionary, far: float = 3.4, side: float = 0.0) -> void:
	var f: Vector3 = Player.facing_of(it)
	var at: Vector3 = (it["pos"] as Vector3) + f * far + Vector3(f.z, 0, -f.x) * side
	at = ctx.grid.free_spot(at, 0.4)
	await tp(at)
	look_at((it["pos"] as Vector3) + Vector3.UP * 1.0)
	await wait(0.3)

func strip(id: String, n: int, gap: float) -> void:
	for i: int in n:
		await shot("%s_%d" % [id, i])
		await wait(gap)

func run(_c: Ctx) -> void:
	dev("god")
	dev("power")
	dev("doors")
	dev("freeze", {"on": true})
	await wait(3.0)
	check(await until(func() -> bool: return int(ctx.G["quest"]["step"]) == 1, 4.0), "step 1")
	var runes: Array = ctx.G["runes"]
	check(not runes.is_empty(), "flip-flops lie about")
	var r: Dictionary = runes[0]
	var at: Vector3 = ctx.grid.free_spot((r["pos"] as Vector3) + Vector3(1.2, 0, 1.2), 0.4)
	at.y = (r["pos"] as Vector3).y
	await tp(at)
	look_at(r["pos"])
	await wait(0.6)
	ctx.send({"t": "use", "id": r["id"]})
	await strip("1_rune", 4, 0.08)
	check(int(ctx.G["quest"]["held"]) == 1, "one in the pocket")
	var shrine: Dictionary = item("shrine")
	await stand(shrine, 2.4)
	ctx.send({"t": "use", "id": shrine["id"]})
	await strip("2_give", 6, 0.12)
	dev("story", {"n": 2})
	await wait(1.0)
	dev("freeze", {"on": false})
	dev("spawn", {"n": 8, "ty": "walker"})
	for i: int in 14:
		ctx.emit("soul", {"from": (shrine["pos"] as Vector3) + Vector3(randf_range(-5, 5), 0, randf_range(1, 6)), "to": shrine["pos"]})
		await wait(0.1)
		if i in [4, 9, 13]:
			await shot("3_souls_%d" % i)
	dev("freeze", {"on": true})
	dev("killall")
	dev("story", {"n": 3})
	await wait(0.15)
	await strip("4_full", 3, 0.2)
	var dial: Dictionary = item("dial")
	await stand(dial, 2.6)
	ctx.send({"t": "use", "id": dial["id"]})
	await strip("5_dial", 5, 0.05)
	var hole: Dictionary = item("portal")
	await stand(hole, 7.0)
	dev("story", {"n": 4})
	await strip("6_open", 6, 0.3)
	await stand(hole, 2.6)
	ctx.send({"t": "use", "id": hole["id"]})
	await until(func() -> bool: return int(ctx.G["quest"]["step"]) == 5, 3.0)
	await strip("7_down", 7, 0.08)
	await wait(4.0)
	await shot("7_rise")
	dev("story", {"n": 6})
	await wait(1.0)
	await strip("8_win", 5, 0.6)
