extends TestCase
## What I do with the special weapons and what the server hears of it.

var rig: ToysRig

func _start(id: String, more: Dictionary = {}, mates: int = 0) -> void:
	await tree.process_frame
	rig = ToysRig.new()
	tree.root.add_child(rig)
	rig.start(mates)
	if id != "":
		rig.give(id, more)
	rig.run(1.2) # drawn

func _done() -> void:
	rig.queue_free()
	await tree.process_frame

func _click(right: bool = false) -> void:
	if right:
		rig.w.right = true
	else:
		rig.w.held = true
		rig.w.clicked = 0.2
	rig.run(0.05)
	rig.w.held = false
	rig.w.right = false

func test_a_card_is_one_message_and_the_server_counts() -> void:
	await _start("cards")
	rig.ctx.player.yaw = 0.7
	var e: Dictionary = {"pid": 1, "uid": 7, "pages": 1, "ready": 0, "left": 39, "heart": false,
		"hand": [{"uid": 7, "c": "bunny"}, {"uid": 8, "c": "mat"}, {"uid": 9, "c": "gary"}]}
	rig.hear("deck", e.duplicate(true))
	_click(true)
	eq(rig.w.kind().uid, 8, "aim changes the front without waiting")
	rig.hear("deck", e.duplicate(true))
	_click()
	var said: Array = rig.ctx.of("card")
	eq(said.size(), 2, "one selection and one play")
	eq(said.back().uid, 8, "late updates cannot change my choice")
	eq(said.back().c, "mat", "ticket and identity")
	near(float(said.back().yaw), 0.7, 0.001, "aim goes along")
	var s: WeaponSlot = rig.w.slots.list[0]
	e.left = 38
	e.hand.remove_at(1)
	rig.hear("deck", e.duplicate(true))
	s.fill()
	s.gain(9, false)
	rig.hear("ammo", {"pid": 1, "slot": "all"})
	rig.hear("boon", {"pid": 1, "what": "ammo", "w": "cards", "to": "mag", "n": 10})
	eq([s.mag, s.reserve, s.capacity], [38, 0, 40], "only the host changes the count")
	e.pid = 2
	e.left = 11
	rig.hear("deck", e)
	eq(s.mag, 38, "somebody else's deck is not mine")
	await _done()

func test_the_lid_leaves_at_once_and_comes_home() -> void:
	await _start("shield")
	var lid: Toy = rig.toys.of("lid")
	var kind: WeaponKind = rig.w.kinds["shield"]
	_click()
	var said: Array = rig.ctx.of("shield")
	eq(said.size(), 1, "one throw")
	eq(str(said[0]["a"]), "throw", "a throw")
	near((said[0]["d"] as Vector3).length(), 1.0, 0.001, "direction is a direction")
	ok(lid.out(1), "it flies before the server has spoken")
	ok(kind.out, "and the arm is empty")
	rig.run(0.25)
	_click()
	eq(str(rig.ctx.of("shield").back()["a"]), "back", "a second click calls it home")
	var n: int = int(said[0]["n"])
	var o: Vector3 = said[0]["o"]
	rig.hear("lid", {"v": [[1, n, LidRules.V.THROW, 0, o, o + Vector3(0, 0, -6), 200, 0]]})
	rig.hear("lid", {"v": [[1, n, LidRules.V.BACK, 500, o + Vector3(0, 0, -6), o, 200, 0]]})
	rig.hear("lid", {"v": [[1, n, LidRules.V.CAUGHT, 700, o, o, 0, 0]]})
	rig.run(1.2)
	ok(not lid.out(1), "caught")
	ok(not kind.out, "back on the arm")
	await _done()

func test_a_refused_throw_gives_the_lid_back() -> void:
	await _start("shield")
	_click()
	var n: int = int(rig.ctx.of("shield")[0]["n"])
	rig.hear("lid", {"v": [[1, n, LidRules.V.GONE, 0, Vector3.ZERO, Vector3.ZERO, 0, 0]]})
	rig.run(0.1)
	ok(not rig.w.kinds["shield"].out, "it never left")
	await _start("shield")
	_click()
	rig.run(2.0)
	ok(not rig.w.kinds["shield"].out, "nor when the server says nothing at all")
	await _done()

func test_holding_the_lid_up_is_blocking() -> void:
	await _start("shield")
	rig.w.right = true
	rig.run(0.2)
	ok(rig.w.kinds["shield"].blocking(), "right button blocks")
	rig.w.right = false
	rig.run(0.2)
	ok(not rig.w.kinds["shield"].blocking(), "and stops")
	eq(rig.ctx.of("shield").size(), 0, "nothing was thrown")
	await _done()

