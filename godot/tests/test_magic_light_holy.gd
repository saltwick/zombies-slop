extends TestCase
## Lightning and light: what each spell and each upgrade says it does.

## The share of a walker's health in the table.
static func _k(spell: String) -> float:
	return float(Data.row("spells", spell)["k"])

func _crowd(r: MagicRig, n: int, x: float, gap: float) -> Array[Zom]:
	var out: Array[Zom] = []
	for i: int in n:
		out.append(r.tank(r.at(x + gap * i, 0)))
	return out

func test_pass_it_on() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "lightning")
	var list: Array[Zom] = _crowd(r, 12, 5.0, 3.0)
	r.at_zom(r.p, "chain_lightning", list[0])
	near(r.lost(list[0]), _k("chain_lightning"), 0.01, "the first")
	ok(r.st(list[0], "shocked"), "twitches")
	near(r.lost(list[3]), _k("chain_lightning") * pow(0.95, 3), 0.01, "a little weaker each time")
	ok(r.lost(list[6]) > 0.0 and r.lost(list[7]) == 0.0, "and six more")
	r.rest(r.p)
	r.cast(r.p, "chain_lightning", r.at(-10, 0))
	r.read()
	eq(SimRig.events(r.log, "nocast").size(), 1, "nobody there: nothing spent")
	near(r.magic().ledger(r.p).mana, 100.0, 0.1, "no mana")
	r.done()

func test_lightning_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "lightning", ["more_jumps", "long_arcs", "overload"])
	var list: Array[Zom] = _crowd(r, 12, 3.0, 8.0 / 3.0)
	r.at_zom(r.p, "chain_lightning", list[0])
	ok(r.lost(list[9]) > 0.0 and r.lost(list[10]) == 0.0, "Extension Lead: nine")
	near(r.sim.status.call("left", list[0], "shocked"), 0.45, 0.02, "Static Socks: longer")
	near(float(AbilityRules.numbers(r.p.stats, "chain_lightning")["jump"]), 9.0, 0.01, "and further")
	var before: float = list[0].hp
	r.sim.hit(Hit.make(list[0], r.p, 1000.0, ["gun"], "gun"))
	near(before - list[0].hp, 1300.0, 1.0, "Overload")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "lightning", ["loose_wire"])
	list = _crowd(r, 3, 5.0, 3.0)
	r.at_zom(r.p, "chain_lightning", list[0])
	r.run(2.0)
	before = list[1].hp
	var h: Hit = Hit.make(list[0], r.p, 1000.0, ["gun", "bullet"], "gun")
	h.weapon = r.p.weapon()
	r.sim.hit(h)
	ok(before - list[1].hp > 300.0, "Loose Wire: bullets jump")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "lightning", ["storm"])
	list = _crowd(r, 1, 5.0, 1.0)
	for i: int in 3:
		r.rest(r.p)
		r.at_zom(r.p, "chain_lightning", list[0])
		r.run(0.8)
	r.run(1.0)
	ok(SimRig.events(r.log, "summon").any(func(e: Dictionary) -> bool: return e.get("what", "") == "storm"), "Weather Permitting: every third cast")
	r.done()

func test_applause() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "lightning")
	var z: Zom = r.tank(r.at(4, 0))
	var brute: Zom = r.tank(r.at(-4, 0), "brute")
	var out: Zom = r.tank(r.at(0, 10))
	z.speed = 1.0
	var start: float = z.pos.x
	r.cast(r.p, "thunderclap", r.at(5, 0))
	r.run(0.45)
	ok(z.pos.x - start > 5.0, "far away: %.1f" % (z.pos.x - start))
	r.run(0.1)
	ok(r.st(z, "shocked"), "stunned where it lands")
	ok(r.st(brute, "shocked") and brute.pos.distance_to(r.at(-4, 0)) < 1.0, "big lads only stand there")
	eq(r.lost(out), 0.0, "8 m")
	near(r.lost(z), 0.15, 0.01, "not much damage")
	r.done()

