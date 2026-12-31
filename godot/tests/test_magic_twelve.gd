extends TestCase
## The spells of docs/MAGIC.md that are new or changed, and what their glow-ups add. Ward and Ice Wall have files of their own.

func _spell(r: MagicRig, a: String) -> Array:
	return SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e["a"] == a)

func _bed(school: String, spell: String = "", tricks: Array = [], n: int = 1, map: Dictionary = {}) -> MagicRig:
	var r := MagicRig.new(n, map)
	r.learn(r.p, school)
	for t: String in tricks:
		r.trick(r.p, spell, t)
	return r

# ---- fireball ----
func test_fireball_grows_in_the_hand() -> void:
	var r: MagicRig = _bed("fire", "fireball", ["charge"])
	var z: Zom = r.tank(r.at(10, 0))
	r.cast(r.p, "fireball", z.chest())
	near(SimRig.events(r.read(), "cast")[0]["charge"], 1.2, 0.01, "the view knows it is held")
	r.hold(r.p, "fireball", 0.6, z.chest())
	eq(r.lost(z), 0.0, "still in the hand")
	ok(not r.magic().ledger(r.p).ready.has("fireball"), "charging has no cooldown yet")
	r.let_go(r.p, "fireball", z.chest())
	r.run(1.0)
	near(r.magic().ledger(r.p).ready.fireball - r.sim.now, 7.05, 0.06, "cooling after release")
	var t: Dictionary = _spell(r, "throw")[0]
	near(t["share"], 0.5, 0.06, "half full")
	near(t["r"], 3.2 * (1.0 + t["share"]), 0.02, "wider")
	near(r.lost(z), 0.45 * (1.0 + t["share"]) + 0.03, 0.03, "harder")
	ok(not t["nuke"], "no nuke in it")
	r.rest(r.p)
	r.cast(r.p, "fireball", z.chest())
	r.let_go(r.p, "fireball", z.chest())
	r.run(1.0)
	near(_spell(r, "throw")[1]["share"], 0.0, 0.05, "a tap is the old one")
	r.done()

func test_fireball_costs_what_is_in_it() -> void:
	var r: MagicRig = _bed("fire", "fireball", ["charge"])
	r.cast(r.p, "fireball", r.at(10, 0))
	r.hold(r.p, "fireball", 1.3, r.at(10, 0))
	near(r.magic().ledger(r.p).mana, 100.0 - 45.0 - 20.0 + 7.7 * 1.3, 0.8, "twenty more for a full one")
	r.hold(r.p, "fireball", 3.0, r.at(10, 0))
	eq(_spell(r, "throw").size(), 1, "nobody can carry it for ever")
	r.done()

func test_fireball_nuke() -> void:
	var r: MagicRig = _bed("fire", "fireball", ["charge", "nuke"])
	var z: Zom = r.tank(r.at(16, 0))
	var far: Zom = r.tank(r.at(16, 8))
	r.cast(r.p, "fireball", z.chest())
	r.hold(r.p, "fireball", 2.6, z.chest())
	r.let_go(r.p, "fireball", z.chest())
	r.run(1.2)
	ok(_spell(r, "throw")[0]["nuke"] and _spell(r, "land")[0]["nuke"], "told")
	near(r.lost(z), 0.45 * 3.6 + 0.06, 0.05, "the old Fire Blast")
	ok(r.lost(far) > 0.5, "eight metres away: %.2f" % r.lost(far))
	near(SimRig.events(r.log, "cd")[0]["secs"], 22.0, 0.1, "not every second")
	r.done()

func test_fire_leaps() -> void:
	var r: MagicRig = _bed("fire", "firewall", ["leap"])
	var z: Zom = r.tank(r.at(6, 3))
	r.cast(r.p, "firewall", r.at(5, 0))
	r.hold(r.p, "firewall", 0.6, r.at(9, 0))
	r.let_go(r.p, "firewall", r.at(9, 0))
	r.run(3.0)
	var list: Array = _spell(r, "leap")
	ok(not list.is_empty() and list[0].get("z", 0) == z.id, "the fire jumps to somebody near it")
	ok(r.st(z, "burning"), "who burns")
	r.run(12.0)
	ok(_spell(r, "leap").size() <= 8, "and it ends")
	r.done()

