extends TestCase
## The dedicated server (rooms with codes) and the calls the menu makes on App.

const PORT := 8421

func _run(all: Array, fn: Callable, most: float = 6.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(most * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame
		for c: NetClient in all:
			c.poll(0.016)
		if fn.call():
			return true
	return false

func _client(who: String, code: String, create: bool, states: Dictionary, ends: Dictionary) -> NetClient:
	var c := NetClient.new()
	c.message.connect(func(m: Dictionary) -> void:
		if m["t"] == "g":
			states[who] = m)
	c.ended.connect(func(why: String) -> void: ends[who] = why)
	c.start_remote("ws://127.0.0.1:%d" % PORT, {"name": who, "color": 1, "code": code, "create": create})
	return c

func test_net_rooms_by_code() -> void:
	await tree.process_frame
	var s := GameServer.new()
	tree.root.add_child(s)
	s.serve_public({"map": "classic", "difficulty": "normal", "seed": 5})
	ok(s.listen(PORT, true), "port opens")
	var g: Dictionary = {}
	var ends: Dictionary = {}
	var all: Array = [_client("Ann", "", true, g, ends), _client("Zed", "", true, g, ends)]
	ok(await _run(all, func() -> bool: return g.has("Ann") and g.has("Zed")), "two rooms made")
	var code: String = str(g.get("Ann", {}).get("code", ""))
	eq(code.length(), 4, "four letters: %s" % code)
	ok(code != g.get("Zed", {}).get("code"), "each its own")
	all.append(_client("Ben", code.to_lower(), false, g, ends))
	all.append(_client("Lost", "QQQQ", false, g, ends))
	ok(await _run(all, func() -> bool: return ends.has("Lost") and g.has("Ben") and g["Ann"]["players"].size() == 2), "Ben finds Ann by code")
	eq(ends.get("Lost"), "code", "a wrong code is told so")
	eq(g["Zed"]["players"].size(), 1, "the other room is left alone")
	for c: NetClient in all:
		c.quit()
	s.shutdown()
	s.free()

func test_net_app_calls() -> void:
	await tree.process_frame
	var seen: Array[String] = []
	var note: Callable = func(st: String) -> void: seen.append(st)
	App.state_changed.connect(note)
	App.host({"port": PORT + 1, "map": "classic", "seed": 3, "name": "Host", "dev": true})
	ok(await _run([], func() -> bool: return App.state == "lobby" and not App.lobby.is_empty()), "lobby opens")
	var g: Dictionary = {}
	var ends: Dictionary = {}
	App.set_lobby("difficulty", "overtime")
	App.set_lobby({"map": "big", "seed": 9})
	App.ready(true)
	ok(await _run([], func() -> bool: return App.lobby["map"] == "big" and App.lobby["difficulty"] == "overtime" and App.lobby["seed"] == 9), "map, difficulty, seed")
	ok(await _run([], func() -> bool: return App.lobby["players"][0]["ready"]), "ready")
	App.set_lobby("map", "classic")
	App.start()
	ok(await _run([], func() -> bool: return App.state == "game" and App.ctx != null, 30.0), "game opens")
	App.send({"t": "dev", "cmd": "round", "n": 25})
	App.send({"t": "dev", "cmd": "spawn", "n": 24})
	ok(await _run([], func() -> bool: return App.state == "over", 40.0), "standing still in round 25 ends the game")
	App.start()
	ok(await _run([], func() -> bool: return App.state == "game" and App.ctx != null and App.ctx.G["phase"] == "play", 30.0), "again")
	ok(await _run([], func() -> bool: return App.ctx != null and App.ctx.player.pos.length() > 1.0, 1.0), "at a spawn point of the new game")
	App.send({"t": "dev", "cmd": "round", "n": 25})
	App.send({"t": "dev", "cmd": "spawn", "n": 24})
	ok(await _run([], func() -> bool: return App.state == "over", 40.0), "and again")
	App.to_lobby()
	ok(await _run([], func() -> bool: return App.state == "lobby" and App.ctx == null), "back to the lobby")
	App.start()
	ok(await _run([], func() -> bool: return App.state == "game", 30.0), "and into the next game")
	App.leave()
	eq(App.state, "menu", "out")
	App.state_changed.disconnect(note)
	print(seen)
