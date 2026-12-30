extends Scenario
## The real game: draw, shoot, reload, aim, knife, grenade against real zombies, with pictures and frame times.

func options() -> Dictionary:
	return {"round": 6}

func run(c: Ctx) -> void:
	var w: Weapons = c.weapons
	check(w != null, "weapons module is there")
	dev("god")
	dev("weapon", {"w": "ak", "tier": 3})
	check(await until(func() -> bool: return w.current == "ak", 4.0), "the server hands me an ak")
	await wait(1.0)
	await shot("1_hip")
	dev("spawn", {"n": 12, "ty": "walker"})
	await wait(2.5)
	var kills: int = int(c.me.get("kills", 0))
	hold("ads", true)
	await wait(0.4)
	await shot("2_aim")
	var worst: float = 0.0
	for i: int in 240:
		var best: ZView = w.hits.pick(c.player.eye_pos(), c.player.look_dir(), 60.0, -1.0)
		if best:
			look_at(best.pos + Vector3.UP * best.height * 0.75)
		if i == 30:
			hold("fire", true)
		if i == 60:
			hold("fire", false)
		if i == 90 or i == 150:
			hold("fire", true)
		if i == 140:
			hold("fire", false)
		if i == 100:
			await shot("3_shooting")
		await get_tree().process_frame
		if i != 101: # the picture itself
			if c.dt > 0.03:
				print("[scenario] slow frame %d: %.0f ms" % [i, c.dt * 1000.0])
			worst = maxf(worst, c.dt)
	hold("fire", false)
	hold("ads", false)
	print("[scenario] worst frame while shooting %.1f ms, kills %d" % [worst * 1000.0, int(c.me.get("kills", 0)) - kills])
	await wait(0.3)
	await press("reload")
	await wait(w.reload_total * 0.24)
	await shot("4_reload")
	await wait(w.reload_total)
	check(w.slots.active().full(), "magazine is full")
	await press("melee")
	await wait(0.12)
	await shot("5_slash")
	await wait(0.7)
	await press("slot4")
	await wait(1.2)
	await shot("6_knife")
	check(await until(func() -> bool: return c.me.get("kout", false), 2.0), "the server knows the knife is out")
	await press("next_weapon")
	await wait(0.6)
	hold("grenade", true)
	await wait(0.35)
	await shot("7_cook")
	hold("grenade", false)
	await wait(0.15)
	await shot("7_grenade")
	await wait(1.0)
	var d: Vector3 = c.player.look_dir() # nose against a wall
	var far: float = c.grid.ray(c.player.eye_pos(), Vector3(d.x, 0, d.z).normalized(), 40.0)
	await tp(c.player.pos + Vector3(d.x, 0, d.z).normalized() * maxf(0.0, far - 0.5))
	await wait(0.4)
	await shot("8_wall")
