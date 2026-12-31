extends TestCase
## Ward: what it holds, what it costs, what it stops, and that nobody gets stuck, squeezed or lost because of it.

func _held(r: MagicRig, q: SimPlayer = null) -> SpellsWard.Held:
	return r.magic().run_of(q if q else r.p, "ward") as SpellsWard.Held

func _bed(tricks: Array = [], n: int = 1, map: Dictionary = {}) -> MagicRig:
	var r := MagicRig.new(n, map)
	for q: SimPlayer in r.sim.players.values():
		r.learn(q, "shield")
	for t: String in tricks:
		r.trick(r.p, "ward", t)
	return r

## Real zombies that walk.
func _crowd(r: MagicRig, n: int, at: Vector3, ty: String = "walker") -> Array[Zom]:
	var out: Array[Zom] = []
	for i: int in n:
		var z: Zom = r.sim.add_zombie(ty, at + Vector3((i % 6) * 0.9, 0, (floori(i / 6.0) - n / 12.0) * 0.9), 0.0)
		z.state = E.ZS.CHASE
		z.hp = 1.0e7
		z.max_hp = 1.0e7
		out.append(z)
	return out

func _up(r: MagicRig, to: Vector3) -> void:
	r.p.pitch = 0.0
	r.cast(r.p, "ward", to + Vector3.UP * 1.6)

## The owner does what a client does: turns, says it holds, and is pushed back or walks as far as the host's number lets it.
func _stand(r: MagicRig, secs: float, walk: float = 0.0) -> void:
	for i: int in roundi(secs / 0.1):
		var w: SpellsWard.Held = _held(r)
		if w == null:
			return
		var v: float = minf(walk, w.v) if walk > 0.0 else minf(0.0, w.v)
		r.p.pos = r.sim.grid.slide(r.p.pos, WardRules.forward(w.yaw) * v * 0.1, 0.4)
		r.hold(r.p, "ward", 0.1)

func test_speed_under_load() -> void:
	near(WardRules.speed(0.0, 6.0), 5.1, 0.001, "nobody there: a little slower")
	near(WardRules.speed(6.0, 6.0), 2.55, 0.001, "half")
	near(WardRules.speed(12.0, 6.0), 0.0, 0.001, "I hold them")
	near(WardRules.speed(18.0, 6.0), -0.75, 0.001, "they push me")
	near(WardRules.speed(60.0, 6.0), -1.5, 0.001, "never faster than that")
	eq([WardRules.weight("walker"), WardRules.weight("hound"), WardRules.weight("brute", true), WardRules.weight("llama", true, true), WardRules.weight("boss", true, true)], [1.0, 0.5, 6.0, 16.0, 30.0], "weights")

func test_nobody_gets_through() -> void:
	var r: MagicRig = _bed()
	var list: Array[Zom] = _crowd(r, 60, r.at(4, 0))
	_up(r, r.at(10, 0))
	var worst: float = 0.0
	var jitter: float = 0.0
	var before: Dictionary = {}
	var aside: Dictionary[int, bool] = {}
	var front: float = float(Data.row("spells", "ward")["front"])
	var hp: float = r.p.hp
	for i: int in 60: # six seconds
		_stand(r, 0.1)
		var w: SpellsWard.Held = _held(r)
		if w == null:
			break
		for z: Zom in list:
			var at: Vector2 = WardRules.local(r.p.pos, w.yaw, z.pos)
			if absf(at.x) > 2.6:
				aside[z.id] = true # the sides are free: whoever walks round comes to me, that is not through
			if absf(at.x) < 2.2 and at.y > 0.0 and not aside.has(z.id):
				worst = maxf(worst, WardRules.depth(at.x, 5.0, front) - at.y)
				if i > 30 and before.has(z.id):
					jitter = maxf(jitter, (z.pos - before[z.id]).length())
			before[z.id] = z.pos
		if i == 25:
			ok(w.load > 6.0, "sixty of them press: %.1f" % w.load)
	ok(worst < 0.25, "nobody in front comes closer than the wall: %.2f m" % worst)
	ok(jitter < 0.9, "nobody jumps about: %.2f m in a tenth" % jitter)
	eq(r.p.hp, hp, "and nobody in front hits me while the sides are free")
	r.done()

func test_pushing() -> void:
	var r: MagicRig = _bed(["spikes"])
	var list: Array[Zom] = [r.tank(r.at(3, 0)), r.tank(r.at(3, 1))]
	_up(r, r.at(10, 0))
	_stand(r, 2.0, 5.0)
	ok(list[0].pos.x - r.p.pos.x > 1.4 and list[0].pos.x > r.at(0, 0).x + 1.0, "they are pushed along")
	var gone: float = list[0].pos.x - 41.0
	ok(gone > 5.0, "%.1f m" % gone)
	ok(r.lost(list[0]) > 0.3, "with spikes that hurts: %.2f" % r.lost(list[0]))
	r.done()

func test_not_into_walls_and_not_over_edges() -> void:
	var m: Dictionary = SimRig.flat_map()
	m["pillars"] = [{"x0": 24, "z0": 1, "x1": 24, "z1": 38}]
	var r: MagicRig = _bed([], 1, m)
	var z: Zom = r.tank(r.at(4, 0))
	_up(r, r.at(10, 0))
	_stand(r, 3.0, 5.0)
	ok(z.pos.x < 48.0 - 0.2 and r.sim.grid.node_at(z.pos) >= 0, "a wall behind it stops it: %.2f" % z.pos.x)
	ok(z.pos.x - r.p.pos.x > 1.2, "and me: it is not squeezed through")
	r.done()

