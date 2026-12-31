extends TestCase
## Guns with a module of their own (deck, lid, flame, wonder guns) set off effects like every other gun, and the dev commands of this part.

var r: FxKit

func _start(gun: String, mods: Array = []) -> Dictionary:
	r = FxKit.new()
	return r.gun(gun, 5, mods, true)

func _listen(event: String, more: Dictionary = {}) -> void:
	r.p.stats.hooks = {}
	r.grant(r.p, [more.merged({"hook": event, "do": "launch", "up": 1})])
	r.read()

func test_deck() -> void:
	_start("cards", ["fifth_bang"])
	var d: SimModule = r.sim.module("cards")
	_listen("hit", {"tag": "gun"})
	var z: Zom = r.dummy(r.at(0, -5), 1e6)
	d.call("strike", z, r.p, "bill", 1.0, Vector3.ZERO, PackedStringArray(["card", "shock"]))
	eq(r.boons("launch").size(), 1, "a card hit is a hit of the gun")
	var before: float = z.hp
	var o: Zom = r.dummy(r.at(1, -5), 1e6)
	for i: int in 5:
		d.call("strike", z, r.p, "bill")
	ok(o.hp < 1e6 and z.hp < before, "the mod works on it")
	r.p.weapon()["sig"] = true
	r.sim.refresh_stats(r.p)
	r.read()
	d.deck_for(r.p).refill(["mat", "mat", "mat", "mat", "bunny"])
	for i: int in 4:
		r.sim.now += 1.0
		d.tick(0.05)
		d.bot_play(r.p)
	var hand: int = SimRig.events(r.read(), "card").filter(func(m: Dictionary) -> bool: return m["left"] >= 0).size()
	r.run(0.6)
	var again: Array = SimRig.events(r.log, "card").filter(func(m: Dictionary) -> bool: return m["left"] == -1 and m["i"] == 1)
	ok(hand >= 4 and again.size() >= 1, "every fourth card is played twice: %d, %d" % [hand, again.size()])
	r.done()

func test_wonder_guns() -> void:
	for id: String in Data.t("weapons"):
		if not Guns.def(id).has("fx"):
			continue
		_start(id)
		_listen("impact", {"tag": "gun"})
		r.dummy(r.at(0, -5), 100.0)
		r.sim.message(r.p, {"t": "boom", "w": id, "pos": r.at(0, -5)})
		eq(r.boons("launch").size(), 1, id + " lands")
		if Guns.def(id)["fx"] == "hole":
			_listen("expire", {"if": "bodies:1"})
			r.p.stats.hooks["expire"][0]["e"].erase("if")
			r.run(float(Data.t("wonder")["hole"]["secs"]) + 0.2)
			eq(SimRig.events(r.log, "boon").filter(func(m: Dictionary) -> bool: return m["what"] == "launch").size(), 2, "and the hole closes")
		r.done()

func test_flame() -> void:
	_start("violet")
	_listen("shot", {"every": 4})
	for i: int in 8:
		r.sim.now += 0.2
		r.sim.message(r.p, {"t": "flame", "d": Vector3(0, 0, -1)})
	eq(r.boons("launch").size(), 2, "every fourth puff")
	var z: Zom = r.dummy(r.at(0, -4), 1e6)
	r.sim.now += 0.2
	r.sim.message(r.p, {"t": "flame", "d": Vector3(0, 0, -1)})
	_listen("hit")
	r.run(1.5)
	ok(z.hp < 1e6 and r.boons("launch").is_empty(), "burning on is no hit")
	r.done()

class Ear extends SimModule:
	var got: Array = []
	func on_hit(h: Hit) -> void:
		if h.how == "shield":
			got.append([h.nth, h.amount])

