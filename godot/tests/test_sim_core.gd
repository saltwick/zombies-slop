extends TestCase
## Damage order, points, health, coming and going.

func test_damage_order() -> void:
	var r := SimRig.new()
	r.p.weapons[0] = Guns.fresh("pistol", 2) # rare: x2, native common
	r.p.weapons[0]["pap"] = true             # x2.5
	r.sim.refresh_stats(r.p)
	r.grant(r.p, [{"stat": "damage", "tag": "bullet", "mul": 2.0}, {"stat": "damage", "tag": "melee", "mul": 50.0}, {"stat": "damage", "add": 5.0}, {"stat": "head_mult", "mul": 1.5}])
	var z: Zom = r.dummy(r.at(5, 0), 100000.0)
	r.sim.status.call("add", z, "marked", 5.0) # x1.15
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[z.id, true]]})
	near(100000.0 - z.hp, (35.0 * 2.0 * 2.5 + 5.0) * 2.0 * (3.0 * 1.5) * 1.15, 0.6, "tier, machine, add, tag, head, status")
	r.done()

func test_insta_and_big() -> void:
	var r := SimRig.new()
	r.sim.start_fx("insta", 10.0)
	var z: Zom = r.dummy(r.at(5, 0), 5000.0)
	var b: Zom = r.dummy(r.at(0, 8), 5000.0, "llama")
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[z.id, false]]})
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[b.id, false]]})
	ok(z.gone, "insta kills a walker")
	near(5000.0 - b.hp, 70.0, 0.1, "a big one takes double")
	r.done()

func test_shotgun_like_js() -> void:
	var r := SimRig.new()
	r.sim.give_weapon(r.p, "shotgun")
	var z: Zom = r.dummy(r.at(3, 0), 5000.0)
	r.sim.message(r.p, {"t": "hit", "w": "shotgun", "h": [[z.id, 1], [z.id, 0], [z.id, 0], [z.id, 0]]})
	near(5000.0 - z.hp, 62.0 * (1.5 + 3.0), 0.1, "one head pellet, three in the body")
	r.done()

func test_validation() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(5, 0), 5000.0)
	for m: Dictionary in [{"t": "hit", "w": "raygun", "h": [[z.id, 0]]}, {"t": "hit", "w": "pistol", "h": "x"}, {"t": "hit", "w": 4, "h": [[z.id]]}, {"t": "hit"}, {"t": "boom", "w": "grenade"},
			{"t": "boom", "w": "goose", "pos": z.pos}, {"t": "melee", "ids": "no"}, {"t": "i", "pos": Vector3(NAN, 0, 0), "yaw": 0.0, "pitch": 0.0}, {"t": 5}, {}, {"t": "cur", "i": "a"}, {"t": "revive", "id": "x"}, {"t": "use", "id": 3}, {"t": "swap", "i": "q"}, {"t": "kick", "id": []}, {"t": "chat", "m": 7}]:
		r.sim.message(r.p, m)
	near(z.hp, 5000.0, 0.01, "nothing got through")
	ok(r.p.pos.is_finite(), "position still fine")
	for i: int in 100:
		r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[z.id, 0]]})
	near(5000.0 - z.hp, 35.0 * 8.0, 0.1, "rate limit: burst of 8")
	r.done()

func test_points_merge() -> void:
	var r := SimRig.new()
	r.sim.give_weapon(r.p, "shotgun")
	var before: int = r.p.points
	for i: int in 3:
		var z: Zom = r.dummy(r.at(3, i * 1.5), 5000.0)
		r.sim.message(r.p, {"t": "hit", "w": "shotgun", "h": [[z.id, 0]]})
	var ev: Array = SimRig.events(r.run(0.05), "pts")
	eq(ev.size(), 1, "one event")
	eq(ev[0]["n"], 30, "sum")
	eq(r.p.points, before + 30, "points")
	r.sim.start_fx("double", 5.0)
	r.sim.points(r.p, 10, "x")
	r.sim.points(r.p, 10, "x", true)
	eq(r.p.points, before + 60, "double, flat is not doubled")
	r.done()

func test_melee_kill() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(r.at(1.8, 0), 170.0)
	var far: Zom = r.dummy(r.at(7, 0), 170.0)
	var tough: Zom = r.dummy(r.at(0, 1.8), 400.0)
	var before: int = r.p.points
	r.sim.message(r.p, {"t": "melee", "ids": [z.id, far.id, tough.id]})
	ok(z.gone and not far.gone, "near one dead, far one out of reach")
	near(tough.hp, 220.0, 0.1, "180 damage")
	ok(tough.stun_t > r.sim.now and tough.knock_t > 0.0, "pushed and stunned")
	eq(r.p.points, before + 130 + 10, "melee points")
	eq(r.p.kills, 1, "kills")
	r.done()

