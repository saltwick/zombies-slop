extends TestCase
## What may be cast, bought and seen; free casts; and that no spell ever does anything to a friend.

func _altar_map() -> Dictionary:
	var m: Dictionary = SimRig.flat_map()
	m["items"] = [{"id": "a_fire", "kind": "altar", "school": "fire", "x": 21, "z": 20}, {"id": "a_ice", "kind": "altar", "school": "ice", "x": 21, "z": 21},
		{"id": "a_toon", "kind": "altar", "school": "toon", "x": 21, "z": 19}, {"id": "tutor", "kind": "tutor", "x": 34, "z": 20}]
	return m

func _shop() -> MagicRig:
	var r := MagicRig.new()
	r.sim.grid = MapGrid.compile(_altar_map())
	r.sim.nav.setup(r.sim.grid)
	r.p.points = 100000
	r.p.pos = Vector3(41, 0, 41)
	return r

func _toast(r: MagicRig) -> String:
	r.run(0.35)
	var list: Array = SimRig.events(r.log, "toast")
	r.log = []
	return list[-1]["key"] if not list.is_empty() else ""

func _buy(r: MagicRig, id: String, spell: String, slot: int = -1) -> void:
	r.run(0.35)
	var i: int = (Data.row("schools", str(r.sim.grid.items[id]["school"]))["spells"] as Array).find(spell)
	var m: Dictionary = {"t": "use", "id": id, "spot": i, "want": spell}
	if slot >= 0:
		m["slot"] = slot
	r.sim.message(r.p, m)

func test_altars() -> void:
	var r: MagicRig = _shop()
	_buy(r, "a_fire", "fireball")
	eq([r.p.spells, r.p.points], [["fireball", ""], 97500], "one press, one spell, first free slot")
	var got: Dictionary = SimRig.events(r.read(), "learn")[0]
	eq([got["school"], got["kind"], got["cost"], got["spell"], got["slot"], got["swap"]], ["fire", "spell", 2500, "fireball", 0, ""], "told")
	_buy(r, "a_ice", "ice_wall")
	eq(r.p.spells, ["fireball", "ice_wall"], "any school goes with any other")
	r.read()
	_buy(r, "a_toon", "pocket_hole")
	eq([_toast(r), r.p.spells, r.p.points], ["altar_full", ["fireball", "ice_wall"], 95000], "both full: F does nothing")
	_buy(r, "a_toon", "pocket_hole", 0)
	eq([r.p.spells, r.p.points], [["pocket_hole", "ice_wall"], 92500], "the key of a slot puts it there")
	eq(SimRig.events(r.read(), "learn")[-1]["swap"], "fireball", "and says what went")
	_buy(r, "a_fire", "fireball", 1)
	eq([r.p.spells, r.p.points], [["pocket_hole", "fireball"], 92500], "paid once is paid for good")
	_buy(r, "a_fire", "fireball", 0)
	eq([r.p.spells, r.p.points], [["fireball", "pocket_hole"], 92500], "its other key: they change places")
	_buy(r, "a_fire", "fireball")
	eq(r.p.points, 92500, "nobody pays twice")
	var row: Dictionary = WorldState.player_row(r.sim, r.p)
	eq([row["spells"], (row["bought"] as Array).size()], [["fireball", "pocket_hole"], 3], "everybody can see it")
	r.done()

func test_old_way_to_buy() -> void:
	var r: MagicRig = _shop()
	for i: int in 3:
		r.run(0.35)
		r.sim.message(r.p, {"t": "use", "id": "a_fire"})
	eq([r.p.spells, r.p.points], [["fireball", "firewall"], 95000], "bots without a spot get one after the other")
	r.done()

