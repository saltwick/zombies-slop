extends TestCase
## Fire and ice: what each spell and each upgrade says it does.

func test_hot_potato() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "fire")
	var a: Zom = r.tank(r.at(8, 0))
	var b: Zom = r.tank(r.at(8, 3.2))
	var far: Zom = r.tank(r.at(8, 9))
	r.at_zom(r.p, "fireball", a)
	var got: Array = r.read()
	eq(SimRig.events(got, "cast").size(), 1, "everybody hears of it")
	near(r.magic().ledger(r.p).mana, 55.0, 0.1, "45 mana")
	r.run(0.4)
	near(r.lost(a), 0.45, 0.02, "k on the one it hits")
	ok(r.st(a, "burning"), "burns")
	ok(r.lost(b) > 0.2 and r.lost(b) < 0.4, "less at the rim: %.2f" % r.lost(b))
	eq(far.hp, far.max_hp, "not outside")
	r.run(4.5)
	near(r.lost(a), 0.45 + 0.24, 0.05, "0.06 a second for 4 s")
	r.done()

func test_fire_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "fire", ["extra_meat"])
	var b: Zom = r.tank(r.at(8, 4.4))
	r.at_zom(r.p, "fireball", r.tank(r.at(8, 0)))
	r.run(0.4)
	ok(r.lost(b) > 0.0, "Extra Large Potato is wider")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "fire", ["slow_cook"])
	var z: Zom = r.tank(r.at(8, 0))
	r.at_zom(r.p, "fireball", z)
	r.run(7.0)
	near(r.lost(z), 0.45 + 0.06 * 1.5 * 6.0, 0.06, "Slow Cooker: longer and harder")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "fire", ["hot_floor"])
	z = r.tank(r.at(8, 0))
	r.at_zom(r.p, "fireball", z)
	r.run(0.5)
	ok(r.surf(z.pos, "fire") != null, "The Floor Is Lunch")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "fire", ["backdraft"])
	z = r.dummy(r.at(8, 0), 10.0)
	r.sim.status.call("add", z, "burning", 3.0, 0.1, r.p)
	r.sim.hit(Hit.make(z, r.p, 100.0, ["gun"], "gun"))
	ok(SimRig.events(r.read(), "boon").any(func(e: Dictionary) -> bool: return e["what"] == "mana" and e["n"] >= 4.0), "Second Hand Smoke gives mana")
	r.done()

	r = MagicRig.new()
	r.learn(r.p, "fire", ["chain_reaction"])
	z = r.dummy(r.at(8, 0), 10.0)
	b = r.tank(r.at(9.5, 0))
	r.sim.status.call("add", z, "burning", 3.0, 0.1, r.p)
	r.sim.hit(Hit.make(z, r.p, 100.0, ["gun"], "gun"))
	ok(r.lost(b) > 0.2 and r.st(b, "burning"), "Everybody Goes Off")
	r.done()

## Holds the button and follows these points with the aim, `secs` for each stretch.
func _draw(r: MagicRig, q: SimPlayer, points: Array, secs: float) -> void:
	r.cast(q, "firewall", points[0])
	for i: int in range(1, points.size()):
		var n: int = maxi(1, int(secs / 0.05))
		for k: int in n:
			var to: Vector3 = (points[i - 1] as Vector3).lerp(points[i], float(k + 1) / n)
			r.sim.message(q, {"t": "cast", "spell": "firewall", "a": "hold", "o": r.eye(q), "d": (to - r.eye(q)).normalized()})
			r.run(0.05)
	r.sim.message(q, {"t": "cast", "spell": "firewall", "a": "release"})
	r.run(0.1)

func _len(r: MagicRig) -> float:
	return SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == "end")[-1]["len"]

func _wall(r: MagicRig, secs: float) -> float:
	_draw(r, r.p, [r.at(4, -6), r.at(4, 14)], secs)
	return _len(r)

