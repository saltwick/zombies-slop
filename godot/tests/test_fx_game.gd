extends TestCase
## Whole games with effects: four bots with random builds to round 12, and what a tick costs when everybody has everything.

const GUNS: Array[String] = ["ak", "m60", "spas", "deagle", "raygun", "mp5", "rpg", "m4"]

func _game(map: String, seed_: int) -> Sim:
	var sim := Sim.new().setup({"map": map, "seed": seed_, "dev": true})
	for i: int in 4:
		sim.add_bot()
	sim.module("bots").set("alone", true)
	sim.start()
	for p: SimPlayer in sim.players.values():
		p.god = true
	return sim

static func _guns() -> Array:
	return Data.t("weapons").keys().filter(func(id: String) -> bool: return Guns.def(id).get("kind", "") == "hitscan")

## What a player might do between two rounds, at random.
func _shop(sim: Sim, p: SimPlayer) -> void:
	var perks: Array = Data.t("perks").keys().filter(func(id: String) -> bool: return Data.row("perks", id).has("effects"))
	sim.module("perks").call("give", p, sim.pick(perks))
	if sim.chance(0.4):
		sim.give_weapon(p, sim.pick(_guns()), sim.rng.randi_range(1, 4))
		p.cur = p.weapons.size() - 1
	var bench: SimModule = sim.module("bench")
	bench.call("lift", p, p.weapon(), 1, 5)
	bench.call("gift_mod", p, p.weapon())
	if sim.chance(0.5) and not p.weapon()["pap"]:
		sim.module("gun_wash").call("wash", p, p.weapon())
	if sim.chance(0.3):
		var school: String = sim.pick(Data.t("schools").keys())
		if not Data.row("schools", school).is_empty() and p.spells.has(""):
			Loadout.put(sim, p, sim.pick(Data.row("schools", school)["spells"]))
	sim.refresh_stats(p)

func _play(map: String, seed_: int) -> void:
	var sim: Sim = _game(map, seed_)
	var seen: int = 0
	var worst: int = 0
	var t: int = 0
	while int(sim.G["round"]) < 12 and t < 20 * 60 * 45 and sim.G["phase"] == "play":
		t += 1
		if int(sim.G["round"]) != seen:
			seen = int(sim.G["round"])
			for p: SimPlayer in sim.players.values():
				_shop(sim, p)
		var a: int = Time.get_ticks_usec()
		sim.step(0.05)
		worst = maxi(worst, Time.get_ticks_usec() - a)
		sim.take_outbox()
	print("      %s: round %d after %d s of game time, slowest tick %.1f ms" % [map, sim.G["round"], sim.now, worst / 1000.0])
	eq(sim.G["phase"], "play", "still going")
	ok(int(sim.G["round"]) >= 12, "reached round %d, %s left" % [sim.G["round"], sim.G["left"]])
	eq((sim.module("glowups") as Glowups).history.size(), 4, "first spell and three glow-ups")
	for p: SimPlayer in sim.players.values():
		ok(Glowups.mem(p).has("first_spell"), "bot picked a spell")
		eq(p.glow.size(), 3, "%s chose three glow-ups: %s" % [p.name, p.glow])
		ok(p.pos.is_finite() and is_finite(p.hp) and p.kills > 0 and p.points >= 0, "%s killed %d" % [p.name, p.kills])
		print("        %s: %d kills, %s with %s, %s" % [p.name, p.kills, p.weapon()["id"], p.weapon()["mods"], p.glow])
	sim.dispose()

func test_random_builds_classic() -> void:
	_play("classic", 21)

func test_random_builds_other_seed() -> void:
	_play("classic", 77)

## Round 50: twelve offers taken, five snacks, a finished gun with five mods. That is as far as a build gets while 150 zombies are alive.
func test_late_builds_speed() -> void:
	var sim: Sim = _arena(50)
	for p: SimPlayer in sim.players.values():
		for id: String in ["jug", "dtap", "speed", "magnet", "luck"]:
			sim.module("perks").call("give", p, id)
		for i: int in 12:
			var rarity: String = str(sim.weighted(Progress.odds(i, 1.0)))
			(sim.module("glowups") as Glowups).take(p, (sim.module("glowups") as Glowups).deal(p, rarity)[0])
	var ms: float = _measure(sim, "round 50, late builds")
	ok(ms < 10.0, "average %.2f ms" % ms) # the goal is 6 on a quiet machine, this only catches a step backwards

## Every snack and every glow-up on all four, and each dead one replaced at once. No game gets there; it must stay far below the 50 ms of a tick.
func test_all_glowups_speed() -> void:
	var sim: Sim = _arena(25)
	for p: SimPlayer in sim.players.values():
		for id: String in Data.t("perks"):
			if Data.row("perks", id).has("effects"):
				p.perks.append(id)
		for id: String in Data.t("glowups"):
			if Data.row("glowups", id).has("effects"):
				(sim.module("glowups") as Glowups).take(p, id)
	var ms: float = _measure(sim, "round 25, all glow-ups at once")
	ok(ms < 20.0, "average %.2f ms" % ms)

func _arena(round_: int) -> Sim:
	var sim: Sim = _game("classic", 11)
	sim.module("bots").set("aim", 1.0)
	sim.step(0.05)
	sim.G["round"] = round_
	sim.G["inter"] = 9999.0
	for p: SimPlayer in sim.players.values():
		p.weapons.clear()
		sim.give_weapon(p, "ak", 5)
		p.cur = 0
		p.weapon()["pap"] = true
		p.weapon()["mods"] = ["ricochet", "fifth_bang", "headbanger", "crowd_pleaser", "puddle"]
	return sim

func _measure(sim: Sim, what: String) -> float:
	for p: SimPlayer in sim.players.values():
		for q: String in p.mem.get("quests", {}):
			(sim.module("quests") as Quests)._finish(q, p)
		sim.refresh_stats(p)
	for i: int in 150:
		sim.spawn_one("runner")
	for i: int in 100:
		sim.step(0.05)
		sim.take_outbox()
	const N := 400
	var total: int = 0
	var worst: int = 0
	var kills: int = 0
	for p: SimPlayer in sim.players.values():
		kills -= p.kills
	for i: int in N:
		while sim.zombies.size() < 150:
			sim.spawn_one("runner")
		var a: int = Time.get_ticks_usec()
		sim.step(0.05)
		var d: int = Time.get_ticks_usec() - a
		total += d
		worst = maxi(worst, d)
		sim.take_outbox()
	for p: SimPlayer in sim.players.values():
		kills += p.kills
	print("      %s, 150 zombies, 4 shooting: %.2f ms per tick, worst %.2f, %.0f kills a second" % [what, total / 1000.0 / N, worst / 1000.0, kills * 20.0 / N])
	sim.dispose()
	return total / 1000.0 / N
