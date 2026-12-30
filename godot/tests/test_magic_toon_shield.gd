extends TestCase
## Cartoons and shields: what each spell and each upgrade says it does.

## An empty hall with a ceiling and a wall in the middle: x = 0..80, wall at cell x 25, ceiling 6 m.
static func hall() -> Dictionary:
	var m: Dictionary = SimRig.flat_map()
	m["rooms"]["hall"]["sky"] = false
	m["rooms"]["hall"]["ceil"] = 6
	m["pillars"] = [{"x0": 25, "z0": 10, "x1": 25, "z1": 30}]
	return m

static func in_hall(r: MagicRig) -> void:
	r.sim.grid = MapGrid.compile(hall())
	r.sim.nav.setup(r.sim.grid)

func test_heavy_hint() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "toon")
	var z: Zom = r.tank(r.at(10, 0))
	r.on_spot(r.p, "anvil", z.pos)
	var tell: Array = SimRig.events(r.read(), "spell")
	ok(tell.size() == 1 and tell[0]["a"] == "tell" and is_equal_approx(tell[0]["secs"], 0.7), "a shadow first")
	r.run(0.65)
	eq(z.hp, z.max_hp, "0.7 s")
	r.run(0.15)
	near(r.lost(z), 1.1, 0.02, "outside: the full height bonus")
	ok(r.st(z, "flattened"), "flat")
	near(z.slow, 0.4, 0.01, "and slow")
	r.done()
	r = MagicRig.new()
	in_hall(r)
	r.learn(r.p, "toon", ["bigger_shadow", "extra_flat"])
	z = r.tank(r.at(8, 0))
	var b: Zom = r.tank(r.at(8, 3.4))
	r.on_spot(r.p, "anvil", z.pos)
	r.run(0.55)
	near(r.lost(z), 0.5 + 0.36, 0.02, "less under a 6 m ceiling, and sooner")
	ok(r.lost(b) > 0.0, "Bigger Shadow is wider")
	near(r.sim.status.call("left", z, "flattened"), 8.0, 0.1, "Extra Flat: longer")
	z.hp = 1.0
	r.sim.hit(Hit.make(z, r.p, 100.0, ["gun"], "gun"))
	ok(SimRig.events(r.read(), "boon").size() > 0, "and mana for a flat one")
	r.done()

func test_whatever_was_up_there() -> void:
	var seen: Dictionary = {}
	var r := MagicRig.new()
	r.learn(r.p, "toon", ["heavy_things"])
	for i: int in 40:
		if seen.size() == 4:
			break
		var z: Zom = r.tank(r.at(10, 0))
		var b: Zom = r.tank(r.at(10, 4.6))
		r.rest(r.p)
		r.on_spot(r.p, "anvil", z.pos)
		r.run(0.8)
		var got: Array = r.log
		r.log = []
		var what: String = SimRig.events(got, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == "land")[0]["what"]
		seen[what] = true
		eq(r.lost(b) > 0.0, what == "piano", "%s: only a piano is that wide" % what)
		match what:
			"safe": ok((r.sim.module("summons").get("loot") as Array).any(func(l: Dictionary) -> bool: return l["kind"] == "coins"), "a safe has coins")
			"fridge": ok(r.surf(z.pos, "ice") != null and r.st(z, "frozen"), "a fridge freezes")
			"cow": ok(SimRig.events(got, "summon").size() > 0, "a cow walks off")
		r.sim.remove_zombie(z)
		r.sim.remove_zombie(b)
		for id: int in (r.sim.surfaces.get("patches") as Dictionary).keys():
			r.sim.surfaces.call("end", id)
	eq(seen.size(), 4, "all four: %s" % [seen.keys()])
	r.done()

