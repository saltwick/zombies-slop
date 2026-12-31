extends Scenario
## --map=big --look=dark

func options() -> Dictionary:
	return {"map": "big", "seed": 4}

func run(c: Ctx) -> void:
	await wait(1.0)
	for cmd: String in ["god", "doors", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	await wait(0.5)
	var deck := c.grid.carousel
	await tp(Vector3(39, 0, 54.4))
	look_at(deck.center + Vector3.UP * 1.3)
	await wait(0.7)
	await shot("01_approach")
	hold("move_forward", true)
	await until(func() -> bool: return c.player.pos.distance_to(deck.center) < 2.75, 2.0)
	hold("move_forward", false)
	await wait(0.3)
	check(deck.holds(c.player.pos), "walked aboard")
	c.player.yaw += 0.63
	c.player.pitch = -0.19
	var start := c.player.pos
	var yaw := c.player.yaw
	var initial := c.carousel_angle()
	dev("power")
	await wait(5.0)
	for at: Vector3 in [Vector3(36, 0, 47), Vector3(48, 0, 49), Vector3(44, 0, 42), Vector3(40, 0, 43)]:
		dev("spawn", {"ty": "walker", "n": 1, "pos": at})
	await wait(1.8)
	var a := c.carousel_angle() - initial
	print("[scenario] angle ", a, " yaw ", c.player.yaw, " position ", c.player.pos)
	check(deck.turn(start, a).distance_to(c.player.pos) < 0.05, "rider stays with the deck")
	check(absf(angle_difference(yaw + a, c.player.yaw)) < 0.02, "view turns too")
	for z: ZView in c.zombies.values():
		if z.pos.x > 46:
			look_at(z.pos + Vector3.UP * 1.1)
			break
	await frames(3)
	await shot("02_riding")
	await until(func() -> bool: return _aboard(c) >= 2, 6.0)
	check(_aboard(c) >= 2, "zombies walked aboard")
	await press("dance")
	await wait(0.4)
	camera(Vector3(48, 3.7, 54), Vector3(43, 1.44, 48.5), 61)
	await frames(3)
	await shot("03_deck")
	await wait(1.15)
	await shot("03_turn")
	await wait(0.55)
	camera(Vector3(48, 3.4, 43), Vector3(43, 1.25, 48), 62)
	await frames(3)
	await shot("04_chase")
	await wait(0.2)
	camera(Vector3.INF)
	c.player.stop_dance()
	await wait(0.35)
	var target: ZView
	for z: ZView in c.zombies.values():
		if deck.holds(z.pos) and (target == null or z.pos.distance_to(c.player.pos) < target.pos.distance_to(c.player.pos)):
			target = z
	check(target != null, "has a target on the deck")
	if target:
		look_at(target.pos + Vector3.UP * 1.2)
		await frames(2)
		await shot("05_fight")
		await press("fire")
		check(await until(func() -> bool: return target.hp < 100 or not c.zombies.has(target.id), 1.0), "shot a zombie from the deck")

func _aboard(c: Ctx) -> int:
	var n := 0
	for z: ZView in c.zombies.values():
		if c.grid.carousel.holds(z.pos):
			n += 1
	return n