# ---- ice patch ----
func test_ice_patch_is_a_strip() -> void:
	var r: MagicRig = _bed("ice")
	var near_: Zom = r.tank(r.at(3, 1.2))
	var far: Zom = r.tank(r.at(11, -1.2))
	var beside: Zom = r.tank(r.at(6, 3.5))
	var behind: Zom = r.tank(r.at(-2.5, 0))
	r.cast(r.p, "frost_shot", r.at(10, 0))
	r.run(0.6)
	for z: Zom in [near_, far]:
		ok(r.st(z, "chilled") and z.slow < 0.6, "slow at %.0f m" % (z.pos.x - r.p.pos.x))
		near(r.lost(z), 0.12, 0.01, "a little damage")
	ok(not r.st(beside, "chilled") and not r.st(behind, "chilled"), "nobody else")
	var land: Dictionary = _spell(r, "land")[0]
	eq((land["pts"] as Array).size(), 2, "flat floor: one piece")
	near((land["pts"][1] as Vector3).x - r.p.pos.x, 11.8, 0.6, "eleven metres")
	near(land["width"], 3.5, 0.01, "wide")
	ok(r.surf(r.at(6, 1.5), "ice") != null and r.surf(r.at(6, 2.2), "ice") == null, "the ground is ice where the breath went")
	var row: Dictionary = SimRig.events(r.log, "surf")[0]
	eq([row["strip"]["i"], row["strip"]["n"]], [0, 1], "one line of one")
	r.done()

func test_ice_patch_goes_up_the_stairs() -> void:
	var m: Dictionary = SimRig.flat_map()
	m["rooms"]["up"] = {"name": "Up", "h": 2, "ceil": 8, "sky": true, "rects": [[28, 1, 38, 38]]}
	m["rooms"]["hall"]["rects"] = [[1, 1, 27, 38]]
	m["ramps"] = [{"x0": 24, "z0": 1, "x1": 27, "z1": 38, "room": "hall", "dir": 1, "lo": 0, "hi": 2}]
	var g: MapGrid = MapGrid.compile(m)
	var r: MagicRig = _bed("ice", "", [], 1, m)
	r.p.pos = Vector3(43, 0, 41)
	r.cast(r.p, "frost_shot", Vector3(53, 1.6, 41))
	r.run(0.6)
	var pts: Array = _spell(r, "land")[0]["pts"]
	ok(pts.size() >= 3 and (pts[-1] as Vector3).y > 0.8, "bends with the floor: %s" % [pts])
	ok(r.surf(Vector3(50, g.floor_at(Vector3(50, 1, 41)), 41), "ice") != null, "ice on the slope")
	r.done()

func test_ice_patch_glow_ups() -> void:
	var r: MagicRig = _bed("ice", "frost_shot", ["solid", "shatter"])
	var z: Zom = r.dummy(r.at(5, 0), 5000.0)
	var pal: Zom = r.tank(r.at(5, 2.4))
	r.cast(r.p, "frost_shot", r.at(10, 0))
	r.run(0.6)
	ok(r.st(z, "iced") and z.held, "frozen solid")
	var before: float = z.hp
	r.sim.hit(Hit.make(z, r.p, 1000.0, ["gun"], "gun"))
	near(before - z.hp, 1500.0, 1.0, "takes half again as much, and does not break")
	z.hp = 1.0
	r.sim.hit(Hit.make(z, r.p, 1000.0, ["gun"], "gun"))
	r.run(0.2)
	ok(z.gone and r.lost(pal) > 0.4, "it shatters and takes the neighbour along: %.2f" % r.lost(pal))
	eq(_spell(r, "shards").size(), 1, "told")
	r.done()

