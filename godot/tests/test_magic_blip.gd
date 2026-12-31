extends TestCase
## Blip: the paid start boundary, never into a wall or out of the map on any level, what its upgrades say, and what the sim lets a client do.

func _grid(id: String, doors: bool) -> MapGrid:
	var m: Dictionary = Data.map(id)
	var g := MapGrid.compile(m)
	if doors:
		for door: String in g.doors:
			g.set_open(door)
	return g

func test_blip_cannot_skip_a_start_door() -> void:
	for id: String in ["classic", "big", "resort"]:
		var g: MapGrid = _grid(id, false)
		var start := g.node_room(g.spawn_node)
		for n: int in g.node_count():
			if g.node_room(n) != start:
				continue
			var p := g.node_center(n)
			if not AbilityRules.stands(g, p):
				continue
			for yaw: int in 16:
				for pitch: float in [-0.6, 0.0, 0.45]:
					var aim := AbilityRules.look(yaw * TAU / 16, pitch)
					var q := AbilityRules.blip_target(g, AbilityRules.blip_eye(p, p.y + 1.65), aim, 24.0)
					if q.ok and g.room_at(q.pos) != start:
						ok(false, "%s: free Blip from %s to %s" % [id, p, q.pos])
						return

## From everywhere, on every level, in every direction, with the longest reach there is.
func test_fuzz_classic() -> void:
	_fuzz("classic")

func test_fuzz_big() -> void:
	_fuzz("big")

func _fuzz(id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for doors: bool in [false, true]:
		var g: MapGrid = _grid(id, doors)
		var landed: int = 0
		var levels: Dictionary = {}
		for i: int in 4000:
			var n: int = rng.randi() % g.node_count()
			var c: Vector3 = g.node_center(n)
			var feet := Vector3(c.x + rng.randf_range(-0.9, 0.9), 0.0, c.z + rng.randf_range(-0.9, 0.9))
			feet.y = g.node_floor(n, feet.x, feet.z)
			if not AbilityRules.stands(g, feet):
				continue
			var q: Dictionary = AbilityRules.blip_target(g, AbilityRules.blip_eye(feet, feet.y + 1.65), AbilityRules.look(rng.randf() * TAU, rng.randf_range(-1.4, 1.4)), rng.randf_range(4.0, 26.0))
			if not q["ok"]:
				continue
			landed += 1
			var to: Vector3 = q["pos"]
			levels[roundi(to.y)] = true
			if not (AbilityRules.stands(g, to) and absf(g.ground_at(to, 0.4, 0.15) - to.y) < 0.05):
				ok(false, "%s: from %s to %s" % [id, feet, to])
		ok(landed > 2500, "%s: %d landings" % [id, landed])
		print("      %s, doors %s: %d landings on heights %s" % [id, "open" if doors else "shut", landed, levels.keys()])

## A client may say anything: the player always ends up on a floor, in the map, with an open way.
func test_fuzz_messages() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for id: String in ["classic", "big"]:
		var sim: Sim = Sim.new().setup({"map": id, "seed": 3, "dev": true})
		var p: SimPlayer = sim.join({"t": "join", "name": "A", "color": 0})
		sim.message(p, {"t": "start"})
		sim.G["inter"] = 9999.0
		var went: int = 0
		for i: int in 700:
			var before: Vector3 = p.pos
			p.mem.erase("magic")
			p.buckets.clear()
			p.tp_t = 0.0
			var to: Vector3 = p.pos + Vector3(rng.randf_range(-16, 16), rng.randf_range(-5, 7), rng.randf_range(-16, 16))
			if i % 3 == 0:
				to.y = sim.grid.floor_at(to)
			sim.message(p, {"t": "blip", "from": p.pos + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), "to": to})
			if p.pos != before:
				went += 1
				if not AbilityRules.stands(sim.grid, p.pos) or p.pos.distance_to(before) > 22.0:
					ok(false, "%s: %s to %s became %s" % [id, before, to, p.pos])
			sim.take_outbox()
		ok(went > 60, "%s: %d went through" % [id, went])
		for bad: Variant in [null, "x", Vector3(NAN, 0, 0), Vector3(INF, 0, 0), Vector3(-50, 0, -50), 7]:
			var before: Vector3 = p.pos
			sim.message(p, {"t": "blip", "from": bad, "to": bad})
			eq(p.pos, before, "nonsense moves nobody")
		sim.dispose()

