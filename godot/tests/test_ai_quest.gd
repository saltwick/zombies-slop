extends TestCase
## The quest from the power switch to the win, spawning rules, and whole rounds.

const Rig := preload("res://tests/ai_rig.gd")

func _use(r: Rig, p: SimPlayer, id: String, at: Vector3) -> void:
	r.move(p, at)
	p.pos.y = at.y
	r.step(5)
	r.sim.message(p, {"t": "use", "id": id})
	r.step()

func _quest(map: String) -> void:
	var r := Rig.new(map, 2, 77)
	var p: SimPlayer = r.player()
	for q: SimPlayer in r.sim.active():
		q.god = true
	r.open_all()
	var quest := r.sim.module("quest") as QuestModule
	var G: Dictionary = r.sim.G
	eq(quest.step(), 0, "start")
	var power: Dictionary = r.sim.grid.items_of("power")[0]
	_use(r, p, power["id"], power["stand"])
	eq(quest.step(), 1, "power is on")
	eq((G["runes"] as Array).size(), 5, "pieces on the map")
	var shrine: Dictionary = r.sim.grid.items_of("shrine")[0]
	while not (G["runes"] as Array).is_empty() and quest.step() == 1:
		var piece: Dictionary = G["runes"][0]
		_use(r, p, piece["id"], piece["pos"])
		if int(G["quest"]["held"]) == 0:
			ok(false, "could not take piece %s" % piece["id"])
			break
	_use(r, p, shrine["id"], shrine["stand"])
	eq(quest.step(), 2, "all pieces placed")
	for i: int in int(G["quest"]["soulsNeed"]):
		var z: Zom = r.sim.add_zombie("walker", shrine["stand"], 0.0)
		r.sim.kill(z, p, null)
	eq(quest.step(), 3, "fed")
	for d: Dictionary in r.sim.grid.items_of("dial"):
		var i: int = int(d["dial"])
		for turn: int in 6:
			if int(G["quest"]["dials"][i]) != int(G["quest"]["clues"][i]):
				_use(r, p, d["id"], d["stand"])
	eq(quest.step(), 4, "dials")
	var portal: Dictionary = r.sim.grid.items_of("portal")[0]
	_use(r, p, portal["id"], portal["stand"])
	eq(quest.step(), 5, "fight")
	var boss := r.sim.module("boss") as BossModule
	for i: int in 3:
		if boss.up():
			boss.dev_jump(p, 54)
	r.step(130)
	eq(quest.step(), 6, "won")
	var words: String = str(Data.text("quest_step_1", {"n": 5, "many": "x"}))
	ok(words.contains("5"), "step text: " + words)
	r.done()

func test_quest_classic() -> void:
	_quest("classic")

func test_quest_big() -> void:
	_quest("big")

func test_machine_room_trip() -> void:
	var r := Rig.new("classic", 1, 5)
	var p: SimPlayer = r.player()
	r.open_all()
	r.sim.G["power"] = true
	var it: Dictionary = r.sim.grid.items_of("portal")[0]
	_use(r, p, it["id"], it["stand"])
	ok(r.z.map.away(p.node), "not in the machine room: %s" % p.pos)
	ok(r.sim.spawn_one("walker") == null, "zombies spawn although nobody is upstairs")
	r.step(20 * 41)
	ok(not r.z.map.away(p.node), "not thrown out after 40 s")
	ok(float(r.sim.G["portal"]["cd"]) > 50.0, "cooldown")
	r.done()

func test_spawns_keep_their_distance() -> void:
	for map: String in ["classic", "big"]:
		var r := Rig.new(map, 2, 5)
		var a: Vector3 = r.player(0).pos
		var shut: int = 0
		for i: int in 200:
			var ty: String = ["walker", "hound", "brute", "runner"][i % 4]
			var z: Zom = r.sim.spawn_one(ty)
			if z == null:
				ok(false, "nowhere to spawn on " + map)
				break
			if z.win.is_empty():
				for p: SimPlayer in r.sim.active():
					ok(z.pos.distance_to(p.pos) > 4.2, "%s at %.1f m on %s" % [ty, z.pos.distance_to(p.pos), map])
			if not r.sim.nav.reachable(z.node):
				shut += 1
		eq(shut, 0, "spawns behind closed doors on " + map)
		ok(a.is_finite(), "")
		r.done()

func test_dummy_is_harmless_then_clever() -> void:
	var r := Rig.new("classic", 1, 5)
	var p: SimPlayer = r.player()
	r.put(p, 20, 20)
	p.hp = 100000.0
	var z: Zom = r.sim.add_zombie("dummy", r.at(26, 18), 0.0)
	r.step(20 * 30)
	ok(r.count("dummy") > 3, "it does nothing funny: %d events" % r.count("dummy"))
	ok(r.count("dummy", "say") > 0, "it says nothing")
	ok(r.until(40.0, func() -> bool: return not z.atk.is_empty()), "never found the player: %s" % z.pos)
	r.done()

func test_five_rounds_all_zombies_die() -> void:
	var r := Rig.new("classic", 2, 1234)
	r.sim.hold_rounds = false
	r.open_all()
	for i: int in 2:
		r.player(i).god = true
	r.put(r.player(0), 20, 20)
	r.put(r.player(1), 24, 16)
	var oldest: float = 0.0
	var done: bool = r.until(420.0, func() -> bool:
		if r.ticks % 4 == 0:
			for p: SimPlayer in r.sim.active():
				for z: Zom in r.sim.near(p.pos, 3.0):
					if not z.outside():
						r.sim.hit(Hit.make(z, p, 400.0, ["bullet"], "gun"))
						break
		for z: Zom in r.sim.zombies.values():
			oldest = maxf(oldest, r.sim.now - z.born)
		return int(r.sim.G["round"]) >= 6)
	ok(done, "stuck in round %s with %d zombies: %s" % [r.sim.G["round"], r.sim.zombies.size(), r.sim.zombies.values().map(func(z: Zom) -> String: return "%s %s st%d age%d" % [z.ty, z.pos, z.state, int(r.sim.now - z.born)]).slice(0, 5)])
	for z: Zom in r.sim.zombies.values():
		oldest = maxf(oldest, r.sim.now - z.born)
	print("      5 rounds in %.0f s of game time" % r.sim.now)
	r.done()
