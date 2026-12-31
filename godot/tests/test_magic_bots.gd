extends TestCase
## Bots with magic: they buy it, use each of the twelve through the front door, and only when it makes sense.

func test_each_of_the_twelve() -> void:
	for id: String in AbilityRules.all_spells():
		var r := MagicRig.new(1)
		var bots: SimModule = r.sim.module("bots")
		var b: SimPlayer = bots.call("add_bot")
		b.pos = r.at(0, 0)
		b.hp = 1.0e6
		b.max_hp = 1.0e6
		b.spells = [id, ""]
		r.sim.refresh_stats(b)
		b.hp = b.max_hp * (0.3 if id in ["halo", "bubble", "ward"] else 1.0)
		var alone: Zom = r.tank(r.at(8, 0))
		r.run(2.0)
		if not id in ["halo", "bubble", "ward"]:
			eq(SimRig.events(r.log, "cast").size(), 0, "%s: not for a single one" % id)
		r.sim.remove_zombie(alone)
		b.pos = r.at(0, 0)
		for i: int in 12:
			r.tank(r.at((2.5 if id in ["ward", "bubble"] else 4.0 if id == "thunder" else 7.0) + 0.6 * (i % 4), -1.0 + 0.8 * (i / 4)))
		for i: int in 60:
			b.pos = r.at(0, 0)
			r.run(0.1)
		var casts: Array = SimRig.events(r.log, "cast").filter(func(e: Dictionary) -> bool: return e["pid"] == b.id)
		ok(not casts.is_empty() and casts[0]["spell"] == id, "%s: cast %d times" % [id, casts.size()])
		r.done()

func test_they_shop_at_altars() -> void:
	var r := MagicRig.new(1)
	var b: SimPlayer = r.sim.module("bots").call("add_bot")
	r.sim.grid.items["t_altar"] = {"id": "t_altar", "kind": "altar", "school": "fire", "pos": b.pos + Vector3(1, 0, 0)}
	b.points = 6000
	for i: int in 80:
		b.pos = (r.sim.grid.items["t_altar"]["pos"] as Vector3) + Vector3(-1, 0, 0)
		r.run(0.1)
	ok(b.spells.has("fireball") and b.spells.has("firewall"), "both hands full: %s" % [b.spells])
	r.done()
