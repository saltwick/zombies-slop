extends TestCase
## How long the brains take. Budget: 6 ms per tick for 150-200 zombies on a Ryzen 3700X, 4 players running about.

const Rig := preload("res://tests/ai_rig.gd")

func _run(map: String, n: int, label: String, secs: float = 12.0) -> float:
	var r := Rig.new(map, 4, 5)
	r.open_all()
	var goals: Array[int] = [-1, -1, -1, -1]
	for p: SimPlayer in r.sim.active():
		p.god = true
	for i: int in n:
		var ty: String = ["walker", "runner", "runner", "runner", "spitter", "brute", "hound"][i % 7]
		var z: Zom = r.sim.spawn_one(ty)
		if z != null and not z.win.is_empty():
			r.sim.G["boards"][z.win["id"]] = 0
	r.step(60)
	r.total = 0
	r.worst = 0
	r.ticks = 0
	var times: PackedInt32Array = []
	var parts := Vector3.ZERO
	var fields: int = 0
	for t: int in int(secs / Rig.DT):
		for i: int in 4: # each player jogs from place to place
			var p: SimPlayer = r.player(i)
			if goals[i] < 0 or p.node == goals[i] or t % 160 == i * 40:
				for k: int in 40:
					goals[i] = r.z.map.random_node(r.sim.rng)
					if r.sim.nav.reachable(goals[i]) and not r.z.map.away(goals[i]) and r.sim.nav.dist(goals[i], p.node) < 40.0:
						break
			var to: int = r.sim.nav.next(goals[i], p.node)
			if to >= 0:
				r.move(p, p.pos.move_toward(r.sim.grid.node_center(to), 6.0 * Rig.DT))
		r.step()
		times.append(r.z.last_usec)
		parts += Vector3(r.z.part_usec) / 1000.0
		fields += 1 if r.z.part_usec.x > 1000 else 0
	times.sort()
	var avg: float = r.total / 1000.0 / r.ticks
	print("      %s, %d zombies: %.2f ms average, %.2f median, %.2f at 95%%, %.2f worst, %d pairs" % [label, r.sim.zombies.size(), avg, times[times.size() / 2] / 1000.0, times[int(times.size() * 0.95)] / 1000.0, r.worst / 1000.0, r.z.crowd.pairs])
	print("        fields %.2f, thinking %.2f, crowding %.2f; ticks with a new field %d%%" % [parts.x / r.ticks, parts.y / r.ticks, parts.z / r.ticks, 100 * fields / r.ticks])
	r.done()
	return avg

func test_speed_big() -> void:
	ok(_run("big", 180, "Pier") < 6.0, "too slow")

func test_speed_classic() -> void:
	ok(_run("classic", 180, "Court") < 6.0, "too slow")

func test_speed_packed() -> void:
	# everybody in one room around two players that stand still
	var r := Rig.new("classic", 2, 5)
	for i: int in 2:
		r.put(r.player(i), 20 + i, 20)
		r.player(i).god = true
	for i: int in 180:
		r.sim.add_zombie("runner", r.at(17 + i % 10, 15 + i % 9), 0.0)
	r.step(60)
	r.total = 0
	r.worst = 0
	r.ticks = 0
	r.step(200)
	var avg: float = r.total / 1000.0 / r.ticks
	print("      packed courtyard, 180 zombies: %.2f ms average, %.2f worst, %d pairs" % [avg, r.worst / 1000.0, r.z.crowd.pairs])
	ok(avg < 8.0, "too slow")
	r.done()
