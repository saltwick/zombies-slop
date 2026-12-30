extends TestCase
## Gun places, weapon offers (sim/offers.gd), chair, goose, ducks and toilet (sim/silly.gd).

const Rig := preload("res://tests/shop_rig.gd")

func test_any_three_guns() -> void:
	var two: Array = [{"id": "ak"}, {"id": "rifle"}]
	eq(Rules.swap_slot(two, 1), -1, "a free place")
	var three: Array = [{"id": "pistol"}, {"id": "ak"}, {"id": "rifle"}]
	for cur: int in 3:
		eq(Rules.swap_slot(three, cur), cur, "full: the one in my hands goes, whatever it is")
	var r := Rig.new()
	for id: String in ["golden", "deagle"]:
		r.sim.give_weapon(r.p, id)
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol", "golden", "deagle"], "three handguns")
	for id: String in ["ak", "rifle", "shotgun"]:
		r.p.cur = r.p.weapons.map(func(w: Dictionary) -> bool: return Rules.is_handgun(w["id"])).find(true)
		r.sim.give_weapon(r.p, id)
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["ak", "rifle", "shotgun"], "and three big ones without a handgun")
	eq(Rules.hand_slot(r.p.weapons), 0, "downed without a handgun: the first gun")
	var players: SimModule = r.module("players")
	for id: String in ["ak", "rifle", "shotgun"]:
		players.call("take_weapon", r.p, id)
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol"], "nobody is left without a gun")
	r.close()

func test_a_gift_with_full_hands() -> void:
	var r := Rig.new()
	var offers: SimModule = r.module("offers")
	ok(offers.call("offer", r.p, "ak"), "free slot: handed over")
	offers.call("offer", r.p, "rifle")
	ok(not offers.call("offer", r.p, "shotgun"), "full: it lies down next to me")
	var d: Dictionary = r.sim.G["drops"][-1]
	eq([d["kind"], d["w"], d["for"]], ["gun", "shotgun", r.p.id], "with my name on it")
	ok((d["pos"] as Vector3).distance_to(r.p.pos) < 2.0, "within reach")
	var id: String = "gun:%d" % int(d["id"])
	var q: SimPlayer = r.add_player()
	q.pos = r.p.pos
	r.advance(1.0)
	r.sim.message(q, {"t": "use", "id": id})
	ok(Rules.slot_of(q.weapons, "shotgun") < 0, "not for anybody else")
	eq(Rules.floor_gun(d, {"id": q.id, "weapons": q.weapons}, Data.tables), {}, "nor do they see a prompt")
	r.p.cur = 1
	r.sim.message(r.p, {"t": "use", "id": id})
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol", "shotgun", "rifle"], "F swaps the gun in the hand")
	r.p.cur = 0
	offers.call("offer", r.p, "awp", 5.0)
	r.advance(1.0)
	r.sim.message(r.p, {"t": "use", "id": "gun:%d" % int(r.sim.G["drops"][-1]["id"])})
	eq(r.p.weapons[0]["id"], "awp", "a handgun goes like any other")
	offers.call("offer", r.p, "minigun", 5.0)
	var guns: int = r.p.weapons.size()
	r.advance(6.0)
	ok(r.sim.G["drops"].is_empty() and r.p.weapons.size() == guns, "leaving it keeps what I have, and it goes away")
	r.close()

func test_chair_pays_the_sitter() -> void:
	var r := Rig.new()
	var mate: SimPlayer = r.add_player()
	r.go("chair")
	r.use("chair")
	eq(r.sim.G["chair"], r.p.id, "seated")
	r.go("chair", mate)
	r.use("chair", mate)
	eq(r.sim.G["chair"], r.p.id, "taken")
	ok(r.module("silly").before_message(r.p, {"t": "fire"}), "no shooting from the chair")
	ok(not r.module("silly").before_message(mate, {"t": "fire"}), "others shoot")
	ok(not r.module("silly").before_message(r.p, {"t": "use"}), "can still press F to stand up")
	r.p.points = 0
	var z := Zom.new()
	r.module("silly").on_kill(z, mate, null)
	eq(r.p.points, 20, "paid for somebody else's kill")
	r.module("silly").on_kill(z, r.p, null)
	eq(r.p.points, 20, "not for your own")
	r.advance(3.0)
	var row: Dictionary = {}
	r.module("silly").player_row(r.p, row)
	ok(row["chair"] >= 3, "seconds counted")
	r.p.pos += Vector3(3, 0, 0)
	r.advance(0.2)
	eq(r.sim.G["chair"], null, "walking off stands up")
	r.go("chair")
	r.use("chair")
	r.module("silly").on_player_damage(r.p, 10.0, Vector3.ZERO, [])
	eq(r.sim.G["chair"], null, "a hit stands you up")
	r.go("chair")
	r.use("chair")
	r.sim.teleport(r.p, Vector3.ZERO)
	eq(r.sim.G["chair"], null, "a teleport stands you up")
	r.close()

func test_goose_ducks_toilet() -> void:
	var r := Rig.new()
	r.p.points = 3000
	r.go("goose")
	for i: int in 3:
		r.use("goose")
	eq(r.p.points, 1500, "three bribes")
	eq(r.sim.G["goose"], 3, "satisfied")
	eq(r.p.weapon().get("id"), "goose", "the launcher")
	r.use("goose")
	eq(r.p.points, 1500, "no more money wanted")
	var mate: SimPlayer = r.add_player()
	r.p.points = 0
	mate.points = 0
	for id: String in ["duck0", "duck0", "nope", "duck1", "duck2"]:
		r.sim.message(r.p, {"t": "duck", "id": id})
	eq(r.sim.G["ducks"].size(), 3, "each once")
	eq([r.p.points, mate.points], [2300, 2000], "100 each duck, 2000 for all at three")
	var toilet: SimModule = r.module("silly")
	r.go("toilet")
	r.clear()
	r.use("toilet")
	eq(r.events("toilet").size(), 1, "flush")
	r.use("toilet")
	eq(r.events("toast")[-1]["key"], "prompt_toilet_refill", "refilling")
	var seen: Dictionary = {}
	for i: int in 400:
		r.advance(25.5)
		r.p.cds.erase("toast")
		r.clear()
		toilet.call("_flush", r.p)
		for e: Dictionary in r.events("toast"):
			seen[e["key"]] = true
	for key: String in ["prompt_toilet_points", "prompt_toilet_drop", "prompt_toilet_firesale", "prompt_toilet_tenant", "prompt_flush"]:
		ok(seen.has(key), "outcome happens: " + key)
	r.close()