func test_hot_line() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "fire")
	near(_wall(r, 2.0), 10.0, 0.3, "at most 10 m")
	for x: float in [-6.0, -3.0, 0.0, 3.5]:
		ok(r.surf(r.at(4, x), "fire") != null, "burns at %s" % x)
	ok(r.surf(r.at(4, 7), "fire") == null, "and ends")
	near(r.magic().ledger(r.p).mana, 100.0 - 20.0 - 30.0 + 2.1 * 7.7, 1.6, "20 and 3 a metre")
	ok((r.sim.surfaces.get("patches") as Dictionary).size() <= 4, "few patches: %d" % (r.sim.surfaces.get("patches") as Dictionary).size())
	ok(float(r.sim.surfaces.call("avoid_cost", r.sim.grid.node_at(r.at(4, 0)))) > 0.0, "zombies will not cross it on purpose")
	var z: Zom = r.tank(r.at(4, 0))
	r.run(1.0)
	ok(r.st(z, "burning") and r.lost(z) > 0.08, "who stands in it burns")
	r.run(8.0)
	ok(r.surf(r.at(4, 0), "fire") == null, "8 s")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "fire", ["wide_wall"])
	near(_wall(r, 2.6), 16.0, 0.4, "Fire Hazard is longer")
	r.run(9.0)
	ok(r.surf(r.at(4, 0), "fire") != null, "and burns longer")
	r.done()

func test_hot_line_stops() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "fire")
	r.cast(r.p, "firewall", r.at(4, -6))
	ok(not r.magic().ledger(r.p).ready.has("firewall"), "painting")
	r.run(2.0)
	near(SimRig.events(r.log, "cd")[-1].secs, 10.0, 0.01, "wait after painting")
	ok(r.magic().run_of(r.p, "firewall") == null, "no more words from the client: it ends by itself")
	r.rest(r.p)
	r.magic().ledger(r.p).mana = 0.0 # slack only
	r.p.mem["magic"].mana = -5.0
	var l: float = _wall(r, 2.0)
	ok(l < 7.0, "stops when the mana is gone: %.1f" % l)
	r.rest(r.p)
	_draw(r, r.p, [r.at(4, 0), r.at(4, 0.01)], 5.0)
	near(_len(r), 1.5 * 5.0, 0.4, "standing still uses it up too")
	r.done()

## Two halls and one doorway of 2 m between them, 2.6 m high: x 20..21 at z 40..42.
static func door_map() -> Dictionary:
	return {"id": "test", "name": "Test", "test": true, "size": [40, 40], "rooms": {
		"hall": {"name": "Hall", "h": 0, "ceil": 5, "rects": [[1, 1, 38, 19]]}, "back": {"name": "Back", "h": 0, "ceil": 5, "rects": [[1, 21, 38, 38]]}},
		"doors": [{"id": "d", "a": "hall", "b": "back", "x0": 20, "z0": 20, "x1": 20, "z1": 20, "cost": 750, "label": "Door"}], "windows": [], "spawns": {"players": [[20, 16], [21, 16], [22, 16], [23, 16]], "ground": [{"x": 5, "z": 5, "room": "hall"}, {"x": 34, "z": 34, "room": "back"}]}, "items": []}

func _door_rig(players: int = 1) -> MagicRig:
	var r := MagicRig.new(players, door_map())
	r.sim.grid.set_open("d", true)
	r.sim.nav.refresh()
	for q: SimPlayer in r.sim.players.values():
		r.learn(q, "fire")
		q.pos = Vector3(41.0 + (q.id - 1) * 0.6, 0.0, 34.0)
	return r

const FRAME: Array = [Vector3(39.7, 0.1, 40), Vector3(39.7, 3.3, 40), Vector3(42.3, 3.3, 40), Vector3(42.3, 0.1, 40)]