func test_ice_slide() -> void:
	var r: MagicRig = _bed("ice", "frost_shot", ["slide", "rink"], 2)
	var ride: SimModule = r.sim.module("ice_ride")
	r.cast(r.p, "frost_shot", r.at(10, 0))
	r.let_go(r.p, "frost_shot")
	r.run(1.0)
	ok(not ride.call("riding", r.p), "a tap is only the patch")
	r.rest(r.p)
	r.cast(r.p, "frost_shot", r.at(10, 0))
	r.hold(r.p, "frost_shot", 0.4)
	ok(not ride.call("riding", r.p), "not yet")
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(2.0, 0)
	q.flags = int(E.F["SPRINT"])
	for i: int in 12:
		r.hold(r.p, "frost_shot", 0.1)
		r.p.pos += Vector3(1.0, 0, 0)
	ok(ride.call("riding", r.p), "keep holding: riding")
	ok(not r.magic().ledger(r.p).ready.has("frost_shot"), "ride still running")
	var start: Dictionary = SimRig.events(r.log, "ice").filter(func(e: Dictionary) -> bool: return e["a"] == "start")[0]
	near(start["stay"], 6.0, 0.01, "this ribbon stays")
	eq((ride.get("guests") as Dictionary).keys(), [2], "a friend who runs onto it comes along")
	r.sim.message(q, {"t": "ice", "off": true})
	eq((ride.get("guests") as Dictionary).size(), 0, "until they jump off")
	ok(r.magic().ledger(r.p).mana < 84.0, "it costs while it lasts: %.0f" % r.magic().ledger(r.p).mana)
	r.let_go(r.p, "frost_shot")
	r.run(0.1)
	ok(not ride.call("riding", r.p), "let go: over")
	near(r.magic().ledger(r.p).ready.frost_shot - r.sim.now, 7.95, 0.06, "wait starts after riding")
	var z: Zom = r.tank(r.p.pos - Vector3(5, 0, 0))
	r.run(0.3)
	ok(r.st(z, "iced"), "who steps on the ribbon is ice")
	r.done()

# ---- lightning ----
func test_ball_lightning() -> void:
	var r: MagicRig = _bed("lightning", "chain_lightning", ["ball"])
	var list: Array[Zom] = []
	for i: int in 4:
		list.append(r.tank(r.at(8 + 3 * i, 2 * (i % 2))))
	r.at_zom(r.p, "chain_lightning", list[0])
	var first: float = r.lost(list[1])
	r.run(6.0)
	ok(_spell(r, "hop").size() >= 3, "it hops: %d" % _spell(r, "hop").size())
	ok(r.lost(list[1]) + r.lost(list[2]) > first * 2.0 + 0.5, "and zaps")
	r.rest(r.p)
	r.at_zom(r.p, "chain_lightning", list[0])
	eq(_spell(r, "ball").size(), 1, "one ball at a time")
	r.run(2.5)
	eq(_spell(r, "end").size(), 1, "gone after eight seconds")
	r.done()

func test_rush() -> void:
	var r: MagicRig = _bed("lightning", "rush", ["bump", "frenzy"], 3)
	var q: SimPlayer = r.sim.players[2]
	var away: SimPlayer = r.sim.players[3]
	q.pos = r.at(5, 0)
	away.pos = r.at(20, 0)
	r.cast(r.p, "rush", r.at(5, 0))
	r.run(0.1)
	eq(_spell(r, "land")[0]["pids"], [1, 2], "everybody near, and me")
	near(q.stats.value("move_speed", 1.0), 1.3, 0.001, "faster")
	near(q.stats.value("fire_rate", 1.0), 1.25, 0.001, "shoots faster")
	near(q.stats.value("reload_time", 1.0), 0.8, 0.001, "loads faster")
	near(away.stats.value("move_speed", 1.0), 1.0, 0.001, "not from over there")
	near(WorldState.player_row(r.sim, q)["rush"]["left"], 6.9, 0.11, "seven seconds")
	var z: Zom = r.tank(q.pos + Vector3(0.8, 0, 0))
	q.vel = Vector3(6, 0, 0)
	r.run(0.1)
	ok(r.st(z, "shocked") and r.lost(z) > 0.15, "whom we run through is shocked")
	for i: int in 5:
		r.sim.hit(Hit.make(r.dummy(r.at(9, i), 1.0), q, 100.0, ["gun"], "gun"))
	r.run(0.05)
	ok(float(WorldState.player_row(r.sim, r.p)["rush"]["left"]) > 8.0, "kills make it last, for all of us")
	r.run(12.0)
	ok(not q.mem.has("rush") and is_equal_approx(q.stats.value("move_speed", 1.0), 1.0), "and then it is over")
	r.done()