func test_applause_from_above() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "lightning", ["encore"])
	var floor_at: Vector3 = r.p.pos
	var z: Zom = r.tank(r.at(10.5, 0))
	r.p.pos = floor_at + Vector3.UP * 3.5
	r.air(r.p, true)
	r.cast(r.p, "thunderclap", r.at(5, 0))
	r.run(0.2)
	eq(r.lost(z), 0.0, "waits for the landing")
	r.p.pos = floor_at
	r.air(r.p, false)
	r.run(0.35)
	near(r.lost(z), 0.15, 0.01, "wider by the fall")
	var lands: Array = SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == "land")
	near(lands[0]["r"], 11.5, 0.01, "+1 m a metre")
	r.run(1.2)
	lands = SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == "land")
	eq(lands.size(), 2, "Encore claps again")
	r.done()

func test_bus() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "lightning", ["marathon"])
	near(float(AbilityRules.numbers(r.p.stats, "lightning_sprint")["secs"]), 8.0, 0.01, "Next Bus: longer")
	near(r.p.stats.ask("air_run", 0.0, AbilityRules.tags("lightning_sprint")), 6.0, 0.01, "and over nothing")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "lightning")
	var z: Zom = r.tank(r.at(4, 0.8))
	r.cast(r.p, "lightning_sprint", r.at(9, 0))
	var start: Vector3 = r.p.pos
	for i: int in 12:
		r.p.pos = start + Vector3(0.6 * i, 0, 0)
		r.p.vel = Vector3(12, 0, 0)
		r.run(0.05)
	near(r.lost(z), 0.25, 0.01, "once for each pass")
	ok(r.st(z, "shocked"), "shocked")
	r.run(5.0)
	ok(r.magic().runs.is_empty(), "5 s")
	r.done()

func test_light() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "holy")
	var z: Zom = r.tank(r.at(10, 0))
	var elite: Zom = r.tank(r.at(10, 1.0), "brute")
	r.on_spot(r.p, "smite", r.at(10, 0))
	r.run(0.4)
	eq(z.hp, z.max_hp, "half a second")
	r.run(0.2)
	near(r.lost(z), _k("smite"), 0.01, "then light")
	near(r.lost(elite), 2.0 * _k("smite"), 0.02, "twice for elites")
	r.sim.status.call("add", z, "marked", 6.0)
	r.sim.status.call("add", elite, "marked", 6.0)
	r.rest(r.p)
	r.on_spot(r.p, "smite", r.at(10, 0))
	r.run(0.6)
	near(r.lost(z), 3.0 * _k("smite"), 0.05, "twice for marked, not four times")
	near(r.lost(elite), 4.0 * _k("smite"), 0.05, "and for a marked elite")
	r.done()

func test_holy_upgrades() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "holy", ["pillars", "confession", "tithe"])
	var list: Array[Zom] = [r.tank(r.at(10, 0)), r.tank(r.at(10, 4)), r.tank(r.at(10, -5)), r.tank(r.at(16, 0))]
	r.on_spot(r.p, "smite", r.at(10, 0))
	r.run(0.6)
	near(r.lost(list[1]), 0.5 * _k("smite"), 0.01, "Cc: Everybody")
	ok(r.lost(list[2]) > 0.0 and r.lost(list[3]) == 0.0, "two more")
	r.sim.status.call("add", list[0], "marked", 6.0, 1.0, r.p)
	near(r.sim.status.call("left", list[0], "marked"), 9.6, 0.15, "Confession: longer")
	var before: float = list[0].hp
	r.sim.hit(Hit.make(list[0], r.p, 1000.0, ["gun"], "gun"))
	near(before - list[0].hp, 1000.0 * 1.15 * 1.2, 1.0, "and more damage")
	var other: SimPlayer = r.sim.players[2]
	var pts: int = other.points
	list[0].hp = 1.0
	r.sim.hit(Hit.make(list[0], r.p, 1000.0, ["gun"], "gun"))
	eq(other.points - pts, 15, "Collection Plate pays everybody")
	r.done()

