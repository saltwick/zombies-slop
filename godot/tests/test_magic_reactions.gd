extends TestCase
## Elements that meet, patches that meet, players who help each other, and the map's own water. The table itself is walked through in test_sim_status.gd.

func _kinds(r: MagicRig) -> Array:
	return SimRig.events(r.log, "react").map(func(e: Dictionary) -> String: return e["kind"])

func _last(r: MagicRig) -> Dictionary:
	return SimRig.events(r.log, "react")[-1]

## [what lies there, spell that meets it, reaction, what is there afterwards]. Always by two players: both must be named and paid.
const PAIRS: Array = [
	["ice", "fireball", "steam_bath", "water"],
	["water", "chain_lightning", "live_water", "live_water"],
	["water", "frost_shot", "big_freeze", "ice"],
	["live_water", "frost_shot", "freeze_live", "ice"],
	["fire", "thunderclap", "fanned_flames", "fire"],
	["fire", "thunder", "fanned_flames", "fire"],
	["water", "thunder", "splash", "water"],
	["fire", "boxing_glove", "fanned_flames", "fire"],
	["fire", "smite", "fire_on_holy", "holy_fire"],
	["holy", "fireball", "holy_fire", "holy_fire"],
	["hole", "fireball", "hole_geyser", "hole"],
	["gas", "fireball", "gas_bang", ""],
	["fire", "frost_shot", "ice_on_fire", "water"],
	["bubble", "fireball", "flaming_dome", "flame_dome"],
	["bubble", "chain_lightning", "tesla_dome", "tesla_dome"],
]

func test_spells_meet_patches() -> void:
	for row: Array in PAIRS:
		var r := MagicRig.new(2)
		var b: SimPlayer = r.sim.players[2]
		for school: String in Data.t("schools"):
			r.learn(r.p, school)
		var spot: Vector3 = r.at(7, 0)
		b.pos = r.at(-20, 0)
		r.sim.surfaces.call("add", row[0], spot, {"by": b, "r": 2.5, "ttl": 9.0, "exit": r.at(12, 8)})
		var z: Zom = r.tank(spot + Vector3(0, 0, 2.9 if row[0] == "bubble" else 0.0) if row[0] != "hole" else r.at(7, 0), "brute")
		var before: Array = [r.p.points, b.points]
		if row[1] == "smite":
			r.on_spot(r.p, "smite", spot)
		else:
			r.at_zom(r.p, row[1], z)
		r.run(0.7)
		var name: String = "%s on %s" % [row[1], row[0]]
		var got: Array = SimRig.events(r.log, "react").filter(func(e: Dictionary) -> bool: return e["kind"] == row[2])
		eq(got.size(), 1, "%s: %s once, got %s" % [name, row[2], _kinds(r)])
		if got.size() > 0:
			eq(got[0]["by"], 1, name + ": who finished it")
			eq(got[0]["with"], [2], name + ": who laid it")
			var bonus: int = int(Data.row("reactions", row[2])["bonus"])
			ok(r.p.points - before[0] >= bonus and b.points - before[1] >= bonus, name + ": both are paid")
		if row[3] != "":
			ok(r.surf(spot, row[3]) != null, "%s leaves %s" % [name, row[3]])
		else:
			ok(r.surf(spot, row[0]) == null, name + ": gone")
		for q: SimPlayer in [r.p, b]:
			eq(q.hp, q.max_hp, name + ": friends are not hurt")
		r.done()

func test_the_owners_example() -> void:
	# a friend's ice, my fire, a third one's lightning: melted, then charged
	var r := MagicRig.new(3)
	r.learn(r.p, "fire")
	r.learn(r.sim.players[2], "ice")
	r.learn(r.sim.players[3], "lightning")
	for i: int in [2, 3]:
		r.sim.players[i].pos = r.at(0, i)
	var z: Zom = r.tank(r.at(9, 0))
	r.at_zom(r.sim.players[2], "frost_shot", z)
	r.run(0.5)
	r.at_zom(r.p, "fireball", z)
	r.run(0.5)
	ok(r.st(z, "wet"), "wet")
	r.run(0.4)
	var hp: float = z.hp
	r.at_zom(r.sim.players[3], "chain_lightning", z)
	r.run(1.2)
	eq(_kinds(r).slice(0, 3), ["steam_bath", "overcharge", "live_water"] if _kinds(r)[1] == "overcharge" else ["steam_bath", "live_water", "overcharge"], "one after the other")
	ok((hp - z.hp) / r.rh > 0.36 * 1.5 + 0.3, "wet and in the water: a lot more")
	r.done()