func test_flame_pours_ten_a_second_and_stops() -> void:
	await _start("violet")
	var had: int = rig.w.slots.list[0].mag
	rig.w.held = true
	rig.run(1.0)
	var n: int = rig.ctx.of("flame").size()
	ok(n >= 8 and n <= 12, "about ten a second, got %d" % n)
	eq(rig.w.slots.list[0].mag, had - n, "one fuel for each")
	rig.w.held = false
	rig.run(0.4)
	eq(rig.ctx.of("flame").size(), n, "no fuel after letting go")
	await _done()

func _noodles() -> Toy:
	await _start("pistol")
	rig.ctx.me["gum"] = 40.0
	rig.ctx.me["fists"] = 1
	rig.run(1.0)
	return rig.toys.of("noodle")

func test_noodles_poke_flail_and_clap() -> void:
	var n: Toy = await _noodles()
	ok(n.out, "the pickle is eaten, the fists are up")
	ok(rig.ctx.of("gum").any(func(m: Dictionary) -> bool: return m["a"] == "o" and m["on"]), "the server knows")
	rig.zombie(7, Vector3(0, 0, -3.0))
	rig.ctx.sent.clear()
	_click()
	var p: Array = rig.ctx.of("gum").filter(func(m: Dictionary) -> bool: return m["a"] == "p")
	eq(p.size(), 1, "one poke")
	if p.size() == 1:
		eq(p[0]["ids"], [7], "it names who it hit")
	rig.run(0.6)
	eq(rig.ctx.of("fire").size(), 0, "the pistol stays quiet")
	rig.w.held = true
	rig.run(1.2)
	rig.w.held = false
	ok(rig.ctx.of("gum").filter(func(m: Dictionary) -> bool: return m["a"] == "g").size() >= 4, "holding is flailing")
	rig.run(0.8)
	rig.w.right = true
	rig.run(0.05)
	rig.w.right = false
	eq(rig.ctx.of("gum").filter(func(m: Dictionary) -> bool: return m["a"] == "b").size(), 0, "the clap winds up first")
	rig.run(0.5)
	eq(rig.ctx.of("gum").filter(func(m: Dictionary) -> bool: return m["a"] == "b").size(), 1, "then it lands once")
	await _done()

func test_noodles_end_when_the_time_is_up() -> void:
	var n: Toy = await _noodles()
	rig.ctx.me["gum"] = 0.0
	rig.run(0.1)
	ok(not n.out, "hands are hands again")
	rig.w.clicked = 0.2
	rig.w.held = true
	rig.run(0.1)
	eq(rig.ctx.of("gum").filter(func(m: Dictionary) -> bool: return m["a"] == "p").size(), 0, "no more poking")
	await _done()

func test_washed_tray_and_pickup_selection() -> void:
	await _start("cards", {"pap": true})
	var tray: Toy = rig.toys.of("cards_hand")
	var hand: Array = []
	for id: String in ["monitor", "mat", "bunny", "bill", "clamp", "nurse"]:
		hand.append({"uid": hand.size(), "c": id})
	for n: int in [4, 6, 4]:
		rig.hear("deck", {"pid": 1, "uid": n - 1, "pages": 5, "ready": 0, "left": 25, "heart": false, "pickup": true, "hand": hand.slice(0, n)})
		rig.run(0.1)
		eq(tray._cards.filter(func(m: MeshInstance3D) -> bool: return m.visible).size(), n, "all faces")
		eq(tray._pages.size(), 5, "page clips independent of hand")
		eq(rig.w.kind().uid, n - 1, "honour the last holder's selection on pickup")
	_click(true)
	eq(rig.w.kind().uid, 0, "cycle around the larger hand")
	await _done()

func test_ray_fuel_and_remote_tail() -> void:
	await _start("freezer", {}, 1)
	var ray: Toy = rig.toys.of("cold_ray")
	var s := rig.w.slots.active()
	rig.w.held = true
	rig.run(6.1)
	ok(s.mag >= 3 and s.mag <= 5, "still pouring at six seconds")
	eq(ray._active.size(), 1, "one continuous beam")
	eq(rig.ctx.heard.count("freezer"), 1, "one start sound")
	rig.run(0.6)
	ok(s.mag == 0 and rig.w.reloading, "auto reload after 6.5 seconds")
	rig.w.held = false
	eq(ray._active.size(), 0, "cut off on empty")
	eq(rig.ctx.heard.count("freeze_end"), 1, "one tail")
	rig.run(2.0)
	ok(s.full() and s.reserve == 325, "one tank loaded")
	rig.hear("cold_ray", {"pid": 2, "d": Vector3.FORWARD, "reach": 24.0, "pap": true})
	rig.run(0.2)
	ok(ray._active[2].face.visible, "a friend's beam")
	rig.run(0.2)
	eq(ray._active.size(), 0, "no stuck beam if the last message goes missing")
	await _done()