func _walls(r: MagicRig) -> Array:
	return (r.sim.surfaces.get("patches") as Dictionary).values().filter(func(s: SurfacePatch) -> bool: return s.wall)

func test_fire_up_a_wall_and_round_a_door() -> void:
	var r := _door_rig()
	_draw(r, r.p, FRAME, 0.9)
	var got: Array = _walls(r)
	ok(got.size() >= 3 and got.size() <= 10, "lines on the wall: %d" % got.size())
	near(_len(r), 3.2 * 2 + 2.6, 0.9, "as long as the frame")
	var top: float = 0.0
	for s: SurfacePatch in got:
		ok(s.n.is_equal_approx(Vector3.FORWARD), "sticks to the wall in front: %s" % s.n)
		near(s.a.z, 40.0, 0.02, "on the wall")
		top = maxf(top, maxf(s.a.y, s.b.y))
	near(top, 3.3, 0.15, "over the top")
	ok(got.any(func(s: SurfacePatch) -> bool: return not s.gate.is_empty()), "it knows its doorway")
	ok(r.sim.surfaces.call("avoid_cost", r.sim.grid.node_at(Vector3(41, 0, 41))) > 0.0, "a painted doorway counts for the way")
	eq(r.sim.surfaces.call("avoid_cost", r.sim.grid.node_at(Vector3(35, 0, 39))), 0.0, "the hall does not")
	var through: Zom = r.tank(Vector3(41, 0, 40.6))
	var beside: Zom = r.tank(Vector3(39.7, 0, 39.5))
	var far: Zom = r.tank(Vector3(36, 0, 39.5))
	var out: Zom = r.tank(Vector3(41, 0, 37.5))
	r.run(1.0)
	ok(r.st(through, "burning"), "who walks through the burning frame catches fire")
	ok(r.st(beside, "burning"), "who brushes the wall too")
	ok(not r.st(far, "burning") and not r.st(out, "burning"), "nobody else")
	eq(r.p.hp, r.p.max_hp, "players are not hurt")
	r.run(8.5)
	eq(_walls(r).size(), 0, "8 s")
	eq(r.sim.surfaces.call("avoid_cost", r.sim.grid.node_at(Vector3(41, 0, 41))), 0.0, "and the way is free again")
	r.done()

func test_fire_high_up_does_nothing() -> void:
	var r := _door_rig()
	_draw(r, r.p, [Vector3(30, 4.2, 40), Vector3(35, 4.2, 40)], 1.0)
	ok(_walls(r).size() > 0 and _len(r) > 4.0, "it burns up there and costs its length: %.1f" % _len(r))
	var z: Zom = r.tank(Vector3(33, 0, 39.5))
	r.run(1.0)
	ok(not r.st(z, "burning"), "but reaches nobody below")
	r.done()

func test_fire_from_floor_to_wall_in_one_go() -> void:
	var r := _door_rig()
	_draw(r, r.p, [Vector3(36, 0, 37), Vector3(36, 0, 40), Vector3(36, 1.8, 40)], 0.7)
	var all: Array = (r.sim.surfaces.get("patches") as Dictionary).values()
	var floor_: Array = all.filter(func(s: SurfacePatch) -> bool: return not s.wall)
	ok(floor_.size() > 0 and _walls(r).size() > 0, "both: %d and %d" % [floor_.size(), _walls(r).size()])
	near(_len(r), 4.8, 0.6, "length")
	ok(floor_.any(func(s: SurfacePatch) -> bool: return s.holds(Vector3(36, 0, 39.7))), "the floor burns up to the wall")
	r.done()

