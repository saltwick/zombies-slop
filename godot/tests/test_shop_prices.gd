extends TestCase
## Prices, payment and distance checks of the things in sim/shop.gd.

const Rig := preload("res://tests/shop_rig.gd")

func _prompt(r: Rig, id: String) -> Dictionary:
	var item: Dictionary = r.grid.items.get(id, r.grid.doors.get(id, {}))
	return Rules.prompt(item, r.sim.G, r.module("shop").call("row_of", r.p), Data.tables)

func test_wall_gun_and_ammo() -> void:
	var r := Rig.new()
	r.p.points = 5000
	r.go("wb_smg")
	var q: Dictionary = _prompt(r, "wb_smg")
	eq(q["key"], "prompt_buy", "buy key with a free slot")
	eq(q["cost"], 1200, "smg price")
	r.use("wb_smg")
	eq(r.p.points, 3800, "paid for the gun")
	eq(r.p.weapon().get("id"), "smg", "holding it")
	eq(_prompt(r, "wb_smg")["key"], "prompt_refill", "refill when owned")
	eq(_prompt(r, "wb_smg")["cost"], 600, "refill is half")
	r.use("wb_smg")
	eq(r.p.points, 3200, "paid for ammo")
	eq(r.events("ammo")[-1]["slot"], r.p.cur, "ammo event for the slot")
	r.p.weapons[r.p.cur]["pap"] = true
	eq(_prompt(r, "wb_smg")["cost"], 2500, "packed ammo")
	r.p.points = 2499
	ok(not _prompt(r, "wb_smg")["ok"], "one point short")
	r.use("wb_smg")
	eq(r.p.points, 2499, "nothing taken when too poor")
	eq(r.events("toast")[-1]["key"], "prompt_poor", "told why")
	r.close()

func test_full_hands_names_the_gun_to_drop() -> void:
	var r := Rig.new()
	r.p.points = 5000
	r.p.weapons = [r.gun("pistol"), r.gun("ak"), r.gun("rifle")]
	r.p.cur = 1
	var q: Dictionary = _prompt(r, "wb_shotgun")
	eq(q["key"], "prompt_buy_drop", "says it drops one")
	eq(q["vars"]["drop"], Guns.def("ak")["name"], "the held big gun")
	r.go("wb_shotgun")
	r.use("wb_shotgun")
	eq(r.p.weapons.size(), 3, "still three")
	eq(r.p.weapons[1]["id"], "shotgun", "replaced the held one")
	r.close()

func test_wrong_distance_rejected() -> void:
	var r := Rig.new()
	r.p.points = 20000
	for id: String in ["wb_smg", "d_court", "case0", "box0", "perk_revive", "power", "goose"]:
		r.p.pos = Vector3(-60, 0, -60)
		r.use(id)
		eq(r.p.points, 20000, "too far: " + id)
	r.go("wb_smg")
	r.p.pos.y = 5.0
	r.use("wb_smg")
	eq(r.p.points, 20000, "one floor up")
	ok(not r.sim.G["doors"].get("d_court", false), "door stays shut")
	r.p.pos = Vector3(-60, 0, -60)
	r.sim.G["boards"]["w1"] = 2
	r.use("w1")
	eq(r.sim.G["boards"]["w1"], 2, "window out of reach")
	r.close()

func test_door() -> void:
	var r := Rig.new()
	r.p.points = 749
	r.go("d_court")
	r.use("d_court")
	ok(not r.sim.G["doors"].get("d_court", false), "too poor")
	r.p.points = 1000
	r.p.pos = r.grid.doors["d_court"]["pos"] + Vector3(6, 0, 0) # 4 m from the edge of a 4 m doorway
	r.use("d_court")
	ok(r.sim.G["doors"].get("d_court", false), "open from the edge of a wide door")
	eq(r.p.points, 250, "paid 750")
	ok(r.grid.open.get("d_court", false), "grid knows")
	eq((r.sim.nav as Rig.NoNav).refreshed, 1, "paths refreshed")
	r.use("d_court")
	eq(r.p.points, 250, "cannot buy twice")
	r.close()

func test_price_factor() -> void:
	var r := Rig.new()
	r.sim.G["price_mul"] = 1.5
	r.p.points = 5000
	eq(_prompt(r, "d_court")["cost"], 1130, "door scaled and rounded to 10")
	eq(_prompt(r, "wb_smg")["cost"], 1800, "gun scaled")
	r.sim.G["price_mul"] = 1.0
	eq(_prompt(r, "d_court")["cost"], 750, "factor 1 leaves it alone")
	r.close()

