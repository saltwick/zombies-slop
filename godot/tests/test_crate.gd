extends TestCase
## The luggage case (sim/crates.gd): the roll, taking what is in it, and that nothing is ever lost.

const Rig := preload("res://tests/shop_rig.gd")

func _open(r: Rig, kind: String = "", id: String = "", tier: int = -1) -> void:
	if kind != "":
		r.module("crates").call("rig", r.p, kind, id, tier)
	r.go("case0")
	r.use("case0")

func _case(r: Rig) -> Dictionary:
	return r.sim.G["cases"]["case0"]

func _prompt(r: Rig, who: SimPlayer = null) -> Dictionary:
	return Rules.prompt(r.grid.items["case0"], r.sim.G, r.module("shop").call("row_of", who if who != null else r.p), Data.tables)

func test_opens_shows_and_hands_over() -> void:
	var r := Rig.new()
	r.p.points = 2000
	eq(_prompt(r)["cost"], 1500, "price")
	_open(r, "knife", "m9")
	eq(r.p.points, 500, "paid")
	var e: Dictionary = r.events("case")[0]
	eq(e["strip"].size(), 48, "cards")
	eq(e["strip"][e["win"]], ["knife", "m9", 0], "the winner is on the reel from the start")
	eq(_case(r)["item"], [], "but the state everybody gets does not tell")
	ok(_prompt(r).is_empty(), "nothing to press while it runs")
	r.advance(5.0)
	eq(r.events("unbox").size(), 0, "still running")
	r.advance(0.5)
	eq(r.events("unbox")[0]["item"], ["knife", "m9", 0], "same item as on the reel")
	ok(r.events("unbox")[0]["rare"], "a knife is news")
	eq(r.p.knife, "bowie", "it lies in the case, I still have mine")
	eq(_prompt(r)["key"], "prompt_case_wear", "take it")
	eq(_prompt(r)["vars"]["drop"], Data.row("knives", "bowie")["name"], "says what goes")
	r.use("case0")
	eq(r.p.knife, "m9", "mine")
	eq(_case(r)["s"], "idle", "closed again")
	eq(r.p.points, 500, "taking it is free")
	eq(_prompt(r)["key"], "prompt_case", "and it can be opened again")
	r.close()

func test_full_hands_swap_the_held_gun() -> void:
	var r := Rig.new()
	r.p.points = 9000
	r.p.weapons = [r.gun("pistol"), r.gun("ak"), r.gun("smg")]
	r.p.cur = 1
	_open(r, "gun", "awp", 3)
	r.advance(5.5)
	eq(_prompt(r)["key"], "prompt_take_drop", "names what goes")
	eq(_prompt(r)["vars"]["drop"], Guns.def("ak")["name"], "the one in my hand")
	r.use("case0")
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol", "awp", "smg"], "swapped, never a question")
	eq(r.p.weapons[1]["tier"], 3, "in the tier the reel showed")
	r.close()

func test_a_gun_i_have() -> void:
	var r := Rig.new()
	r.p.points = 3000
	r.p.weapons = [r.gun("pistol"), r.gun("ak", {"tier": 2, "mods": ["ricochet"]})]
	_open(r, "gun", "ak", 3)
	r.advance(5.5)
	eq(_prompt(r)["key"], "prompt_case_better", "better tier")
	r.use("case0")
	eq([r.p.weapons.size(), r.p.weapons[1]["tier"], r.p.weapons[1]["mods"]], [2, 3, ["ricochet"]], "the same gun, one tier up, mods kept")
	eq(r.p.points, 1500, "no refund for that")
	_open(r, "gun", "ak", 1)
	r.advance(5.5)
	eq(_prompt(r)["key"], "prompt_case_spare", "worse tier")
	r.clear()
	r.use("case0")
	eq(r.p.weapons[1]["tier"], 3, "never downgrades")
	eq(r.p.points, 750, "half the price back")
	eq(r.events("ammo").size(), 1, "and full ammo")
	r.close()

