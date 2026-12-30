extends TestCase
## Every action of sim/actions.gd does what docs/CONTENT.md section 7 says, once, with numbers.

var r: FxKit

func _rig(players: int = 1) -> FxKit:
	r = FxKit.new(players)
	return r

func test_scale() -> void:
	_rig()
	r.grant(r.p, [{"hook": "pre", "do": "scale", "mul": 1.5}, {"hook": "pre", "do": "scale", "mul": 1, "mul_per": {"of": "dist", "from": 10, "k": 0.1, "max": 0.8}}])
	var z: Zom = r.dummy(r.at(0, -15), 1000.0)
	r.hurt(z, 100.0)
	near(z.hp, 1000.0 - 100.0 * 1.5 * 1.5, 0.5, "1.5 x (1 + 5 m x 0.1)")
	r.grant(r.p, [{"hook": "pre", "do": "scale", "mul": 5}, {"hook": "pre", "do": "scale", "mul": 5}])
	z.hp = 1000.0
	r.hurt(z, 100.0)
	near(z.hp, 400.0, 0.5, "all scales together stop at 6")
	r.done()

func test_strike() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -5), 1000.0)
	r.act("strike", {"cur": 0.5}, {"z": z})
	near(z.hp, 500.0, 0.5, "half of what is left")
	r.act("strike", {"k": 0.1}, {"z": z})
	near(z.hp, 500.0 - r.rh() * 0.1, 0.5, "a share of a walker's health")
	z.hp = 200.0
	r.act("strike", {"execute": 0.15}, {"z": z})
	ok(not z.gone, "20% is above 15%")
	z.hp = 140.0
	r.act("strike", {"execute": 0.15}, {"z": z})
	ok(z.gone, "14% is below")
	var big: Zom = r.dummy(r.at(0, -8), 100000.0, "llama")
	r.act("strike", {"k": 500.0}, {"z": big})
	near(big.hp, 99000.0, 1.0, "a big one loses 1% at most")
	r.act("strike", {"cur": 0.5, "boss": 0.01}, {"z": big})
	near(big.hp, 98000.0, 1.0, "and 1% of its full health for a share")
	r.done()

func test_explode() -> void:
	_rig()
	var a: Zom = r.dummy(r.at(0, -5), 5000.0)
	var b: Zom = r.dummy(r.at(1, -5), 5000.0)
	var far: Zom = r.dummy(r.at(8, -5), 5000.0)
	var h: Hit = Hit.make(a, r.p, 400.0, PackedStringArray(["bullet"]))
	r.act("explode", {"power": 1.0, "r": 3}, {"h": h, "z": a, "pos": a.pos})
	eq(a.hp, 5000.0, "the one that was hit is left out")
	ok(b.hp < 5000.0 and b.hp > 4500.0, "the neighbour takes up to 400: %f" % b.hp)
	eq(far.hp, 5000.0, "out of reach")
	r.p.yaw = 0.0
	var behind: Zom = r.dummy(r.at(0, 3), 5000.0)
	var before: float = b.hp
	r.act("explode", {"k": 0.5, "r": 8, "around": "me", "cone": 40})
	ok(b.hp < before and behind.hp == 5000.0, "the cone only looks forward")
	r.act("explode", {"k": 0.5, "r": 8, "around": "me", "status": "burning", "secs": 4, "dot": 0.1, "delay": 0.2, "n": 2})
	before = behind.hp
	r.run(0.3)
	ok(behind.hp < before and behind.status.has("burning"), "later, and it burns")
	before = behind.hp
	r.run(0.2)
	ok(behind.hp < before - r.rh() * 0.2, "n + delay: a second one")
	r.done()

func test_chain() -> void:
	_rig()
	var list: Array = []
	for i: int in 4:
		list.append(r.dummy(r.at(i * 3.0, -5), 5000.0))
	var h: Hit = Hit.make(list[0], r.p, 200.0, PackedStringArray(["bullet"]))
	r.act("chain", {"n": 2, "r": 5, "power": 0.5}, {"h": h, "z": list[0], "pos": list[0].pos})
	eq([list[0].hp, list[1].hp, list[2].hp, list[3].hp], [5000.0, 4900.0, 4900.0, 5000.0], "two jumps, not the first one")
	h.over = 700.0
	r.act("chain", {"n": 1, "r": 5, "power": 1, "of": "overkill"}, {"h": h, "z": list[0], "pos": list[0].pos})
	eq(list[1].hp, 4200.0, "what was too much for the kill")
	eq(SimRig.events(r.read(), "chain").size(), 2, "clients see both")
	r.done()

