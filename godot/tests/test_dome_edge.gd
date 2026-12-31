extends TestCase
## Nobody pokes through a dome: not the long ones, and not those who come out of thin air inside it.

func test_hounds_stay_out() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	for i: int in 16:
		var z: Zom = r.sim.add_zombie("hound", r.p.pos + Vector3(7.0, 0, 0).rotated(Vector3.UP, TAU * i / 16), 0.0)
		z.max_hp = 1.0e6
		z.hp = 1.0e6
	r.cast(r.p, "bubble", r.p.pos)
	r.run(1.0)
	var deep: float = 9.0
	for i: int in 50:
		r.run(0.05)
		var s: SurfacePatch = r.surf(r.p.pos, "bubble")
		if s == null:
			break
		for z: Zom in r.sim.zombies.values():
			deep = minf(deep, Vector2(z.pos.x - s.pos.x, z.pos.z - s.pos.z).length() - s.r)
	print("closest to the rim: %.2f" % deep)
	ok(deep > 1.0, "snout outside")
	r.done()

func test_out_of_thin_air() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	r.cast(r.p, "bubble", r.at(6, 0))
	r.run(0.1)
	var s: SurfacePatch = r.sim.surfaces.call("dome_at", r.p.pos)
	ok(s != null, "a dome")
	var z: Zom = r.sim.add_zombie("hound", s.pos + Vector3(0.6, 0, 0), 0.0)
	z.state = E.ZS.SPAWN
	z.rise_t = r.sim.now + 1.0
	r.run(0.4)
	ok(Vector2(z.pos.x - s.pos.x, z.pos.z - s.pos.z).length() > s.r + 1.0, "out before it is there")
	r.done()
