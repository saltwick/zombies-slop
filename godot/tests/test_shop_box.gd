extends TestCase
## The mystery box (sim/box.gd).

const Rig := preload("res://tests/shop_rig.gd")

func _open(r: Rig) -> Dictionary:
	r.p.points = 100000
	var at: String = r.sim.G["box"]["at"]
	r.go(at)
	r.use(at)
	return r.sim.G["box"]

func test_roll_then_take() -> void:
	var r := Rig.new()
	eq(r.sim.G["box"]["at"], "box0", "starts where the map says")
	var b: Dictionary = _open(r)
	eq(b["state"], "roll", "rolling")
	eq(r.p.points, 100000 - 950, "paid")
	eq(b["weapon"], "", "the result is not in G yet")
	r.advance(3.8)
	eq(b["state"], "roll", "not before 4 s")
	r.advance(0.3)
	eq(b["state"], "ready", "ready")
	var weapon: String = b["weapon"]
	var tier: int = b["tier"]
	ok(weapon != "pistol" and not Guns.def(weapon).is_empty(), "a real gun you do not have: " + weapon)
	ok(tier >= Guns.native_tier(weapon), "never under native")
	r.use("box0")
	eq(b["state"], "idle", "closed again")
	eq(r.p.weapon().get("id"), weapon, "in the hands")
	eq(r.p.weapon().get("tier"), tier, "with the rolled tier")
	eq(r.p.points, 100000 - 950, "taking is free")
	r.close()

func test_full_hands_one_press() -> void:
	var r := Rig.new()
	r.p.weapons = [r.gun("pistol"), r.gun("ak"), r.gun("smg")]
	r.p.cur = 1
	var b: Dictionary = _open(r)
	r.advance(4.1)
	var weapon: String = b["weapon"]
	var says: Dictionary = Rules.prompt(r.grid.items["box0"], r.sim.G, r.module("shop").call("row_of", r.p), Data.tables)
	eq(says["key"], "prompt_take_drop", "names what goes before I press")
	eq(says["vars"]["drop"], Guns.def("ak")["name"], "the one in my hand")
	r.use("box0")
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol", weapon, "smg"], "one press, swapped, no question")
	r.close()

func test_only_the_buyer_takes() -> void:
	var r := Rig.new()
	var b: Dictionary = _open(r)
	r.advance(4.1)
	var other: SimPlayer = r.add_player()
	r.go("box0", other)
	r.use("box0", other)
	eq(b["state"], "ready", "not for somebody else")
	eq(other.weapons.size(), 1, "got nothing")
	r.close()

func test_takes_back_after_ten_seconds() -> void:
	var r := Rig.new()
	var b: Dictionary = _open(r)
	r.advance(4.1)
	r.advance(9.7)
	eq(b["state"], "ready", "still there")
	r.advance(0.4)
	eq(b["state"], "idle", "gone")
	r.use("box0")
	eq(r.p.weapons.size(), 1, "nothing to take, a new roll instead")
	r.close()

func test_leaver_loses_it_quickly() -> void:
	var r := Rig.new()
	var b: Dictionary = _open(r)
	r.advance(4.1)
	r.p.online = false
	r.advance(1.1)
	eq(b["state"], "idle", "closed a second after they left")
	r.close()

func test_moves_and_refunds() -> void:
	var r := Rig.new()
	var box: SimModule = r.module("box")
	var moved: bool = false
	for i: int in 12:
		var b: Dictionary = r.sim.G["box"]
		var at: String = b["at"]
		_open(r)
		var after_paying: int = r.p.points
		r.advance(4.1)
		if b["state"] == "moving":
			moved = true
			ok(i >= 4, "never in the first four uses, moved on use %d" % (i + 1))
			eq(r.p.points, after_paying + 950, "money back")
			r.advance(5.1)
			ok(b["at"] != at, "stands somewhere else")
			eq(b["state"], "idle", "usable")
			eq(box.get("uses"), 0, "count starts over")
			break
		r.advance(10.1)
	ok(moved, "moved within 8 uses")
	r.close()

