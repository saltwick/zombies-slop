extends TestCase
## Elastic Pickle: how long it lasts, how fast you may punch, what a punch reaches and how hard it hits.

const Kit := preload("res://tests/toys_kit.gd")

func _setup(round_: int = 5) -> Array:
	var k := Kit.make(round_)
	var p: SimPlayer = k.player()
	k.sim.module("gum").give(p)
	return [k, p]

func _punch(k: Variant, p: SimPlayer, a: String, zs: Array, d: Vector3 = Vector3(0, 0, -1)) -> void:
	k.send(p, {"t": "gum", "a": a, "d": d, "l": 8.0, "ids": zs.map(func(z: Zom) -> int: return z.id)})

func test_lasts_thirty_seconds() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var gum: SimModule = k.sim.module("gum")
	ok(gum.is_gum(p), "rubber")
	k.run(29.5)
	ok(gum.is_gum(p), "still rubber at 29.5 s")
	k.run(1.0)
	ok(not gum.is_gum(p), "over after 30 s")
	eq(gum.left(p), 0.0, "nothing left")
	k.sim.ev("powerup", {"kind": "gum", "by": p.id})
	ok(gum.is_gum(p), "picking one up works")
	k.done()

func test_punch_budget() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var z: Zom = k.zombie(Vector3(40, 0, 55), "walker", 1000000.0)
	for i: int in 5:
		_punch(k, s[1], "p", [z])
	near(z.max_hp - z.hp, 2.0 * GumRules.damage("pistol", 5, "walker", z.max_hp, k.sim.diff), 1.0, "two punches from a full budget")
	k.run(1.0)
	var before: float = z.hp
	_punch(k, s[1], "b", [z])
	_punch(k, s[1], "b", [z])
	near(before - z.hp, GumRules.damage("bazooka", 5, "walker", z.max_hp, k.sim.diff), 1.0, "one bazooka per 2 s")
	k.done()

func test_reach() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var close: Zom = k.zombie(Vector3(40, 0, 49), "walker", 1000000.0)   # 11 m
	var far: Zom = k.zombie(Vector3(40, 0, 45), "walker", 1000000.0)     # 15 m
	var behind: Zom = k.zombie(Vector3(40, 0, 64), "walker", 1000000.0)
	_punch(k, p, "p", [far, close])
	ok(close.hp < close.max_hp, "pistol reaches 11 m")
	k.run(1.0)
	_punch(k, p, "p", [far])
	_punch(k, p, "p", [behind])
	eq(far.hp, far.max_hp, "not 15 m")
	eq(behind.hp, behind.max_hp, "not behind")
	k.done()

func test_walls_stop_fists() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var z: Zom = k.zombie(Vector3(40, 0, 52), "walker", 1000000.0)
	k.grid.walls.append(AABB(Vector3(30, 0, 55), Vector3(20, 6, 0.3)))
	_punch(k, s[1], "p", [z])
	eq(z.hp, z.max_hp, "wall in the way")
	k.done()

func test_gatling_hits_four_and_kicks() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var zs: Array = []
	for i: int in 7:
		zs.append(k.zombie(Vector3(39.0 + i * 0.3, 0, 56.5 - i * 0.2), "walker", 1000000.0))
	_punch(k, s[1], "g", zs)
	var hit: int = zs.filter(func(z: Zom) -> bool: return z.hp < z.max_hp).size()
	eq(hit, 4, "four at most")
	ok(zs[0].knock_t > 0.0 and zs[0].knock_v.z < 0.0, "shoved away")
	k.done()

func test_big_ones_are_capped_and_rubber_takes_less() -> void:
	var s := _setup(30)
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	eq(GumRules.damage("pistol", 30, "brute", 1000.0, k.sim.diff), 140.0, "brute cap 14%")
	eq(GumRules.damage("bazooka", 30, "boss", 100000.0, k.sim.diff), 2200.0, "boss cap 2.2%")
	p.hp = 100.0
	k.sim.damage_player(p, 35.0, Vector3(40, 0, 58), ["melee"])
	eq(p.hp, 79.0, "rubber takes 60% of a swing")
	k.sim.damage_player(p, 35.0, Vector3(40, 0, 58), ["spit"])
	eq(p.hp, 44.0, "spit is not a swing")
	k.done()

func test_drop_limits() -> void:
	var k := Kit.make(2)
	var gum: SimModule = k.sim.module("gum")
	ok(not gum.roll_drop(0.0), "not before round 3")
	k.sim.G["round"] = 3
	ok(not gum.roll_drop(0.5), "bad luck")
	ok(gum.roll_drop(0.0), "a fruit")
	ok(not gum.roll_drop(0.0), "one a round")
	gum.on_round_start(4)
	for i: int in 2:
		k.sim.drop_at("gum", Vector3(10, 0, 10))
	ok(not gum.roll_drop(0.0), "two in the world is enough")
	k.done()

func test_rocket_needs_something_to_grab() -> void:
	var k := Kit.make()
	var eye := Vector3(40, 1.65, 60)
	ok(GumRules.rocket_plan(k.grid, eye, Vector3(0, 0, -1), 0.0).is_empty(), "nothing in 14 m")
	ok(GumRules.rocket_plan(k.grid, eye, Vector3(0, -1, 0), 0.0).is_empty(), "not the floor")
	k.grid.walls.append(AABB(Vector3(30, 0, 50), Vector3(20, 6, 1)))
	var plan: Dictionary = GumRules.rocket_plan(k.grid, eye, Vector3(0, 0, -1), 0.0)
	ok(not plan.is_empty(), "a wall")
	ok((plan["vel"] as Vector3).z < 0.0 and (plan["vel"] as Vector3).y > 0.0, "flies at it")
	k.done()
