extends TestCase
## Whole games without a screen: bots play ten rounds, and how long a tick takes.

func _game(map: String, bots: int, gun: String) -> Sim:
	var sim := Sim.new().setup({"map": map, "seed": 11, "dev": true})
	for i: int in bots:
		sim.add_bot()
	sim.module("bots").set("alone", true)
	sim.start()
	for p: SimPlayer in sim.players.values():
		p.god = true
		sim.give_weapon(p, gun, 5)
		p.weapon()["pap"] = true
	return sim

func test_ten_rounds() -> void:
	var sim: Sim = _game("classic", 4, "m60")
	var rounds: Dictionary = {}
	var t: int = 0
	while int(sim.G["round"]) < 11 and t < 20 * 60 * 40 and sim.G["phase"] == "play":
		t += 1
		sim.step(0.05)
		sim.take_outbox()
		if not rounds.has(sim.G["round"]):
			rounds[sim.G["round"]] = roundi(sim.now)
	print("      ten rounds took %d s of game time, rounds began at %s" % [sim.now, rounds])
	eq(sim.G["phase"], "play", "still going")
	ok(int(sim.G["round"]) >= 11, "reached round %d, left %s, queue %d" % [sim.G["round"], sim.G["left"], (sim.module("rounds").get("queue") as Array).size()])
	for p: SimPlayer in sim.players.values():
		ok(p.pos.is_finite() and p.kills > 0, "%s killed %d" % [p.name, p.kills])
	sim.dispose()

func test_same_seed_same_game() -> void:
	var sums: Array = []
	for i: int in 2:
		var sim: Sim = _game("classic", 2, "ak")
		for t: int in 1200:
			sim.step(0.05)
			sim.take_outbox()
		var s: String = str(sim.G["round"])
		for z: Zom in sim.zombies.values():
			s += "|%d %s" % [z.id, z.pos.snapped(Vector3.ONE * 0.01)]
		for p: SimPlayer in sim.players.values():
			s += "|%d %d" % [p.points, p.kills]
		sums.append(s.md5_text())
		sim.dispose()
	eq(sums[0], sums[1], "deterministic")

func test_tick_speed() -> void:
	var sim: Sim = _game("classic", 4, "pistol")
	sim.module("bots").set("aim", 0.0)
	sim.step(0.05)
	sim.G["round"] = 20
	sim.G["inter"] = 9999.0
	for i: int in 150:
		sim.spawn_one("runner")
	for i: int in 200:
		sim.step(0.05)
		sim.take_outbox()
	for i: int in 24: # something on the ground and on the bodies too
		var z: Zom = sim.zombies.values()[i * 5]
		sim.surfaces.call("add", ["fire", "ice", "water"][i % 3], z.pos, {"by": sim.players[1], "ttl": 60.0})
	var spent: Dictionary = {}
	var worst: int = 0
	var total: int = 0
	const N := 200
	for i: int in N:
		var a: int = Time.get_ticks_usec()
		sim.step(0.05)
		var d: int = Time.get_ticks_usec() - a
		total += d
		worst = maxi(worst, d)
		sim.take_outbox()
	for m: SimModule in sim.modules: # each module once more by itself, to see where the time goes
		var a: int = Time.get_ticks_usec()
		for i: int in 40:
			m.tick(0.05)
		spent[(m.get_script() as GDScript).resource_path.get_file().get_basename()] = (Time.get_ticks_usec() - a) / 40000.0
	var brains: float = spent["zombies"]
	var core: float = total / 1000.0 / N - brains
	print("      %d zombies: %.2f ms per tick, worst %.2f, without zombie brains %.2f" % [sim.zombies.size(), total / 1000.0 / N, worst / 1000.0, core])
	for k: String in spent:
		if spent[k] > 0.05:
			print("        %s %.2f ms" % [k, spent[k]])
	ok(core < 5.0, "core under 5 ms, is %.2f" % core)
	sim.dispose()
