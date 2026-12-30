extends TestCase
## Statuses, ground patches and every reaction in data/reactions.json.

func _st(r: SimRig, z: Zom, id: String) -> bool:
	return r.sim.status.call("has", z, id)

func test_burning() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(10, 0), 1000.0)
	r.sim.status.call("add", z, "burning", 3.0, 100.0, r.p)
	r.run(3.2)
	near(1000.0 - z.hp, 300.0, 51.0, "100 per second for 3 s")
	eq(z.status_bits, 0, "over")
	r.done()

func test_slow_hold_tiny() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(10, 0), 1000.0)
	r.sim.status.call("add", z, "chilled", 2.0, 1.0)
	near(z.slow, 0.35, 0.001, "chilled")
	r.sim.status.call("add", z, "wet", 2.0)
	near(z.slow, 0.35 * 0.85, 0.001, "both")
	r.sim.status.call("add", z, "frozen", 99.0)
	ok(z.held and not _st(r, z, "wet"), "frozen holds, takes the water")
	near(r.sim.status.call("left", z, "frozen"), 6.0, 0.01, "capped")
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[z.id, 0]]})
	ok(z.gone, "shatters at the first hit")
	var t: Zom = r.dummy(r.at(10, 3), 1000.0)
	r.sim.status.call("add", t, "tiny", 8.0)
	ok(t.tiny and t.scale < 0.5, "small")
	r.run(8.2)
	ok(t.gone or (not t.tiny and t.scale == 1.0), "and big again")
	r.done()

func test_big_ones() -> void:
	var r := SimRig.new()
	var b: Zom = r.dummy(r.at(10, 0), 90000.0, "llama")
	r.sim.status.call("add", b, "frozen", 4.0)
	ok(not b.held and _st(r, b, "chilled"), "ice only slows it")
	near(b.slow, 0.6, 0.01, "less than others")
	ok(not r.sim.status.call("add", b, "tiny", 4.0), "never tiny")
	ok(not r.sim.status.call("add", r.dummy(r.at(12, 0), 900.0, "brute"), "tiny", 4.0), "nor a brute")
	r.done()

func test_patch_effects() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(10, 0), 100000.0)
	r.sim.surfaces.call("add", "fire", z.pos, {"by": r.p, "r": 2.0})
	r.run(0.6)
	ok(_st(r, z, "burning") and z.hp < 100000.0, "fire burns")
	ok(float(r.sim.surfaces.call("avoid_cost", r.sim.grid.node_at(z.pos))) > 0.0, "zombies dislike the spot")
	var ends: Array = SimRig.events(r.run(8.0), "surf").filter(func(e: Dictionary) -> bool: return e["a"] == "end")
	eq(ends.size(), 1, "it ends")
	ok(not r.sim.surfaces.call("avoiding"), "and the way is free")
	r.sim.damage_player(r.p, 50.0, r.p.pos)
	r.sim.surfaces.call("add", "holy", r.p.pos, {"by": r.p})
	r.run(2.1)
	ok(r.p.hp >= 70.0, "holy ground heals")
	r.done()

func test_line_and_caps() -> void:
	var r := SimRig.new()
	var s: SurfacePatch = r.sim.surfaces.call("add", "fire", r.at(0, 10), {"len": 8.0, "yaw": PI / 2.0, "r": 0.7, "by": r.p})
	ok(s.holds(r.at(3.9, 10)) and s.holds(r.at(-3.9, 10.5)) and not s.holds(r.at(0, 11.5)), "a line along x")
	for i: int in 60:
		r.sim.surfaces.call("add", "ice", r.at(-30 + (i % 20) * 3, -25 + (i / 20) * 3), {"by": r.p, "r": 0.8})
	var n: int = 0
	for q: SurfacePatch in (r.sim.surfaces.get("patches") as Dictionary).values():
		n += 1 if q.kind == "ice" else 0
	eq(n, int(Data.row("surfaces", "ice")["per_player"]), "cap per player")
	var late: Array = r.sim.surfaces.call("join_events", r.p)
	eq(late.size(), n + 1, "full list for late joiners")
	r.done()