func test_knock() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -2))
	var brute: Zom = r.dummy(r.at(1, -2), 1000.0, "brute")
	r.act("knock", {"r": 4, "speed": 10, "stun": 0.5, "around": "me"})
	ok(z.knock_t > r.sim.now and z.stun_t > r.sim.now, "away it goes")
	ok(brute.knock_t <= r.sim.now, "heavy ones stay")
	var y: Zom = r.dummy(r.at(2, 0))
	r.act("knock", {"r": 4, "speed": 0, "stun": 2, "around": "me"})
	ok(y.stun_t > r.sim.now + 1.5 and y.knock_t <= r.sim.now, "speed 0 only stares")
	r.done()

func test_status_and_surface() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -5))
	var o: Zom = r.dummy(r.at(1, -5))
	r.act("status", {"id": "chilled", "secs": 3}, {"z": z, "pos": z.pos})
	ok(z.status.has("chilled") and not o.status.has("chilled"), "only the one that was hit")
	r.act("status", {"id": "marked", "secs": 3, "r": 4}, {"z": z, "pos": z.pos})
	ok(z.status.has("marked") and o.status.has("marked"), "everybody within r")
	ok(z.status["marked"]["linked"], "made by a hook")
	r.act("surface", {"kind": "ice", "r": 1.8, "ttl": 7}, {"pos": z.pos})
	var at: Array = r.sim.surfaces.call("at", z.pos)
	ok(at.size() == 1 and at[0].kind == "ice" and at[0].linked and at[0].by == r.p, "a linked patch of mine")
	r.p.yaw = 0.0
	r.act("surface", {"kind": "gas", "r": 2, "ttl": 7, "around": "aim", "dist": 6})
	eq((r.sim.surfaces.call("at", r.at(0, -6)) as Array).size() >= 1, true, "in front of me")
	r.done()

func test_heal() -> void:
	_rig(3)
	var q: SimPlayer = r.sim.players[2]
	var far: SimPlayer = r.sim.players[3]
	far.pos = r.at(30, 0)
	for o: SimPlayer in [r.p, q, far]:
		o.hp = 50.0
	r.act("heal", {"n": 20})
	eq([r.p.hp, q.hp], [70.0, 50.0], "only me")
	r.act("heal", {"n": 25, "who": "team", "r": 12})
	eq([r.p.hp, q.hp, far.hp], [95.0, 75.0, 50.0], "friends within r")
	r.act("heal", {"n": 5, "who": "both"}, {"who": far})
	eq([r.p.hp, far.hp], [100.0, 55.0], "me and the other one, never above full")
	r.done()

func test_points() -> void:
	_rig(2)
	var q: SimPlayer = r.sim.players[2]
	r.p.points = 1000
	q.points = 0
	r.act("points", {"n": 30})
	eq(r.p.points, 1030, "a number")
	r.p.points = 1000
	r.act("points", {"frac": 0.08, "max": 500})
	eq(r.p.points, 1080, "interest")
	r.p.points = 100000
	r.act("points", {"frac": 0.08, "max": 500})
	eq(r.p.points, 100500, "with a limit")
	r.act("points", {"n": 10, "who": "team"})
	eq(q.points, 10, "for the team")
	r.p.points = 0
	r.grant(r.p, [{"hook": "kill", "do": "points", "mul": 5}])
	var z: Zom = r.dummy(r.at(0, -5), 10.0)
	var h: Hit = r.hurt(z, 100.0)
	ok(h.paid > 0 and r.p.points == h.paid * 5, "5 times the kill: %d of %d" % [r.p.points, h.paid])
	r.done()