func test_lid() -> void:
	_start("shield")
	r.gun("shield", 2) # not washed: its signature does the same thing on top
	r.p.stats.hooks = {}
	r.grant(r.p, [{"hook": "pre", "do": "scale", "mul": 1, "mul_per": {"of": "nth", "k": 1.0, "max": 3}}])
	var ear := Ear.new()
	r.sim.on_hit.append(ear)
	for i: int in 3:
		r.dummy(r.at(0, -3 - i * 3), 1e6)
	for n: int in 2:
		ear.got.clear()
		r.sim.now += 2.0
		r.sim.message(r.p, {"t": "shield", "a": "throw", "n": n, "o": r.p.pos + Vector3.UP * 1.5, "d": Vector3(0, -0.05, -1).normalized()})
		r.run(3.0)
		ok(ear.got.size() >= 2, "it bounces: %s" % [ear.got])
		for i: int in ear.got.size():
			eq(ear.got[i][0], i, "counts its hits, from 0 again with each throw")
			near(ear.got[i][1], ear.got[0][1] * (1.0 + mini(i, 3)), 1.0, "and each one takes more")
	print("      lid, first hit %.0f" % ear.got[0][1])
	r.sim.on_hit.erase(ear)
	r.done()

## The action `cast` against the real spells, not the stand-in.
func test_real_free_cast() -> void:
	r = FxKit.new()
	if r.sim.module("abilities") == null:
		r.done()
		return
	var z: Zom = r.dummy(r.at(0, -6), 1e6)
	r.sim.step(0.05)
	r.act("cast", {"spell": "smite", "mul": 1.0, "aim": "strongest"})
	r.run(3.0)
	ok(z.hp < 1e6, "smite comes down: %f" % (1e6 - z.hp))
	r.done()

func test_dev_commands() -> void:
	r = FxKit.new()
	r.sim.message(r.p, {"t": "dev", "cmd": "perk", "id": "jug"})
	ok(r.p.perks.has("jug"), "perk")
	r.sim.message(r.p, {"t": "dev", "cmd": "perk", "id": "jug", "off": true})
	ok(not r.p.perks.has("jug") and r.p.max_hp == 125.0, "perk off")
	r.sim.message(r.p, {"t": "dev", "cmd": "glow", "id": "double_jump"})
	r.sim.message(r.p, {"t": "dev", "cmd": "quest", "n": 2})
	ok(not Quests.earned(r.p, "double_jump") and int(r.sim.G["quest"]["step"]) == 2, "quest is the story again")
	r.sim.message(r.p, {"t": "dev", "cmd": "glow_quest"})
	ok(Quests.earned(r.p, "double_jump"), "glow_quest is mine")
	r.done()

func test_absolute_zero() -> void:
	var w := _start("freezer", ["overtime"])
	r.perk("dtap")
	r.glow("fat_payload")
	ok(w.sig, "washed epic or better wakes Smash Hit")
	var z := r.dummy(r.at(0, -26), 1e6)
	var side := r.dummy(r.at(2, -26), 1e6)
	var msg := {"t": "flame", "w": "freezer", "d": Vector3.FORWARD}
	for i: int in 13:
		r.sim.message(r.p, msg)
		r.run(0.1)
	ok(z.held and z.status.has("frozen"), "wash, two tiers and Second Helpings freeze in 1.3s, Fat Payload reaches past 24m")
	var cap: int = roundi(Guns.mag(w) * 1.6)
	eq(r.p.mem.freezer.mag, cap - 13, "Double Bagged and fixed fuel rate")
	r.act("ammo", {"n": 3}, {"weapon": w})
	eq(r.p.mem.freezer.mag, cap - 10, "an ammo mod refills fuel")
	r.run(0.4)
	r.sim.message(r.p, msg)
	r.run(0.1)
	ok(z.gone and side.hp < 1e6 and side.status.has("chilled"), "shattering makes the signature burst")
	r.done()

func test_freezer_rejects_forged_projectiles() -> void:
	_start("freezer")
	var z := r.dummy(r.at(0, -5), 1e6)
	r.shoot(z)
	r.sim.message(r.p, {"t": "boom", "w": "freezer", "pos": z.chest()})
	r.sim.message(r.p, {"t": "flame", "w": "freezer", "d": Vector3(NAN, 0, 0)})
	r.sim.message(r.p, {"t": "flame", "w": 4, "d": Vector3.FORWARD})
	r.p.cur = 0
	r.sim.message(r.p, {"t": "flame", "w": "freezer", "d": Vector3.FORWARD})
	r.run(0.4)
	ok(z.hp == 1e6 and not z.held and z.cold == 0.0, "no shells, hits, bad aim or shooting from the bag")
	eq(SimRig.events(r.log, "fire").size(), 0, "no false remote tracer")
	r.done()
