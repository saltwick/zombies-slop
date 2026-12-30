extends TestCase
## The Banned Deck, including staged draws against a stationary crowd.

const Deck := preload("res://sim/deck.gd")
const Kit := preload("res://tests/toys_kit.gd")
const BIG_HP := 1000000.0

## A player with a deck who looks down -Z, the given cards stacked on top.
func _setup(cards: Array, pap: bool = false, round_: int = 10) -> Array:
	var k := Kit.make(round_)
	var p: SimPlayer = k.player()
	k.arm(p, "cards", pap)
	k.sim.module("cards").dev(p, {"cmd": "card", "l": cards, "free": true})
	return [k, p]

func _play(k: Variant, p: SimPlayer, pitch: float = -0.12) -> void:
	var d: Deck = k.sim.module("cards").deck_for(p)
	var h: Dictionary = d.hand[0]
	k.send(p, {"t": "card", "yaw": 0.0, "pitch": pitch, "uid": h.uid, "c": h.c})
	k.run(0.6)

func _lost(z: Zom) -> float:
	return z.max_hp - z.hp

func test_hand_and_draw() -> void:
	var s := _setup(["debt", "bunny", "mat", "clamp", "bill", "monitor", "nurse"])
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var d: Deck = k.sim.module("cards").deck_for(p)
	eq(d.hand.size(), 3, "three visible")
	var n: int = d.left()
	_play(k, p)
	eq(d.hand.size(), 4, "two extra at once")
	eq(d.left(), n - 1, "no free ammo")
	k.run(0.2)
	eq(d.hand.size(), 5, "normal draw at .8")
	_play(k, p)
	k.run(0.25)
	eq(d.hand.size(), 4, "shrinks")
	_play(k, p)
	k.run(0.25)
	eq(d.hand.size(), 3, "three again")
	_play(k, p)
	eq(d.hand.size(), 2, "not yet")
	k.run(0.2)
	eq(d.hand.size(), 3, "now")
	k.done()

func _big(id: String) -> Array:
	var s := _setup(["bunny", "monitor", id])
	_play(s[0], s[1])
	_play(s[0], s[1])
	return s

func test_bunnies() -> void:
	for pap: bool in [false, true]:
		var s := _setup(["bunny"], pap)
		var k: Variant = s[0]
		var crowd: Array[Zom] = k.crowd(Vector3(40, 0, 52), 6, "walker", BIG_HP)
		_play(k, s[1])
		var ev: Array = k.of("cfx", "bun")
		eq(int(ev[0]["n"]), 7 if pap else 4, "bunny count")
		k.run(15.0)
		ok(not k.sim.module("cards").bunnies.is_empty(), "time to sacrifice")
		k.run(15.0)
		eq(k.sim.module("cards").bunnies.size(), 0, "all popped")
		var best: float = 0.0
		for z: Zom in crowd:
			best = maxf(best, _lost(z))
		ok(best >= 1.3 * k.hp() - 1.0, "a bunny hurt the crowd, %f" % best)
		ok(k.of("cfx", "pop").size() > 0, "pop event")
		k.done()

func test_welcome_mat() -> void:
	var s := _setup(["mat"])
	var k: Variant = s[0]
	_play(k, s[1], -0.4)
	var at: Vector3 = k.of("cfx", "mat")[0]["pos"]
	near(at.y, 0.0, 0.01, "mat on the floor")
	ok(at.z < 58.0 and at.z > 50.0, "mat in front, %s" % at)
	k.run(1.0)
	eq(k.of("cfx", "snap").size(), 0, "nobody on it yet")
	var z: Zom = k.zombie(at, "walker", BIG_HP)
	var by: Zom = k.zombie(at + Vector3(3, 0, 0), "walker", BIG_HP)
	k.run(0.1)
	eq(k.of("cfx", "snap").size(), 1, "it snaps")
	near(_lost(z), 2.5 * k.hp(), 1.0, "the visitor")
	near(_lost(by), 2.5 * k.hp(), 1.0, "and the neighbour within 5 m")
	eq(k.sim.module("cards").mats.size(), 0, "used up")
	k.done()

