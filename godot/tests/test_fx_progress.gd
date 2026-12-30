extends TestCase
## Snacks, glow-ups, the bench and the Gun Wash: buying, choosing, requirements, prices, late joiners. docs/CONTENT.md sections 2, 3, 9, 10.

var r: FxKit

func _start(players: int = 1) -> void:
	r = FxKit.new(players)
	r.sim.G["power"] = true
	for p: SimPlayer in r.sim.players.values():
		p.points = 100000

func _glow() -> Glowups:
	return r.sim.module("glowups")

func _ids(q: SimPlayer) -> Array:
	return Glowups.mem(q)["ids"]

# ---- snacks ----
func test_perks() -> void:
	_start()
	r.use("perk", {"perk": "jug"})
	ok(r.p.perks.has("jug") and r.p.max_hp == 250.0 and r.p.points == 97500, "bought once for 2500: %d" % r.p.points)
	r.use("perk", {"perk": "jug"})
	eq(r.p.points, 97500, "not twice")
	var all: Array = Data.t("perks").keys()
	for id: String in all:
		r.use("perk", {"perk": id})
	eq(r.p.perks.size(), 5, "five snacks fit")
	r.glow("second_stomach")
	eq(r.p.perks.size(), 6, "two more slots and one for free")
	r.use("perk", {"perk": all.filter(func(id: String) -> bool: return not r.p.perks.has(id))[0]})
	eq(r.p.perks.size(), 7, "and room for another")
	eq(r.row()["perk_slots"], 7, "clients know")
	r.sim.G["power"] = false
	r.p.perks.clear()
	r.use("perk", {"perk": "jug"})
	r.use("perk", {"perk": "revive"})
	eq(r.p.perks, ["revive"] as Array[String], "only one works without power")
	r.done()

func test_down_keeps_perks() -> void:
	_start(2)
	for id: String in ["jug", "speed"]:
		r.perk(id)
	r.p.safe_t = 0.0
	r.sim.damage_player(r.p, 9999.0, r.p.pos)
	ok(r.p.down and r.p.perks.size() == 2, "going down costs nothing")
	r.p.bleed = 0.01
	r.run(0.2)
	ok(r.p.dead and r.p.perks.is_empty(), "bleeding out costs all")
	r.done()

func test_prices() -> void:
	_start()
	r.glow("coupon_book")
	r.use("perk", {"perk": "jug"})
	eq(r.p.points, 100000 - 2200, "12% off, rounded to 10")
	r.p.points = 2199
	r.p.perks.clear()
	r.use("perk", {"perk": "jug"})
	ok(r.p.perks.is_empty() and r.p.points == 2199, "one point short")
	for i: int in 30:
		r.act("buff", {"stat": "price", "mul": 0.9, "secs": 0, "stacks": 30, "uses": 1})
	eq(r.p.prices()["perk"], 0.5, "never below half")
	eq(Rules.prompt({"id": "x", "kind": "perk", "perk": "jug"}, r.sim.G, r.row(), Data.tables)["cost"], 1250, "the client computes the same")
	r.done()

# ---- glow-ups ----
func test_offer() -> void:
	_start(3)
	r.sim.G["inter"] = 8.0
	_glow().on_round_end(4)
	ok(_glow().history.is_empty(), "nothing after round 4")
	_glow().on_round_end(5)
	eq(r.sim.G["inter"], 25.0, "the break is longer")
	var offers: Array = SimRig.events(r.read(), "glow")
	eq(offers.size(), 3, "one offer for each")
	var rarities: Dictionary = {}
	for o: Dictionary in offers:
		rarities[o["rarity"]] = true
		eq(o["offer"].size(), 3, "three cards")
		for id: String in o["offer"]:
			eq(Data.row("glowups", id)["rarity"], o["rarity"], "of the shared rarity")
	eq(rarities.size(), 1, "one rarity for all")
	var want: String = _ids(r.p)[1]
	r.sim.message(r.p, {"t": "glow", "i": 7})
	eq(_ids(r.p).size(), 3, "there is no eighth card")
	r.sim.message(r.p, {"t": "glow", "i": 1})
	eq(Effects.base_id(r.p.glow[0]), want, "the second card")
	r.sim.message(r.p, {"t": "glow", "i": 1})
	eq(r.p.glow.size(), 1, "one for each offer")
	r.run(1.0)
	ok(r.sim.G["inter"] > 20.0 and r.row(r.sim.players[2]).get("choosing", false), "the others are still thinking")
	for i: int in [2, 3]:
		r.sim.message(r.sim.players[i], {"t": "glow", "i": 0})
	r.run(0.1)
	ok(r.sim.G["inter"] <= 3.0, "everybody is done: %f" % r.sim.G["inter"])
	r.done()

