extends TestCase
## Rules of the browser game around joining, leading, chatting and coming back. Rows of docs/PARITY.md that were only read before.

const Rig := preload("res://tests/ai_rig.gd")
const Flat := preload("res://tests/sim_rig.gd")

func _heard(sim: Sim, kind: String) -> int:
	return sim.take_outbox().filter(func(o: Array) -> bool: return o[2].get("k") == kind).size()

func test_parity_names_and_colours() -> void:
	var sim: Sim = Sim.new().setup({"map": "classic", "seed": 1})
	var names: Array = []
	var colours: Dictionary = {}
	for who: String in ["Ann", "ann", "Ann", "", "x".repeat(40), "Ben", "Cid", "Dot"]:
		var p: SimPlayer = sim.join({"t": "join", "name": who, "color": 3})
		names.append(p.name)
		colours[p.color] = true
	eq(names.slice(0, 5), ["Ann", "ann 2", "Ann 3", "Slopper 4", "x".repeat(16)], "names")
	eq(colours.size(), 8, "eight colours")
	eq(sim.join({"t": "join", "name": "Late", "color": 0}), null, "the ninth stays out")
	sim.dispose()

func test_parity_late_joiner() -> void:
	for row: Array in [[1, 500, ["pistol"]], [4, 1700, ["pistol"]], [5, 2100, ["pistol", "smg"]], [10, 4100, ["pistol", "ak"]], [30, 9000, ["pistol", "ak"]]]:
		var r := Rig.new("classic", 1)
		r.sim.G["round"] = row[0]
		var p: SimPlayer = r.sim.join({"t": "join", "name": "Late", "color": 0})
		eq(p.points, row[1], "points in round %d" % row[0])
		eq(p.weapons.map(func(w: Dictionary) -> String: return w["id"]), row[2], "guns in round %d" % row[0])
		eq(p.cur, (row[2] as Array).size() - 1, "holds the better one")
		near(p.safe_t - r.sim.now, 4.0, 0.01, "nobody hurts them at first")
		r.done()

func test_parity_only_the_leader() -> void:
	var sim: Sim = Sim.new().setup({"map": "classic", "seed": 1})
	var a: SimPlayer = sim.join({"t": "join", "name": "A", "color": 0})
	var b: SimPlayer = sim.join({"t": "join", "name": "B", "color": 1})
	for m: Dictionary in [{"t": "start"}, {"t": "set", "map": "big"}, {"t": "kick", "id": a.id}, {"t": "host", "id": b.id}]:
		sim.take_outbox()
		b.cds.erase("toast")
		sim.message(b, m)
		eq(_heard(sim, "toast"), 1, "B hears no to " + str(m["t"]))
	eq([sim.G["phase"], sim.G["map"], a.online, sim.module("players").get("host_id")], ["lobby", "classic", true, a.id], "and nothing happened")
	sim.message(a, {"t": "host", "id": b.id})
	eq(sim.module("players").get("host_id"), b.id, "A hands it over")
	sim.message(b, {"t": "start"})
	eq(sim.G["phase"], "play", "B may start now")
	sim.dispose()

func test_parity_leader_gone_ten_seconds() -> void:
	var r := Flat.new(3)
	r.sim.leave(r.p, false)
	r.run(9.5)
	eq(r.sim.module("players").get("host_id"), 1, "a reload keeps the crown")
	r.run(1.0)
	eq(r.sim.module("players").get("host_id"), 2, "then the first of the others")
	r.done()

func test_parity_chat_and_emote_limits() -> void:
	var r := Flat.new()
	for row: Array in [["chat", {"t": "chat", "m": "hi"}, 5, 1.0], ["emote", {"t": "emote", "e": "honk"}, 6, 3.0]]:
		r.sim.take_outbox()
		for i: int in 20:
			r.sim.message(r.p, row[1])
		eq(_heard(r.sim, row[0]), row[2], "%s: so many at once" % row[0])
		r.run(1.0)
		for i: int in 20:
			r.sim.message(r.p, row[1])
		near(_heard(r.sim, row[0]), row[3], 0.1, "%s: so many a second" % row[0])
	r.sim.message(r.p, {"t": "emote", "e": "backflip"})
	eq(_heard(r.sim, "emote"), 0, "only the four we know")
	r.run(5.0)
	r.sim.take_outbox()
	r.sim.message(r.p, {"t": "chat", "m": "a".repeat(300)})
	eq(str(r.sim.take_outbox()[0][2]["m"]).length(), 140, "long lines are cut")
	r.done()

