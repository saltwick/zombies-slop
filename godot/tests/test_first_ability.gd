extends TestCase

func test_private_draw_and_timeout() -> void:
	var r := FxKit.new(4)
	var g := r.sim.module("glowups") as Glowups
	var first: SimPlayer = r.sim.players[2]
	Loadout.put(r.sim, first, "fireball")
	var cash: int = r.p.points
	r.sim.G.inter = 8.0
	g.on_round_end(1)
	var offers: Array = SimRig.events(r.read(), "glow")
	eq(offers.size(), 4, "one draw each")
	var unique: Dictionary = {}
	for o: Dictionary in offers:
		ok(o.ability and o.rerolls == 0, "free spell")
		unique[str(o.offer)] = true
		var jobs: Array = []
		for id: String in o.offer:
			jobs.append(Data.row("spells", id).job)
		eq(jobs, ["damage", "control", "team"], "one of each")
	ok(unique.size() > 1, "different draws")
	var left: Array = Glowups.mem(r.p).ids
	var picked: String = left[0]
	r.sim.message(r.p, {"t": "glow", "i": 0})
	eq(r.p.spells[0], picked, "first slot")
	eq(r.row().first_spell, picked, "friends can see")
	eq(r.p.points, cash, "free")
	ok(r.p.bought.has(picked) and r.p.glow.is_empty(), "keep it when swapping")
	var other: Array = Glowups.mem(first).ids
	ok(not other.has("fireball"), "no duplicate")
	r.run(25.1)
	eq(first.spells[0], "fireball", "keep existing spell")
	ok(first.spells[1] in other, "timeout picks one of the three")
	r.sim.start()
	ok(g.history.is_empty() and r.p.spells[0] == "" and not r.row().has("first_spell"), "start clean")
	r.done()

func test_first_glow_and_late_join() -> void:
	var r := FxKit.new()
	var g := r.sim.module("glowups") as Glowups
	for n: int in range(1, 27):
		g.on_round_end(n)
	eq(g.history.size(), 8, "first spell and seven glow-ups")
	var q: SimPlayer = r.join("Late")
	q.load_t = r.sim.now + 40
	r.run(0.1)
	ok(Glowups.mem(q).ids.is_empty(), "no timer during load")
	q.load_t = 0.0
	r.run(0.1)
	for p: SimPlayer in [r.p, q]:
		var m: Dictionary = Glowups.mem(p)
		eq(m.rarity, "ability", "ability comes first")
		g.choose(p, 1)
		ok(m.ids.any(func(id: String) -> bool: return Progress.spell_of(id) == p.spells[0]), "an upgrade I can use")
		eq(m.seen, 1, "all glow-ups still due")
		g.choose(p, 0)
		eq(p.glow.size(), 1, "one upgrade")
	var n: int = 0
	for end: int in range(1, 31):
		if Progress.offers_after(end):
			n += 1
			eq(Progress.offer_round(n), end, "the panel and host agree")
	eq(n, 8, "3, 6, 10, 14, 18, 22, 26, 30")
	eq(Progress.odds(0, 0.0), Progress.odds(1, 0.0), "same early odds")
	ok(Progress.odds(2, 0.0).unhinged > 2.0, "then higher")
	r.done()

func test_cooldown_build() -> void:
	var r := FxKit.new()
	for id: String in AbilityRules.all_spells() + ["blip"]:
		ok(AbilityRules.cooldown(null, id) >= 5.0, "base wait " + id)
	Loadout.put(r.sim, r.p, "fireball")
	for i: int in 8:
		r.glow("quick_study")
	var cd: float = 8.0 * pow(0.8, 8)
	near(AbilityRules.cooldown(r.p.stats, "fireball"), cd, 0.001, "every pick counts")
	near(AbilityRules.mana_cost(r.p.stats, "fireball"), 45.0 * pow(0.85, 8), 0.001, "and mana keeps up with the shorter wait")
	eq(AbilityRules.mana_cost(r.p.stats, "blip"), AbilityRules.mana_cost(null, "blip"), "Blip is no spell")
	var l := SpellLedger.of(r.sim, r.p)
	l.cool(r.sim, r.p, "fireball")
	r.run(cd + 0.05)
	ok(l.rested(r.sim, r.p, "fireball"), "under two seconds")
	r.grant(r.p, [{"stat": "cooldown", "mul": 0.0}])
	l.charge(r.sim, r.p, "fireball", 0.0)
	eq(l.refuses(r.sim, r.p, "fireball", 0.0), "cooldown", "one in this tick")
	r.run(0.1)
	eq(l.refuses(r.sim, r.p, "fireball", 0.0), "", "ready next tick")
	r.done()

func test_grenade_pouch() -> void:
	var r := FxKit.new(2)
	r.p.points = 1000
	var shop := r.sim.module("shop")
	shop.on_round_start(2)
	r.sim.module("drops").call("collect", "maxammo", r.p)
	eq(r.row().grenades, 0, "no free grenades")
	var z: Zom = r.dummy(r.at(7, 0))
	var boom: Dictionary = {"t": "boom", "w": "grenade", "pos": z.pos}
	r.sim.message(r.p, boom)
	eq(z.hp, 1000.0, "no unbought explosion")
	r.use("grenades")
	eq(r.row().grenades, 4, "full pouch")
	r.use("grenades")
	eq(r.p.points, 750, "charged once")
	r.sim.message(r.p, {"t": "nade", "o": r.p.pos, "d": Vector3.FORWARD})
	r.sim.message(r.p, boom)
	ok(z.hp < 1000.0, "valid throw")
	shop.on_round_start(3)
	eq(r.row().grenades, 3, "no round refill")
	r.sim.module("drops").call("collect", "maxammo", r.p)
	eq(r.row().grenades, 4, "refill purchased pouch")
	var friend: SimPlayer = r.sim.players[2]
	eq(r.row(friend).grenades, 0, "friend has no pouch")
	r.glow("loud_noises", friend)
	shop.on_round_start(4)
	eq(r.row(friend).grenades, 1, "bonus works without a pouch")
	r.sim.message(r.p, {"t": "dev", "cmd": "grenades"})
	eq(r.row().grenades, 4, "dev refill")
	r.done()

func test_eight_players_with_instant_resets() -> void:
	var r := MagicRig.new(8)
	r.sim.start_fx("zoomies", 10.0)
	for p: SimPlayer in r.sim.active():
		Loadout.put(r.sim, p, "fireball")
		r.grant(p, [{"stat": "cooldown", "mul": 0.0}])
	r.read()
	var casts: int = 0
	for tick: int in 20:
		for p: SimPlayer in r.sim.active():
			for i: int in 3:
				r.cast(p, "fireball", p.pos + Vector3.FORWARD * 12)
		var events: Array = SimRig.events(r.read(), "cast")
		ok(events.size() <= 8, "one cast per player each tick")
		casts += events.size()
		r.run(0.05)
	var budget: int = 8 * int(SpellLedger.net().casts) * 2
	ok(casts >= 8 and casts <= budget, "burst and one second of casts")
	print("      480 presses with no mana cost or cooldown, %d casts" % casts)
	r.done()