func test_left_behind() -> void:
	var r := Rig.new()
	r.p.points = 1500
	_open(r, "gloves", "sport")
	r.p.pos = Vector3(-60, 0, -60)
	r.advance(5.5 + 24.0)
	eq(_case(r)["s"], "wait", "it waits for me")
	r.advance(2.0)
	eq(_case(r)["s"], "idle", "not for ever")
	eq([r.p.gloves, r.p.points], ["plain", 750], "I keep mine and get points")
	eq(r.events("case_got")[0]["how"], "left", "the screen says so")
	r.close()

func test_down_dead_and_gone() -> void:
	var r := Rig.new()
	r.p.points = 1500
	_open(r, "gloves", "sport")
	r.p.down = true
	r.advance(60.0)
	eq(_case(r)["s"], "wait", "on the floor no time is lost")
	ok(Rules.prompt(r.grid.items["case0"], r.sim.G, r.module("shop").call("row_of", r.p), Data.tables)["ok"], "still mine")
	r.p.down = false
	r.use("case0")
	eq(r.p.gloves, "sport", "taken after getting up")
	r.p.points = 1500
	_open(r, "gun", "awp", 2)
	r.p.online = false
	r.advance(40.0)
	eq(_case(r)["s"], "idle", "nobody blocks the case by leaving")
	eq(r.p.points, 750, "the points are there when they come back")
	r.close()

func test_others_wait_their_turn() -> void:
	var r := Rig.new()
	var mate: SimPlayer = r.add_player()
	r.p.points = 1500
	mate.points = 5000
	_open(r, "knife", "karambit")
	r.go("case0", mate)
	for s: float in [0.5, 6.0]:
		r.advance(s)
		eq(_prompt(r, mate)["key"], "prompt_case_busy", "somebody else's")
		r.use("case0", mate)
		eq([mate.points, mate.knife], [5000, "bowie"], "not paid, not stolen")
	r.close()

func test_coming_back_in_the_middle() -> void:
	var r := Rig.new()
	r.p.points = 1500
	_open(r, "knife", "falchion")
	r.advance(2.0)
	var list: Array = r.module("crates").join_events(r.p)
	eq(list.size(), 1, "the reel for its owner")
	near(float(list[0]["gone"]), 2.0, 0.11, "where it is by now")
	eq(r.module("crates").join_events(r.add_player()), [], "somebody new only sees the lid")
	r.advance(4.0)
	eq(r.module("crates").join_events(r.p), [], "stopped: the state tells")
	eq(_case(r)["item"], ["knife", "falchion", 0], "what lies in it")
	r.close()

func test_odds() -> void:
	var r := Rig.new()
	var crates: SimModule = r.module("crates")
	var c: Dictionary = Data.row("crates", "stash")
	var n: int = 20000
	var kinds: Dictionary = {"gun": 0, "knife": 0, "gloves": 0}
	var ids: Dictionary = {}
	for i: int in n:
		var it: Array = crates.call("draw", r.p, c)
		kinds[it[0]] += 1
		ids[it[1]] = int(ids.get(it[1], 0)) + 1
		if it[0] == "gun" and int(it[2]) < Guns.native_tier(it[1]):
			fails.append("tier below its own: " + str(it))
	var all: float = 0.0
	for k: String in kinds:
		all += float(c["odds"][k])
	for k: String in kinds:
		near(kinds[k] / float(n), float(c["odds"][k]) / all, 0.008, "share of " + k)
	for id: String in c["knives"].keys() + c["gloves"].keys() + c["guns"].keys():
		ok(ids.has(id), "comes up: " + id)
	for id: String in ids:
		ok(not Data.row("knives", id).get("off", false) and not Data.row("gloves", id).get("off", false), "resting ones never: " + id)
	r.close()

func test_never_worse_and_pool_runs_dry() -> void:
	var r := Rig.new()
	var crates: SimModule = r.module("crates")
	var c: Dictionary = Data.row("crates", "stash")
	r.p.knife = "karambit"
	r.p.gloves = "midas"
	for i: int in 4000:
		var it: Array = crates.call("draw", r.p, c)
		if it[0] == "knife":
			eq(it[1], "butterfly", "only the other one of the best two")
		elif it[0] == "gloves":
			fails.append("nothing beats the best gloves, so guns: " + str(it))
	r.close()

