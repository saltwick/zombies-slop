extends TourBase
## A stab of the Sleeve Surprise on the ground hurts everybody next to the one I look at, three at most. Real click, real zombies.

func run(_c: Ctx) -> void:
	area = "guns"
	await begin()
	await clean()
	await home_again()
	await new_round(25)
	await gun("blade", 4)
	var z: Array[int] = await line_up([Vector2(1.7, 0.0), Vector2(1.7, -0.9), Vector2(1.7, 0.9), Vector2(2.0, 0.4)], "walker")
	await until(func() -> bool: return ctx.weapons.cd <= 0.0, 2.0)
	aim_at(z[0])
	mark()
	await shoot()
	await wait(0.6)
	var hurt: Dictionary = {}
	for e: Dictionary in events("zhit"):
		hurt[e.get("id", e.get("z", str(e)))] = true
	await shot("blade_sweep")
	check(hurt.size() == 3, "one stab hurt %d of %d zombies next to each other: %s" % [hurt.size(), z.size(), events("zhit").slice(0, 2)])