func test_knife_gloves() -> void:
	var r := SimRig.new()
	r.p.gloves = "hydra"
	r.sim.refresh_stats(r.p)
	r.p.hp = 50.0
	var z: Zom = r.dummy(r.at(1.8, 0), 280.0)
	r.sim.message(r.p, {"t": "melee", "ids": [z.id]})
	ok(z.gone, "180 x 1.6 = 288")
	near(r.p.hp, 75.0, 0.1, "knife kill heals 25")
	r.done()

## (400 x (1 + round x .12)) x (1 - .6 d / 5), d measured to the body
func test_grenade_falloff() -> void:
	var r := FxKit.new()
	r.sim.G["round"] = 4
	var c: Vector3 = r.at(12, 0)
	var list: Array[Zom] = [r.dummy(c, 9999.0), r.dummy(c + Vector3(2, 0, 0), 9999.0), r.dummy(c + Vector3(0, 0, 5.2), 9999.0), r.dummy(c + Vector3(0, 0, 5.6), 9999.0)]
	r.use("grenades", {})
	r.sim.message(r.p, {"t": "nade", "o": r.p.pos, "d": Vector3.FORWARD})
	r.sim.message(r.p, {"t": "boom", "w": "grenade", "pos": c + Vector3.UP * 0.1})
	var full: float = 400.0 * (1.0 + 4 * 0.12)
	near(9999.0 - list[0].hp, full, 0.1, "centre")
	near(9999.0 - list[1].hp, full * (1.0 - 0.6 * 1.55 / 5.0), 0.1, "2 m")
	near(9999.0 - list[2].hp, full * (1.0 - 0.6 * 4.75 / 5.0), 0.1, "5.2 m")
	near(list[3].hp, 9999.0, 0.1, "outside")
	ok(list[1].knock_v.x > 4.0, "thrown outward")
	r.done()

func test_self_damage() -> void:
	var r := FxKit.new()
	r.use("grenades", {})
	r.sim.message(r.p, {"t": "nade", "o": r.p.pos, "d": Vector3.FORWARD})
	r.sim.message(r.p, {"t": "boom", "w": "grenade", "pos": r.p.pos + Vector3.UP})
	near(r.p.max_hp - r.p.hp, 12.0, 0.5, "12 at the centre")
	r.done()

func test_down_and_revive() -> void:
	var r := SimRig.new(2)
	var q: SimPlayer = r.sim.players[2]
	r.sim.damage_player(q, 99.0, r.at(1, 0))
	ok(not q.down, "still up")
	r.sim.damage_player(q, 5.0, r.at(1, 0))
	ok(q.down and q.downs == 1, "down")
	r.sim.message(r.p, {"t": "revive", "id": q.id, "on": true})
	r.run(1.5)
	near(q.rev, 0.5, 0.05, "half way")
	near(q.bleed, 45.0, 0.1, "no bleeding while being helped")
	r.run(1.7)
	ok(q.alive() and q.hp == q.max_hp and r.p.revives == 1, "up again")
	r.sim.damage_player(q, 500.0, r.at(1, 0))
	ok(not q.down, "safe for two seconds")
	r.run(2.1)
	r.sim.damage_player(q, 500.0, r.at(1, 0))
	r.run(46.0)
	ok(q.dead and not q.down, "bled out")
	eq(q.weapons.size(), 1, "guns gone")
	r.sim.module("rounds").call("start_round", 2)
	ok(q.alive(), "back at the next round")
	r.done()

func test_regen() -> void:
	var r := SimRig.new()
	r.sim.damage_player(r.p, 85.0, r.at(1, 0))
	r.run(2.9)
	near(r.p.hp, 40.0, 0.1, "not yet")
	r.run(1.1)
	near(r.p.hp, 80.0, 6.0, "40 per second after 3 s")
	r.done()

## Sam: "can we give solos a bit more hp". Gone again when a friend comes, back when they leave.
func test_alone_a_bit_more_health() -> void:
	var r := SimRig.new()
	near(r.p.hp, 125.0, 0.1, "full from the start")
	var q: SimPlayer = r.sim.module("players").call("join", {"name": "Friend"})
	r.run(0.1)
	near(r.p.max_hp, 100.0, 0.1, "two: the usual health")
	ok(r.p.hp <= 100.0 and q.max_hp == 100.0, "for both")
	r.sim.module("players").call("leave", q)
	r.run(0.1)
	near(r.p.max_hp, 125.0, 0.1, "alone again")
	r.done()

