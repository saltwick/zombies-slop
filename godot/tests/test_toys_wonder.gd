extends TestCase
## The five wonder effects: gust, freeze, shrink, black hole, bees.

const Kit := preload("res://tests/toys_kit.gd")
const HP := 1000000.0

func _setup(id: String) -> Array:
	var k := Kit.make(10)
	var p: SimPlayer = k.player()
	k.arm(p, id)
	return [k, p]

func _boom(k: Variant, p: SimPlayer, id: String, at: Vector3) -> void:
	k.send(p, {"t": "boom", "w": id, "pos": at})

func test_gust() -> void:
	var s := _setup("gust")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var walker: Zom = k.zombie(Vector3(40, 0, 50), "walker", HP)
	var brute: Zom = k.zombie(Vector3(41, 0, 48), "brute", HP)
	var llama: Zom = k.zombie(Vector3(39, 0, 46), "llama", HP)
	var side: Zom = k.zombie(Vector3(52, 0, 56), "walker", HP)
	_boom(k, p, "gust", Vector3(40, 1, 50))
	ok(walker.gone, "blown away")
	near(HP - brute.hp, 3500.0, 1.0, "brutes take the plain damage")
	near(HP - llama.hp, 350.0, 1.0, "big ones a tenth")
	eq(side.hp, HP, "only in front")
	eq(p.kills, 1, "paid")
	k.done()

func _hold(k: Variant, p: SimPlayer, pulses: int, other: SimPlayer = null) -> void:
	for i: int in pulses:
		k.send(p, {"t": "flame", "w": "freezer", "d": Vector3.FORWARD})
		if other:
			k.send(other, {"t": "flame", "w": "freezer", "d": Vector3.FORWARD})
		k.run(0.1)

func test_freeze() -> void:
	var s := _setup("freezer")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var z: Zom = k.zombie(Vector3(40, 0, 50), "walker", HP)
	_hold(k, p, 12)
	near(z.cold, 0.48, 0.001, "halfway")
	var slow := z.slow
	ok(slow < 1.0 and not z.held, "still moving")
	k.run(0.3)
	near(z.cold, 0.48, 0.001, "brief grace")
	k.run(0.6)
	ok(z.cold < 0.3 and z.slow > slow, "warms back up")
	k.run(1.0)
	eq(z.slow, 1.0, "no permanent slow")
	_hold(k, p, 24)
	ok(not z.held and z.slow < slow, "very slow just before full")
	_hold(k, p, 1)
	ok(z.held and z.status.has("frozen"), "solid at 2.5 seconds")
	var left := z.hp
	_hold(k, p, 6)
	eq(z.hp, left, "the same beam never breaks its own ice")
	eq(k.of("cold_snap").size(), 1, "one snap")
	ok(k.sim.hit(Hit.make(z, k.player(), 1.0, ["gun"], "gun")), "a friend's hit shatters it")
	k.done()

func test_ray_order_cover_and_weight() -> void:
	var s := _setup("freezer")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var far: Zom = k.zombie(Vector3(40, 0, 47), "walker", HP)
	var third: Zom = k.zombie(Vector3(40, 0, 49), "walker", HP)
	var second: Zom = k.zombie(Vector3(40, 0, 51), "walker", HP)
	var first: Zom = k.zombie(Vector3(40, 0, 53), "walker", HP)
	var side: Zom = k.zombie(Vector3(41.1, 0, 51), "walker", HP)
	_hold(k, p, 10)
	ok(first.cold > second.cold and second.cold > third.cold and third.cold > 0.0, "three, weaker in depth order")
	eq(far.cold + side.cold, 0.0, "no fourth or cone")
	k.grid.walls.append(AABB(Vector3(39, 0, 55), Vector3(2, 3, 0.3)))
	_hold(k, p, 14)
	eq(first.cold, 0.0, "wall cuts off the ray")
	k.done()
	for ty: String in ["brute", "llama", "boss"]:
		s = _setup("freezer")
		k = s[0]
		var z: Zom = k.zombie(Vector3(40, 0, 50), ty, HP)
		_hold(k, s[1], 25)
		ok(not z.held and z.slow < 1.0, ty + " takes longer")
		_hold(k, s[1], 16)
		eq(z.held, ty == "brute", ty + " only brutes freeze")
		k.done()

func test_ray_friends_and_new_shot() -> void:
	var s := _setup("freezer")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var q: SimPlayer = k.player()
	k.arm(q, "freezer")
	var z: Zom = k.zombie(Vector3(40, 0, 50), "walker", HP)
	_hold(k, p, 12, q)
	near(z.cold, 0.96, 0.001, "two players add up")
	_hold(k, p, 5, q)
	ok(z.held and not z.gone, "both may keep holding")
	k.run(0.4)
	_hold(k, q, 1)
	ok(z.gone, "a new pull breaks it")
	k.done()