func test_near_miss_never_changes_the_result() -> void:
	var r := Rig.new()
	var near_ones: int = 0
	for i: int in 300:
		r.clear()
		r.p.points = 1500
		r.go("case0")
		r.use("case0")
		var e: Dictionary = r.events("case")[0]
		var win: int = e["win"]
		ok(absf(float(e["stop"])) < 0.5, "the marker stands on the winner")
		if absf(float(e["stop"])) > 0.4:
			near_ones += 1
			ok(r.module("crates").call("is_rare", e["strip"][win + int(signf(float(e["stop"])))]), "something good right next to it")
		r.advance(5.5)
		eq(r.events("unbox")[0]["item"], e["strip"][win], "the item under the marker")
		r.advance(26.0)
	ok(near_ones > 30 and near_ones < 110, "now and then: %d of 300" % near_ones)
	r.close()

func test_new_game_starts_closed() -> void:
	var r := Rig.new()
	r.p.points = 1500
	_open(r)
	r.sim.reset("play")
	eq(_case(r)["s"], "idle", "closed")
	r.advance(6.0)
	eq(r.events("unbox").size(), 0, "nothing left over")
	r.close()

func _say(r: Rig, what: String, who: SimPlayer = null) -> void:
	r.sim.message(who if who != null else r.p, {"t": "case", "id": "case0", "do": what})

func test_no_thanks() -> void:
	var r := Rig.new()
	r.p.points = 1500
	r.p.weapons = [r.gun("pistol")]
	_open(r, "gun", "awp", 3)
	_say(r, "no")
	eq(_case(r)["s"], "spin", "nothing to turn down while it runs")
	r.advance(5.5)
	eq(_prompt(r)["also"], ["share", "no"], "both on offer")
	eq(_prompt(r)["refund"], 750, "says what comes back")
	r.p.pos = Vector3(-60, 0, -60)
	_say(r, "no")
	eq(_case(r)["s"], "wait", "not from the other end of the map")
	r.go("case0")
	_say(r, "no")
	eq(_case(r)["s"], "idle", "closed, the next one can open it")
	eq([r.p.points, r.p.weapons.size()], [750, 1], "half the price back, no gun")
	eq(r.events("case_got")[0]["how"], "no", "told")
	_say(r, "no")
	eq(r.p.points, 750, "once")
	r.close()

func test_share_with_the_team() -> void:
	var r := Rig.new()
	r.p.points = 1500
	_open(r, "gun", "awp", 3)
	r.advance(5.5)
	_say(r, "share")
	ok(not _case(r).get("shared", false), "alone there is nobody to share with")
	var q: SimPlayer = r.add_player()
	q.weapons = [r.gun("awp", {"tier": 4}), r.gun("ak")]
	r.go("case0", q)
	eq(_prompt(r, q)["key"], "prompt_case_busy", "not theirs yet")
	_say(r, "share", q)
	_say(r, "no", q)
	eq([_case(r)["s"], _case(r).get("shared", false)], ["wait", false], "only the owner decides")
	r.advance(15.0)
	_say(r, "share")
	eq(r.events("case_shared").size(), 1, "everybody hears of it")
	eq(_prompt(r)["also"], ["no"], "shared once is enough")
	ok(not _prompt(r, q)["ok"], "a friend with a better one leaves it")
	r.use("case0", q)
	eq(_case(r)["s"], "wait", "still there")
	r.advance(15.0)
	eq(_case(r)["s"], "wait", "the time starts again, they have to walk")
	q.weapons = [r.gun("ak")]
	r.use("case0", q)
	eq(q.weapons.size(), 2, "theirs")
	eq([q.weapons[1]["id"], q.weapons[1]["tier"]], ["awp", 3], "in the tier the reel showed")
	eq([_case(r)["s"], _case(r).get("shared", false)], ["idle", false], "closed, and the next find is private again")
	eq(r.p.points, 0, "sharing pays nothing")
	r.close()

func test_shared_but_nobody_wants_it() -> void:
	var r := Rig.new()
	r.p.points = 1500
	var q: SimPlayer = r.add_player()
	q.gloves = "sport"
	_open(r, "gloves", "sport")
	r.advance(5.5)
	_say(r, "share")
	eq(_prompt(r, q)["key"], "prompt_case_have", "they wear the same")
	r.advance(26.0)
	eq([_case(r)["s"], r.p.points], ["idle", 750], "the points go to whoever paid")
	r.close()