## A client that uses the shared rule is never refused, whatever it looks at.
func test_honest_clients() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for id: String in ["classic", "big"]:
		var sim: Sim = Sim.new().setup({"map": id, "seed": 3, "dev": true})
		var p: SimPlayer = sim.join({"t": "join", "name": "A", "color": 0})
		sim.message(p, {"t": "start"})
		for door: String in sim.grid.doors:
			sim.grid.set_open(door)
		var tried: int = 0
		var away: int = 0
		for i: int in 1500:
			p.mem.erase("magic")
			p.buckets.clear()
			var from: Vector3 = p.pos
			var eye: Vector3 = AbilityRules.blip_eye(from, from.y + rng.randf_range(1.0, 1.7))
			var d: Vector3 = AbilityRules.look(rng.randf() * TAU, rng.randf_range(-1.2, 1.2))
			var q: Dictionary = AbilityRules.blip_target(sim.grid, eye, d, 14.0)
			if not q["ok"]:
				continue
			tried += 1
			sim.message(p, {"t": "blip", "from": from, "to": q["pos"], "o": eye, "d": d})
			away += 1 if p.pos.distance_to(q["pos"]) > 0.01 else 0
			sim.take_outbox()
		eq(away, 0, "%s: %d of %d landed elsewhere" % [id, away, tried])
		ok(tried > 800, "%s: %d tries" % [id, tried])
		sim.dispose()

func _blip(r: MagicRig, to: Vector3) -> Array:
	r.sim.message(r.p, {"t": "blip", "from": r.p.pos, "to": to})
	return r.read()

func test_costs_and_events() -> void:
	var r := MagicRig.new()
	var got: Array = _blip(r, r.at(10, 0))
	eq(SimRig.events(got, "blip").size(), 1, "told")
	near(r.magic().ledger(r.p).mana, 75.0, 0.1, "25 mana")
	ok(SimRig.events(got, "tp").is_empty(), "the client was right, nothing to correct")
	got = _blip(r, r.at(3, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "cooldown", "not at once again")
	ok(SimRig.events(got, "tp").size() == 1, "and it is told where it is")
	r.run(5.0)
	got = _blip(r, r.at(30, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "aim", "too far")
	r.magic().ledger(r.p).mana = 0.0
	got = _blip(r, r.at(-3, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "mana", "mana ends")
	r.done()

func test_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "blip", ["far", "farther", "quick"])
	var row: Dictionary = AbilityRules.numbers(r.p.stats, "blip")
	near(row["range"], 24.0, 0.01, "Longer Legs, Somebody Else's Legs")
	near(row["mana"], 25.0 * 0.72, 0.01, "Hiccups: cheaper")
	near(row["cd"], 2.5, 0.001, "and quicker")
	ok(not SimRig.events(_blip(r, r.at(22, 0)), "blip").is_empty(), "the sim lets them")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "blip", ["elbows"])
	var z: Zom = r.tank(r.at(11, 0))
	z.speed = 1.0
	_blip(r, r.at(10, 0))
	r.run(0.4)
	ok(z.pos.x > r.p.pos.x + 2.5, "Elbows Out")
	r.run(4.6)
	r.learn(r.p, "blip", ["elbows", "splat"])
	_blip(r, z.pos - Vector3(1, 0, 0))
	r.run(0.1)
	ok(r.st(z, "flattened"), "Bad Landing")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "blip", ["spare"])
	r.p.mem.erase("magic")
	r.magic().ledger(r.p).mana = -20.0
	ok(not SimRig.events(_blip(r, r.at(5, 0)), "blip").is_empty(), "One for the Road needs no mana")
	r.magic().ledger(r.p).mana = -20.0
	ok(SimRig.events(_blip(r, r.at(5, 0)), "blip").is_empty(), "one")
	r.run(12.1)
	r.magic().ledger(r.p).mana = -20.0
	ok(not SimRig.events(_blip(r, r.at(5, 0)), "blip").is_empty(), "back after 12 s")
	r.done()

	r = MagicRig.new(2)
	r.learn(r.p, "blip", ["decoy", "house_call"])
	ok(SimRig.events(_blip(r, r.at(5, 0)), "summon").size() == 1, "Cardboard Me stays behind")
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(8, 0)
	r.sim.damage_player(q, 9999.0, q.pos)
	r.run(5.0)
	var before: float = r.magic().ledger(r.p).mana
	_blip(r, r.at(7, 0))
	near(r.magic().ledger(r.p).mana, before, 0.5, "House Call costs nothing")
	near(r.p.stats.ask("revive_speed", 1.0), 2.0, 0.01, "and revives faster")
	r.done()