func test_hole() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(10, 0), 5000.0)
	var big: Zom = r.dummy(r.at(10.5, 0), 5000.0, "brute")
	r.sim.surfaces.call("add", "hole", z.pos, {"by": r.p, "exit": r.at(-10, 0)})
	r.run(0.3)
	ok(z.gone and not r.sim.zombies.has(z.id) and not big.gone, "small one fell in")
	eq(r.sim.surfaces.call("pending"), 1, "the round waits for it")
	r.run(3.0)
	ok(not z.gone and z.pos.distance_to(r.at(-10, 0)) < 12.0 and z.pos.y > 3.0, "it rains out of the exit")
	r.run(1.8)
	ok(z.gone or z.hp < 5000.0, "and hits the floor")
	r.done()

## One situation per reaction: each must send its react event, and those with a morph must leave that kind behind.
func test_every_reaction() -> void:
	var table: Dictionary = Data.t("reactions")
	var by_element: Dictionary = {"fire": "fire", "ice": "ice", "water": "water", "shock": "live_water", "holy": "holy"}
	for id: String in table:
		var rx: Dictionary = table[id]
		if rx["when"] == "entity":
			continue
		var r := SimRig.new()
		var spot: Vector3 = r.at(12, 0)
		var z: Zom = r.dummy(spot, 1.0e6)
		var pal: Zom = r.dummy(spot + Vector3(1.6, 0, 0), 1.0e6)
		match str(rx["when"]):
			"surface":
				r.sim.surfaces.call("add", rx["b"], spot, {"by": r.p, "r": 2.5, "exit": spot + Vector3(-1, 0, 0)})
				if by_element.has(rx["a"]):
					r.sim.surfaces.call("add", by_element[rx["a"]], spot + Vector3(1, 0, 0), {"by": r.p, "r": 2.0})
				else:
					r.sim.surfaces.call("touch", spot, 1.0, rx["a"], r.p)
			"status":
				r.sim.status.call("add", z, rx["b"], 5.0, 1.0, r.p)
				r.sim.status.call("add", z, rx["a"], 5.0, 1.0, r.p)
				ok(z.gone and pal.hp < 1.0e6, id + ": dead, and its neighbour got shards")
			"hit":
				r.sim.status.call("add", z, rx["b"], 5.0, 1.0, r.p)
				var h: Hit = Hit.make(z, r.p, 1000.0, [rx["a"], "ability"], "power")
				h.dir = Vector3.RIGHT
				r.sim.hit(h)
				ok(pal.hp < 1.0e6, id + ": the neighbour was hurt")
		var got: Array = SimRig.events(r.read(), "react")
		ok(got.size() >= 1 and got[0]["kind"] == id, "%s: event, got %s" % [id, got])
		if rx.has("morph"):
			ok(r.sim.surfaces.call("kind_at", spot, rx["morph"]) != null, "%s leaves %s" % [id, rx["morph"]])
		if rx.has("spread"):
			ok((r.sim.surfaces.get("patches") as Dictionary).size() >= 1 + int(rx["spread"]["n"]) - 1, id + " spreads")
		for part: Dictionary in rx.get("result", []):
			ok(r.sim.surfaces.call("kind_at", spot, part["kind"]) != null, "%s also makes %s" % [id, part["kind"]])
		r.run(1.0)
		r.done()

func test_reaction_by_two_players() -> void:
	var r := SimRig.new(2)
	var q: SimPlayer = r.sim.players[2]
	r.sim.surfaces.call("add", "water", r.at(8, 0), {"by": r.p, "r": 3.0})
	var before: int = q.points
	eq(r.sim.surfaces.call("touch", r.at(9, 0), 1.0, "shock", q), ["live_water"], "touch says what happened")
	eq(q.points, before + int(Data.row("reactions", "live_water")["bonus"]), "the finisher gets the bonus")
	r.done()