func test_pocket_hole() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "toon")
	var z: Zom = r.dummy(r.at(8, 0), 1.0e6)
	var brute: Zom = r.dummy(r.at(8.5, 0.5), 1.0e6, "brute")
	r.on_spot(r.p, "pocket_hole", r.at(8, 0))
	r.run(0.2)
	ok(z.gone and not brute.gone, "small ones fall in")
	r.on_spot(r.p, "pocket_hole", r.at(14, 12))
	var s: SurfacePatch = r.surf(r.at(8, 0), "hole")
	near(s.exit.distance_to(r.at(14, 12)), 0.0, 0.3, "the second press is the way out")
	eq(SimRig.events(r.log, "cast").size(), 1, "and costs nothing")
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(8, 1)
	r.run(0.1)
	ok(q.pos.distance_to(r.at(8, 1)) < 0.1, "nobody falls in against their will")
	r.sim.message(q, {"t": "hole", "id": s.id})
	ok(q.pos.distance_to(r.at(14, 12)) < 1.0, "but may jump")
	r.run(3.0)
	ok(not z.gone and z.pos.distance_to(r.at(14, 12)) < 10.0 and z.pos.y > 1.0, "rains at the exit")
	r.run(1.5)
	near(r.lost(z), 0.6, 0.02, "k")
	ok(r.st(z, "flattened"), "flat")
	r.done()

func test_pocket_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "toon", ["deep_pockets", "big_ones_too"])
	var list: Array[Zom] = []
	for i: int in 18:
		list.append(r.dummy(r.at(8 + 0.1 * (i % 6), 0.1 * (i / 6)), 1.0e6))
	var brute: Zom = r.dummy(r.at(8, 0), 1.0e6, "brute")
	r.on_spot(r.p, "pocket_hole", r.at(8, 0))
	r.run(0.3)
	var s: SurfacePatch = r.surf(r.at(8, 0), "hole")
	eq(s.swallowed, 19, "a whole crowd fits, and the Big Lad with it")
	near(s.ttl, 11.0, 0.01, "and longer")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "toon", ["big_ones_too"])
	brute = r.dummy(r.at(8, 0), 1.0e6, "brute")
	r.on_spot(r.p, "pocket_hole", r.at(8, 0))
	r.run(4.6)
	near(r.lost(brute), 1.8, 0.05, "One Size Fits All: they fall in, three times the damage")
	r.done()

## "It didn't seem to work reliably": it took eight and then let the rest walk over it.
func test_an_open_hole_always_works() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "toon", [])
	for i: int in 30:
		r.dummy(r.at(8 + 0.1 * (i % 6), 0.1 * (i / 6)), 1.0e6)
	r.on_spot(r.p, "pocket_hole", r.at(8, 0))
	r.run(0.6)
	var s: SurfacePatch = r.surf(r.at(8, 0), "hole")
	eq(s.swallowed, 24, "as many as fit")
	r.run(1.4)
	ok(r.surf(r.at(8, 0), "hole") == null, "full: it is gone, nobody walks over an open hole")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "toon", [])
	var list: Array[Zom] = []
	for i: int in 12: # they come running, from beyond it
		var z: Zom = r.sim.add_zombie("runner", r.at(12 + 0.8 * (i / 3), 0.7 * (i % 3) - 0.7), 0.0)
		z.state = E.ZS.CHASE
		z.hp = 1.0e7
		z.max_hp = 1.0e7
		list.append(z)
	var brute: Zom = r.dummy(r.at(8.6, 0), 1.0e6, "brute")
	r.on_spot(r.p, "pocket_hole", r.at(8, 0))
	r.run(0.5)
	ok(r.sim.zombies.has(brute.id) and brute.stun_t > r.sim.now + 0.5, "a Big Lad is stuck with one leg")
	var fell: Dictionary[int, bool] = {}
	for i: int in 40:
		r.run(0.1)
		for z: Zom in list:
			if not r.sim.zombies.has(z.id):
				fell[z.id] = true
	print("        runners that fell in: %d of 12" % fell.size())
	ok(fell.size() >= 11, "runners do not jump it: %d of 12" % fell.size())
	r.done()