func test_wall_and_clap() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "lightning")
	r.sim.surfaces.call("add", "fire", r.at(4, 0), {"by": r.sim.players[2], "r": 0.8, "len": 8.0})
	var z: Zom = r.tank(r.at(6.8, 1))
	r.cast(r.p, "thunderclap", r.at(5, 0))
	eq(_kinds(r).size(), 0, "not read yet")
	r.run(0.3)
	eq(_kinds(r), ["fanned_flames"], "one reaction")
	var fires: int = 0
	for s: SurfacePatch in (r.sim.surfaces.get("patches") as Dictionary).values():
		fires += 1 if s.kind == "fire" else 0
	ok(fires >= 5, "the fire is carried around: %d" % fires)
	ok(r.lost(z) > 0.15, "and burns more of them")
	r.done()

func test_statuses_of_two() -> void:
	var r := MagicRig.new(2)
	r.learn(r.p, "fire")
	var b: SimPlayer = r.sim.players[2]
	r.learn(b, "ice")
	var z: Zom = r.tank(r.at(8, 0))
	var pal: Zom = r.tank(r.at(10.6, 0))
	r.sim.status.call("add", z, "frozen", 4.0, 1.0, b)
	r.at_zom(r.p, "fireball", z)
	r.run(0.5)
	ok(z.gone and _kinds(r).has("shatter"), "Hot And Cold: %s" % [_kinds(r)])
	eq(_last(r)["with"], [2], "with the one who froze it")
	ok(r.lost(pal) > 0.3, "shards")
	var y: Zom = r.tank(r.at(8, 9))
	r.sim.status.call("add", y, "flattened", 4.0, 1.0, b)
	r.learn(r.p, "toon")
	y.speed = 1.0
	var other: Zom = r.tank(r.at(12, 13))
	r.at_zom(r.p, "boxing_glove", y)
	r.run(0.6)
	ok(_kinds(r).has("paper_planes"), "Paper Planes")
	ok(r.lost(other) > 0.4, "hits others")
	r.done()

func test_bonus_has_a_limit() -> void:
	var r := MagicRig.new()
	var before: int = r.p.points
	for i: int in 20:
		r.sim.surfaces.call("add", "water", r.at(8, 0), {"by": r.p, "r": 2.0})
		r.sim.surfaces.call("touch", r.at(8, 0), 1.0, "shock", r.p)
		for id: int in (r.sim.surfaces.get("patches") as Dictionary).keys():
			r.sim.surfaces.call("end", id)
	eq(r.p.points - before, 300, "300 a round")
	r.done()

func test_nobody_floods_the_map() -> void:
	var r := MagicRig.new(8)
	for i: int in 60:
		for q: SimPlayer in r.sim.players.values():
			var at: Vector3 = r.at(-35 + (i % 24) * 2.9, -30 + q.id * 6.5)
			for kind: String in ["ice", "fire", "water"]:
				r.sim.surfaces.call("add", kind, at + Vector3(0, 0, ["ice", "fire", "water"].find(kind) * 2.2), {"by": q, "r": 0.9, "ttl": 60.0})
	var all: Dictionary = r.sim.surfaces.get("patches")
	ok(all.size() <= int(Data.row("abilities", "patches")["most"]), "%d patches" % all.size())
	var share: Dictionary = {}
	for s: SurfacePatch in all.values():
		share[s.by.id] = int(share.get(s.by.id, 0)) + 1
	ok(share.size() == 8 and share.values().min() >= 6, "everybody keeps their part: %s" % [share.values()])
	r.done()

