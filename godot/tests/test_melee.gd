extends TestCase
## The four knives of the luggage case and its four pairs of gloves, on a real sim.

func _rig(knife: String, round_: int = 15) -> SimRig:
	var r := SimRig.new()
	r.p.knife = knife
	r.sim.G["round"] = round_
	r.sim.refresh_stats(r.p)
	return r

func _hit(r: SimRig, list: Array, heavy: bool = false) -> void:
	var ids: Array = list.map(func(z: Zom) -> int: return z.id)
	r.sim.message(r.p, {"t": "melee", "ids": ids, "heavy": heavy})

func test_damage_grows_with_the_round() -> void:
	for id: String in Data.t("crates")["stash"]["knives"]:
		var k: Dictionary = Data.row("knives", id)
		for n: int in [10, 20, 25]:
			var r: SimRig = _rig(id, n)
			var z: Zom = r.dummy(r.at(1.8, 0), 1e6)
			_hit(r, [z])
			near(1e6 - z.hp, float(k["k"]) * Hooks.rh(r.sim), 1.0, "%s in round %d" % [id, n])
			r.done()

func test_big_ones_have_a_limit() -> void:
	var r: SimRig = _rig("m9", 20)
	var z: Zom = r.dummy(r.at(1.8, 0), 100000.0, "llama")
	_hit(r, [z])
	near(100000.0 - z.hp, maxf(550.0, 100000.0 * float(Data.row("combat", "melee")["boss"])), 1.0, "a small share of its health")
	r.done()

func test_cleave_reach_and_leap() -> void:
	for row: Array in [["falchion", 8], ["m9", 2], ["butterfly", 3]]:
		var r: SimRig = _rig(row[0])
		var list: Array = []
		for i: int in 10:
			list.append(r.dummy(r.at(1.6, -1.0 + i * 0.2), 1e6))
		_hit(r, list)
		eq(list.filter(func(z: Zom) -> bool: return z.hp < 1e6).size(), row[1], "%s hits this many" % row[0])
		r.done()
	var far: Dictionary = {}
	for id: String in ["butterfly", "m9"]:
		var r: SimRig = _rig(id)
		var z: Zom = r.dummy(r.at(5.6, 0), 1e6)
		_hit(r, [z])
		far[id] = z.hp < 1e6
		r.done()
	eq(far, {"butterfly": false, "m9": true}, "only the fork gets there")

func test_hits_protect() -> void:
	var r: SimRig = _rig("falchion")
	r.sim.damage_player(r.p, 20.0, r.at(1, 0))
	near(r.p.hp, 105.0, 0.1, "nothing without a hit")
	_hit(r, [r.dummy(r.at(1.8, 0), 1e6)])
	r.sim.damage_player(r.p, 20.0, r.at(1, 0))
	near(r.p.hp, 93.0, 0.1, "40% less right after one")
	r.run(1.3)
	r.sim.damage_player(r.p, 20.0, r.at(1, 0))
	near(r.p.hp, 73.0, 0.1, "over")
	r.done()

func test_rhythm_and_healing() -> void:
	var r: SimRig = _rig("butterfly")
	var z: Zom = r.dummy(r.at(1.8, 0), 1e6)
	for i: int in 9:
		_hit(r, [z])
		r.run(0.35)
	near(r.p.stats.ask("melee_rate", 1.0), pow(1.08, 5), 0.01, "five steps faster")
	r.run(2.6)
	near(r.p.stats.ask("melee_rate", 1.0), 1.0, 0.001, "gone after a pause")
	r.done()
	r = _rig("karambit")
	r.p.hp = 50.0
	_hit(r, [r.dummy(r.at(1.8, 0), 10.0)])
	near(r.p.hp, 68.0, 0.1, "a knife kill heals 18")
	r.done()

func test_gloves() -> void:
	var r := SimRig.new()
	var wear := func(id: String) -> void:
		r.p.gloves = id
		r.sim.refresh_stats(r.p)
	wear.call("bloodhound")
	r.p.hp = 50.0
	r.sim.give_weapon(r.p, "ak")
	r.sim.message(r.p, {"t": "hit", "w": "ak", "h": [[r.dummy(r.at(5, 0), 10.0).id, false]]})
	near(r.p.hp, 57.0, 0.1, "a kill with a gun heals")
	r.sim.hit(Hooks.hit_k(r.sim, r.dummy(r.at(5, 0), 10.0), r.p, 1.0, PackedStringArray(["ability", "fire"])))
	near(r.p.hp, 64.0, 0.1, "one with a spell too")
	var before: float = r.p.stats.ask("head_mult", 3.0)
	wear.call("specialist")
	near(r.p.stats.ask("head_mult", 3.0), before * 1.3, 0.001, "headshots")
	wear.call("sport")
	near(r.p.stats.ask("move_speed", 5.0), 5.6, 0.001, "on foot")
	wear.call("plain")
	r.p.points = 0
	r.sim.kill(r.dummy(r.at(5, 0), 10.0), r.p, Hit.make(r.dummy(r.at(5, 1), 10.0), r.p, 1.0, ["bullet"]))
	var plain: int = r.p.points
	wear.call("midas")
	r.p.points = 0
	r.sim.kill(r.dummy(r.at(5, 0), 10.0), r.p, Hit.make(r.dummy(r.at(5, 1), 10.0), r.p, 1.0, ["bullet"]))
	near(r.p.points, plain * 1.3, 10.0, "kills pay more: %d, plain %d" % [r.p.points, plain])
	r.done()
