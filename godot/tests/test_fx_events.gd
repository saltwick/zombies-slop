extends TestCase
## Which events fire, when, and the brakes: every, gap, icd, need, linked hits, depth, budgets. docs/CONTENT.md sections 5 and 8.

var r: FxKit

func _count(event: String, e: Dictionary = {}) -> void:
	r.p.stats.hooks = {}
	r.grant(r.p, [e.merged({"hook": event, "do": "points", "n": 1})])
	r.p.points = 0

func test_what_the_client_reports() -> void:
	r = FxKit.new()
	r.gun("ak")
	for row: Array in [
		["reload", {"t": "did", "k": "reload", "w": "ak", "n": 20, "empty": true}],
		["land", {"t": "did", "k": "land", "n": 4.0}],
	]:
		_count(row[0])
		r.sim.message(r.p, row[1])
		eq(r.p.points, 1, row[0])
	var z: Zom = r.dummy(r.at(0.5, 0))
	_count("stomp")
	r.p.flags = int(E.F["AIR"])
	r.sim.message(r.p, {"t": "did", "k": "stomp", "id": z.id})
	eq(r.p.points, 1, "stomp")
	r.sim.message(r.p, {"t": "did", "k": "stomp", "id": 12345})
	eq(r.p.points, 1, "no such zombie")
	r.done()

func test_shots_and_kills() -> void:
	r = FxKit.new(2)
	r.gun("ak")
	var a: Zom = r.dummy(r.at(0, -5), 1e6)
	var b: Zom = r.dummy(r.at(0, -7), 1e6)
	_count("shot")
	r.shoot(a)
	eq(r.p.points, 11, "shot, and 10 for the hit")
	_count("shot_done", {"if": "bodies:2"})
	r.shoot([a, b])
	eq(r.p.points, 21, "one shot through two")
	_count("hit")
	r.shoot([a, b])
	eq(r.p.points, 22, "each of them a hit")
	r.sim.players[2].points = 0
	r.grant(r.sim.players[2], [{"hook": "friend_kill", "r": 10, "do": "points", "n": 12}])
	a.hp = 1.0
	r.shoot(a)
	eq(r.sim.players[2].points, 12, "a friend nearby earns too")
	r.sim.players[2].pos = r.at(15, 0)
	b.hp = 1.0
	r.shoot(b)
	eq(r.sim.players[2].points, 12, "not from far away")
	r.done()

func test_multikill() -> void:
	r = FxKit.new()
	_count("multikill", {"need": 3})
	for i: int in 2:
		r.dummy(r.at(i, -5), 1.0)
	r.sim.module("combat").call("blast", r.p, r.at(0, -5), 4.0, 100.0, {"tags": PackedStringArray(["explosive"]), "full": true, "no_points": true})
	var two: int = r.p.points
	for i: int in 4:
		r.dummy(r.at(i, -5), 1.0)
	r.sim.module("combat").call("blast", r.p, r.at(0, -5), 6.0, 100.0, {"tags": PackedStringArray(["explosive"]), "full": true})
	eq((r.p.points - two) % 10, 1, "only the blast with four dead counts, once: %d %d" % [two, r.p.points])
	_count("multikill", {"need": 3})
	var cast: Dictionary = {"spell": "fireball", "mana": 20.0, "back": 0.0, "kills": 0}
	var paid: int = 0
	for i: int in 5:
		paid += r.hurt(r.dummy(r.at(i, -5), 1.0), 50.0, ["ability"], {"cast": cast}).paid
	eq(r.p.points - paid, 1, "a cast that kills one after the other: once, at the third")
	r.done()

func test_counters() -> void:
	r = FxKit.new()
	_count("tick", {"every": 5})
	for i: int in 14:
		Hooks.fire(r.sim, "tick", r.p, {})
	eq(r.p.points, 2, "every fifth")
	_count("tick", {"every": 3, "gap": 1})
	for i: int in 6:
		Hooks.fire(r.sim, "tick", r.p, {})
		r.sim.now += 0.5 if i != 1 else 2.0
	eq(r.p.points, 1, "a break starts the count again")
	_count("tick", {"icd": 1})
	for i: int in 5:
		Hooks.fire(r.sim, "tick", r.p, {})
		r.sim.now += 0.3
	eq(r.p.points, 2, "a pause between")
	_count("tick", {"every": 2, "icd": 10})
	for i: int in 9:
		Hooks.fire(r.sim, "tick", r.p, {})
	r.sim.now += 11.0
	Hooks.fire(r.sim, "tick", r.p, {})
	eq(r.p.points, 2, "what comes during the pause is kept, not lost")
	_count("tick", {"chance": 0.3})
	for i: int in 1000:
		Hooks.fire(r.sim, "tick", r.p, {})
	ok(r.p.points > 240 and r.p.points < 360, "30%%: %d of 1000" % r.p.points)
	r.done()

func test_linked_hits_set_off_nothing() -> void:
	r = FxKit.new()
	_count("hit")
	r.p.stats.hooks["kill"] = [{"source": "test", "e": {"hook": "kill", "do": "points", "n": 1}}]
	r.p.stats.hooks["pre"] = [{"source": "test", "e": {"hook": "pre", "do": "scale", "mul": 3}}]
	var z: Zom = r.dummy(r.at(0, -5), 1000.0)
	r.hurt(z, 100.0, ["bullet"], {"linked": true, "no_points": true})
	eq([z.hp, r.p.points], [900.0, 0], "no pre, no hit")
	z.hp = 1.0
	var h: Hit = r.hurt(z, 100.0, ["bullet"], {"linked": true})
	ok(z.gone and h.paid > 0 and r.p.points == h.paid, "no kill either, but it pays")
	r.p.points = 0
	z = r.dummy(r.at(0, -5), 1000.0)
	r.hurt(z, 100.0, ["fire", "dot"], {"no_points": true})
	eq([z.hp, r.p.points], [900.0, 0], "damage over time is no hit")
	z.hp = 1.0
	h = r.hurt(z, 100.0, ["fire", "dot"])
	eq(r.p.points - h.paid, 1, "but it kills")
	r.done()