func test_fire_two_painters_and_a_late_guest() -> void:
	var r := _door_rig(2)
	var q: SimPlayer = r.sim.players[2]
	r.cast(r.p, "firewall", FRAME[0])
	r.cast(q, "firewall", FRAME[3])
	for k: int in 20:
		for w: Array in [[r.p, FRAME[0], FRAME[1]], [q, FRAME[3], FRAME[2]]]:
			var to: Vector3 = (w[1] as Vector3).lerp(w[2], k / 19.0)
			r.sim.message(w[0], {"t": "cast", "spell": "firewall", "a": "hold", "o": r.eye(w[0]), "d": (to - r.eye(w[0])).normalized()})
		r.run(0.05)
	var by: Dictionary = {}
	for s: SurfacePatch in _walls(r):
		by[s.by] = true
	eq(by.size(), 2, "both burn")
	var rows: Array = r.sim.surfaces.call("join_events", q)
	eq(rows.size(), (r.sim.surfaces.get("patches") as Dictionary).size(), "a late guest hears of all of it")
	for e: Dictionary in rows:
		if e.has("n"):
			ok(e.has("way") and e["n"] is Vector3 and float(e["ttl"]) > 0.0, "with its wall")
	r.done()

func test_fire_doorway_is_never_shut_for_good() -> void:
	var r := _door_rig()
	r.p.god = true
	_draw(r, r.p, FRAME, 0.7)
	for s: SurfacePatch in _walls(r):
		s.end = r.sim.now + 60.0
	var pack: Array[Zom] = []
	for i: int in 6:
		var z: Zom = r.sim.add_zombie("runner", Vector3(39.0 + i * 0.8, 0, 48.0), 0.0)
		z.hp = 1.0e6
		z.max_hp = 1.0e6
		pack.append(z)
	var waited: bool = false
	for i: int in 40:
		r.run(0.25)
		waited = waited or (r.sim.now > 0.0 and pack.all(func(z: Zom) -> bool: return z.pos.z > 41.0) and i == 8)
		if pack.all(func(z: Zom) -> bool: return z.pos.z < 39.5):
			break
	r.run(0.5)
	ok(waited, "they think about it first")
	ok(pack.all(func(z: Zom) -> bool: return z.pos.z < 40.5), "all came through: %s" % [pack.map(func(z: Zom) -> float: return snappedf(z.pos.z, 0.1))])
	ok(pack.all(func(z: Zom) -> bool: return z.hp < z.max_hp), "and got burnt")
	r.done()

func test_fire_on_walls_reacts() -> void:
	var r := _door_rig()
	r.learn(r.p, "lightning")
	_draw(r, r.p, FRAME, 0.7)
	r.rest(r.p)
	r.p.pos = Vector3(41, 0, 37)
	r.read()
	r.cast(r.p, "thunderclap", Vector3(41, 0, 39))
	r.run(0.8)
	ok(SimRig.events(r.log, "react").any(func(e: Dictionary) -> bool: return e["kind"] == "fanned_flames"), "wind carries it off the wall")
	ok((r.sim.surfaces.get("patches") as Dictionary).values().any(func(s: SurfacePatch) -> bool: return not s.wall and s.kind == "fire"), "onto the floor")
	r.done()

func test_little_sun() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "fire")
	var a: Zom = r.tank(r.at(8.5, 0))
	var b: Zom = r.tank(r.at(11, 0))
	r.cast(r.p, "mini_nuke", r.at(5, 0))
	r.run(1.5)
	eq(a.hp, a.max_hp, "still charging")
	r.at_zom(r.p, "fireball", a)
	eq(SimRig.events(r.read(), "nocast").size(), 1, "hands are full")
	r.run(0.9)
	near(r.lost(a), 1.5, 0.05, "then everything goes")
	eq(b.hp, b.max_hp, "within 9 m")
	eq(r.p.hp, r.p.max_hp, "friends and caster only get a tan")
	r.rest(r.p)
	r.cast(r.p, "mini_nuke", r.at(5, 0))
	r.run(1.0)
	r.sim.message(r.p, {"t": "cast", "spell": "mini_nuke", "a": "release"})
	r.run(0.1)
	near(r.magic().ledger(r.p).mana, 100.0 - 80.0 + 40.0 + 1.1 * 7.7, 1.0, "half the mana back")
	r.run(3.0)
	near(r.lost(a), 1.5 + 0.24, 0.1, "no bang")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "fire", ["short_fuse"])
	near(float(AbilityRules.numbers(r.p.stats, "mini_nuke")["charge"]), 1.43, 0.01, "Short Fuse")
	ok(r.p.stats.ask("charge_walk", 0.0, AbilityRules.tags("mini_nuke")) > 0.0, "at full speed")
	r.done()