func test_ammo() -> void:
	_rig()
	var w: Dictionary = r.gun("ak")
	r.read()
	r.act("ammo", {"n": 2, "to": "mag"}, {"weapon": w})
	r.act("ammo", {"n": 2, "to": "mag"}, {"weapon": w})
	var b: Array = r.boons()
	eq(b.size(), 1, "free bullets come once a tick per gun")
	eq([b[0]["what"], b[0]["w"], b[0]["n"], b[0]["to"], b[0]["pay"], b[0]["pid"]], ["ammo", "ak", 2, "mag", false, r.p.id], "shape")
	r.act("ammo", {"frac": 0.4, "to": "mag", "pay": true}, {"weapon": w})
	b = r.boons()
	eq([b[0]["frac"], b[0]["pay"]], [0.4, true], "out of the reserve is passed on")
	r.run(0.05)
	r.act("ammo", {"frac": 1, "to": "mag", "guns": "all"})
	eq(r.boons().size(), r.p.weapons.size(), "all guns: one each")
	r.done()

func test_mana() -> void:
	_rig()
	r.read()
	var sum: float = 0.0
	for i: int in 20:
		r.act("mana", {"n": 4})
	for b: Dictionary in r.boons("mana"):
		sum += b["n"]
	near(sum, 16.0, 0.05, "a burst of 16")
	for i: int in 40:
		r.act("mana", {"n": 4})
		r.sim.step(0.05)
	sum = 0.0
	for b: Dictionary in r.boons("mana"):
		sum += b["n"]
	near(sum, 16.0, 1.0, "then 8 a second")
	var c: Dictionary = {"spell": "fireball", "mana": 40.0, "back": 0.0, "kills": 0}
	for i: int in 3:
		r.act("mana", {"refund": 0.5}, {"cast": c})
	near(c["back"], 30.0, 0.01, "at most 75% of a cast comes back")
	c["back"] = 0.0
	r.act("mana", {"refund": 1}, {"cast": c})
	near(c["back"], 40.0, 0.01, "a free cast is free")
	r.done()

func test_launch_and_cooldown() -> void:
	_rig()
	r.read()
	r.act("launch", {"up": 7.5})
	r.act("launch", {"back": 9})
	r.act("cooldown", {"what": "blip", "frac": 1})
	r.act("cooldown", {"what": "spells", "secs": 1})
	var b: Array = r.boons()
	eq([b[0]["what"], b[0]["up"], b[0]["jumps"]], ["launch", 7.5, true], "up")
	eq(b[1]["back"], 9, "back")
	eq([b[2]["what"], b[2]["frac"]], ["cooldown:blip", 1], "blip")
	eq([b[3]["what"], b[3]["secs"]], ["cooldown:spells", 1], "spells")
	r.done()

func test_buff() -> void:
	_rig()
	var w: Dictionary = r.gun("ak", -1, ["nosy"])
	var tags: PackedStringArray = PackedStringArray(["bullet", "gun"])
	var row: Dictionary = {"source": "mod:x", "key": "x", "gun": "ak"}
	r.act("buff", {"stat": "damage", "for": "gun", "mul": 1.1, "secs": 1, "stacks": 3}, {"row": row})
	near(r.p.stats.value("damage", 100.0, tags), 110.0, 0.01, "one stack")
	for i: int in 5:
		r.act("buff", {"stat": "damage", "for": "gun", "mul": 1.1, "secs": 1, "stacks": 3}, {"row": row})
	near(r.p.stats.value("damage", 100.0, tags), 133.1, 0.01, "three at most")
	eq(r.row()["buffs"][0]["stacks"], 3, "clients know")
	r.sim.refresh_stats(r.p)
	near(r.p.stats.value("damage", 100.0, tags), 133.1, 0.01, "survives new stats")
	r.run(1.1)
	near(r.p.stats.value("damage", 100.0, tags), 100.0, 0.01, "over")
	r.act("buff", {"stat": "damage", "mul": 4, "secs": 9, "uses": 1, "bound": true}, {"row": row})
	near(Damage.full(r.p, w, 100.0, tags, true), 400.0, 0.1, "only this gun")
	near(Damage.full(r.p, r.p.weapons[0], 100.0, tags, true), 100.0, 0.1, "not the other")
	r.shoot(r.dummy(r.at(0, -5), 1e6))
	near(Damage.full(r.p, w, 100.0, tags, true), 100.0, 0.1, "one shot")
	r.act("buff", {"stat": "price", "mul": 0.5, "secs": 0, "uses": 1}, {"row": row})
	r.run(3.0)
	eq(r.p.prices()["door"], 0.5, "secs 0 lasts")
	r.p.points = 1000
	r.sim.pay(r.p, 100)
	r.run(0.05)
	eq(r.p.prices().get("door", 1.0), 1.0, "used up by buying something")
	r.done()