# ---- the map's own water and patches ----
## A pool of 12 x 12 m, 1 m of water in a hall without a hole for it: the floor is the bottom.
static func pool_map() -> Dictionary:
	var m: Dictionary = SimRig.flat_map()
	m["waters"] = [{"id": "pool", "x0": 24, "z0": 17, "x1": 29, "z1": 22, "deep": 1.0}]
	m["surfaces"] = [{"kind": "ice", "cx": 10, "cz": 10, "r": 3}, {"kind": "gas", "cx": 14, "cz": 10, "r": 2, "ttl": 5}]
	return m

func _pool(players: int = 2) -> MagicRig:
	var r := MagicRig.new(players)
	r.sim.grid = MapGrid.compile(pool_map())
	r.sim.nav.setup(r.sim.grid)
	r.sim.surfaces.call("reset", "play")
	r.sim.surfaces.call("on_start")
	for q: SimPlayer in r.sim.players.values():
		r.learn(q, "ice")
		r.learn(q, "fire")
		r.learn(q, "lightning")
	r.p.pos = Vector3(44, 0, 40)
	return r

const POOL := Vector3(54, 0, 40)

func test_start_patches() -> void:
	var r: MagicRig = _pool()
	var ice := Vector3(21, 0, 21)
	ok(r.surf(ice, "ice") != null and r.surf(Vector3(29, 0, 21), "gas") != null, "there from the start")
	r.run(6.0)
	ok(r.surf(ice, "ice") != null and r.surf(Vector3(29, 0, 21), "gas") == null, "for ever, unless it has a time")
	for i: int in 40:
		r.sim.surfaces.call("add", "ice", Vector3(5 + (i % 10) * 3, 0, 50 + (i / 10) * 3), {"by": r.p, "r": 0.9})
	ok(r.surf(ice, "ice") != null, "does not count for anybody's share")
	r.sim.surfaces.call("touch", ice, 1.0, "fire", r.p)
	ok(r.surf(ice, "water") != null, "melts")
	r.run(12.5)
	var again: SurfacePatch = r.surf(ice, "ice")
	ok(again != null and again.by == null and not is_finite(again.end), "and comes back")
	var row: Dictionary = (r.sim.surfaces.call("join_events", r.p) as Array).filter(func(e: Dictionary) -> bool: return e["id"] == again.id)[0]
	eq(row["ttl"], -1.0, "clients hear: for ever")
	r.done()

func test_pool_is_wet() -> void:
	var r: MagicRig = _pool()
	var z: Zom = r.tank(POOL)
	var dry: Zom = r.tank(Vector3(44, 0, 36))
	r.run(0.6)
	ok(r.st(z, "wet") and not r.st(dry, "wet"), "feet in the water")
	ok(r.surf(POOL, "water") != null and r.surf(POOL + Vector3.UP * 1.2, "water") == null, "only below the surface")
	eq((r.sim.surfaces.get("patches") as Dictionary).size(), 2, "and no patch for it")
	r.done()

func test_pool_lightning() -> void:
	var r: MagicRig = _pool()
	var z: Zom = r.tank(POOL)
	var far: Zom = r.tank(POOL + Vector3(5, 0, 5))
	r.p.pos = POOL + Vector3(-3, 0, 3)
	r.at_zom(r.p, "chain_lightning", z)
	r.run(0.1)
	var s: SurfacePatch = r.surf(POOL, "live_water")
	ok(s != null and is_equal_approx(s.pos.y, 1.0) and s.r <= 1.01, "at the height of the water, no bigger than the touch")
	eq(r.surf(far.pos, "live_water"), null, "not the whole pool")
	var hp: float = z.hp
	var mine: float = r.p.hp
	r.p.pos = POOL + Vector3(0.5, 0, 0)
	r.run(2.0)
	ok(hp - z.hp > 0.3 * r.rh, "hurts who stands in it")
	eq(r.p.hp, mine, "not friends")
	r.run(3.5)
	eq(r.surf(POOL, "live_water"), null, "normal time, not for ever")
	# at the edge it is cut off
	r.sim.surfaces.call("touch", Vector3(47.5, 0.5, 40), 1.5, "shock", r.p)
	ok(r.surf(Vector3(48.3, 0, 40), "live_water") != null and r.surf(Vector3(47.7, 0, 40), "live_water") == null, "only in the water")
	r.done()

