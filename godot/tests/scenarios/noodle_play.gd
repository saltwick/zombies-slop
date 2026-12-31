extends Scenario
## Noodle Arms with real keys: does fire poke, holding it flail, and aim clap? Zombies must get hurt, the gun must stay quiet.
func options() -> Dictionary:
	return {"map": "classic", "seed": 14, "round": 6}

func run(ctx: Ctx) -> void:
	dev("god")
	dev("calm", {"on": true})
	await wait(0.5)
	var fwd: Vector3 = Vector3(-sin(ctx.player.yaw), 0, -cos(ctx.player.yaw))
	for i: int in 3:
		dev("spawn", {"n": 1, "ty": "brute", "pos": ctx.player.pos + fwd * 3.0 + Vector3(fwd.z, 0, -fwd.x) * (i - 1) * 1.3})
	await wait(0.6) # up on their feet first, nobody can be hit while rising
	dev("freeze", {"on": true})
	dev("gum", {"n": 1, "v": 25})
	await wait(1.6)
	var mag: int = ctx.weapons.ammo["mag"]
	for one: Array in [["fire", 0.08, "poke"], ["fire", 1.4, "flail"], ["ads", 0.1, "clap"]]:
		var hp: float = _hp(ctx)
		press(one[0], one[1])
		await wait(maxf(0.12, one[1] * 0.8))
		await shot("noodle_" + one[2])
		if one[2] == "flail":
			for i: int in 2:
				await get_tree().process_frame
				await shot("noodle_flail_%d" % i)
		await wait(one[1] * 0.2 + 1.2)
		check(_hp(ctx) < hp and ctx.weapons.ammo["mag"] == mag, one[2] + " with the real key hurts zombies and fires no gun")
		print("NOODLE %s: %s, zombies lost %.0f, gun fired %d" % [one[2], "ok" if _hp(ctx) < hp else "WRONG", hp - _hp(ctx), mag - ctx.weapons.ammo["mag"]])

func _hp(ctx: Ctx) -> float:
	var sum: float = 0.0
	for z: ZView in ctx.zombies.values():
		sum += z.hp
	return sum

