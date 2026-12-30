extends TestCase
## Ice Wall: where it fits, what it stops, how it breaks, whom it lifts, and that nothing of it stays behind.

func _bed(tricks: Array = [], n: int = 1, map: Dictionary = {}) -> MagicRig:
	var r := MagicRig.new(n, map)
	for q: SimPlayer in r.sim.players.values():
		r.learn(q, "ice")
	for t: String in tricks:
		r.trick(r.p, "ice_wall", t)
	return r

func _walls(r: MagicRig) -> IceWalls:
	return r.sim.module("ice_walls") as IceWalls

func _put(r: MagicRig, at: Vector3, turn: float = 0.0, q: SimPlayer = null) -> void:
	var who: SimPlayer = q if q else r.p
	r.rest(who)
	r.cast(who, "ice_wall", at, {"at": at, "turn": turn > 0.0})
	r.sim.step(0.05)

func _walker(r: MagicRig, at: Vector3, ty: String = "walker") -> Zom:
	var z: Zom = r.sim.add_zombie(ty, at, 0.0)
	z.state = E.ZS.CHASE
	z.hp = 1.0e7
	z.max_hp = 1.0e7
	return z

func _a(r: MagicRig, what: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(SimRig.events(r.log, "wall").filter(func(e: Dictionary) -> bool: return e.get("a", "") == what))
	return out

func test_it_stands_and_goes() -> void:
	var r: MagicRig = _bed()
	var nodes: int = r.sim.grid.prim_on.size()
	_put(r, r.at(6, 0))
	r.run(1.0)
	eq(_a(r, "add").size(), 1, "told")
	eq((_a(r, "add")[0]["blocks"] as Array).size(), 5, "five blocks")
	near(r.sim.grid.ray(r.at(0, 0) + Vector3.UP, Vector3.RIGHT, 20.0), 5.6, 0.3, "in the way")
	r.run(11.5)
	eq(_a(r, "break").size(), 5, "gone after twelve seconds")
	eq(_a(r, "break")[0]["how"], "end", "of old age")
	near(r.sim.grid.ray(r.at(0, 0) + Vector3.UP, Vector3.RIGHT, 20.0), 20.0, 0.1, "free again")
	for i: int in 6:
		_put(r, r.at(6, i % 3))
		r.run(0.5)
	eq(_walls(r).walls.size(), 1, "one for each of us")
	ok(r.sim.grid.prim_on.size() <= nodes + 14, "places are used again: %d" % (r.sim.grid.prim_on.size() - nodes))
	r.done()

func test_doorway() -> void:
	var m: Dictionary = SimRig.flat_map()
	m["pillars"] = [{"x0": 24, "z0": 1, "x1": 24, "z1": 19}, {"x0": 24, "z0": 21, "x1": 24, "z1": 38}]
	var r: MagicRig = _bed([], 1, m)
	r.p.pos = Vector3(43, 0, 41)
	_put(r, Vector3(49, 0, 41))
	r.run(0.6)
	var n: int = (_a(r, "add")[0]["blocks"] as Array).size()
	ok(n >= 1 and n <= 3, "as many as fit: %d" % n)
	near(r.sim.grid.ray(Vector3(43, 1, 41), Vector3.RIGHT, 12.0), 5.6, 0.4, "and it is shut")
	r.done()

func test_low_ceiling() -> void:
	var m: Dictionary = SimRig.flat_map()
	m["rooms"]["hall"].erase("sky")
	m["rooms"]["hall"]["ceil"] = 2.6
	var r: MagicRig = _bed([], 1, m)
	r.p.pos = r.at(6, 0)
	r.p.pitch = -1.2
	_put(r, r.at(6, 0))
	r.run(0.8)
	eq(_a(r, "add").size(), 1, "it fits")
	var over_me: int = 0
	for b: IceWalls.Block in _walls(r).walls[0].blocks:
		var top: float = float(b.row["h"])
		ok(top <= 2.6, "under the ceiling: %.2f" % top)
		if IceWallRules.inside(b.row["pos"], _walls(r).walls[0].yaw, float(b.row["w"]), 1.0, r.p.pos, 0.4):
			over_me += 1
			ok(top <= 2.6 - AbilityRules.HEIGHT, "and room for a head: %.2f" % top)
	ok(over_me < 5, "only where somebody stands")
	r.done()

func test_it_lifts() -> void:
	var r: MagicRig = _bed()
	var z: Zom = _walker(r, r.at(6, 0))
	_put(r, r.at(6, 0))
	r.run(0.6)
	ok(z.pos.y > 2.0 and z.pos.y < 3.2, "a walker goes up with it: %.2f" % z.pos.y)
	r.run(13.0)
	ok(z.pos.y < 0.2, "and comes down again")
	ok(r.sim.grid.node_at(z.pos) >= 0, "on the floor")
	r.done()

func test_bullets_and_knives() -> void:
	var r: MagicRig = _bed()
	var z: Zom = _walker(r, r.at(10, 0))
	r.sim.status.call("add", z, "frozen", 9.0, 1.0, r.p, false)
	_put(r, r.at(5, 0))
	r.run(0.5)
	for i: int in 6:
		r.sim.message(r.p, {"t": "fire", "w": r.p.weapon()["id"], "o": r.eye(r.p), "d": [Vector3.RIGHT]})
		r.run(0.2)
	ok(not _a(r, "hit").is_empty(), "bullets chip it")
	ok(r.sim.grid.ray(r.eye(r.p), Vector3.RIGHT, 20.0) < 6.0, "and end there")
	ok(_walls(r).between(r.at(10, 0) + Vector3.UP, r.eye(r.p)), "spit asks and is told")
	var hp: float = r.p.hp
	AiAttacks.spit(r.sim, z, r.p.pos, 20.0)
	r.run(1.6)
	eq(r.p.hp, hp, "it does not come through")
	var left: float = _walls(r).walls[0].blocks[2].hp
	r.p.pos = r.at(3.7, 0)
	r.p.yaw = -PI * 0.5
	r.sim.message(r.p, {"t": "melee", "ids": []})
	r.run(0.3)
	ok(_walls(r).walls[0].blocks[2].hp < left, "a knife too")
	r.done()

func test_they_break_through() -> void:
	# a corridor that is shut: no way round
	var m: Dictionary = SimRig.flat_map()
	m["rooms"]["hall"]["rects"] = [[1, 20, 38, 21]]
	var r: MagicRig = _bed([], 1, m)
	for i: int in 8:
		_walker(r, r.at(12 + i * 0.8, i % 3 - 1))
	_put(r, r.at(6, 0))
	var t: float = 0.0
	while t < 11.0 and _a(r, "break").is_empty():
		r.run(0.25)
		t += 0.25
	ok(not _a(r, "break").is_empty(), "a block falls after %.1f s" % t)
	ok(t > 1.5, "not at once")
	r.p.hp = 1.0e6
	r.run(5.0)
	ok(r.sim.zombies.values().any(func(z: Zom) -> bool: return z.pos.x < r.at(5.0, 0).x), "through the gap")
	r.done()

func test_they_go_round() -> void:
	var r: MagicRig = _bed()
	var z: Zom = _walker(r, r.at(14, 0))
	_put(r, r.at(7, 0))
	r.run(9.0)
	ok(z.pos.distance_to(r.p.pos) < 3.0, "round it: %.1f m away" % z.pos.distance_to(r.p.pos))
	eq(_a(r, "break").size(), 0, "nobody bothers to break it in the open")
	r.done()

func test_big_ones_do_not_care() -> void:
	for ty: String in ["boss", "llama"]:
		if not Data.t("zombies").has(ty):
			continue
		var r: MagicRig = _bed()
		var z: Zom = _walker(r, r.at(12, 0), ty)
		_put(r, r.at(6, 0))
		r.p.hp = 1.0e6
		r.run(9.0)
		ok(not _a(r, "break").is_empty(), "%s smashes it, now %.1f m away" % [ty, z.pos.distance_to(r.p.pos)])
		r.done()

func test_fire_melts_it() -> void:
	var r: MagicRig = _bed()
	_put(r, r.at(6, 0))
	r.run(0.5)
	for i: int in 12:
		_walls(r).heat(r.at(6, 0), 2.0, r.p)
		r.run(0.1)
	ok(not _a(r, "break").is_empty(), "melts")
	r.done()

func test_shards_and_topple() -> void:
	var r: MagicRig = _bed(["shards", "topple"])
	var z: Zom = r.tank(r.at(9, 0))
	_put(r, r.at(6, 0))
	r.run(1.0)
	_put(r, r.at(6, 0))
	r.run(1.5)
	eq(_a(r, "fall").size(), 1, "press again: it goes over")
	ok(r.lost(z) > 0.3, "on top of them")
	r.done()

func test_late_joiner_sees_it() -> void:
	var r: MagicRig = _bed()
	_put(r, r.at(6, 0))
	r.run(0.5)
	eq(_walls(r).join_events(r.p).size(), 1, "told to whoever comes in now")
	r.done()
