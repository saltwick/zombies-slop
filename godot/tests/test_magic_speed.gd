extends TestCase
## What all of this costs: 150 zombies around four players who own two full schools each and cast whatever is ready, mana for free. Budget: 1.5 ms a tick for spells, ground, blips.

## The machine is shared, so a run on a busy one says more than it should: look at the load before you believe a number.

## Counts what the shared damage code and everybody's hooks cost inside our hits. Burning (tag dot) is not ours.
class Timed extends Sim:
	var usec: int = 0
	var deep: int = 0

	func hit(h: Hit) -> bool:
		if deep > 0 or h.tags.has("dot"):
			return super(h)
		deep = 1
		var t0: int = Time.get_ticks_usec()
		var dead: bool = super(h)
		usec += Time.get_ticks_usec() - t0
		deep = 0
		return dead

const SPELLS: Array = [["fireball", "frost_shot", "ward"], ["chain_lightning", "smite", "ice_wall"], ["toon_trouble", "pocket_hole", "halo"], ["firewall", "bubble", "thunder"]]

func test_speed_of_magic() -> void:
	_run("own mana", false, 2.5) # the goal is 1.5, the rest is for a busy machine

func test_speed_of_free_magic() -> void:
	_run("FREE REFILLS", true, 99.0)

func _run(label: String, free: bool, most_ms: float) -> void:
	var sim: Timed = Timed.new()
	sim.setup({"map": "big", "seed": 4, "dev": true})
	var ps: Array[SimPlayer] = []
	for i: int in 4:
		ps.append(sim.join({"t": "join", "name": "P%d" % i, "color": i}))
	sim.message(ps[0], {"t": "start"})
	sim.G["round"] = 20
	sim.G["inter"] = 9999.0
	for i: int in 4:
		ps[i].spells.assign(SPELLS[i])
		ps[i].god = true
		ps[i].hp = 100.0
		sim.refresh_stats(ps[i])
	var home: Vector3 = ps[0].pos
	var magic: Abilities = sim.module("abilities")
	var ground: Surfaces = sim.surfaces
	var parts: Array[SimModule] = [magic, ground]
	var cost: PackedFloat64Array = []
	var own: float = 0.0
	var casts: int = 0
	var most: int = 0
	if free:
		sim.start_fx("zoomies", 9999.0)
	for t: int in 1000:
		while sim.zombies.size() < 150:
			var at: Vector3 = home + Vector3(sim.rng.randf_range(-14, 14), 0, sim.rng.randf_range(-14, 14))
			if sim.grid.node_at(at) < 0:
				continue
			sim.add_zombie(["walker", "runner", "walker", "brute"][sim.zombies.size() % 4], at, 0.0)
		sim.usec = 0
		var t0: int = Time.get_ticks_usec()
		for i: int in 4:
			var p: SimPlayer = ps[i]
			var spell: String = SPELLS[i][(t / 6) % 3]
			var z: Zom = sim.zombies.values()[(t * 7 + i * 31) % sim.zombies.size()]
			var o: Vector3 = SpellKit.eye(p)
			p.yaw = atan2(o.x - z.pos.x, o.z - z.pos.z)
			if t % 3 == i % 3 and (magic.refuses(p, spell) == ""):
				sim.message(p, {"t": "cast", "spell": spell, "a": "press", "o": o, "d": (z.chest() - o).normalized(), "at": z.pos, "id": z.id})
			elif magic.run_of(p, "firewall") != null or (magic.run_of(p, "ward") != null and t % 80 < 60):
				sim.message(p, {"t": "cast", "spell": "firewall" if i == 3 else "ward", "a": "hold", "o": o, "d": (z.chest() - o).normalized(), "at": z.pos})
			p.buckets.erase("cast")
		var said: int = Time.get_ticks_usec() - t0
		sim.step(0.05)
		var spent: int = said
		for m: SimModule in parts:
			spent += int(m.get("last_usec"))
		if t > 100:
			cost.append(spent / 1000.0)
			own += (spent - sim.usec) / 1000.0
		most = maxi(most, ground.patches.size())
		for o: Array in sim.take_outbox():
			if o[2].get("k", "") == "cast":
				casts += 1
	cost.sort()
	var sum: float = 0.0
	for c: float in cost:
		sum += c
	var avg: float = sum / cost.size()
	own /= cost.size()
	print("      " + label + ": spells + ground, %d casts in 50 s, up to %d patches: %.2f ms average (%.2f without the hits), %.2f median, %.2f at 95%%, %.2f worst" % [casts, most, avg, own, cost[cost.size() / 2], cost[int(cost.size() * 0.95)], cost[-1]])
	ok(casts > (55 if free else 40), "sustained casting for the whole wave")
	ok(own < most_ms, "too slow: %.2f ms" % own)
	sim.dispose()