func test_big_ones_push_back() -> void:
	var r: MagicRig = _bed()
	for i: int in 3:
		_crowd(r, 1, r.at(3.4, i * 1.9 - 1.9), "brute")
	_up(r, r.at(10, 0))
	_stand(r, 1.6)
	near(_held(r).load, 18.0, 1.5, "three Big Lads")
	ok(_held(r).v < -0.4, "I go backwards")
	r.done()

func test_what_it_stops() -> void:
	var r: MagicRig = _bed([], 2)
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(-2, 0)
	_up(r, r.at(10, 0))
	r.hold(r.p, "ward", 0.2)
	for who: SimPlayer in [r.p, q]:
		var hp: float = who.hp
		r.sim.damage_player(who, 30.0, r.at(2.5, 0), ["zombie", "melee"])
		eq(who.hp, hp, "a swing from the front")
		r.sim.damage_player(who, 30.0, r.at(-1, 3), ["zombie", "melee"])
		ok(who.hp < hp, "not one from the side")
	var hp: float = q.hp
	var z: Zom = r.tank(r.at(12, 0), "spitter")
	AiAttacks.spit(r.sim, z, q.pos, 20.0)
	r.hold(r.p, "ward", 1.6)
	eq(q.hp, hp, "spit")
	ok(SimRig.events(r.log, "spell").any(func(e: Dictionary) -> bool: return e["a"] == "block"), "told")
	r.let_go(r.p, "ward")
	r.run(0.1)
	AiAttacks.spit(r.sim, z, q.pos, 20.0)
	r.run(1.6)
	ok(q.hp < hp, "but only while it is up")
	r.done()

func test_it_ends() -> void:
	var r: MagicRig = _bed()
	_crowd(r, 40, r.at(3.5, 0))
	_up(r, r.at(10, 0))
	var t: float = 0.0
	while _held(r) != null and t < 40.0:
		_stand(r, 0.5)
		r.p.hp = r.p.max_hp
		t += 0.5
	ok(t > 5.0 and t < 16.0, "a full crowd: %.1f s" % t)
	var ends: Array = SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] in ["burst", "end"])
	eq(ends.map(func(e: Dictionary) -> String: return e["a"]), ["burst", "end"], "it bursts")
	near(SimRig.events(r.log, "cd")[-1]["secs"], 8.0, 0.01, "eight seconds until the next")
	r.done()
	r = _bed()
	_up(r, r.at(10, 0))
	t = 0.0
	while _held(r) != null and t < 60.0:
		r.hold(r.p, "ward", 0.5)
		t += 0.5
	ok(t > 20.0 and t < 32.0, "with nobody there it ends too, nothing comes back meanwhile: %.1f s" % t)
	r.rest(r.p)
	_up(r, r.at(10, 0))
	r.hold(r.p, "ward", 0.5)
	r.let_go(r.p, "ward")
	r.run(0.1)
	near(SimRig.events(r.log, "cd")[-1]["secs"], 5.0, 0.01, "let go early: five")
	r.done()

func test_throw() -> void:
	var r: MagicRig = _bed(["throw"])
	var list: Array[Zom] = _crowd(r, 18, r.at(2.8, 0))
	_up(r, r.at(10, 0))
	_stand(r, 1.0)
	var load: float = _held(r).load
	r.let_go(r.p, "ward")
	r.run(1.0)
	var t: Dictionary = SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == "throw")[0]
	near(t["share"], load / 24.0, 0.05, "with all it held")
	var far: float = 0.0
	for z: Zom in list:
		far = maxf(far, z.pos.x - r.p.pos.x)
	ok(far > 7.0, "off they go: %.1f m" % far)
	ok(list.filter(func(z: Zom) -> bool: return r.lost(z) > 0.3).size() >= 8, "and it hurts")
	r.done()

func test_two_wards_side_by_side() -> void:
	var r: MagicRig = _bed([], 2)
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(0, 4.6)
	var list: Array[Zom] = _crowd(r, 50, r.at(4, 2.3))
	_up(r, r.at(10, 0))
	r.cast(q, "ward", q.pos + Vector3(10, 1.6, 0))
	for i: int in 40:
		for w: SimPlayer in [r.p, q]:
			r.sim.message(w, {"t": "cast", "spell": "ward", "a": "hold", "o": r.eye(w), "d": Vector3.RIGHT})
		r.run(0.1)
		for z: Zom in list:
			ok(z.pos.is_finite(), "somewhere")
	for w: SimPlayer in [r.p, q]:
		if _held(r, w) == null:
			continue
		for z: Zom in list:
			var at: Vector2 = WardRules.local(w.pos, _held(r, w).yaw, z.pos)
			ok(absf(at.x) > 2.3 or at.y < 0.2 or at.y > WardRules.depth(at.x, 5.0, 1.5) - 0.3, "nobody between me and my wall: %s" % at)
	r.done()

func test_down_with_it() -> void:
	var r: MagicRig = _bed()
	_up(r, r.at(10, 0))
	r.hold(r.p, "ward", 0.3)
	r.sim.module("players").call("_go_down", r.p)
	r.run(0.1)
	ok(_held(r) == null and not r.p.mem.has("warding"), "down: gone")
	r.done()