func test_safe() -> void:
	_rig()
	r.run(4.0)
	r.act("safe", {"secs": 2})
	near(r.p.safe_t - r.sim.now, 2.0, 0.01, "2 s")
	for i: int in 200:
		r.act("safe", {"secs": 2})
		r.sim.step(0.05)
		if r.p.safe_t < r.sim.now:
			break
	ok(r.p.safe_t < r.sim.now, "never longer than 5 s in a row")
	r.act("safe", {"secs": 2})
	ok(r.p.safe_t < r.sim.now, "then a pause")
	r.run(3.2)
	r.act("safe", {"secs": 2})
	ok(r.p.safe_t > r.sim.now, "and again")
	r.done()

func test_bleed_and_grant() -> void:
	_rig(2)
	r.p.down = true
	r.p.bleed = 10.0
	r.act("bleed", {"n": 4})
	eq(r.p.bleed, 14.0, "4 s more")
	r.act("bleed", {"n": 400})
	ok(r.p.bleed < 100.0, "never more than a full one: %f" % r.p.bleed)
	r.p.down = false
	var w: Dictionary = r.gun("ak", 2)
	var free: int = Guns.slots_of(w, r.p.stats)
	r.p.points = 0
	for i: int in free + 1:
		r.act("grant", {"what": "mod_or_points", "n": 1000})
	eq((w["mods"] as Array).size(), free, "fills the slots")
	eq(r.p.points, 1000, "then it pays")
	r.done()

func test_drop() -> void:
	_rig()
	var at: Vector3 = r.at(10, 0)
	r.act("drop", {"kind": "coins"}, {"pos": at})
	r.act("drop", {"kind": "candy"}, {"pos": r.at(-6, 0)})
	r.p.points = 0
	r.run(4.0)
	r.p.stats._add["pickup_radius"] = [["", 6.0]]
	r.p.stats._cache = {}
	r.p.hp = 50.0
	r.run(0.1)
	eq(r.p.points, 30, "the magnet eats the candy, not the coins")
	ok(r.p.hp >= 60.0, "candy heals")
	var g: Dictionary = WorldState.build(r.sim)
	eq(g["drops"].filter(func(d: Dictionary) -> bool: return d["kind"] == "coins").size(), 1, "clients see the pile")
	r.p.pos = at
	r.run(0.1)
	ok(r.p.points >= 170 and r.p.points <= 190, "50 + 25 a second: %d" % r.p.points)
	for i: int in 9:
		r.act("drop", {"kind": "coins"}, {"pos": r.at(20, i)})
	eq((r.sim.module("summons") as Summons).loot.size(), 6, "six piles at most")
	r.run(26.5)
	eq((r.sim.module("summons") as Summons).loot.size(), 0, "they do not stay for ever")
	var before: int = r.sim.G["drops"].size()
	for i: int in 9:
		r.act("drop", {"kind": "powerup"}, {"pos": r.at(20, i)})
	eq(r.sim.G["drops"].size() - before, 4, "power-ups count for the four of a round")
	r.done()

func test_summon() -> void:
	_rig()
	var s: Summons = r.sim.module("summons")
	var row: Dictionary = {"row": {"source": "a", "key": "a"}}
	for i: int in 4:
		r.act("summon", {"what": "goose", "secs": 6, "every_s": 0.5, "k": 0.35, "max": 2}, row.duplicate())
	eq(s.pals.size(), 2, "max 2 of one effect, the oldest goes")
	var z: Zom = r.dummy(r.at(0, -5), 5000.0)
	r.run(3.0)
	ok(z.hp < 5000.0 - r.rh() * 0.35 * 4, "two geese pecked: %f" % (5000.0 - z.hp))
	ok(not SimRig.events(r.log, "pets").is_empty(), "clients see them walk")
	r.run(4.0)
	eq(s.pals.size(), 0, "6 s are over")
	for i: int in 9:
		r.act("summon", {"what": "goose", "secs": 6, "max": 1, "k": 0.1}, {"row": {"source": "s%d" % i}})
	eq(s.pals.size(), 6, "six for each player")
	s.reset("play")
	r.act("summon", {"what": "goose", "secs": 0, "max": 1, "follow": true, "k": 0.5, "every_s": 1}, row.duplicate())
	var first: int = s.pals[0].id
	r.act("summon", {"what": "goose", "secs": 0, "max": 1, "follow": true, "k": 0.5, "every_s": 1}, row.duplicate())
	eq([s.pals.size(), s.pals[0].id], [1, first], "the lasting one stays the same")
	r.p.pos = r.at(14, 14)
	z.pos = Vector3(3, 0, 3)
	r.run(4.0)
	ok(s.pals[0].pos.distance_to(r.p.pos) < 4.0, "it follows")
	eq(s.join_events(r.p).size(), 1, "late joiners hear of it")
	r.done()