func test_solo_self_revive_and_over() -> void:
	var r := SimRig.new()
	r.p.perks.append("revive")
	r.sim.refresh_stats(r.p)
	if r.p.stats.has("self_revive"):
		r.sim.damage_player(r.p, 500.0, r.at(1, 0))
		r.run(4.2)
		ok(r.p.alive() and r.p.perks.is_empty(), "got up alone, the drink is used up")
		r.run(2.5)
	else:
		fails.append("perks.json: revive has no self_revive stat")
	r.sim.damage_player(r.p, 500.0, r.at(1, 0))
	var out: Array = r.run(0.1)
	eq(r.sim.G["phase"], "over", "nobody left")
	eq(SimRig.events(out, "over").size(), 1, "over event")
	r.sim.message(r.p, {"t": "restart"})
	eq(r.sim.G["phase"], "play", "again")
	eq(r.p.points, 500, "fresh")
	r.done()

func test_reconnect() -> void:
	var r := SimRig.new(2)
	var q: SimPlayer = r.sim.players[2]
	r.sim.give_weapon(q, "ak")
	q.points = 4321
	r.sim.leave(q)
	eq(r.sim.active().size(), 1, "gone")
	var again: SimPlayer = r.join("other", q.token)
	ok(again == q and q.online, "same player")
	eq(q.points, 4321, "points kept")
	eq(q.weapons.size(), 2, "guns kept")
	r.sim.G["round"] = 8
	var late: SimPlayer = r.join("P0", "nonsense")
	eq(late.name, "P0 2", "unique name")
	ok(late.color != r.p.color and late.color != q.color, "own colour")
	eq(late.points, 500 + 7 * 400, "late money")
	eq(late.weapons.size(), 2, "late gun")
	r.done()

func test_full_and_host() -> void:
	var r := SimRig.new(8)
	ok(r.join("ninth") == null, "full")
	r.sim.leave(r.p, true)
	r.run(0.1)
	eq(r.sim.module("players").get("host_id"), 2, "next one leads")
	r.sim.message(r.sim.players[2], {"t": "kick", "id": 3})
	ok(not r.sim.players.has(3), "kicked")
	r.sim.message(r.sim.players[4], {"t": "kick", "id": 5})
	ok(r.sim.players.has(5), "only the host kicks")
	r.done()

func test_weapon_slots() -> void:
	var r := SimRig.new()
	r.sim.give_weapon(r.p, "ak")
	r.sim.give_weapon(r.p, "m60")
	r.sim.give_weapon(r.p, "deagle")
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol", "ak", "deagle"], "full: the new one replaces what I hold, whatever kind it is")
	r.sim.give_weapon(r.p, "awp", 4, 1)
	eq(r.p.weapons[1]["id"], "awp", "put in place 1")
	eq(r.p.weapons[1]["tier"], 4, "tier given")
	ok(not r.p.owned("ak", r.sim.now).is_empty(), "bullets of the old gun still count")
	for id: String in ["deagle", "awp", "pistol"]:
		r.sim.module("players").call("take_weapon", r.p, id)
	eq(r.p.weapons.map(func(w: Dictionary) -> String: return w["id"]), ["pistol"], "never without any gun")
	r.done()

func test_golden_breaks() -> void:
	var r := SimRig.new()
	r.sim.give_weapon(r.p, "golden")
	var n: int = 0
	while r.p.weapon()["id"] == "golden" and n < 2000:
		n += 1
		r.sim.now += 1.0
		r.sim.message(r.p, {"t": "fire", "w": "golden", "o": r.p.pos, "d": [Vector3.FORWARD]})
	ok(n > 10 and n < 400, "broke after %d shots" % n)
	r.done()

func test_hooks() -> void:
	var r := SimRig.new()
	r.grant(r.p, [{"hook": "kill", "tag": "bullet", "do": "explode", "r": 3.0, "dmg": 1000.0}, {"hook": "kill", "do": "points", "n": 7, "every": 2}, {"hook": "hit", "do": "status", "id": "burning", "secs": 3.0, "power": 10.0, "if": "head"}])
	var a: Zom = r.dummy(r.at(5, 0), 10.0)
	var b: Zom = r.dummy(r.at(6, 0), 100.0)
	var c: Zom = r.dummy(r.at(15, 0), 100000.0)
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[a.id, 0]]})
	ok(a.gone and b.gone, "the kill exploded and took the neighbour")
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[c.id, 0]]})
	ok(not r.sim.status.call("has", c, "burning"), "body: no fire")
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[c.id, 1]]})
	ok(r.sim.status.call("has", c, "burning"), "head: fire")
	r.done()

