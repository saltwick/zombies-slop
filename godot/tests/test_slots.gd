extends TestCase
## The slot machines: they take five points and give nothing. Except once in a very long while.

func _rig(map: Dictionary = {}) -> SimRig:
	if map.is_empty():
		map = SimRig.flat_map()
		map["items"] = [{"id": "slot1", "kind": "slots", "room": "hall", "at": [41, 0, 5], "yaw": 0}, {"id": "slot2", "kind": "slots", "room": "hall", "at": [47, 0, 5], "yaw": 0}]
	return SimRig.new(1, map)

func _pull(r: SimRig, id: String = "slot1") -> void:
	r.p.pos = r.sim.grid.items[id]["stand"]
	r.sim.message(r.p, {"t": "use", "id": id})

func test_a_pull_takes_five_and_gives_nothing() -> void:
	var r := _rig()
	r.p.points = 10000
	var chance: float = float(Data.t("slots")["chance"])
	ok(chance > 0.0005 and chance < 0.005, "about one in 500")
	var pulls: int = 0
	var near_misses: int = 0
	for i: int in 60:
		_pull(r)
		r.run(5.0)
		if r.sim.G["reels"]["slot1"]["s"] != "idle":
			break # the one in 500 may come at any time, that is the point
		pulls += 1
		eq(r.p.points, 10000 - pulls * 5, "five less, nothing back")
	for e: Dictionary in SimRig.events(r.log, "slot"):
		if e["a"] == "pull" and not e["show"][0] == e["show"][2]:
			near_misses += 1 if e["show"][0] == e["show"][1] else 0
			eq((e["stops"] as Array).size(), 3, "three stops")
	ok(pulls > 20, "%d pulls" % pulls)
	ok(near_misses > 0, "near misses happen")
	eq(SimRig.events(r.log, "buy").size(), 0, "no purchase for effects that pay for purchases")
	r.done()

func test_losing_reels_never_match() -> void:
	var r := _rig()
	for i: int in 400:
		var s: Array = r.sim.module("slots").call("_lose", i % 2 == 0)
		ok(s[0] != s[2] and (s[0] == s[1]) == (i % 2 == 0), "never three")
	r.done()

func test_busy_machine_and_empty_pockets() -> void:
	var r := _rig()
	r.p.points = 9
	_pull(r)
	eq(r.p.points, 4, "one pull")
	r.run(0.5)
	_pull(r)
	eq(r.p.points, 4, "not while it spins")
	r.run(6.0)
	_pull(r)
	eq(r.p.points, 4, "not without money")
	r.done()

## What a jackpot can hand out in points at most, over the odds, stays under the price of a pull.
func test_expected_value_stays_below_the_price() -> void:
	var cfg: Dictionary = Data.t("slots")
	var j: Dictionary = cfg["jackpot"]
	var sum: float = 0.0
	var weight: float = 0.0
	for n: String in j["points"]:
		sum += float(n) * float(j["points"][n])
		weight += float(j["points"][n])
	var points: float = sum / weight * float(j["loot"]["points"])
	var all: float = 0.0
	for k: String in j["powerups"]:
		all += float(j["powerups"][k])
	var share: float = float(j["loot"]["powerup"]) / all # an upper estimate for the rare ones: drawing without putting back
	var nuke: float = 4.0 * 400.0 * minf(1.0, share * float(j["powerups"].get("nuke", 0)) * 1.3) # four players
	var parcel: float = 750.0 * minf(1.0, share * float(j["powerups"].get("crate", 0)) * 1.3)
	var ev: float = (points + nuke + parcel) * float(cfg["chance"])
	print("        guaranteed points: %.0f a jackpot, %.2f a pull; with nuke and parcel for four players %.2f; price %d" % [points, points * float(cfg["chance"]), ev, int(cfg["cost"])])
	ok(ev < float(cfg["cost"]), "nobody gets rich")

func test_jackpot_spits_and_then_rests() -> void:
	var r := _rig()
	r.p.points = 100
	var j: Dictionary = Data.t("slots")["jackpot"]
	r.sim.message(r.p, {"t": "dev", "cmd": "jackpot"})
	_pull(r)
	r.run(3.5)
	r.p.pos = Vector3(10, 0, 70) # nobody near: everything stays on the floor
	var kinds: Dictionary = {}
	var spots: Array[Vector3] = []
	var ids: Dictionary = {}
	for i: int in 280:
		r.run(0.05)
		for d: Dictionary in r.sim.G["drops"]:
			if not ids.has(d["id"]):
				ids[d["id"]] = true
				spots.append(d["pos"])
				var k: String = d["kind"] if d["kind"] in ["points", "gun"] else "powerup"
				kinds[k] = int(kinds.get(k, 0)) + 1
	eq(kinds.get("points", 0), int(j["loot"]["points"]), "points")
	eq(kinds.get("gun", 0), int(j["loot"]["gun"]), "guns")
	eq(kinds.get("powerup", 0), int(j["loot"]["powerup"]), "power-ups")
	for at: Vector3 in spots:
		ok(not r.sim.grid.blocked(at, 0.35) and r.sim.nav.reachable(r.sim.grid.node_at(at)), "lands where one can walk: %s" % at)
	var secs: float = float(j["every"]) * ids.size()
	ok(secs >= 8.0 and secs <= 12.0, "%.1f s of it" % secs)
	eq(r.sim.G["reels"]["slot1"]["s"], "rest", "then it needs a break")
	r.p.points = 100
	_pull(r)
	eq(r.p.points, 100, "no pull now")
	r.run(0.3)
	_pull(r, "slot2")
	eq(r.sim.G["reels"]["slot2"]["s"], "spin", "the one next to it works")
	r.run(40.0)
	eq(r.sim.G["drops"].size(), 0, "what nobody takes goes away")
	r.run(150.0)
	eq(r.sim.G["reels"]["slot1"]["s"], "idle", "and works again")
	r.done()