## Hooks that call each other in a circle: explosion on kill, on hit, chain on hit, a cast that fires hits, and so on.
func test_no_endless_loops() -> void:
	r = FxKit.new()
	r.grant(r.p, [
		{"hook": "kill", "do": "explode", "k": 5, "r": 8}, {"hook": "hit", "do": "explode", "k": 5, "r": 8}, {"hook": "hit", "do": "chain", "n": 9, "r": 9, "power": 1},
		{"hook": "kill", "do": "status", "id": "burning", "secs": 3, "dot": 1, "r": 9}, {"hook": "kill", "do": "surface", "kind": "fire", "r": 4, "ttl": 8},
	])
	for i: int in 150:
		r.dummy(r.at(i % 15 - 7, -3 - i / 15.0), 20000.0)
	var t0: int = Time.get_ticks_usec()
	for z: Zom in r.sim.zombies.values().slice(0, 30):
		r.hurt(z, 1e6)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	ok(r.p.linked_n > 120, "the budget was needed: %d" % r.p.linked_n)
	ok(ms < 400.0, "30 kills in one tick took %.1f ms" % ms)
	r.run(3.0)
	r.done()

func test_depth() -> void:
	r = FxKit.new()
	_count("a")
	r.p.stats.hooks["a"] = [{"source": "test", "e": {"hook": "a", "do": "cast", "spell": "x"}}]
	var again := Loop.new()
	again.sim = r.sim
	r.sim._by_name["abilities"] = again
	r.p.buckets["hk_cast"] = [1e9, r.sim.now]
	Hooks.fire(r.sim, "a", r.p, {})
	ok(again.n >= 1 and again.n <= 4, "an event that causes itself stops: %d" % again.n)
	r.done()

class Loop extends SimModule:
	var n: int = 0
	func free_cast(p: SimPlayer, _s: String, _m: float, _a: String, _c: Dictionary) -> void:
		n += 1
		if n < 100:
			Hooks.fire(sim, "a", p, {})

func test_order_of_a_hit() -> void:
	r = FxKit.new()
	var w: Dictionary = r.gun("ak", 3, ["slow_fat"])
	r.grant(r.p, [{"stat": "damage", "tag": "bullet", "mul": 2}, {"hook": "pre", "do": "scale", "mul": 1.5}])
	var z: Zom = r.dummy(r.at(0, -5), 1e6)
	r.sim.status.call("add", z, "marked", 5.0, 1.0, r.p)
	var taken: float = r.sim.status.call("scale_damage", z, 1.0, Hit.make(z, r.p, 1.0, PackedStringArray(["bullet"])))
	r.shoot(z, true)
	var want: float = float(Guns.def("ak")["dmg"]) * Guns.damage_mult(w) * 2.0 * 1.8 * float(Guns.def("ak")["head"]) * taken * 1.5
	near(1e6 - z.hp, want, want * 0.01, "tier x player x gun x head x status x pre")
	r.done()

func test_status_limit() -> void:
	r = FxKit.new()
	var z: Zom = r.dummy(r.at(0, -5), 1e6)
	for id: String in Data.t("statuses"):
		if Data.t("statuses")[id] is Dictionary and not Data.t("statuses")[id].get("kill_on_hit", false):
			r.sim.status.call("add", z, id, 5.0, 1.0, r.p)
	var k: float = r.sim.status.call("scale_damage", z, 1.0, Hit.make(z, r.p, 1.0, PackedStringArray(["bullet"])))
	ok(k <= 2.5, "all statuses together: x%.2f" % k)
	r.done()

func test_ring_of_players() -> void:
	r = FxKit.new(2)
	r.grant(r.p, [{"hook": "down", "do": "explode", "around": "me", "k": 2.5, "r": 8}])
	var z: Zom = r.dummy(r.at(1, 0), 100000.0)
	r.p.safe_t = 0.0
	r.p.stats._cache = {}
	r.sim.damage_player(r.p, 9999.0, z.pos)
	ok(r.p.down and z.hp < 100000.0, "down fires while the effects are still there")
	r.done()

func test_cheated() -> void:
	r = FxKit.new()
	r.glow("not_today")
	r.run(4.0)
	r.p.safe_t = 0.0
	var z: Zom = r.dummy(r.at(1, 0))
	r.sim.damage_player(r.p, 9999.0, z.pos)
	ok(not r.p.down and r.p.hp > 0.0, "not today: %f" % r.p.hp)
	ok(z.stun_t > r.sim.now, "and everybody is thrown back")
	r.p.safe_t = 0.0
	r.sim.damage_player(r.p, 9999.0, z.pos)
	ok(r.p.down or r.sim.G["phase"] != "play", "only once in a while")
	r.done()

func test_damage_to_mana() -> void:
	r = FxKit.new()
	r.glow("mana_shield")
	r.p.safe_t = 0.0
	r.p.mana = 100.0
	r.read()
	r.sim.damage_player(r.p, 40.0, r.at(1, 0))
	var b: Array = r.boons("mana")
	ok(b.size() == 1 and b[0]["n"] < 0.0 and b[0]["why"] == "soak", "mana pays: %s" % [b])
	ok(r.p.hp > 60.0, "less health lost: %f" % r.p.hp)
	r.done()