func test_way_back() -> void:
	var r := MagicRig.new()
	r.grant(r.p, [{"stat": "blip_return", "add": 3}])
	var start: Vector3 = r.p.pos
	_blip(r, r.at(8, 0))
	r.p.hp = 30.0
	r.sim.message(r.p, {"t": "blip", "back": true})
	eq(r.p.pos, start, "back where it began")
	eq(r.p.hp, r.p.max_hp, "with the health from then")
	r.sim.message(r.p, {"t": "blip", "back": true})
	eq(r.p.pos, start, "once")
	r.done()

func test_host_checks_the_whole_wait_and_real_resets() -> void:
	var r := MagicRig.new()
	r.grant(r.p, [{"hook": "kill", "do": "cooldown", "what": "spells", "secs": 1}])
	_blip(r, r.at(5, 0))
	r.run(4.9)
	var before: Vector3 = r.p.pos
	var to: Vector3 = r.at(-5, 0)
	r.sim.message(r.p, {"t": "i", "pos": to, "yaw": 0.0, "pitch": 0.0})
	r.sim.message(r.p, {"t": "blip", "from": before, "to": to})
	var refused: Array = r.read()
	eq(SimRig.events(refused, "nocast")[0].why, "cooldown", "a spell-only perk cannot shorten Blip")
	eq(r.p.pos, before, "stays put")
	r.run(0.1)
	eq(SimRig.events(_blip(r, r.at(-5, 0)), "blip").size(), 1, "ready at five")
	r.grant(r.p, [{"hook": "kill", "do": "cooldown", "what": "blip", "frac": 1}])
	r.run(0.05)
	Hooks.fire(r.sim, "kill", r.p, {})
	eq(SimRig.events(_blip(r, r.at(5, 0)), "blip").size(), 1, "an actual reset works at once")
	r.sim.message(r.p, {"t": "dev", "cmd": "rest"})
	eq(SimRig.events(_blip(r, r.at(-5, 0)), "blip").size(), 1, "Ready again")
	r.done()

func test_spare_then_regular_then_hiccups() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "blip", ["quick", "spare"])
	for i: int in 2:
		r.run(0.05)
		eq(SimRig.events(_blip(r, r.at(4, 0)), "blip").size(), 1, "two right away")
	near(r.magic().ledger(r.p).mana, 100.0 - 25.0 * 0.72, 0.01, "one free")
	r.run(2.4)
	ok(SimRig.events(_blip(r, r.at(-4, 0)), "blip").is_empty(), "no third yet")
	r.run(0.1)
	eq(SimRig.events(_blip(r, r.at(-4, 0)), "blip").size(), 1, "half the wait")
	r.done()

func test_two_spares_recover_one_at_a_time() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "blip", ["spare"])
	(r.sim.module("glowups") as Glowups).take(r.p, "frequent_flyer")
	Quests.of(r.p)["frequent_flyer"]["done"] = true
	r.sim.refresh_stats(r.p)
	var ledger: SpellLedger = r.magic().ledger(r.p)
	for i: int in 2:
		r.run(0.05)
		_blip(r, r.at(4, 0))
	eq(ledger.spares(r.sim, r.p, "blip"), 0, "spent both")
	near(ledger.mana, 100.0, 0.01, "two free jumps")
	r.run(12.0)
	eq(ledger.spares(r.sim, r.p, "blip"), 1, "one back")
	r.run(12.0)
	eq(ledger.spares(r.sim, r.p, "blip"), 2, "both back")
	r.done()