func test_timeout_picks_for_you() -> void:
	_start()
	r.sim.G["inter"] = 8.0
	_glow().new_offer("mild")
	r.run(24.0)
	eq(r.p.glow.size(), 0, "still time")
	r.run(1.2)
	eq(r.p.glow.size(), 1, "25 s are over")
	eq(SimRig.events(r.log, "picked")[0]["auto"], true, "and everybody hears that it was chance")
	r.done()

func test_reroll() -> void:
	_start()
	_glow().new_offer("mild")
	r.sim.message(r.p, {"t": "reroll"})
	r.sim.message(r.p, {"t": "glow", "i": 0})
	r.perk("luck")
	_glow().new_offer("spicy")
	var before: Array = _ids(r.p).duplicate()
	r.sim.message(r.p, {"t": "reroll"})
	var after: Array = _ids(r.p).duplicate()
	for id: String in after:
		ok(not before.has(id), "a new card: " + id)
	r.sim.message(r.p, {"t": "reroll"})
	eq(_ids(r.p), after, "one reroll")
	r.done()

func test_odds() -> void:
	_start()
	var sum: Dictionary = Progress.odds(0, 0.0)
	eq([sum["mild"], sum["spicy"], sum["unhinged"]], [60.0, 30.0, 10.0], "the first offer")
	ok(Progress.odds(0, 3.0)["unhinged"] > 10.0 and Progress.odds(20, 9.0)["mild"] >= 0.0, "luck and time shift it, never below 0")
	var n: Dictionary = {"mild": 0, "spicy": 0, "unhinged": 0}
	for i: int in 3000:
		n[r.sim.weighted(Progress.odds(0, 0.0))] += 1
	near(n["mild"] / 30.0, 60.0, 4.0, "mild")
	near(n["unhinged"] / 30.0, 10.0, 3.0, "unhinged")
	r.done()

func test_requirements_and_stacks() -> void:
	_start()
	var me: Dictionary = {"spells": ["", ""], "weapons": [Guns.fresh("pistol")], "cur": 0, "perks": [], "glow": []}
	ok(not Progress.fits("hotter", me, 1), "no fire, no hotter")
	ok(not Progress.fits("chemistry", me, 1), "no spell, no chemistry")
	me["spells"] = ["fireball", ""]
	ok(Progress.fits("hotter", me, 1) and Progress.fits("hydra_breath", me, 1) and Progress.fits("chemistry", me, 1), "with fire")
	ok(Progress.fits("sore_loser", me, 1) and not Progress.fits("doorman", me, 1), "the class of the gun in the hand")
	ok(not Progress.fits("pyramid_scheme", me, 1) and Progress.fits("pyramid_scheme", me, 2), "needs friends")
	me["glow"] = ["thick_skin", "thick_skin"]
	ok(Progress.fits("thick_skin", me, 1), "a third one")
	me["glow"].append("thick_skin")
	ok(not Progress.fits("thick_skin", me, 1), "not a fourth")
	for i: int in 3:
		r.glow("thick_skin")
	eq(r.p.max_hp, 220.0, "they add up")
	for i: int in 60: # never something that does not fit, never two times the same
		var cards: Array = _glow().deal(r.p, Progress.RARITIES[i % 3])
		eq(cards.size(), 3, "three")
		for id: String in cards:
			ok(cards.count(id) == 1 and Progress.fits(id, {"spells": r.p.spells, "weapons": r.p.weapons, "cur": r.p.cur, "perks": [], "glow": r.p.glow}, 1), id)
	r.done()

