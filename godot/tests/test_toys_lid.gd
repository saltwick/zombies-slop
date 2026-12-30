extends TestCase
## Bin Lid of Justice: the block, the throw, the ricochets and the way home.

const Kit := preload("res://tests/toys_kit.gd")

func _setup(pap: bool = false) -> Array:
	var k := Kit.make(10)
	var p: SimPlayer = k.player()
	k.arm(p, "shield", pap)
	return [k, p]

func _throw(k: Variant, p: SimPlayer, d: Vector3 = Vector3(0, 0, -1)) -> void:
	k.send(p, {"t": "shield", "a": "throw", "n": 5, "o": p.pos + Vector3(0, 1.5, 0), "d": d.normalized()})

func _rows(k: Variant, kind: int) -> Array:
	var out: Array = []
	for e: Dictionary in k.of("lid"):
		for row: Array in e["v"]:
			if row[2] == kind:
				out.append(row)
	return out

func test_block_angle() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var lid: SimModule = k.sim.module("lid")
	p.flags = int(E.F["BLOCK"])
	for case: Array in [[0.0, true], [70.0, true], [-70.0, true], [85.0, false], [180.0, false]]:
		var a: float = deg_to_rad(case[0])
		var from: Vector3 = p.pos + Vector3(-sin(a), 0, -cos(a)) * 1.5
		near(lid.on_player_damage(p, 100.0, from, ["melee"]), 30.0 if case[1] else 100.0, 0.01, "swing from %d deg" % case[0])
	eq(lid.on_player_damage(p, 100.0, p.pos + Vector3(0, 0, -1), ["spit"]), 100.0, "only swings")
	p.flags = 0
	eq(lid.on_player_damage(p, 100.0, p.pos + Vector3(0, 0, -1), ["melee"]), 100.0, "not held up")
	p.flags = int(E.F["BLOCK"])
	_throw(k, p)
	eq(lid.on_player_damage(p, 100.0, p.pos + Vector3(0, 0, -1), ["melee"]), 100.0, "nothing to hold up while it flies")
	ok(k.of("block").size() > 0, "block event")
	k.done()

func test_throw_hit_and_return() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var z: Zom = k.zombie(Vector3(40, 0, 52), "walker", 1000000.0)
	_throw(k, p)
	ok(k.sim.module("lid").is_out(p), "in the air")
	k.run(2.0)
	near(z.max_hp - z.hp, 2.0 * float(Guns.def("shield")["dmg"]), 1.0, "damage of the table and 10% a round")
	ok(not k.sim.module("lid").is_out(p), "back on the arm")
	eq(_rows(k, LidRules.V.THROW).size(), 1, "throw row")
	eq(_rows(k, LidRules.V.BACK).size(), 1, "back row")
	eq(_rows(k, LidRules.V.CAUGHT).size(), 1, "caught row")
	k.done()

func test_ricochets_between_bodies() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var zs: Array[Zom] = k.crowd(Vector3(40, 0, 50), 8, "walker", 1000000.0)
	_throw(k, s[1])
	k.run(4.5)
	var hits: int = _rows(k, LidRules.V.HIT).size()
	eq(hits, 6, "six bodies per throw")
	ok(zs.filter(func(z: Zom) -> bool: return z.hp < z.max_hp).size() >= 3, "it spreads them around")
	k.done()

func test_wall_bounce_and_recall() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	k.grid.walls.append(AABB(Vector3(30, 0, 54), Vector3(20, 6, 0.3)))
	_throw(k, p)
	k.run(0.5)
	var walls: Array = _rows(k, LidRules.V.WALL)
	ok(walls.size() >= 1, "bounced")
	ok((walls[0][4] as Vector3).z > 54.2 and (walls[0][4] as Vector3).z < 55.0, "at the wall: %s" % walls[0][4])
	k.send(p, {"t": "shield", "a": "back"})
	k.run(1.2)
	ok(not k.sim.module("lid").is_out(p), "recalled within a second")
	k.done()

func test_boss_cap_and_lost_owner() -> void:
	var s := _setup()
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var llama: Zom = k.zombie(Vector3(40, 0, 52), "llama", 1000000.0)
	k.grid.walls.append(AABB(Vector3(30, 0, 62), Vector3(20, 6, 0.3)))
	_throw(k, p)
	k.run(4.0)
	ok(llama.max_hp - llama.hp <= 2600.0 * 1.25 + 1.0, "one throw, limited damage: %f" % (llama.max_hp - llama.hp))
	_throw(k, p)
	p.down = true
	k.sim.touch_standing()
	k.player(Vector3(50, 0, 60))
	k.run(0.1)
	ok(not k.sim.module("lid").is_out(p), "down: back on the arm")
	eq(_rows(k, LidRules.V.GONE).size(), 1, "gone row")
	k.done()

func test_needs_the_lid() -> void:
	var k := Kit.make()
	var p: SimPlayer = k.player()
	_throw(k, p)
	ok(not k.sim.module("lid").is_out(p), "no lid, no throw")
	eq(_rows(k, LidRules.V.GONE).size(), 1, "told to put it back")
	k.done()