func test_gun_odds() -> void:
	var r := Rig.new()
	var box: SimModule = r.module("box")
	var weapons: Dictionary = Data.t("weapons")
	var sum: float = 0.0
	for id: String in weapons:
		if id != "pistol":
			sum += float(weapons[id].get("box", 0))
	var count: Dictionary = {}
	for i: int in 20000:
		var id: String = box.call("roll_weapon", r.p)
		count[id] = count.get(id, 0) + 1
	ok(not count.has("pistol"), "never what you hold")
	for id: String in weapons:
		var want: float = 0.0 if id == "pistol" else float(weapons[id].get("box", 0)) / sum
		near(float(count.get(id, 0)) / 20000.0, want, 0.006, "share of " + id)
	r.close()

func test_tier_odds_grow_with_round() -> void:
	var r := Rig.new()
	var box: SimModule = r.module("box")
	var rows: Array = Data.row("economy", "box")["tier_bonus"]
	for case: Array in [[1, rows[0]["plus"]], [23, rows[4]["plus"]]]:
		r.sim.G["round"] = case[0]
		var count := [0, 0, 0, 0]
		for i: int in 20000:
			count[box.call("roll_tier", r.p, "smg")] += 1
		var plus: Array = case[1]
		for n: int in [1, 2, 3]:
			near(count[n] / 20000.0, float(plus[n - 1]), 0.01, "round %d, +%d" % [case[0], n])
	r.sim.G["round"] = 40
	for i: int in 2000:
		var tier: int = box.call("roll_tier", r.p, "raygun")
		ok(tier == 4, "an unreal gun cannot roll past the cap")
	r.close()

func test_fire_sale_ends_cleanly() -> void:
	var r := Rig.new()
	r.module("drops").call("collect", "firesale", r.p)
	ok(r.sim.G["fireSale"], "on")
	eq(r.sim.G["sale"].size(), 2, "a box on every other spot")
	r.p.points = 100
	r.go("box1")
	r.use("box1")
	eq(r.p.points, 90, "ten points")
	eq(r.sim.G["sale"]["box1"]["state"], "roll", "rolling")
	eq(r.module("box").get("uses"), 0, "sale rolls do not wear the box out")
	r.advance(29.0 - 0.6)
	ok(r.sim.G["fireSale"], "still on")
	eq(r.sim.G["sale"]["box1"]["state"], "idle", "not taken in time")
	r.use("box1")
	eq(r.sim.G["sale"]["box1"]["state"], "roll", "rolled just before the end")
	r.advance(1.5)
	ok(not r.sim.G["fireSale"], "over")
	eq(r.sim.G["sale"].keys(), ["box1"], "idle ones gone, the busy one stays")
	r.advance(3.0)
	r.use("box1")
	ok(r.sim.G["sale"].is_empty(), "gone once taken")
	eq(r.p.weapons.size(), 2, "and the gun was handed out")
	eq(r.sim.G["box"]["at"], "box0", "the real box never moved")
	r.close()

func test_double_box_house_rule() -> void:
	var r := Rig.new()
	r.grid.flags = {"boxes_mul": 2.0}
	r.sim.reset("play")
	r.p = r.add_player()
	eq(r.sim.G["sale"].size(), 1, "a second box")
	var second: Dictionary = r.sim.G["sale"].values()[0]
	for i: int in 12:
		var at: String = second["at"]
		r.p.points = 100000
		r.go(at)
		r.use(at)
		r.advance(4.1)
		if second["state"] == "moving":
			r.advance(5.1)
			ok(second["at"] != at and second["at"] != r.sim.G["box"]["at"], "moved to a free spot")
			eq(r.sim.G["sale"].keys(), [second["at"]], "filed under the new spot")
			break
		r.advance(10.1)
	r.module("drops").call("collect", "firesale", r.p)
	eq(r.sim.G["sale"].size(), 2, "fire sale fills the last spot")
	r.advance(31.0)
	eq(r.sim.G["sale"].size(), 1, "the second box stays after the sale")
	r.close()
