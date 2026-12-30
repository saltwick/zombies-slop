extends TestCase
## Violet Behavior: the cone, the burning afterwards and how it jumps over.

const Kit := preload("res://tests/toys_kit.gd")
const HP := 1000000.0

func _setup() -> Array:
	var k := Kit.make(10)
	var p: SimPlayer = k.player()
	k.arm(p, "violet")
	return [k, p]

func _spray(k: Variant, p: SimPlayer, d: Vector3 = Vector3(0, 0, -1)) -> void:
	k.send(p, {"t": "flame", "d": d.normalized()})

func test_cone() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var inside: Zom = k.zombie(Vector3(40, 0, 52), "walker", HP)
	var edge: Zom = k.zombie(Vector3(42, 0, 52), "walker", HP)
	var wide: Zom = k.zombie(Vector3(46, 0, 52), "walker", HP)
	var far: Zom = k.zombie(Vector3(40, 0, 45), "walker", HP)
	var behind: Zom = k.zombie(Vector3(40, 0, 64), "walker", HP)
	_spray(k, s[1])
	near(HP - inside.hp, 420.0, 0.5, "one puff")
	ok(edge.hp < HP, "the cone widens")
	eq(wide.hp, HP, "but not that much")
	eq(far.hp, HP, "13 m")
	eq(behind.hp, HP, "not behind")
	ok(inside.status.has("burning"), "it burns")
	k.done()

func test_walls_stop_fire() -> void:
	var s := _setup()
	var k: Variant = s[0]
	k.grid.walls.append(AABB(Vector3(30, 0, 55), Vector3(20, 6, 0.3)))
	var z: Zom = k.zombie(Vector3(40, 0, 52), "walker", HP)
	_spray(k, s[1])
	eq(z.hp, HP, "behind a wall")
	k.done()

func test_burn() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var z: Zom = k.zombie(Vector3(40, 0, 52), "walker", HP)
	_spray(k, s[1])
	k.run(6.0)
	# 1 puff and then every half second for 4 s: a sixth of 15% of its life, which beats the gun
	var ticks: float = (HP - 420.0 - z.hp) / (HP * 0.15)
	ok(ticks > 5.9 or z.gone, "burns by share of life, %f ticks" % ticks)
	ok(k.of("ignite").size() >= 1, "ignite event")
	ok(not z.status.has("burning") or z.gone, "goes out")
	k.done()

func test_tough_ones_burn_slower() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var llama: Zom = k.zombie(Vector3(40, 0, 52), "llama", HP)
	_spray(k, s[1])
	k.run(1.1)
	near(HP - llama.hp, 420.0 + 2.0 * 420.0 * 0.6, 1.0, "big ones get 60% of the gun")
	k.done()

func test_spread_from_the_dead() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var first: Zom = k.zombie(Vector3(40, 0, 52), "walker", 100.0)
	var near_by: Array = []
	for i: int in 5:
		near_by.append(k.zombie(Vector3(43.0, 0, 50.0 + i * 0.6), "walker", HP))
	_spray(k, s[1])
	ok(first.gone, "the first one dies of the puff")
	eq(k.sim.module("flame").fires.size(), 3, "it jumps to three")
	k.done()

func test_resting_flame_lights_the_floor_and_melts_ice() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var surfaces: SimModule = k.sim.module("surfaces")
	var down := Vector3(0, -0.5, -1).normalized()
	var spot := Vector3(40, 0, 60 - 1.45 * 2.0)
	for i: int in 4:
		_spray(k, s[1], down)
		k.run(0.1)
	ok(surfaces.call("kind_at", spot, "fire") == null, "not at once")
	for i: int in 4:
		_spray(k, s[1], down)
		k.run(0.1)
	ok(surfaces.call("kind_at", spot, "fire") != null, "a small patch after half a second")
	eq(k.of("surf").size(), 1, "one patch, not one per puff")
	surfaces.call("add", "ice", Vector3(20, 0, 20), {"r": 2.0, "ttl": 30.0})
	s[1].pos = Vector3(20, 0, 23)
	k.run(0.3)
	_spray(k, s[1], down)
	ok(surfaces.call("kind_at", Vector3(20, 0, 20), "ice") == null, "ice melts")
	k.done()

func test_burn_colours_are_in_every_snapshot() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var sim: Sim = k.sim
	var p: SimPlayer = s[1]
	var orange: Zom = k.zombie(Vector3(20, 0, 30), "brute", HP)
	var long: Zom = k.zombie(Vector3(40, 0, 52), "brute", HP)
	var short: Zom = k.zombie(Vector3(40, 0, 55), "brute", HP)
	sim.status.add(orange, "burning", 6.0)
	sim.status.add(long, "burning", 6.0)
	_spray(k, p)
	sim.status.add(short, "burning", 1.0)
	var both := 1 | Snapshot.VIOLET
	k.run(1.5)
	var bytes: PackedByteArray = Snapshot.build(sim)["z"]
	eq(bytes.size(), 3 * 18, "same row size")
	eq(Snapshot.decode(bytes).map(func(row: Array) -> int: return row[6]), [1, both, both], "even when the shorter orange burn has ended")
	k.run(2.6)
	eq(Snapshot.decode(Snapshot.build(sim)["z"]).map(func(row: Array) -> int: return row[6]), [1, 1, 0], "only the longer orange burns remain")
	sim.module("flame").ignite(short, p.id, p.weapon(), 0)
	sim.kill(short, p, null)
	sim.kill(long, p, null)
	eq(k.of("zdie").map(func(e: Dictionary) -> int: return e.bits), [both, 1], "colour at death, even between snapshots")
	k.done()