func test_boards_and_round_cap() -> void:
	var r := Rig.new()
	r.p.points = 0
	r.go("w1")
	r.sim.G["boards"]["w1"] = 0
	for i: int in 6:
		r.use("w1")
	eq(r.sim.G["boards"]["w1"], 6, "all boards back")
	eq(r.p.points, 60, "ten a board")
	r.use("w1")
	eq(r.p.points, 60, "full window pays nothing")
	for i: int in 50:
		r.sim.G["boards"]["w1"] = 0
		r.use("w1")
	eq(r.p.points, 400, "capped per round")
	r.module("shop").on_round_start(2)
	r.sim.G["boards"]["w1"] = 0
	r.use("w1")
	eq(r.p.points, 410, "new round, new cap")
	r.close()

func test_repair_rate() -> void:
	var r := Rig.new()
	r.go("w1")
	r.sim.G["boards"]["w1"] = 0
	r.use("w1")
	r.sim.message(r.p, {"t": "use", "id": "w1"})
	eq(r.sim.G["boards"]["w1"], 1, "a second board needs half a second")
	r.close()

func test_power_and_perk_hook() -> void:
	var r := Rig.new()
	r.p.points = 9000
	eq(_prompt(r, "perk_jug")["key"], "prompt_power_off", "no power")
	ok(_prompt(r, "perk_revive")["ok"], "revive works without power")
	r.go("perk_revive")
	r.use("perk_revive")
	eq(r.p.points, 9000, "nobody sells perks in this rig, so nothing is charged")
	r.go("power")
	r.use("power")
	ok(r.sim.G["power"], "power on")
	ok(_prompt(r, "power").is_empty(), "no prompt once on")
	eq(_prompt(r, "perk_jug")["cost"], Rules.perk_cost("jug", Data.tables), "perk price")
	r.p.perks = ["speed", "dtap", "revive", "stam", "mana"]
	eq(_prompt(r, "perk_jug")["key"], "prompt_perk_full", "five slots")
	r.p.perks = ["jug"]
	ok(_prompt(r, "perk_jug").is_empty(), "owned perk is hidden")
	r.close()

func test_machine_prices() -> void:
	var r := Rig.new()
	r.p.points = 20000
	eq(_prompt(r, "pap")["cost"], 5000, "machine")
	r.p.weapons[0]["pap"] = true
	ok(not _prompt(r, "pap")["ok"], "packed without element: done")
	r.p.weapons[0]["el"] = "fire"
	eq(_prompt(r, "pap")["cost"], 10000, "element reroll")
	r.close()

func test_quest_prompts() -> void:
	var me := {"id": 1, "points": 20000}
	var G := {"power": false, "quest": {"step": 1, "held": 0, "placed": 2}, "portal": {"cd": 0.0}, "goose": 1, "chair": null}
	var t := func(kind: String) -> Dictionary: return Rules.prompt({"kind": kind, "id": kind}, G, me, Data.tables)
	eq(t.call("shrine")["key"], "prompt_shrine_runes", "hungry shrine")
	G["quest"] = {"step": 6}
	eq(t.call("shrine")["cost"], 10000, "wake again")
	eq(t.call("portal")["key"], "prompt_portal_off", "dormant")
	G["power"] = true
	G["portal"] = {"cd": 12.2}
	eq(t.call("portal")["vars"]["secs"], 13, "recharge")
	eq(t.call("goose")["cost"], 500, "bribe")
	ok(t.call("dial").is_empty(), "dial hidden outside step 3")
	G["chair"] = 2
	ok(not t.call("chair")["ok"], "chair taken")

func test_every_prompt_key_has_text() -> void:
	var source: String = ""
	for f: String in ["res://core/rules.gd", "res://sim/shop.gd", "res://sim/silly.gd"]:
		source += FileAccess.get_file_as_string(f)
	var found: Dictionary = {}
	var re := RegEx.create_from_string("\"(prompt_[a-z_]+)\"")
	for m: RegExMatch in re.search_all(source):
		if not m.get_string(1).ends_with("_"):
			found[m.get_string(1)] = true
	re = RegEx.create_from_string("_p\\(me, \"([a-z_]+)\"(?: if [^\"]+ else \"([a-z_]+)\")?")
	for m: RegExMatch in re.search_all(source):
		for i: int in [1, 2]:
			if m.get_string(i) != "":
				found["prompt_" + m.get_string(i)] = true
	for key: String in ["prompt_buy_drop", "prompt_take_drop", "prompt_chair_stand", "prompt_shrine_runes"]:
		found[key] = true
	ok(found.size() > 30, "found the keys (%d)" % found.size())
	for key: String in found:
		ok(Data.strings.has(key), "no text for " + key)