func test_summon_field() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -5), 50000.0)
	r.act("summon", {"what": "bees", "secs": 4, "k": 0.07, "every_s": 0.3, "r": 2.5, "max": 5})
	r.run(4.2)
	near((50000.0 - z.hp) / r.rh(), 0.07 * 13, 0.2, "bees: about 13 stings")
	z.hp = 50000.0
	r.act("summon", {"what": "storm", "secs": 8, "r": 10, "every_s": 0.7, "k": 0.4, "max": 1})
	r.run(8.2)
	near((50000.0 - z.hp) / r.rh(), 0.4 * 11, 1.0, "storm: about 11 strikes")
	r.done()

func test_summon_decoy() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -9))
	z.speed = 3.0
	r.run(0.5)
	eq(z.tgt, r.p, "it wants me")
	r.act("summon", {"what": "cutout", "secs": 5, "r": 16, "max": 1, "hide": true}, {"pos": r.at(0, -13)}, r.p)
	ok(not r.sim.targetable(r.p, z), "and forgets me")
	r.run(2.0)
	ok(z.pos.distance_to(r.at(0, -13)) < 3.0, "goes for the picture: %s" % z.pos)
	r.run(3.5)
	ok(r.sim.targetable(r.p, z), "5 s later I am back")
	r.done()

func test_cast() -> void:
	_rig()
	var magic: FxKit.FakeMagic = r.fake_magic()
	var z: Zom = r.dummy(r.at(0, -5))
	var strong: Zom = r.dummy(r.at(5, -5), 9000.0)
	r.act("cast", {"spell": "anvil", "mul": 0.7, "aim": "it"}, {"z": z, "pos": z.pos})
	eq([magic.casts[0]["spell"], magic.casts[0]["mul"], magic.casts[0]["ctx"]["z"], magic.casts[0]["ctx"]["free"]], ["anvil", 0.7, z, true], "on the one that was hit")
	r.act("cast", {"spell": "smite", "aim": "strongest"})
	eq(magic.casts[1]["ctx"]["z"], strong, "the strongest")
	for i: int in 3:
		r.dummy(r.at(-8 - i, -8))
	r.act("cast", {"spell": "snowball", "aim": "crowd"})
	ok(magic.casts[2]["ctx"]["pos"].x < r.p.pos.x - 5.0, "the crowd")
	r.act("cast", {"spell": "same", "mul": 0.7}, {"spell": "fireball"})
	eq(magic.casts[3]["spell"], "fireball", "the same again")
	for i: int in 10:
		r.act("cast", {"spell": "smite"})
	eq(magic.casts.size(), 4, "4 a second")
	r.run(1.1)
	r.act("cast", {"spell": "chain_lightning", "aim": "mag_targets", "n": 5}, {"mag_targets": [z.id, strong.id, 99999]})
	eq(magic.casts.size(), 6, "one for everybody the magazine hit")
	r.done()

func test_paper_plane() -> void:
	_rig()
	var z: Zom = r.dummy(r.at(0, -5), 5000.0)
	var o: Zom = r.dummy(r.at(0, -9), 5000.0)
	r.act("paper_plane", {"k": 0.5}, {"z": z, "pos": z.pos, "dir": Vector3(0, 0, -1)})
	near(5000.0 - o.hp, r.rh() * 0.5, 1.0, "the next one in the path")
	r.done()

func test_unknown_action_is_harmless() -> void:
	_rig()
	SimActions.run(r.sim, "no_such_thing", r.p, {}, {})
	r.done()
