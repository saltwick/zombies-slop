extends TestCase
## The whole sim step on Soggy Bottom Resort with 200 zombies and four players running about, two of them near the Big Slide.
## Name contains _speed: tools/test.sh runs it alone at the end, so the numbers mean something.

const Rig := preload("res://tests/ai_rig.gd")

func test_step_speed() -> void:
	var r := Rig.new("resort", 4, 5)
	r.open_all()
	for p: SimPlayer in r.sim.active():
		p.god = true
	# top of the tower, foot of the slide, river, far away
	for row: Array in [[0, Vector3(15, 8, 30)], [1, Vector3(33, 0, 33)], [2, Vector3(17, 0, 13)], [3, Vector3(41, 0, 49)]]:
		_stand(r, r.player(row[0]), row[1])
	for i: int in 200:
		var z: Zom = r.sim.spawn_one(["walker", "runner", "runner", "runner", "spitter", "brute", "hound"][i % 7])
		if z != null and not z.win.is_empty():
			r.sim.G["boards"][z.win["id"]] = 0
	r.step(100)
	var goals: Array[int] = [-1, -1, -1, -1]
	var times: PackedInt32Array = []
	var ai: PackedInt32Array = []
	for t: int in 400:
		for i: int in [2, 3]: # two jog about, two stay
			var p: SimPlayer = r.player(i)
			if goals[i] < 0 or p.node == goals[i] or t % 160 == i * 40:
				for k: int in 40:
					goals[i] = r.z.map.random_node(r.sim.rng)
					if r.sim.nav.reachable(goals[i]) and not r.z.map.away(goals[i]) and r.sim.nav.dist(goals[i], p.node) < 40.0:
						break
			var to: int = r.sim.nav.next(goals[i], p.node)
			if to >= 0:
				_stand(r, p, p.pos.move_toward(r.sim.grid.node_center(to), 0.3))
		var t0: int = Time.get_ticks_usec()
		r.sim.step(0.05)
		times.append(Time.get_ticks_usec() - t0)
		ai.append(r.z.last_usec)
		r.sim.take_outbox()
	var n: int = r.sim.zombies.size()
	r.done()
	print("      resort, %d zombies: whole step %s, zombies %s" % [n, _line(times), _line(ai)])
	ok(n > 190, "%d zombies" % n)
	times.sort()
	# Half a tick. The old map without the slide took just as long (12 to 13 ms on a busy machine, both), so this only catches a new way to waste time.
	ok(times[times.size() / 2] < 25000, "median step %d usec" % times[times.size() / 2])

func _stand(r: Rig, p: SimPlayer, at: Vector3) -> void:
	p.pos = at
	var n: int = r.sim.grid.node_at(at)
	if n >= 0:
		p.node = n

func _line(list: PackedInt32Array) -> String:
	var s: PackedInt32Array = list.duplicate()
	s.sort()
	var sum: float = 0.0
	for v: int in s:
		sum += v
	return "%.2f ms average, %.2f median, %.2f at 95%%, %.2f worst" % [sum / s.size() / 1000.0, s[s.size() / 2] / 1000.0, s[int(s.size() * 0.95)] / 1000.0, s[-1] / 1000.0]