func test_mats_are_limited() -> void:
	var s := _setup(["mat", "mat", "mat", "mat", "mat", "mat"])
	var k: Variant = s[0]
	for i: int in 6:
		_play(k, s[1], -0.4)
		k.run(1.0)
	eq(k.sim.module("cards").mats.size(), 5, "five mats per player, the oldest rolls up")
	k.done()

func test_parking_enforcement() -> void:
	var s := _setup(["clamp"])
	var k: Variant = s[0]
	var crowd: Array[Zom] = k.crowd(Vector3(40, 0, 54), 6, "walker", BIG_HP)
	var brute: Zom = k.zombie(Vector3(41, 0, 53), "brute", BIG_HP)
	var llama: Zom = k.zombie(Vector3(38, 0, 53), "llama", BIG_HP)
	_play(k, s[1])
	k.run(0.05)
	for z: Zom in crowd:
		ok(z.status.has("pinned"), "walker pinned")
		ok(z.held, "pinned cannot act")
	near(float(brute.status["pinned"]["end"]) - k.sim.now, 2.5, 0.2, "brutes half as long")
	ok(llama.status.has("chilled") and not llama.status.has("pinned"), "big ones only slow")
	k.done()

func test_second_opinion_revives() -> void:
	var s := _setup(["nurse"])
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var friend: SimPlayer = k.player(Vector3(50, 0, 60))
	friend.down = true
	friend.hp = 0.0
	friend.bleed = 30.0
	k.sim.touch_standing()
	var before: int = p.points
	_play(k, p)
	ok(not friend.down, "friend is up")
	eq(p.revives, 1, "counts as a revive")
	eq(p.points - before, 200, "revive pay")
	k.done()

func test_second_opinion_walks() -> void:
	var s := _setup(["nurse"])
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	_play(k, p)
	eq(k.of("cfx", "ready").size(), 1, "waiting for a body")
	var dead: Zom = k.zombie(Vector3(40, 0, 56), "walker", 10.0)
	var target: Zom = k.zombie(Vector3(40, 0, 50), "walker", BIG_HP)
	k.sim.hit(Hit.make(dead, p, 100.0, ["bullet"]))
	k.run(5.0)
	eq(k.sim.module("cards").pals.size(), 1, "it got back up")
	ok(k.of("cfx", "bite").size() > 0, "and bites")
	ok(_lost(target) >= 1.1 * k.hp() - 1.0, "bite damage %f" % _lost(target))
	k.run(12.0)
	eq(k.sim.module("cards").pals.size(), 0, "not forever")
	k.done()

func test_power_bill() -> void:
	var s := _setup(["bill"])
	var k: Variant = s[0]
	var crowd: Array[Zom] = k.crowd(Vector3(40, 0, 50), 16, "walker", BIG_HP)
	_play(k, s[1])
	eq((k.of("cfx", "bill")[0]["pts"] as Array).size(), 12, "twelve get the bill")
	var hit: int = 0
	for z: Zom in crowd:
		if _lost(z) > 0.0:
			near(_lost(z), 1.8 * k.hp(), 1.0, "bill damage")
			hit += 1
	eq(hit, 12, "exactly twelve")
	k.done()

func test_moth_and_kettle() -> void:
	for id: String in ["moth", "kettle"]:
		var s := _big(id)
		var k: Variant = s[0]
		var z: Zom = k.zombie(Vector3(40, 0, 52), "walker", BIG_HP)
		_play(k, s[1])
		eq(k.of("cfx", "sum").size(), 2, id + " summoned")
		k.run(3.0)
		ok(_lost(z) >= float(k.sim.module("cards").card(id)["k"]) * k.hp() * 2.0 - 1.0, "%s keeps shooting, %f" % [id, _lost(z)])
		ok(k.of("cfx", "zap" if id == "moth" else "spit").size() >= 2, id + " events")
		eq(k.sim.module("cards").bunnies.size() + k.sim.module("cards").monitors.size(), 0, "paid a whole pack and one guard")
		k.run(20.0)
		eq(k.sim.module("cards").moths.size() + k.sim.module("cards").kettles.size(), 0, id + " leaves")
		k.done()