func test_snowball() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "ice")
	var list: Array[Zom] = []
	for i: int in 9:
		list.append(r.tank(r.at(3 + i, 0.2 * (i % 2))))
	r.cast(r.p, "snowball", r.at(10, 0))
	r.run(1.0)
	var run: SpellsIce.Roll = r.magic().run_of(r.p, "snowball")
	eq(run.carried.size(), 6, "carries six")
	ok(list[0].pos.distance_to(run.pos) < 1.8, "they come along")
	r.run(1.2)
	ok(r.magic().run_of(r.p, "snowball") == null, "bursts at the end")
	ok(r.lost(list[0]) > 0.35 and r.st(list[0], "chilled"), "hurts and chills: %.2f" % r.lost(list[0]))
	near(list[0].pos.x - r.p.pos.x, 16.5, 2.5, "sixteen metres away")
	ok(not list[0].data.has("stuck"), "free again")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "ice", ["packed_snow"])
	eq(int(AbilityRules.numbers(r.p.stats, "snowball")["carry"]), 12, "Packed Snow carries more")
	r.cast(r.p, "snowball", r.at(10, 0))
	r.run(2.3)
	ok(r.magic().run_of(r.p, "snowball") != null, "and rolls further")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "ice")
	r.lay("ice", r.at(5, 0), r.p, 3.0)
	r.lay("ice", r.at(9, 0), r.p, 3.0)
	r.cast(r.p, "snowball", r.at(10, 0))
	r.run(1.3)
	ok(r.magic().run_of(r.p, "snowball").pos.x - r.p.pos.x > 13.5, "faster on ice")
	r.done()

func test_pointed_remark() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "ice", ["splinters"])
	var a: Zom = r.tank(r.at(5, 0))
	var b: Zom = r.tank(r.at(12, 0))
	var c: Zom = r.dummy(r.at(20, 0), 5000.0)
	var pal: Zom = r.tank(r.at(21.0, 2.0))
	r.sim.status.call("add", b, "chilled", 9.0, 1.0)
	r.sim.status.call("add", c, "frozen", 5.0, 1.0)
	r.cast(r.p, "ice_lance", r.at(30, 0) + Vector3.UP * 1.2)
	near(r.lost(a), 0.5, 0.01, "through everybody")
	near(r.lost(b), 0.85, 0.01, "more to the cold")
	ok(c.gone, "frozen ones break")
	near(r.lost(pal), 0.3, 0.02, "shards")
	near(AbilityRules.cooldown(r.p.stats, "ice_lance"), 1.95, 0.01, "Splinters: sooner")
	r.run(0.05)
	ok(SimRig.events(r.log, "boon").size() >= 1, "and mana for a kill")
	r.done()

func test_thin_ice() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "ice", ["thin_ice"])
	ok(AbilityRules.knows(r.p.spells, "slip_n_slay"), "the capstone gives a spell")
	r.lay("water", r.at(0, 0), r.p, 2.0)
	r.cast(r.p, "slip_n_slay", r.at(5, 0))
	r.run(0.3)
	ok(r.sim.module("ice_ride").call("riding", r.p), "riding")
	ok(r.surf(r.p.pos, "ice") != null, "water below freezes")
	r.run(8.5)
	ok(not r.sim.module("ice_ride").call("riding", r.p) and r.magic().runs.is_empty(), "7 s")
	r.done()