# ---- holy ----
func test_beam_glow_ups() -> void:
	var r: MagicRig = _bed("holy", "smite", ["mark", "walk"])
	var z: Zom = r.tank(r.at(12, 0))
	var out: Zom = r.tank(r.at(12 + 5.1, 0))
	r.on_spot(r.p, "smite", z.pos)
	r.run(0.65)
	near(r.lost(z), 0.6, 0.01, "one pillar")
	ok(r.st(z, "marked"), "marked")
	var before: float = z.hp
	r.sim.hit(Hit.make(z, r.p, 1000.0, ["gun"], "gun"))
	near(before - z.hp, 1300.0, 1.0, "thirty percent more from everybody")
	r.run(1.6)
	ok(r.lost(out) > 0.3, "more pillars walk out: %.2f" % r.lost(out))
	var steps: Array = _spell(r, "land").map(func(e: Dictionary) -> int: return e["step"])
	eq([steps[0], steps.max()], [0, 3], "three steps")
	r.done()

func test_halo_saves() -> void:
	var r: MagicRig = _bed("holy", "halo", ["save"], 2)
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.at(5, 0)
	r.on_spot(r.p, "halo", q.pos)
	r.run(0.3)
	r.sim.damage_player(q, 9999.0, r.at(6, 0), ["zombie"])
	ok(q.alive(), "nobody goes down in it")
	near(q.hp, q.max_hp * 0.4, 1.0, "but it was close")
	eq(SimRig.events(r.read(), "angel")[0]["a"], "save", "told")
	r.run(1.6)
	r.sim.damage_player(q, 9999.0, r.at(6, 0), ["zombie"])
	ok(q.down, "once each")
	r.done()

# ---- toon ----
func test_toon_trouble_odds() -> void:
	var r: MagicRig = _bed("toon")
	var n: Dictionary = {}
	var row: int = 0
	var last: String = ""
	var c: SpellCast = r.magic()._make(r.p, "toon_trouble")
	for i: int in 6000:
		var what: String = SpellsLuck.roll(r.magic(), c)
		n[what] = int(n.get(what, 0)) + 1
		row += int(what == "fizzle" and last == "fizzle")
		last = what
	eq(row, 0, "never two fizzles in a row")
	near(n["fizzle"] / 6000.0, 0.25, 0.02, "and still one in four")
	near(n["anvil"] / 6000.0, 0.40, 0.025, "anvil")
	near(n["mallet"] / 6000.0, 0.35, 0.025, "mallet")
	r.trick(r.p, "toon_trouble", "luck")
	c = r.magic()._make(r.p, "toon_trouble")
	n = {}
	for i: int in 4000:
		var what: String = SpellsLuck.roll(r.magic(), c)
		n[what] = int(n.get(what, 0)) + 1
	near(n["fizzle"] / 4000.0, 0.10, 0.015, "luckier")
	r.done()

func _trouble(r: MagicRig, what: String, to: Vector3) -> void:
	r.rest(r.p)
	r.p.mem["luck_next"] = what
	r.log = []
	r.on_spot(r.p, "toon_trouble", to)

