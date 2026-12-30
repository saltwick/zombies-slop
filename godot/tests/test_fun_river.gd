extends TestCase
## The current of the lazy river: it carries whoever stands in it, ice stops it, and nobody is ever stuck in it.

const Rig := preload("res://tests/ai_rig.gd")
const Board := preload("res://tests/test_fun_board.gd")

func _grid() -> MapGrid:
	return Board.resort({"pool": "flooded", "bridge": "whole", "slide": "runs", "closed": "none"})

func test_fun_river_carries_me() -> void:
	var g: MapGrid = _grid()
	var m := Mover.new()
	m.grid = g
	m.stats = Stats.new()
	m.extra = MapMotion.of(g)
	m.yaw = PI # +z
	m.place(Vector3(22, -0.5, 18))
	for i: int in 120:
		m.step(1.0 / 60.0)
	near(m.pos.z - 18.0, 2.4, 0.25, "standing: carried down the east side")
	m.place(Vector3(22, -0.5, 14))
	m.fwd = 1.0
	for i: int in 120:
		m.step(1.0 / 60.0)
	var with: float = m.pos.z - 14.0
	m.place(Vector3(22, -0.5, 28))
	m.yaw = 0.0
	for i: int in 120:
		m.step(1.0 / 60.0)
	var against: float = 28.0 - m.pos.z
	print("  walking 2 s: with %.1f m, against %.1f m, still water 10.4 m" % [with, against])
	ok(with > 11.8 and against > 7.0 and against < 9.0, "faster with it, slower against it, never stopped")
	m.place(Vector3(15, 0, 21))
	m.fwd = 0.0
	for i: int in 60:
		m.step(1.0 / 60.0)
	ok(m.pos.distance_to(Vector3(15, m.pos.y, 21)) < 0.25, "dry land stands still")

func test_fun_river_goes_round() -> void:
	var g: MapGrid = _grid()
	var f: WaterFlow = WaterFlow.read(g)
	eq(f.streams.size(), 1, "one stream")
	var p := Vector3(8, -0.5, 20)
	var far: float = 0.0
	var s: float = f.streams[0].place(Vector2(p.x, p.z))
	for i: int in 3000:
		var v: Vector2 = f.push(g.node_at(p), p)
		if v == Vector2.ZERO:
			break
		p = g.push_out(p + Vector3(v.x, 0, v.y) * 0.05, 0.4)
		var s2: float = f.streams[0].place(Vector2(p.x, p.z))
		far += wrapf(s2 - s, -20.0, 20.0)
		s = s2
	print("  a cork in %.0f s: %.0f m of a %.0f m ring" % [150.0, far, f.streams[0].long])
	ok(far > f.streams[0].long * 1.7, "round and round: %.1f" % far)

func test_fun_river_carries_zombies_not_on_ice() -> void:
	for ice: bool in [false, true]:
		var r := Rig.new("resort", 1, 5, _grid())
		r.move(r.player(), Vector3(43, 0, 40)) # far away, all doors shut
		var z: Zom = r.sim.add_zombie("walker", Vector3(21.2, -0.5, 17.2), 0.0)
		r.step(2)
		z.status_bits = 0
		if ice:
			r.sim.surfaces.add("ice", Vector3(22, -0.5, 19), {"r": 4.0, "fixed": true, "quiet": true})
		var cur: SimModule = r.sim.module("currents")
		var at: Vector3 = z.pos
		for i: int in 40:
			z.vel = Vector3.ZERO
			cur.tick(0.05)
		print("  zombie, ice %s: %.2f m in 2 s, from %s to %s" % [ice, z.pos.z - at.z, at, z.pos])
		if ice:
			near(z.pos.z, at.z, 0.01, "frozen water does not flow")
		else:
			near(z.pos.z - at.z, 2.4, 0.35, "drifts with the water")
		r.done()

## A crowd all over the yard, the player in different places: with the current it takes a little longer, and everybody arrives.
func test_fun_river_nobody_is_stuck_a() -> void:
	_compare([["bank, inside", Vector3(12, 0, 24)], ["bank, outside", Vector3(5, 0, 26)], ["island", Vector3(17, 0, 26)]])

func test_fun_river_nobody_is_stuck_b() -> void:
	_compare([["in the water", Vector3(22, -0.5, 22)], ["south", Vector3(15, 0, 37)], ["north, far bank", Vector3(18, 0, 5)]])

func _compare(places: Array) -> void:
	for where: Array in places:
		for seed_: int in [4, 9]:
			var a: Dictionary = _race(where[1], false, seed_)
			var b: Dictionary = _race(where[1], true, seed_)
			print("  %-15s still: mean %.1f s, last %.1f s, longest in water %.1f s | current: mean %.1f s, last %.1f s, longest in water %.1f s, left over %d (still water %d)" % [where[0], a["mean"], a["last"], a["wet"], b["mean"], b["last"], b["wet"], b["left"], a["left"]])
			eq(b["left"], 0, "%s: all arrived" % where[0])
			ok(b["mean"] < a["mean"] * 1.45 + 1.0, "%s: the slowdown stays small" % where[0])

func _race(at: Vector3, on: bool, seed_: int) -> Dictionary:
	var r := Rig.new("resort", 1, 7, _grid())
	var p: SimPlayer = r.player()
	r.move(p, at)
	r.sim.module("currents").set("on", on)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pack: Array[Zom] = []
	while pack.size() < 64:
		var q := Vector3(rng.randf_range(4.5, 25.5), 1.0, rng.randf_range(4.5, 37.5))
		q.y = r.sim.grid.floor_at(q)
		if r.sim.grid.node_at(q) < 0 or r.sim.grid.blocked(q, 0.45) or q.distance_to(at) < 6.0:
			continue
		pack.append(r.sim.add_zombie(["walker", "walker", "walker", "runner", "brute"][pack.size() % 5], q, 0.0))
	var took: Dictionary = {}
	var wet: Dictionary = {}
	var longest: float = 0.0
	var t: float = 0.0
	while t < 60.0 and took.size() < pack.size():
		r.step()
		t += 0.05
		p.hp = p.max_hp
		p.down = false
		for z: Zom in pack:
			if took.has(z.id):
				continue
			if r.sim.grid.water_at(z.pos) > z.pos.y:
				wet[z.id] = float(wet.get(z.id, 0.0)) + 0.05
				longest = maxf(longest, wet[z.id])
			else:
				wet[z.id] = 0.0
			if z.gone or Vector2(z.pos.x - at.x, z.pos.z - at.z).length() < 3.2: # the ring of a crowd of 64 is about this wide
				took[z.id] = t
				r.sim.remove_zombie(z) if not z.gone else null
	for z: Zom in pack:
		if not took.has(z.id):
			print("    left: %s at %s node %d state %d vel %s climb %s" % [z.ty, z.pos, z.node, z.state, z.vel, z.climb])
	var sum: float = 0.0
	var last: float = 0.0
	for v: float in took.values():
		sum += v
		last = maxf(last, v)
	r.done()
	return {"mean": sum / maxi(1, took.size()), "last": last, "wet": longest, "left": pack.size() - took.size()}