func test_long_arm() -> void:
	var r := MagicRig.new()
	in_hall(r)
	r.learn(r.p, "toon", ["come_back"])
	var z: Zom = r.tank(r.at(4, 0))   # the wall is 9 m away
	var free: Zom = r.tank(r.at(-4, 0))
	var brute: Zom = r.tank(r.at(4.5, 0.6), "brute")
	for q: Zom in [z, free, brute]:
		q.speed = 1.0
	r.at_zom(r.p, "boxing_glove", free)
	r.run(1.0)
	near(r.lost(free), 0.3, 0.01, "k")
	ok(free.pos.x < r.p.pos.x - 11.0, "off they fly: %.1f" % (free.pos.x - r.p.pos.x))
	r.rest(r.p)
	z.pos = r.at(5, 0)
	var x: float = brute.pos.x
	r.at_zom(r.p, "boxing_glove", z)
	r.run(1.2)
	near(r.lost(z), 0.9, 0.02, "a wall hurts more")
	ok(r.st(z, "flattened"), "And Stay Out flattens")
	ok(brute.pos.x - x < 4.5, "big lads hardly move: %.1f" % (brute.pos.x - x))
	near(float(AbilityRules.numbers(r.p.stats, "boxing_glove")["range"]), 20.0, 0.01, "and reaches further")
	r.done()

func test_bouncy_knees() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "toon", ["rubber"])
	near(r.magic().cost(r.p, "anvil"), 32.0, 0.01, "on the floor")
	r.air(r.p, true)
	near(r.magic().cost(r.p, "anvil"), 20.8, 0.01, "in the air")
	r.done()

func test_personal_space() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "shield")
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(1, 1)
	var z: Zom = r.dummy(r.at(1.5, 0), 1.0e6)
	r.cast(r.p, "bubble", r.at(5, 0))
	r.run(0.5)
	ok(z.pos.distance_to(r.p.pos) > 3.0, "zombies slide off")
	eq(q.pos, r.at(1, 1), "friends stay where they are")
	var hp: float = q.hp
	r.sim.damage_player(q, 30.0, r.at(6, 0), ["zombie", "spit"])
	eq(q.hp, hp, "spit bounces")
	eq(r.surf(r.p.pos, "bubble").hits, 15, "one hit less")
	for i: int in 15:
		r.sim.damage_player(q, 30.0, r.at(6, 0), ["zombie", "spit"])
	ok(r.surf(r.p.pos, "bubble") == null, "pops after 16")
	r.sim.damage_player(q, 30.0, r.at(6, 0), ["zombie", "spit"])
	ok(q.hp < hp, "and then it is over")
	r.p.mem["magic"].mana = 100.0
	eq(r.magic().refuses(r.p, "bubble"), "cooldown", "the wait starts at the end")
	r.run(14.0)
	eq(r.magic().refuses(r.p, "bubble"), "", "14 s")
	r.done()

func test_zombies_hit_the_dome() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	for i: int in 12:
		var z: Zom = r.sim.add_zombie("walker", r.p.pos + Vector3(4.5, 0, 0).rotated(Vector3.UP, TAU * i / 12), 0.0)
		z.max_hp = 1.0e6
		z.hp = 1.0e6
	r.cast(r.p, "bubble", r.at(5, 0))
	r.run(4.0)
	var s: SurfacePatch = r.surf(r.p.pos, "bubble")
	ok(s != null and s.hits < 14 and s.hits > 2, "twelve walkers knock on it, a few at a time: %s left" % (s.hits if s != null else 0))
	eq(r.p.hp, r.p.max_hp, "nobody gets in")
	r.done()

func test_bubble_upgrades() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield", ["roomy", "quiet_car", "pop_goes", "leftovers"])
	var z: Zom = r.tank(r.at(4.4, 0))
	r.p.hp = 20.0
	r.p.hurt_t = r.sim.now + 99.0
	r.cast(r.p, "bubble", r.at(5, 0))
	var s: SurfacePatch = r.surf(r.p.pos, "bubble")
	near(s.r, 4.0, 0.01, "Open Plan: wider")
	eq(s.hits, 26, "ten more hits")
	near(s.reload, 0.7, 0.001, "Quiet Carriage: reload")
	near(r.p.stats.ask("damage_taken", 100.0, []), 65.0, 0.1, "Leftover Courage")
	r.run(2.0)
	near(r.p.hp, 40.0, 4.0, "and healing")
	r.run(4.3)
	near(r.lost(z), 0.35 * 0.6, 0.2, "Pop Goes the Bubble")
	r.done()