func test_flying_things_wait_until_they_land_and_guns_wait_for_a_press() -> void:
	var r := _rig()
	var drops: SimModule = r.sim.module("drops")
	r.p.pos = Vector3(20, 0, 20)
	r.p.points = 0
	drops.call("toss", "points", Vector3(20, 1, 18), r.p.pos, 0.8, {"n": 100})
	r.run(0.6)
	eq(r.p.points, 0, "still in the air")
	r.run(0.4)
	eq(r.p.points, 100, "caught")
	r.sim.start_fx("double", 10.0)
	drops.call("toss", "points", Vector3(20, 1, 18), r.p.pos, 0.1, {"n": 100})
	r.run(0.4)
	eq(r.p.points, 200, "never doubled")
	var had: int = r.p.weapons.size()
	for w: String in ["smg", "shotgun", "ak"]:
		drops.call("toss", "gun", Vector3(20, 1, 18), r.p.pos, 0.1, {"w": w, "tier": 1})
	r.run(0.5)
	eq(r.p.weapons.size(), had, "standing on guns takes none of them")
	for w: String in ["smg", "shotgun", "ak"]:
		var row: Dictionary = (r.sim.G["drops"] as Array).filter(func(d: Dictionary) -> bool: return d.get("w") == w)[0]
		var held: String = str(r.p.weapons[r.p.cur]["id"])
		var full: bool = r.p.weapons.size() >= r.p.slots()
		var said: Dictionary = Rules.floor_gun(row, r.sim.module("shop").call("row_of", r.p), Data.tables)
		r.sim.message(r.p, {"t": "use", "id": "gun:%d" % int(row["id"])})
		eq(r.p.weapons[r.p.cur]["id"], w, "one press and the %s is in my hand" % w)
		if full:
			eq(said["vars"].get("drop", ""), Rules.weapon_name(held, Data.tables), "the prompt named what goes")
			ok(Rules.slot_of(r.p.weapons, held) < 0, "and that one is gone")
	eq(r.sim.G["drops"].size(), 0, "all taken")
	drops.call("toss", "gun", Vector3(20, 1, 18), r.p.pos + Vector3(8, 0, 0), 0.1, {"w": "awp", "tier": 1})
	r.run(0.4)
	r.sim.message(r.p, {"t": "use", "id": "gun:%d" % int(r.sim.G["drops"][0]["id"])})
	eq(r.sim.G["drops"].size(), 1, "not from eight metres away")
	r.done()

func test_late_joiner_sees_a_jackpot_in_progress() -> void:
	var r := _rig()
	r.p.points = 100
	r.sim.message(r.p, {"t": "dev", "cmd": "jackpot"})
	_pull(r)
	r.run(8.0)
	r.join("Late")
	r.sim.send_state()
	var g: Dictionary = r.read().filter(func(m: Dictionary) -> bool: return m["t"] == "g")[-1]
	eq(g["reels"]["slot1"]["s"], "spit", "it is still being sick")
	ok(float(g["reels"]["slot1"]["left"]) > 1.0, "and says for how long")
	eq(g["reels"]["slot1"]["show"][0], g["reels"]["slot1"]["show"][2], "with three of a kind")
	r.done()

func test_discounts_do_not_touch_a_pull() -> void:
	var r := _rig()
	r.p.points = 100
	r.sim.G["price_mul"] = 3.0
	Buffs.give(r.sim, r.p, "test", "test", "", {"stat": "price", "mul": 0.5, "secs": 0, "uses": 1})
	_pull(r)
	r.run(0.2)
	eq(r.p.points, 95, "five is five")
	ok(not r.p.buffs.is_empty(), "and the discount waits for something worth it")
	r.done()

## The real place: every machine of the resort throws its things where somebody can fetch them.
func test_loot_lands_on_reachable_floor_in_the_resort() -> void:
	var sim: Sim = Sim.new().setup({"grid": MapGrid.compile(Layout.roll(MapLoader.read("resort"), 5, {}).patched()), "seed": 3})
	var slots: SimModule = sim.module("slots")
	var machines: int = 0
	for id: String in sim.grid.items:
		var it: Dictionary = sim.grid.items[id]
		if it["kind"] != "slots":
			continue
		machines += 1
		var home: int = sim.grid.node_at(it["stand"])
		var spots: Dictionary = {}
		for i: int in 60:
			var at: Vector3 = slots.call("landing", it)
			spots[at.snappedf(0.5)] = true
			ok(not sim.grid.blocked(at, 0.35), "%s: free floor at %s" % [id, at])
			ok(sim.nav.dist(home, sim.grid.node_at(at)) <= 14.0, "%s: a short walk to %s" % [id, at])
			near(at.y, 0.0, 0.05, "on this floor")
		ok(spots.size() > 12, "%s: spread out (%d places)" % [id, spots.size()])
	eq(machines, 3, "three machines")
	sim.dispose()

func test_bots_leave_guns_alone() -> void:
	var r := _rig()
	r.p.bot = true
	r.p.pos = Vector3(20, 0, 20)
	r.sim.module("drops").call("toss", "gun", Vector3(20, 1, 18), r.p.pos, 0.1, {"w": "smg", "tier": 1})
	r.sim.module("drops").call("tick", 0.2)
	r.sim.module("drops").call("tick", 0.2)
	eq(r.sim.G["drops"].size(), 1, "still there")
	r.done()