func test_late_joiner() -> void:
	_start()
	for rarity: String in ["mild", "spicy"]:
		_glow().new_offer(rarity)
		r.sim.message(r.p, {"t": "glow", "i": 0})
	var q: SimPlayer = r.join("Late")
	r.run(0.2)
	eq(Glowups.mem(q)["rarity"], "mild", "the first offer they missed")
	r.sim.message(q, {"t": "glow", "i": 0})
	r.run(0.2)
	eq([Glowups.mem(q)["rarity"], _ids(q).size()], ["spicy", 3], "then the second")
	r.sim.leave(q)
	r.run(30.0)
	eq(_ids(q).size(), 3, "it waits while they are away")
	var back: SimPlayer = r.join("Late", q.token)
	eq(back, q, "the same player")
	r.sim.message(q, {"t": "glow", "i": 0})
	eq(q.glow.size(), 2, "both")
	r.done()

func test_quest() -> void:
	_start()
	r.glow("double_jump")
	eq(r.p.stats.value("extra_jumps", 0.0), 0.0, "not yet")
	r.hurt(r.dummy(r.at(0, -4), 1.0), 10.0)
	eq(r.row()["quests"], [{"id": "double_jump", "n": 0, "need": 5, "done": false}], "from the ground does not count")
	r.p.flags = int(E.F["AIR"])
	for i: int in 4:
		r.hurt(r.dummy(r.at(0, -4), 1.0), 10.0)
	r.hurt(r.dummy(r.at(0, -4), 1.0), 10.0, ["explosive"], {"linked": true})
	eq(r.p.stats.value("extra_jumps", 0.0), 1.0, "five from the air, one of them by an effect")
	eq(SimRig.events(r.read(), "glowquest").size(), 1, "everybody hears it")
	r.done()

func test_team_quest() -> void:
	_start(2)
	r.glow("chemistry")
	var q: SimPlayer = r.sim.players[2]
	for i: int in 19:
		r.sim.ticks += 1
		for p: SimPlayer in [r.p, q]: # a reaction is reported to both
			Hooks.fire(r.sim, "react", p, {"pos": r.at(i, 0), "tags": PackedStringArray(["reaction"])})
	eq(r.row()["quests"][0]["n"], 19, "each reaction counts once, whoever made it")
	r.sim.ticks += 1
	Hooks.fire(r.sim, "react", q, {"pos": r.at(5, 5), "tags": PackedStringArray(["reaction"])})
	ok(r.row()["quests"][0]["done"], "20")
	r.done()

func test_bound_and_grants() -> void:
	_start()
	r.gun("mp5") if not Guns.def("mp5").is_empty() else r.gun("smg")
	var w: Dictionary = r.p.weapon()
	var tier: int = Guns.tier_of(w)
	r.glow("class_act")
	ok(r.p.glow[0].begins_with("class_act@"), "remembers the class: " + r.p.glow[0])
	eq(Guns.tier_of(w), mini(5, tier + 1), "one tier up for the class")
	r.p.glow.clear()
	r.sim.refresh_stats(r.p)
	eq(Guns.tier_of(w), tier, "gone with it")
	var had: int = r.p.bananas
	r.glow("nepotism")
	ok(Guns.tier_of(w) == mini(5, tier + 2) and r.p.bananas == had + 1, "two tiers and a banana")
	r.glow("everything_gun")
	eq((w["mods"] as Array).size(), 2, "two free mods")
	r.glow("triple_major")
	eq([r.row()["free_spells"], r.row()["spell_slots"], r.p.spells.size()], [1, 3, 3], "a free spell and a slot for it")
	r.done()

# ---- bench and wash ----
func test_bench_ammo() -> void:
	_start()
	var w: Dictionary = r.gun("ak")
	r.use("bench")
	var cost: int = Progress.ammo_cost(w, r.sim.G, r.sim.module("shop").call("row_of", r.p))
	r.read()
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "ammo"})
	eq([r.p.points, SimRig.events(r.read(), "ammo").size()], [100000 - cost, 1], "paid and filled")
	ok(cost > 0, "%d points" % cost)
	r.p.points = cost - 1
	r.sim.now += 1.0
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "ammo"})
	eq([r.p.points, SimRig.events(r.read(), "ammo").size()], [cost - 1, 0], "too poor")
	for id: String in ["blade", "shield", "cards", "golden"]:
		eq(Progress.ammo_cost(Guns.fresh(id), r.sim.G, {}), 0, id + " is not for sale")
	ok(Progress.ammo_cost(Guns.fresh("raygun"), r.sim.G, {}) > cost, "wonders cost more")
	r.done()