func test_hamster() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "shield", ["hamster"])
	var z: Zom = r.tank(r.at(6, 0))
	var brute: Zom = r.tank(r.at(6, 4), "brute")
	r.lay("ice", r.at(3, 0), r.sim.players[2], 1.5)
	r.cast(r.p, "bubble", r.at(5, 0))
	ok(Hooks.in_ball(r.p), "in the ball")
	var start: Vector3 = r.p.pos
	for i: int in 10:
		r.p.pos = start + Vector3(0.6 * i, 0, 0)
		r.p.vel = Vector3(12, 0, 0)
		r.run(0.05)
	near(r.lost(z), 0.4, 0.02, "rolls over the small")
	eq(r.lost(brute), 0.0, "not the big")
	near(r.surf(r.p.pos, "bubble").pos.distance_to(r.p.pos), 0.0, 0.1, "comes along")
	eq(SimRig.events(r.log, "react").map(func(e: Dictionary) -> String: return e["kind"]), ["speed_ball"], "Zamboni on a friend's ice")
	var row: Dictionary = {}
	r.magic().player_row(r.p, row)
	eq(row["ball"], 20.0, "twice as fast")
	r.run(6.0)
	ok(not Hooks.in_ball(r.p), "6 s")
	r.done()

func test_shove_it() -> void:
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	var list: Array[Zom] = []
	for i: int in 10:
		list.append(r.tank(r.at(3 + i * 0.3, 0.3 * (i % 3 - 1))))
	r.cast(r.p, "shove_it", r.at(20, 0))
	var start: Vector3 = r.p.pos
	for i: int in 16:
		r.p.pos = start + Vector3(0.6 * (i + 1), 0, 0)
		r.run(0.05)
	var run: SpellsShield.Plate = r.magic().run_of(r.p, "shove_it")
	eq(run.carried.size(), 8, "eight at most")
	var hp: float = r.p.hp
	r.sim.damage_player(r.p, 30.0, r.p.pos + Vector3(2, 0, 0), ["zombie"])
	eq(r.p.hp, hp, "nothing hurts from the front")
	r.sim.damage_player(r.p, 30.0, r.p.pos - Vector3(2, 0, 0), ["zombie"])
	ok(r.p.hp < hp, "but from behind")
	for i: int in 5:
		r.p.pos += Vector3(0.6, 0, 0)
		r.run(0.05)
	ok(r.magic().run_of(r.p, "shove_it") == null, "12 m")
	near(r.lost(run.carried[0]), 0.5, 0.02, "slam")
	ok(r.p.pos.distance_to(start) >= 11.5, "went all the way")
	r.done()
	r = MagicRig.new()
	r.learn(r.p, "shield", ["cowcatcher"])
	near(float(AbilityRules.numbers(r.p.stats, "shove_it")["range"]), 18.0, 0.01, "Cowcatcher: further")
	eq(int(AbilityRules.numbers(r.p.stats, "shove_it")["carry"]), 16, "and more")
	r.done()

func test_return_to_sender() -> void:
	for ups: Array in [[], ["with_interest"]]:
		var r := MagicRig.new()
		r.learn(r.p, "shield", ups)
		var z: Zom = r.tank(r.at(4, 0))
		var out: Zom = r.tank(r.at(7.5, 0))
		r.cast(r.p, "return_to_sender", r.at(5, 0))
		for i: int in 9:
			r.sim.damage_player(r.p, 50.0, r.at(-2, 0), ["zombie"])
		eq(r.p.hp, r.p.max_hp, "hits do nothing")
		r.run(0.3)
		r.cast(r.p, "return_to_sender", r.at(5, 0))
		r.run(0.3)
		near(r.lost(z), 2.0 if ups.size() > 0 else 1.4, 0.02, "given back, up to a limit")
		eq(r.lost(out) > 0.0, ups.size() > 0, "With Interest reaches further")
		r.done()
	var r := MagicRig.new()
	r.learn(r.p, "shield")
	var z: Zom = r.tank(r.at(4, 0))
	r.cast(r.p, "return_to_sender", r.at(5, 0))
	r.run(3.1)
	near(r.lost(z), 0.2, 0.01, "after 3 s by itself")
	r.done()
