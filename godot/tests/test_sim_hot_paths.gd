extends TestCase
## Check the shortcuts against the slower queries, including order and boundary ticks.

func test_membership_during_a_blast() -> void:
	var r := SimRig.new()
	var a: Zom = r.dummy(r.at(2, 1))
	var b: Zom = r.dummy(r.at(2, 2))
	var before: Array[Zom] = r.sim.bodies()
	r.sim.remove_zombie(a)
	var c: Zom = r.dummy(r.at(-2, 2))
	eq(before, [a, b], "an in-progress loop retains its input")
	eq(r.sim.bodies(), [b, c], "replacement with the same count")
	r.sim.put_back(a, r.at(4, 3))
	eq(r.sim.near(r.p.pos, 40.0), [b, c, a], "wide search after put back")
	eq(Snapshot.build(r.sim)["z"], Snapshot.encode(r.sim.zombies.values()), "same bytes")
	r.done()

func test_status_refresh_preserves_first_dot() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(2, 1))
	var s: SimModule = r.sim.status
	s.call("add", z, "marked", 3.0)
	s.call("add", z, "burning", 0.45, 20.0)
	r.run(0.2)
	s.call("add", z, "burning", 0.8, 20.0)
	r.run(0.25)
	eq(z.hp, z.max_hp, "no early burn")
	r.run(0.1)
	ok(z.hp < z.max_hp, "first burn still due despite refresh")
	r.run(0.5)
	ok(not z.status.has("burning") and z.status.has("marked"), "expires independently")
	r.done()

func test_obstruction_is_conservative() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rejected: int = 0
	var wrong: int = 0
	for map: String in ["classic", "big"]:
		var grid := MapGrid.new()
		Layout.roll(Data.map(map), 11).apply(grid)
		for w: Dictionary in grid.windows.values():
			var side: Vector3 = Vector3.UP.cross(w["dir"])
			for i: int in 30:
				var eye: Vector3 = w["into"] + w["dir"] * rng.randf_range(0, 10) + side * rng.randf_range(-12, 12) + Vector3.UP * 1.6
				if grid.node_at(eye) < 0:
					continue
				var aim: Vector3 = w["out"] + Vector3.UP
				var d: float = eye.distance_to(aim)
				if grid.ray(eye, (aim - eye) / d, d) >= d - 0.01:
					continue
				var box: AABB = grid.last_occluder()
				if not box.has_volume():
					continue
				for j: int in range(-6, 7):
					var to: Vector3 = aim + side * j * 0.1
					if box.intersects_segment(eye, to) == null:
						continue
					rejected += 1
					d = eye.distance_to(to)
					if grid.ray(eye, (to - eye) / d, d) >= d - 0.01:
						wrong += 1
	ok(rejected > 100, "%d shared obstructions tested" % rejected)
	eq(wrong, 0, "no visible target rejected in %d queries" % rejected)