func test_bench() -> void:
	_start()
	var w: Dictionary = r.gun("ak")
	r.use("bench")
	var b: Dictionary = SimRig.events(r.read(), "bench")[0]
	var native: int = Guns.native_tier("ak")
	eq([b["gun"], b["next"]["to"], b["mods"].size(), b["mod_cost"]], ["ak", native + 1, 2, 2000], "the choice")
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "tier"})
	eq([w["tier"], r.p.points], [native + 1, 100000 - int(b["next"]["cost"])], "a tier")
	r.sim.now += 1.0
	r.p.points = 5000
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "mod", "i": 1})
	eq([w["mods"], r.p.points], [[b["mods"][1]], 3000], "the second mod")
	var c: Dictionary = SimRig.events(r.read(), "bench")[-1]
	ok(c["mod_cost"] == 3000 and c["used"] == 1, "the next one costs more")
	r.p.points = 10
	r.sim.now += 1.0
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "mod", "i": 0})
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "tier"})
	eq([(w["mods"] as Array).size(), w["tier"], r.p.points], [1, native + 1, 10], "too poor")
	r.p.points = 1000000
	for i: int in 12:
		r.sim.now += 1.0
		r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "mod", "i": 0})
	eq((w["mods"] as Array).size(), Guns.slots_of(w, r.p.stats), "no more than there are slots")
	r.p.pos = r.at(30, 0)
	var t: int = w["tier"]
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "tier"})
	eq(w["tier"], t, "too far away")
	r.done()

func test_last_tier_needs_a_banana() -> void:
	_start()
	r.p.points = 10000000
	var w: Dictionary = r.gun("ak")
	r.use("bench")
	for i: int in 8:
		r.sim.now += 1.0
		r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "tier"})
	eq(w["tier"], 4, "stops before the last one")
	r.p.bananas = 1
	r.sim.now += 1.0
	r.sim.message(r.p, {"t": "bench", "id": "t_bench", "what": "tier"})
	eq([w["tier"], r.p.bananas], [5, 0], "the banana does it")
	r.done()

func test_wash() -> void:
	_start()
	var w: Dictionary = r.gun("pistol")
	r.use("pap")
	ok(w["pap"] and w["el"] in ["fire", "ice", "shock"] and not w["sig"], "a cheap one gets an element")
	eq(r.p.points, 95000, "paid once")
	var el: String = w["el"]
	r.use("pap")
	ok(w["el"] != el and r.p.points == 85000, "10000 for another one")
	r.sim.module("bench").call("lift", r.p, w, 3, 5)
	eq(w["sig"], Guns.tier_of(w) >= Guns.EPIC, "raised later, the signature wakes up")
	w = r.gun("ak", 3)
	r.use("pap")
	ok(w["pap"] and w["sig"] and w["el"] == "", "an epic one gets its signature")
	var left: int = r.p.points
	r.use("pap")
	eq(r.p.points, left, "nothing more to do")
	ok(r.p.wstats["ak"].sources.has("sig:ak"), "and it works")
	r.done()

func test_client_rows() -> void:
	_start()
	r.perk("jug")
	r.gun("ak", 3, ["snack_reload"], true)
	r.glow("thick_skin")
	r.act("buff", {"stat": "damage", "mul": 2, "secs": 5})
	var row: Dictionary = r.row()
	for key: String in ["fx", "perks", "glow", "buffs", "weapons", "perk_slots", "spell_slots", "slots", "bananas"]:
		ok(row.has(key), "row has " + key)
	for source: String in row["fx"]:
		ok(not Effects.of(source).is_empty(), "the client finds " + source)
	ok(row["buffs"][0]["secs"] > 4.0, "how long it still lasts")
	r.done()