func test_ray_host_clock_and_fuel() -> void:
	var s := _setup("freezer")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var z: Zom = k.zombie(Vector3(40, 0, 50), "walker", HP)
	_boom(k, p, "freezer", z.chest())
	k.send(p, {"t":"hit", "w":"freezer", "h":[[z.id, true]]})
	for i: int in 200:
		k.send(p, {"t":"flame", "w":"freezer", "d":Vector3.FORWARD, "dt":90, "h":[[z.id,true]]})
	eq(z.hp, HP, "zero time, zero hits")
	k.run(0.1)
	near(z.cold, 0.04, 0.001, "one pulse, even after spam")
	k.run(0.9)
	_hold(k, p, 63)
	eq(p.mem.freezer.mag, 0, "6.5 seconds of fuel")
	k.send(p, {"t":"did","k":"reload","w":"freezer","n":999})
	_hold(k, p, 2)
	eq(p.mem.freezer.mag, 0, "cannot fake a reload")
	k.run(1.8)
	k.send(p, {"t":"did","k":"reload","w":"freezer","n":999})
	eq(p.mem.freezer.reserve, 325, "one magazine from reserve")
	k.sim.ev("ammo", {"pid": p.id, "slot": p.cur})
	_hold(k, p, 1)
	eq(p.mem.freezer.reserve, 390, "slot refill")
	k.sim.ev("ammo", {"pid":p.id,"slot":"all"})
	_hold(k, p, 1)
	eq(p.mem.freezer.reserve, 390, "Max Ammo")
	k.done()

func test_shrink_and_stomp() -> void:
	var s := _setup("shrink")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var z: Zom = k.zombie(Vector3(40, 0, 50), "walker", HP)
	var brute: Zom = k.zombie(Vector3(41, 0, 50), "brute", HP)
	_boom(k, p, "shrink", Vector3(40, 1, 50))
	ok(z.tiny and z.status.has("tiny"), "small")
	ok(not brute.tiny, "brutes keep their size")
	k.run(0.2)
	ok(not z.gone, "nobody stepped yet")
	p.pos = z.pos + Vector3(0.4, 0, 0)
	k.run(0.1)
	ok(z.gone, "stomped")
	k.done()

func test_black_hole() -> void:
	var s := _setup("hole")
	var k: Variant = s[0]
	var walkers: Array = [k.zombie(Vector3(45, 0, 50), "walker", HP), k.zombie(Vector3(40, 0, 45), "walker", HP)]
	var llama: Zom = k.zombie(Vector3(36, 0, 50), "llama", HP)
	var out: Zom = k.zombie(Vector3(55, 0, 50), "walker", HP)
	_boom(k, s[1], "hole", Vector3(40, 1, 50))
	var at: Vector3 = llama.pos
	k.run(0.3)
	ok(walkers[0].gone or walkers[0].pos.x < 45.0, "pulled in")
	k.run(3.0)
	ok(walkers[0].gone and walkers[1].gone, "crushed")
	eq(llama.pos, at, "big ones do not move")
	ok(llama.hp < HP, "but they get squeezed")
	eq(out.pos, Vector3(55, 0, 50), "outside the radius nothing moves")
	k.run(2.0)
	eq(k.sim.module("wonder").fields.size(), 0, "closes")
	k.done()

func test_bees() -> void:
	var s := _setup("bees")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var crowd: Array[Zom] = k.crowd(Vector3(40, 0, 44), 6, "walker", HP)
	_boom(k, p, "bees", Vector3(40, 1, 52))
	k.run(3.0)
	ok(crowd[0].hp < HP * 0.8, "stung again and again, %f" % crowd[0].hp)
	ok(k.of("swarm").size() >= 1, "the cloud goes looking")
	for i: int in 6:
		k.run(1.0)
		_boom(k, p, "bees", Vector3(10, 1, 10))
		k.run(0.05)
	ok(k.sim.module("wonder").fields.size() <= 5, "five clouds each")
	k.done()

func test_wrong_gun_does_nothing() -> void:
	var k := Kit.make()
	var p: SimPlayer = k.player()
	_boom(k, p, "hole", Vector3(40, 1, 50))
	eq(k.sim.module("wonder").fields.size(), 0, "not owned")
	ok(not k.sim.module("wonder").on_message(p, {"t": "boom", "w": "raygun", "pos": Vector3.ZERO}), "plain rockets are left to the combat code")
	k.done()

## The same toys through the game's own module list: combat.gd must pass the fx guns on.
func test_full_game_routes_the_boom() -> void:
	var sim: Sim = Sim.new().setup({"map": "classic", "seed": 3})
	var p: SimPlayer = sim.join({"t": "join", "name": "Ann"})
	sim.message(p, {"t": "start"})
	sim.give_weapon(p, "hole")
	sim.message(p, {"t": "boom", "w": "hole", "pos": p.pos + Vector3(0, 1, -4)})
	eq(sim.module("wonder").fields.size(), 1, "the black hole opens")
	sim.give_weapon(p, "cards")
	sim.module("cards").bot_play(p)
	sim.module("ice_ride").start(p)
	for i: int in 100:
		sim.step(0.05)
	eq(sim.errors, 0, "no errors in the sim")
	ok(sim.module("cards").pend.is_empty() or sim.module("cards").pend.size() < 6, "the card was played")
	sim.dispose()
