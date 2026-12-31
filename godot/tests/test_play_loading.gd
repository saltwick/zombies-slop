extends TestCase
## A computer that is still building the map: nobody sees or hurts its player, the round waits when everybody loads. Found by the autopilot: dead before the first picture.

func test_loading_player_is_safe() -> void:
	var r := SimRig.new()
	var q: SimPlayer = r.sim.join({"t": "join", "name": "Slow", "color": 1, "loads": true})
	r.sim.step(0.05)
	var z: Zom = r.dummy(q.pos + Vector3(1, 0, 0), 100.0)
	ok(not r.sim.targetable(q, z), "not a target while loading")
	r.sim.now += 6.0 # past the usual grace of somebody who joins late
	r.sim.damage_player(q, 50.0, z.pos)
	eq(q.hp, q.max_hp, "not hurt while loading")
	r.sim.message(q, {"t": "i", "pos": q.pos, "yaw": 0.0, "pitch": 0.0, "f": 0})
	ok(r.sim.targetable(q, z), "in the game with the first position")
	r.sim.damage_player(q, 50.0, z.pos)
	eq(q.hp, q.max_hp, "two seconds to look around")
	r.sim.now += 2.1
	r.sim.damage_player(q, 50.0, z.pos)
	ok(q.hp < q.max_hp, "then like everybody")
	r.done()

func test_round_waits_for_the_first_screen() -> void:
	var r := SimRig.new()
	r.p.loads = true
	r.sim.start()
	var before: float = r.sim.G["inter"]
	r.run(1.0)
	eq(r.sim.G["inter"], before, "the clock stands still while everybody loads")
	r.sim.message(r.p, {"t": "i", "pos": r.p.pos, "yaw": 0.0, "pitch": 0.0, "f": 0})
	r.run(1.0)
	ok(float(r.sim.G["inter"]) < before, "and runs once somebody is there")
	r.done()

func test_stale_input_near_spawn_does_not_end_loading() -> void:
	var r := SimRig.new()
	r.p.loads = true
	var old := {"t": "i", "run": r.sim.G.get("run", 0), "pos": r.p.pos + Vector3.RIGHT, "yaw": 0.0, "pitch": 0.0, "f": 0}
	r.sim.start()
	var spawn := r.p.pos
	r.sim.message(r.p, old)
	eq(r.p.pos, spawn, "old body cannot move new player")
	ok(r.p.load_t > r.sim.now, "still protected while the new grid loads")
	old.run = r.sim.G.get("run", 0)
	r.sim.message(r.p, old)
	eq(r.p.pos, old.pos, "movement from the new game works immediately")
	r.done()
