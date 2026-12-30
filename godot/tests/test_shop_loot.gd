extends TestCase
## Power-up drops (sim/drops.gd). The luggage case: tests/test_crate.gd.

const Rig := preload("res://tests/shop_rig.gd")

func test_pickup_radius() -> void:
	var r := Rig.new()
	var drops: SimModule = r.module("drops")
	r.p.pos = Vector3.ZERO
	drops.call("drop_at", "double", Vector3(1.8, 0, 0))
	r.advance(0.1)
	eq(r.sim.G["drops"].size(), 1, "just out of reach")
	r.p.pos = Vector3(0.2, 0, 0)
	r.advance(0.1)
	eq(r.sim.G["drops"].size(), 0, "picked up")
	ok(r.sim.fx_on("double"), "double points running")
	var before: int = r.p.points
	r.sim.points(r.p, 10, "kill")
	eq(r.p.points, before + 20, "twice the points")
	drops.call("drop_at", "insta", Vector3(30, 0, 0))
	r.advance(25.9)
	eq(r.sim.G["drops"].size(), 1, "lies 26 s")
	r.advance(0.3)
	eq(r.sim.G["drops"].size(), 0, "then goes")
	ok(not r.sim.fx_on("insta"), "nobody got it")
	r.close()

func test_magnet_and_luck_perks() -> void:
	var r := Rig.new()
	r.p.perks = ["magnet", "luck"]
	r.sim.refresh_stats(r.p)
	r.p.pos = Vector3.ZERO
	r.module("drops").call("drop_at", "double", Vector3(20, 0, 0))
	near(float(r.sim.G["drops"][0]["t"]), 52.0, 0.01, "drops lie twice as long")
	r.p.pos = Vector3(14.5, 0, 0)
	r.advance(0.1)
	eq(r.sim.G["drops"].size(), 0, "picked up from 5.5 m")
	var count := 0
	for i: int in 20000:
		count += 1 if int(r.module("box").call("roll_tier", r.p, "smg")) > 0 else 0
	near(count / 20000.0, 0.15, 0.01, "luck: half again of the round 1 bonus chance")
	r.close()

func test_powerups() -> void:
	var r := Rig.new()
	var drops: SimModule = r.module("drops")
	var mate: SimPlayer = r.add_player()
	r.p.points = 0
	mate.points = 0
	r.sim.G["boards"]["w1"] = 1
	drops.call("collect", "carpenter", r.p)
	eq(r.sim.G["boards"]["w1"], 6, "boards back")
	eq([r.p.points, mate.points], [200, 200], "carpenter pays everybody")
	drops.call("collect", "maxammo", r.p)
	eq(r.events("ammo").slice(-2).map(func(e: Dictionary) -> String: return str(e["slot"])), ["all", "all"], "full ammo for all")
	var small: Zom = r.sim.add_zombie("walker", Vector3(5, 0, 5))
	var big: Zom = r.sim.add_zombie("llama", Vector3(8, 0, 8))
	var hp: float = big.hp
	drops.call("collect", "nuke", r.p)
	ok(small.gone, "walker dies")
	near(big.hp, hp * 0.96, 1.0, "the llama loses 4%")
	eq([r.p.points, mate.points], [600, 600], "nuke pays 400 each")
	eq(r.sim.G["drops"].size(), 0, "nuke kills drop nothing")
	drops.call("collect", "banana", mate)
	eq(mate.bananas, 1, "golden banana is personal")
	r.go("banana0")
	r.use("banana0")
	r.use("banana0")
	eq(r.p.bananas, 1, "the hidden one only once")
	var had: int = r.p.points
	drops.call("collect", "crate", r.p)
	eq(r.p.points, had + 750, "the parcel of the slot machine is points")
	r.close()

func test_drop_caps_and_bag() -> void:
	var r := Rig.new()
	var drops: SimModule = r.module("drops")
	var z := Zom.new()
	z.ty = "brute"
	for i: int in 2000:
		drops.on_kill(z, r.p, null)
	var kinds: Array = r.sim.G["drops"].map(func(d: Dictionary) -> String: return d["kind"])
	eq(kinds.size(), 4, "four power-ups a round, and nothing that gives the luggage away")
	var seen: Dictionary = {}
	for k: String in kinds:
		ok(Data.row("powerups", k).get("in_bag", false), "from the bag: " + k)
		seen[k] = true
	eq(seen.size(), 4, "no repeats before the bag is empty")
	r.sim.G["drops"].clear()
	drops.on_round_start(2)
	for i: int in 2000:
		drops.on_kill(z, r.p, null)
	ok(r.sim.G["drops"].size() > 0, "a new round drops again")
	r.sim.G["drops"].clear()
	drops.on_round_start(3)
	var quiet: Hit = Hit.make(z, r.p, 1.0, [])
	quiet.quiet = true
	for i: int in 500:
		drops.on_kill(z, r.p, quiet)
	eq(r.sim.G["drops"].size(), 0, "quiet kills drop nothing")
	r.close()