func test_altar_limits() -> void:
	var r: MagicRig = _shop()
	r.p.points = 100
	_buy(r, "a_fire", "fireball")
	ok(r.p.spells == ["", ""] and r.p.points == 100, "poor")
	r.p.points = 9000
	r.p.pos = Vector3(60, 0, 60)
	_buy(r, "a_fire", "fireball")
	eq(r.p.points, 9000, "too far away")
	r.p.pos = Vector3(41, 0, 41)
	r.grant(r.p, [{"stat": "price", "mul": 0.5}])
	_buy(r, "a_fire", "fireball")
	eq(r.p.points, 9000 - 1250, "sale")
	r.grant(r.p, [{"stat": "spell_slots", "add": 1}])
	Loadout.fit(r.p)
	eq(r.p.spells.size(), 3, "a third slot")
	_buy(r, "a_fire", "firewall")
	_buy(r, "a_toon", "toon_trouble")
	eq(r.p.spells, ["fireball", "firewall", "toon_trouble"], "for a third spell")
	r.p.pos = Vector3(69, 0, 41)
	r.p.mem["free_ups"] = 1
	r.run(0.3)
	r.sim.message(r.p, {"t": "learn", "id": "tutor", "up": "far"})
	eq([r.p.schools["blip"]["ups"], r.p.mem["free_ups"]], [["far"], 0], "the tutor still teaches Blip, and a gift is a gift")
	for bad: Variant in [null, 5, "", "nonsense", "slip_n_slay", "mini_nuke", ["fire"]]:
		r.run(0.3)
		r.sim.message(r.p, {"t": "learn", "id": bad, "up": bad, "swap": bad})
		r.sim.message(r.p, {"t": "use", "id": "a_fire", "spot": bad, "want": bad, "slot": bad})
	eq(r.p.spells, ["fireball", "firewall", "toon_trouble"], "nonsense buys nothing")
	r.done()

func test_who_may_cast() -> void:
	var r := MagicRig.new()
	var why := func() -> String:
		var list: Array = SimRig.events(r.read(), "nocast")
		return list[-1]["why"] if not list.is_empty() else ""
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "unknown", "not learned")
	r.learn(r.p, "fire")
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "", "learned")
	r.run(0.5)
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "cooldown", "1.5 s")
	r.run(0.75)
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "", "a little early is the network")
	for i: int in 3:
		r.run(1.5)
		r.cast(r.p, "fireball", r.at(9, 0))
	r.run(1.5)
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "mana", "five in seven seconds is more than there is")
	r.sim.start_fx("zoomies", 5.0)
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "", "FREE REFILLS")
	r.run(1.6)
	r.sim.damage_player(r.p, 9999.0, r.p.pos)
	r.read()
	r.cast(r.p, "fireball", r.at(9, 0))
	eq(why.call(), "down", "on the floor")
	r.done()

func test_steady_cheater() -> void:
	# always 0.35 s early: the cooldown chain does not let anybody gain from it
	var r := MagicRig.new()
	r.learn(r.p, "fire")
	r.sim.start_fx("zoomies", 99.0)
	for i: int in 400:
		r.cast(r.p, "fireball", r.at(9, 0))
		r.run(0.05)
	var n: int = SimRig.events(r.log, "cast").size()
	ok(n <= 15, "%d casts in 20 s, 14 are right" % n)
	r.done()

func test_nonsense() -> void:
	var r := MagicRig.new()
	for school: String in Data.t("schools"):
		r.learn(r.p, school)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var junk: Array = [null, 1, "x", Vector3(NAN, 0, 0), Vector3(INF, 1, 0), Vector3.ZERO, Vector3(1e9, 0, 0), [], {}, -7, true]
	for i: int in 900:
		var m: Dictionary = {"t": ["cast", "hole", "spell", "blip", "learn"][rng.randi() % 5]}
		for k: String in ["spell", "a", "o", "d", "at", "id", "from", "to", "up", "school"]:
			m[k] = junk[rng.randi() % junk.size()]
		if rng.randf() < 0.7:
			m["spell"] = Data.t("spells").keys()[rng.randi() % Data.t("spells").size()]
			m["a"] = ["press", "hold", "release", "off"][rng.randi() % 4]
		r.rest(r.p)
		r.p.buckets.clear()
		r.sim.message(r.p, m)
		if i % 10 == 0:
			r.run(0.05)
	r.run(4.0)
	ok(r.p.pos.is_finite(), "still there")
	r.done()

func test_no_spell_through_walls() -> void:
	var r := MagicRig.new()
	var m: Dictionary = SimRig.flat_map()
	m["pillars"] = [{"x0": 23, "z0": 1, "x1": 23, "z1": 38}]
	r.sim.grid = MapGrid.compile(m)
	r.sim.nav.setup(r.sim.grid)
	for school: String in ["holy", "toon", "fire", "lightning"]:
		r.learn(r.p, school)
	var z: Zom = r.tank(r.at(12, 0))
	for spell: String in ["smite", "anvil", "firewall", "chain_lightning"]:
		r.sim.message(r.p, {"t": "cast", "spell": spell, "a": "press", "o": r.eye(r.p), "d": Vector3.RIGHT, "at": z.pos, "id": z.id})
		r.run(1.0)
	r.sim.message(r.p, {"t": "cast", "spell": "fireball", "a": "press", "o": z.chest() - Vector3(1, 0, 0), "d": Vector3.RIGHT})
	r.run(1.0)
	eq(z.hp, z.max_hp, "the client says behind the wall, the sim says no")
	r.done()

