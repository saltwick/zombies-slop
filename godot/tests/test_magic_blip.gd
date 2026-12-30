extends TestCase
## Blip: the browser game's landings, never into a wall or out of the map on any level, what its upgrades say, and what the sim lets a client do.

func _grid(id: String, doors: bool, bare: bool = false) -> MapGrid:
	var m: Dictionary = Data.map(id)
	if bare: # the browser game has no solid machines, see test_world_golden.gd
		m = m.duplicate()
		m["bodies"] = false
	var g := MapGrid.compile(m)
	if doors:
		for door: String in g.doors:
			g.set_open(door)
	return g

func test_like_the_browser() -> void:
	for id: String in ["classic", "big"]:
		var g: MapGrid = _grid(id, true, true)
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/golden_blip_%s.json" % id))
		var close: int = 0
		for r: Array in rows: # the browser marches in steps of 0.1 m, so its point of impact is up to that much further
			var got: Dictionary = AbilityRules.blip_target(g, Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), 14.0)
			eq(got["ok"], r[6] == 1.0, "%s lands at all" % id)
			close += 1 if (got["pos"] as Vector3).distance_to(Vector3(r[8], r[9], r[10])) < 0.75 else 0
		print("      %s: %d of %d land within 0.75 m of the browser's place" % [id, close, rows.size()])
		ok(close >= rows.size() * 0.98, "%s: only %d of %d" % [id, close, rows.size()])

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
	near(r.magic().ledger(r.p).mana, 78.0, 0.1, "22 mana")
	ok(SimRig.events(got, "tp").is_empty(), "the client was right, nothing to correct")
	got = _blip(r, r.at(3, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "cooldown", "not at once again")
	ok(SimRig.events(got, "tp").size() == 1, "and it is told where it is")
	r.run(0.3)
	got = _blip(r, r.at(30, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "aim", "too far")
	for i: int in 8:
		r.run(0.3)
		got = _blip(r, r.at(-3 if i % 2 == 0 else 3, 0))
	eq(SimRig.events(got, "nocast")[0]["why"], "mana", "mana ends")
	r.done()

func test_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "blip", ["far", "farther", "quick"])
	var row: Dictionary = AbilityRules.numbers(r.p.stats, "blip")
	near(row["range"], 24.0, 0.01, "Longer Legs, Somebody Else's Legs")
	near(row["mana"], 22.0 * 0.72, 0.01, "Hiccups: cheaper")
	near(row["cd"], 0.125, 0.001, "and quicker")
	ok(not SimRig.events(_blip(r, r.at(22, 0)), "blip").is_empty(), "the sim lets them")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "blip", ["elbows"])
	var z: Zom = r.tank(r.at(11, 0))
	z.speed = 1.0
	_blip(r, r.at(10, 0))
	r.run(0.4)
	ok(z.pos.x > r.p.pos.x + 2.5, "Elbows Out")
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
	r.run(0.3)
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