func test_ring() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "holy", ["wide_halo", "choir"])
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(6, 0)
	q.hp = 20.0
	q.hurt_t = r.sim.now + 99.0
	var z: Zom = r.tank(r.at(9, 0))
	r.on_spot(r.p, "halo", r.at(6, 0))
	r.run(1.05)
	var s: SurfacePatch = r.surf(r.at(6, 0), "holy")
	near(s.r, 5.5, 0.01, "Extended Hours: wider")
	near(s.ttl, 11.0, 0.01, "longer")
	near(q.hp, 32.0, 4.0, "12 health a second")
	ok(r.lost(z) > 0.14 and r.st(z, "marked"), "burns the dead: %.2f" % r.lost(z))
	near(s.reload, 0.75, 0.001, "Backing Vocals: reload")
	z.status.clear()
	z.status_bits = 0
	var before: float = z.hp
	r.sim.hit(Hit.make(z, q, 1000.0, ["gun"], "gun"))
	near(before - z.hp, 1200.0, 1.0, "and damage, for friends too")
	r.done()

func test_everyone_up() -> void:
	var r := MagicRig.new(3)
	r.learn(r.p, "holy", ["get_up_all"])
	for i: int in [2, 3]:
		var q: SimPlayer = r.sim.players[i]
		q.pos = r.at(5 + i * 0.5, 0)
		r.sim.damage_player(q, 9999.0, q.pos)
		ok(q.down, "down")
	r.on_spot(r.p, "halo", r.at(6, 0))
	r.run(4.5)
	var a: SimPlayer = r.sim.players[2]
	ok(a.down and a.rev > 0.8 and a.bleed > 44.0, "the ring works on them, nobody bleeds")
	r.run(0.7)
	for i: int in [2, 3]:
		var q: SimPlayer = r.sim.players[i]
		ok(q.alive() and q.hp == q.max_hp, "both up, full health")
	r.done()

func test_angel() -> void:
	var r := MagicRig.new(3)
	r.learn(r.p, "holy", ["overtime_angel"])
	var q: SimPlayer = r.sim.players[2]
	var o: SimPlayer = r.sim.players[3]
	q.pos = r.at(8, 0)
	o.pos = r.at(8, 5)
	near(AbilityRules.cooldown(r.p.stats, "guardian_angel"), 28.0, 0.01, "Two for One: sooner")
	r.cast(r.p, "guardian_angel", q.pos + Vector3.UP, {"id": q.id})
	ok(SpellsHoly.angel_left(r.magic(), q) > 19.0, "the friend has one")
	var seen: Dictionary = {}
	r.magic().player_row(q, seen)
	ok(float(seen.get("angel", 0.0)) > 19.0, "and everybody can see it")
	ok(SpellsHoly.angel_left(r.magic(), o) > 19.0, "the next friend too")
	r.sim.damage_player(q, 9999.0, r.at(0, 0))
	ok(q.alive() and q.hp == 50.0, "the blow is ignored")
	r.sim.damage_player(q, 9999.0, r.at(0, 0))
	ok(q.alive(), "safe for a moment")
	ok(q.stats.ask("glide", 0.0) > 0.0, "glides")
	r.run(1.7)
	r.sim.damage_player(q, 9999.0, r.at(0, 0))
	ok(q.down, "once only")
	r.rest(r.p)
	r.cast(r.p, "guardian_angel", q.pos + Vector3.UP * 0.4, {"id": q.id})
	ok(q.alive() and q.hp == 50.0, "a downed friend gets up")
	r.sim.damage_player(q, 9999.0, r.at(0, 0))
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "holy")
	r.cast(r.p, "guardian_angel", r.at(5, 0))
	ok(SpellsHoly.angel_left(r.magic(), r.p) > 0.0, "nobody there: yourself")
	r.done()