func test_hook_grammar() -> void:
	var r := SimRig.new()
	r.p.weapons[0]["mods"] = ["crowd_pleaser"]
	r.sim.refresh_stats(r.p)
	var a: Zom = r.dummy(r.at(5, 0), 1000.0)
	r.dummy(r.at(6, 0), 1000.0)
	r.dummy(r.at(7, 0), 1000.0)
	r.sim.message(r.p, {"t": "hit", "w": "pistol", "h": [[a.id, 0]]})
	near(1000.0 - a.hp, 35.0 * 1.14, 0.1, "a mod of the gun: two others close by")
	r.grant(r.p, [{"hook": "bump", "if": ["sprinting", "high_hp", "small"], "do": "knock", "r": 1.2, "speed": 7, "stun": 0.5}])
	var c: Zom = r.dummy(r.at(0.8, 0), 1000.0)
	r.run(0.1)
	ok(c.stun_t < r.sim.now, "walking past does nothing")
	r.p.flags = E.F["SPRINT"]
	c.pos = r.at(0.8, 0)
	r.run(0.1)
	ok(c.stun_t > r.sim.now, "sprinting bulldozes")
	r.grant(r.p, [{"hook": "reload", "if": "empty", "do": "knock", "around": "me", "r": 2, "r_per": {"of": "mag", "k": 0.05, "max": 4}, "speed": 9}])
	var d: Zom = r.dummy(r.at(0, 2.7), 1000.0)
	r.sim.message(r.p, {"t": "did", "k": "reload", "n": 10, "empty": true})
	ok(d.knock_t > 0.0, "reload ring, 2 m + .5 for ten bullets")
	r.done()

func test_effect_tables() -> void: # every effect that exists must at least be known to the sim or listed as somebody's job
	var later: Array[String] = ["buff", "summon", "cast"]
	var acts := SimActions.new()
	for table: String in ["perks", "glowups", "gloves", "mods", "signatures"]:
		for id: String in Data.t(table):
			if not Data.t(table)[id] is Dictionary:
				continue
			for e: Variant in Data.t(table)[id].get("effects", []):
				if e is Dictionary and e.has("stat") and not e.has("hook"):
					ok(Data.t("stats").has(e["stat"]), "%s.%s: stat %s is in stats.json" % [table, id, e["stat"]])
				elif e is Dictionary and e.has("do") and not later.has(e["do"]) and not acts.has_method(e["do"]):
					print("      no action yet: %s.%s wants %s" % [table, id, e["do"]])

func test_near() -> void:
	var r := SimRig.new()
	r.sim.rng.seed = 3
	for i: int in 120:
		r.dummy(Vector3(r.sim.rng.randf_range(4, 76), 0, r.sim.rng.randf_range(4, 76)), 100.0)
	for i: int in 40:
		var c := Vector3(r.sim.rng.randf_range(0, 80), r.sim.rng.randf_range(0, 3), r.sim.rng.randf_range(0, 80))
		var rad: float = r.sim.rng.randf_range(0.5, 30.0)
		var want: int = 0
		for z: Zom in r.sim.zombies.values():
			want += 1 if Sim.body_dist(z, c) <= rad else 0
		eq(r.sim.near(c, rad).size(), want, "near %.1f" % rad)
	r.done()

func test_snapshot() -> void:
	var r := SimRig.new()
	var z: Zom = r.dummy(Vector3(12.34, 0, 56.78), 1000.0, "brute")
	z.pos.y = -2.5
	z.hp = 250.0
	z.yaw = -1.0
	z.state = E.ZS.STUN
	z.status_bits = 0x8421
	z.act = 7
	z.seed = 200
	z.scale = 1.25
	var b: PackedByteArray = Snapshot.encode([z])
	eq(b.size(), 18, "18 bytes")
	var o: Array = Snapshot.decode(b)[0]
	eq([o[0], o[1], o[4], o[5], o[6], o[7], o[8]], [z.id, 2, 5, 25, 0x8421, 7, 200], "ids and bytes")
	ok((o[2] as Vector3).distance_to(z.pos) < 0.01, "position")
	near(angle_difference(o[3], -1.0), 0.0, 0.02, "yaw")
	near(o[9], 1.25, 0.01, "scale")
	r.done()