func test_thunder_over_the_pool() -> void:
	var r: MagicRig = _pool()
	r.p.pos = Vector3(56, 0, 40) # it ends at 60
	var z: Zom = r.tank(Vector3(58, 0, 40.5))
	r.cast(r.p, "thunder", Vector3(64, 1.5, 40))
	r.run(0.1)
	eq(_kinds(r), ["splash"], "one splash")
	ok(r.surf(Vector3(61.2, 0, 40), "water") != null or r.surf(Vector3(62.4, 0, 40), "water") != null, "puddles over the edge")
	ok(r.st(z, "wet"), "wet")
	ok(r.surf(POOL, "water") != null, "the pool is still full")
	r.done()

func test_pool_ice_and_fire() -> void:
	var r: MagicRig = _pool()
	var a: SimPlayer = r.p
	var b: SimPlayer = r.sim.players[2]
	b.pos = Vector3(46, 0, 44)
	var z: Zom = r.tank(POOL)
	# A's lightning in the pool while B freezes it
	r.at_zom(a, "chain_lightning", z)
	r.run(0.65)
	var hp: float = z.hp
	r.at_zom(b, "frost_shot", z)
	r.run(0.5)
	ok(SimRig.events(r.log, "react").any(func(e: Dictionary) -> bool: return e["kind"] == "freeze_live" and e["by"] == 2 and e["with"] == [1]), "both had a part in it")
	ok(r.surf(POOL, "ice") != null and r.surf(POOL, "live_water") == null, "the ice wins")
	ok(hp - z.hp < 0.8 * r.rh, "and the shocks are over")
	r.rest(a)
	r.run(1.0)
	r.at_zom(a, "chain_lightning", z)
	r.run(0.2)
	eq(r.surf(POOL, "live_water"), null, "ice does not conduct")
	ok(r.surf(POOL, "water") == null, "nor is it wet on it")
	r.rest(b)
	r.at_zom(b, "fireball", z)
	r.run(0.5)
	ok(r.surf(POOL, "ice") == null and r.surf(POOL, "steam") != null and r.surf(POOL, "water") != null, "fire melts it again")
	r.rest(b)
	r.on_spot(b, "firewall", POOL + Vector3(-7, 0, 3))
	for i: int in 24:
		r.sim.message(b, {"t": "cast", "spell": "firewall", "a": "hold", "o": r.eye(b), "d": Vector3.RIGHT, "at": POOL + Vector3(4, 0, 3)})
		r.run(0.05)
	for s: SurfacePatch in (r.sim.surfaces.get("patches") as Dictionary).values():
		ok(s.kind != "fire" or s.pos.x + s.len * 0.5 < 48.6, "no fire on the water, at %s" % s.pos)
	ok(r.surf(POOL + Vector3(-7, 0, 3), "fire") != null, "but in front of it")
	r.done()

## At the bottom of a pool nobody would see it.
func test_a_hole_in_the_pool_opens_at_the_surface() -> void:
	var r: MagicRig = _pool()
	var level: float = r.sim.grid.water_at(POOL)
	var s: SurfacePatch = r.sim.surfaces.call("add", "hole", POOL, {"by": r.p})
	near(s.pos.y, level, 0.01, "at the height of the water")
	ok(s.pool >= 0 and s.holds(POOL) and s.holds(Vector3(POOL.x, level - 0.3, POOL.z)), "takes swimmers and whoever walks on the bottom")
	var dry: SurfacePatch = r.sim.surfaces.call("add", "hole", Vector3(30, 0, 40), {"by": r.p})
	near(dry.pos.y, 0.0, 0.01, "on the floor elsewhere")
	r.done()