func test_friends_are_left_alone() -> void:
	var r := MagicRig.new(2)
	var q: SimPlayer = r.sim.players[2]
	for school: String in Data.t("schools"):
		r.learn(r.p, school, ["hamster"] if school == "shield" else ["thin_ice"] if school == "ice" else [])
	for spell: String in Data.t("spells"):
		r.rest(r.p)
		var at: Vector3 = r.at(2.5, 0)
		q.pos = at
		q.hp = q.max_hp
		r.tank(at + Vector3(1, 0, 0))
		r.log = []
		r.cast(r.p, spell, at + Vector3.UP * 1.0, {"at": at})
		for i: int in 30:
			r.sim.message(r.p, {"t": "cast", "spell": spell, "a": "hold", "o": r.eye(r.p), "d": Vector3.RIGHT, "at": at})
			r.run(0.1)
		ok(SimRig.events(r.log, "cast").size() >= 1, spell + " was cast")
		eq(q.pos, at, spell + ": not moved")
		eq(q.hp, q.max_hp, spell + ": not hurt")
		for k: String in ["tp", "fling", "dmg"]:
			ok(not SimRig.events(r.log, k).any(func(e: Dictionary) -> bool: return e.get("pid", 0) == q.id), "%s: no %s" % [spell, k])
		for z: Zom in r.sim.zombies.values():
			r.sim.remove_zombie(z)
		r.run(3.0)
	r.done()

func test_free_casts() -> void:
	var r := MagicRig.new()
	var heard: Array = []
	r.learn(r.p, "fire", ["hot_floor"])
	for spell: String in Data.t("spells"):
		if spell in ["slip_n_slay", "guardian_angel", "ward"]: # they need somebody who holds or has them
			continue
		var z: Zom = r.tank(r.at(3.8, 0))
		r.log = []
		r.magic().free_cast(r.p, spell, 0.5, "it", {"z": z, "pos": z.pos})
		r.run(3.4)
		var told: Array = SimRig.events(r.log, "cast")
		ok(told.size() == 1 and told[0]["free"], spell + ": told, and marked as free")
		var hurts: bool = float(Data.row("spells", spell)["k"]) > 0.0 or spell in ["firewall", "halo"]
		if hurts and spell != "lightning_sprint" and spell != "pocket_hole":
			ok(r.lost(z) > 0.0, "%s hurts: %.2f" % [spell, r.lost(z)])
			ok(r.lost(z) <= float(Data.row("spells", spell)["k"]) * 0.5 * 2.3 + 0.8, "%s at half strength: %.2f" % [spell, r.lost(z)])
		near(r.magic().ledger(r.p).mana, 100.0, 0.1, spell + ": free")
		heard.append_array(SimRig.events(r.log, "nocast"))
		if not z.gone:
			r.sim.remove_zombie(z)
		for id: int in (r.sim.surfaces.get("patches") as Dictionary).keys():
			r.sim.surfaces.call("end", id)
		r.sim.module("ice_walls").reset("")
	eq(heard, [], "never refused")
	r.done()

func test_bosses_have_a_limit() -> void:
	var r := MagicRig.new()
	for school: String in Data.t("schools"):
		r.learn(r.p, school)
	r.sim.G["round"] = 40
	for spell: String in ["fireball", "ice_lance", "smite", "anvil", "mini_nuke", "chain_lightning"]:
		var z: Zom = r.dummy(r.at(6, 0), 50000.0, "llama")
		r.rest(r.p)
		r.cast(r.p, spell, z.chest(), {"at": z.pos, "id": z.id})
		r.run(2.6)
		var share: float = (z.max_hp - z.hp) / z.max_hp
		ok(share > 0.0 and share < float(Data.row("spells", spell)["boss"]) * 2.0 + 0.004, "%s takes %.3f of a big one" % [spell, share])
		r.sim.remove_zombie(z)
	r.done()

func test_rows() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	r.learn(r.p, "fire")
	r.sim.message(r.p, {"t": "spell", "spell": "bubble"})
	r.cast(r.p, "bubble", r.at(5, 0))
	r.rest(r.p)
	r.cast(r.p, "mini_nuke", r.at(5, 0))
	var row: Dictionary = WorldState.build(r.sim)["players"][0]
	eq(row["spell"], "mini_nuke", "the spell in the hand")
	ok(row["casting"]["spell"] == "mini_nuke" and row["casting"]["left"] > 2.0, "what is being cast")
	eq(row["bubble"]["hits"], 16, "the bubble")
	r.done()