func test_parity_dead_come_back_next_round() -> void:
	var r := Flat.new(2)
	var q: SimPlayer = r.sim.players[2]
	q.perks = ["jug"]
	q.weapons.append(Guns.fresh("ak"))
	r.sim.module("players").call("_go_down", q)
	eq([q.perks, q.weapons.size()], [["jug"], 2], "down keeps everything")
	r.run(float(Data.t("player")["bleedout"]) + 0.2)
	ok(q.dead, "nobody helped for 45 s")
	eq([q.perks, q.weapons.map(func(w: Dictionary) -> String: return w["id"])], [[], ["pistol"]], "dead loses it")
	r.sim.module("players").call("on_round_start", 2)
	eq([q.dead, q.hp, q.max_hp], [false, 100.0, 100.0], "back and well")
	near(q.safe_t - r.sim.now, 3.0, 0.01, "three seconds of peace")
	r.done()

func test_parity_revive() -> void:
	var r := Flat.new(3)
	var q: SimPlayer = r.sim.players[2]
	q.pos = r.p.pos + Vector3(1, 0, 0)
	r.sim.module("players").call("_go_down", q)
	r.run(5.0)
	var left: float = q.bleed
	r.sim.message(r.p, {"t": "revive", "id": q.id, "on": true})
	r.run(2.8)
	ok(q.down, "not before three seconds")
	near(q.bleed, left, 0.01, "no bleeding while somebody helps")
	r.run(0.3)
	eq([q.down, q.hp, r.p.revives], [false, q.max_hp, 1], "up, full of health, counted")
	near(q.safe_t - r.sim.now, 2.0, 0.15, "two seconds of peace")
	r.done()

func test_parity_windups() -> void:
	var c: Dictionary = Data.t("ai")["windup"]
	eq([c["default"], c["hound"], c["brute"], c["llama"], c["boss"], c["spit"]], [0.42, 0.3, 0.7, 0.8, 0.8, 0.7], "seconds from ../server/ai.js:174")
	var r := Rig.new("classic", 1)
	var p: SimPlayer = r.player()
	var z: Zom = r.sim.add_zombie("hound", p.pos + Vector3(0.9, 0, 0), 0.0)
	z.state = E.ZS.CHASE
	p.hp = 90.0
	ok(r.until(3.0, func() -> bool: return not z.atk.is_empty()), "it goes for you")
	if not z.atk.is_empty():
		near(float(z.atk["at"]) - r.sim.now, 0.3, 0.051, "and bites after 0.3 s")
	r.done()

func test_parity_lid_ducks_under_door_frames() -> void:
	var g := MapGrid.compile(Data.map("classic"))
	for id: String in g.doors:
		g.set_open(id)
	var seen: int = 0
	for d: Dictionary in g.doors.values():
		if not d.has("x0"):
			continue
		var dir: Vector3 = (d["dir"] as Vector3).normalized()
		var at: Vector3 = d["pos"]
		var deep: float = (d["size"] as Vector3).z * 0.5 + 1.5 # stand in front of it
		for h: float in [1.5, 3.9]:
			var from: Vector3 = Vector3(at.x, at.y + h, at.z) - dir * deep
			if g.ray(from, dir, 3.5) < 3.5:
				continue
			var s: LidRules.Lid = LidRules.new_lid(from, dir, false)
			var m: Dictionary = LidRules.march(g, s, 3.0)
			eq(m["hit"], h > 3.65, "%.1f m up through a door" % h)
			if m["hit"]:
				seen += 1
				ok((m["normal"] as Vector3).dot(dir) < -0.9, "it bounces straight back: %s" % m["normal"])
	ok(seen > 0, "some door is high enough to try")