func test_toon_trouble() -> void:
	var r: MagicRig = _bed("toon", "toon_trouble", ["luck"])
	var a: Zom = r.tank(r.at(12, 0))
	_trouble(r, "anvil", a.pos)
	var kinds: Array = []
	for m: Dictionary in r.read():
		if m["t"] == "e" and m["k"] in ["cast", "spell"]:
			kinds.append(m["k"] + str(m["a"]))
	eq(kinds, ["caststart", "spellroll"], "the roll comes at once, after the cast")
	r.run(0.65)
	eq(r.lost(a), 0.0, "still falling")
	r.run(0.1)
	near(r.lost(a), 1.4, 0.1, "CLANG")
	ok(r.st(a, "flattened"), "flat")
	var b: Zom = r.tank(r.at(4, 1.5))
	var past: Zom = r.tank(r.at(7, 0))
	var side: Zom = r.tank(r.at(3, 3.5))
	_trouble(r, "mallet", r.at(12, 0))
	r.run(0.4)
	near(r.lost(b), 1.6, 0.01, "BONK")
	ok(r.lost(past) == 0.0 and r.lost(side) == 0.0, "five by four metres in front of me")
	eq(_spell(r, "land")[0]["n"], 1, "counted")
	_trouble(r, "fizzle", r.at(4, 0))
	r.run(1.2)
	near(r.lost(b), 1.6, 0.01, "nothing")
	near(_spell(r, "end")[0]["back"], 45.0, 0.1, "and the mana is back, with the glow-up")
	eq(SimRig.events(r.log, "boon")[0]["n"], 45.0, "the client hears of it")
	r.done()

func test_piano() -> void:
	var r: MagicRig = _bed("toon", "toon_trouble", ["piano"])
	var a: Zom = r.tank(r.at(12, 0))
	var b: Zom = r.tank(r.at(12, 7))
	r.run(0.1)
	var ring: Array[Zom] = []
	for i: int in 12:
		ring.append(r.tank(r.at(12, 0) + Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * 11.0))
	_trouble(r, "anvil", a.pos)
	r.run(0.8)
	eq(_spell(r, "land")[0]["what"], "piano", "not an anvil any more")
	ok(r.lost(a) >= 1.8 and r.lost(a) < 7.0, "huge: %.2f" % r.lost(a))
	ok(r.st(b, "dancing") and b.held, "who is near dances")
	eq((_spell(r, "keys")[0]["keys"] as Array).size(), 9, "nine keys")
	r.run(2.0)
	ok(ring.filter(func(z: Zom) -> bool: return r.lost(z) > 0.4).size() >= 3, "the keys fly through the room")
	r.run(1.5)
	ok(not r.st(b, "dancing"), "the music stops")
	r.done()

func test_vortex() -> void:
	var r: MagicRig = _bed("toon", "pocket_hole", ["vortex"])
	var a: Zom = r.dummy(r.at(12, 6))
	var far: Zom = r.dummy(r.at(12, 12))
	r.on_spot(r.p, "pocket_hole", r.at(12, 0))
	r.run(0.4)
	ok(a.pos.z < r.p.pos.z + 5.5 and r.st(a, "pulled"), "dragged along the floor")
	r.run(1.8)
	ok(a.gone or not r.sim.zombies.has(a.id), "and gone")
	near(far.pos.z, r.p.pos.z + 12.0, 0.01, "seven metres, no more")
	r.done()

# ---- shield ----
func test_bubble_over_a_friend() -> void:
	var r: MagicRig = _bed("shield", "bubble", ["spiky"])
	r.on_spot(r.p, "bubble", r.at(7, 0))
	r.run(0.1)
	var s: SurfacePatch = r.sim.surfaces.call("dome_at", r.at(7, 0))
	ok(s != null and r.sim.surfaces.call("dome_at", r.p.pos) == null, "out there")
	var z: Zom = r.tank(r.at(10.6, 0))
	SurfaceWork.blow(r.sim.surfaces, s, z, 20.0, z.pos)
	near(r.lost(z), 0.5, 0.01, "the shell gives it back")
	r.run(8.0)
	r.rest(r.p)
	r.cast(r.p, "bubble", r.at(30, 0))
	ok(r.sim.surfaces.call("dome_at", r.p.pos) != null, "without a spot: where I stand")
	r.done()