func test_kettle_melts_ice() -> void:
	var s := _big("kettle")
	var k: Variant = s[0]
	var surfaces: SimModule = k.sim.module("surfaces")
	surfaces.call("add", "ice", Vector3(40, 0, 52), {"r": 2.0, "ttl": 30.0})
	k.zombie(Vector3(40, 0, 52), "walker", BIG_HP)
	_play(k, s[1])
	k.run(3.0)
	ok(surfaces.call("kind_at", Vector3(40, 0, 52), "ice") == null, "fire reached the ice")
	k.done()

func test_gary() -> void:
	var s := _big("gary")
	var k: Variant = s[0]
	var front: Array[Zom] = [k.zombie(Vector3(40, 0, 45), "walker", BIG_HP), k.zombie(Vector3(48, 0, 50), "walker", BIG_HP), k.zombie(Vector3(32, 0, 50), "walker", BIG_HP)]
	var behind: Zom = k.zombie(Vector3(40, 0, 70), "walker", BIG_HP)
	var llama: Zom = k.zombie(Vector3(40, 0, 50), "llama", BIG_HP)
	_play(k, s[1], 0.0)
	eq(k.of("cfx", "gary").size(), 1, "gary shows up")
	k.run(4.0)
	for z: Zom in front:
		near(_lost(z), 4.0 * k.hp(), 1.0, "hosed once")
	near(_lost(llama), minf(llama.max_hp * 0.08, 24.0 * k.hp()), 1.0, "big share capped")
	eq(_lost(behind), 0.0, "behind the player stays dry")
	eq(k.sim.module("cards").garys.size(), 0, "gone")
	k.done()

func test_landlord() -> void:
	var s := _setup(["bunny", "debt", "mat", "rent", "rent", "rent", "rent", "rent", "nurse"])
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var crowd: Array[Zom] = k.crowd(Vector3(40, 0, 50), 20)
	var llama: Zom = k.zombie(Vector3(46, 0, 50), "llama", BIG_HP)
	_play(k, p)
	k.run(0.3)
	for z: Zom in crowd:
		ok(z.status.has("pinned"), "everybody holds their breath")
	k.run(5.0)
	eq(p.kills, 20, "all small ones paid up")
	near(_lost(llama), minf(llama.max_hp * 0.12, 99.0 * 6.0 * k.hp()), 1.0, "boss share")
	var deck: Deck = k.sim.module("cards").deck_for(p)
	eq(deck.pages, 5, "all filed")
	eq(deck.hand.size(), 3, "pages take no space")
	p.glow.append("heart_cards")
	k.sim.G.round += 2
	deck.cards.on_round_start(12)
	eq(deck.pile.count("rent") + deck.pages, 0, "no pages for two rounds")
	eq(deck.left(), 40, "forty even without pages")
	k.sim.G.round += 1
	deck.cards.on_round_start(13)
	eq(deck.pile.count("rent") + deck.pages, 5, "eligible again")
	k.done()

func test_cards_leave_with_their_player() -> void:
	var s := _big("moth")
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	k.player(Vector3(50, 0, 60))
	_play(k, p)
	eq(k.sim.module("cards").join_events(p).size(), 2, "late joiners see the summon")
	p.dead = true
	k.sim.touch_standing()
	k.run(0.2)
	eq(k.sim.module("cards").moths.size(), 0, "gone with the player")
	k.done()

func test_another_players_visit_does_not_hold_a_spent_deck() -> void:
	var s := _setup(["monitor", "bunny", "nurse", "mat"])
	var k: Variant = s[0]
	var p: SimPlayer = s[1]
	var q: SimPlayer = k.player(Vector3(52, 0, 58))
	var cards: SimModule = k.sim.module("cards")
	k.arm(q, "cards")
	var a: Deck = cards.deck_for(p)
	var b: Deck = cards.deck_for(q)
	a.refill(["rent", "rent", "rent", "rent", "rent", "nurse", "mat"])
	b.refill(["fusion"])
	_play(k, p)
	ok(cards.can_recover(p) and not cards.can_recover(q), "Second Opinion is personal")
	_play(k, q)
	k.run(0.3)
	ok(cards.deck_for(q) == null and q.weapon().id != "cards", "unpayable last card retires")
	eq(cards.rents.size(), 1, "other visit still underway")
	eq(cards.deck_for(p), a, "other deck unchanged")
	k.done()
