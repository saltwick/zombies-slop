extends TestCase
## Sim.near() has body_dist() written out for speed. Same zombies in the same order as the plain version, for every kind and exactly on the edge.

func _plain(sim: Sim, pos: Vector3, r: float) -> Array[Zom]:
	var out: Array[Zom] = []
	var wide: float = r + 3.0
	var x0: int = floori((pos.x - wide) / Sim.CELL_HASH)
	var x1: int = floori((pos.x + wide) / Sim.CELL_HASH)
	var z0: int = floori((pos.z - wide) / Sim.CELL_HASH)
	var z1: int = floori((pos.z + wide) / Sim.CELL_HASH)
	if (x1 - x0 + 1) * (z1 - z0 + 1) > sim._hash.size():
		for z: Zom in sim.zombies.values():
			if Sim.body_dist(z, pos) <= r:
				out.append(z)
		return out
	for x: int in range(x0, x1 + 1):
		for y: int in range(z0, z1 + 1):
			for z: Zom in sim._hash.get((x + 512) * 4096 + y + 512, []):
				if not z.gone and Sim.body_dist(z, pos) <= r:
					out.append(z)
	return out

## One dense pack fills few squares of the grid, so every search looks at everybody.
func test_near_in_a_pack() -> void:
	var r := FxKit.new()
	for i: int in 150:
		r.dummy(r.at(r.sim.rng.randf_range(-5, 5), r.sim.rng.randf_range(-5, 5)), 1000.0, ["walker", "hound", "brute"][i % 3])
	r.sim.rehash()
	var wrong: int = 0
	for z: Zom in r.sim.zombies.values():
		for r_: float in [0.5, 2.6, 5.0, 24.0]:
			for at: Vector3 in [z.pos, z.pos + Vector3.RIGHT * (z.radius + r_), z.pos + Vector3.UP * (z.height + r_), z.pos + Vector3(r_, 1.0, -r_)]:
				wrong += 0 if r.sim.near(at, r_) == _plain(r.sim, at, r_) else 1
	eq(wrong, 0, "same zombies, same order")
	r.done()

func test_near_is_body_dist() -> void:
	var r := FxKit.new()
	var kinds: Array[String] = ["walker", "hound", "brute", "llama", "boss"]
	var all: Array[Zom] = []
	for i: int in 300:
		var z: Zom = r.dummy(Vector3(r.sim.rng.randf_range(4, 76), r.sim.rng.randf_range(0, 3), r.sim.rng.randf_range(4, 76)), 1000.0, kinds[i % kinds.size()])
		if i % 7 == 0:
			r.sim.status.call("add", z, "tiny", 99.0, 1.0, r.p)
		all.append(z)
	r.sim.rehash()
	r.sim.remove_zombie(all[5]) # dead since the last rehash: still in the grid, no longer in the list
	all.remove_at(5)
	var sizes: Dictionary = {}
	var hashed: int = 0
	var wrong: int = 0
	var checks: int = 0
	for z: Zom in all:
		sizes["%s %.2f %.2f %s" % [z.ty, z.radius, z.height, z.tiny]] = true
		for r_: float in [0.5, 2.6, 5.0]:
			var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, r.sim.rng.randf() * TAU)
			for at: Vector3 in [z.pos, z.pos + side * (z.radius + r_), z.pos + side * (z.radius + r_ - 0.0001), z.pos + side * (z.radius + r_ + 0.0001),
				z.pos + Vector3.UP * (z.height + r_ + z.radius), z.pos + Vector3.UP * (z.height + r_), z.pos + Vector3.DOWN * (r_ + z.radius), z.pos + Vector3.DOWN * r_,
				z.pos + side * r_ * 0.7 + Vector3.UP * (z.height + r_ * 0.7), z.pos + Vector3(r.sim.rng.randf_range(-9, 9), r.sim.rng.randf_range(-4, 6), r.sim.rng.randf_range(-9, 9))]:
				checks += 1
				wrong += 0 if r.sim.near(at, r_) == _plain(r.sim, at, r_) else 1
				hashed += 1 if pow(ceilf((r_ + 3.0) / 2.0) + 1.0, 2.0) < r.sim._hash.size() else 0
	for x: float in [3.0, 40.0]: # the wide search over everybody
		wrong += 0 if r.sim.near(Vector3(x, 0, 40), 60.0) == _plain(r.sim, Vector3(x, 0, 40), 60.0) else 1
	eq(wrong, 0, "differences in %d searches" % checks)
	ok(hashed == checks, "all of them went through the grid")
	for kind: String in kinds: # brutes and bigger never shrink
		ok(sizes.keys().any(func(k: String) -> bool: return k.begins_with(kind)), "no " + kind)
	ok(sizes.keys().any(func(k: String) -> bool: return k.ends_with("true")), "no tiny one")
	r.done()
