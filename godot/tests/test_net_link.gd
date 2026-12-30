extends TestCase
## Real WebSockets on localhost, host + guests in one process, against the real sim.

const PORT := 8411

class Party:
	var server: GameServer
	var host: NetClient
	var guests: Array[NetClient] = []
	var log: Dictionary = {}              # client -> Array of messages
	var ends: Dictionary = {}             # client -> why

	func watch(c: NetClient) -> NetClient:
		log[c] = []
		c.message.connect(func(m: Dictionary) -> void: log[c].append(m))
		c.ended.connect(func(why: String) -> void: ends[c] = why)
		return c

	func state(c: NetClient) -> Dictionary:
		for i: int in range(log[c].size() - 1, -1, -1):
			if log[c][i]["t"] == "g":
				return log[c][i]
		return {}

	func events(c: NetClient, k: String) -> Array:
		return log[c].filter(func(m: Dictionary) -> bool: return m["t"] == "e" and m["k"] == k)

func _party(port: int, opts: Dictionary = {}) -> Party:
	await tree.process_frame # the runner starts us inside _ready
	var p := Party.new()
	p.server = GameServer.new()
	tree.root.add_child(p.server)
	p.host = p.watch(NetClient.new())
	p.host.start_local(p.server.host_private(opts.merged({"map": "classic", "seed": 3, "dev": true})), {"name": "Host", "color": 0})
	ok(p.server.listen(port), "port opens")
	return p

func _guest(p: Party, who: String, port: int = 0) -> NetClient:
	var c: NetClient = p.watch(NetClient.new())
	c.start_remote("ws://127.0.0.1:%d" % (port if port else p.server.port), {"name": who, "color": 1})
	p.guests.append(c)
	return c

## Runs everybody until fn() is true.
func _run(p: Party, fn: Callable, most: float = 6.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(most * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame
		p.host.poll(0.016)
		for g: NetClient in p.guests:
			g.poll(0.016)
		if fn.call():
			return true
	return false

func _done(p: Party) -> void:
	for g: NetClient in p.guests:
		g.quit()
	p.host.quit()
	p.server.shutdown()
	p.server.free()
	# Each callback closes over its own client. Release disconnected guests
	# as well as those still in the party at shutdown.
	for client: NetClient in p.log:
		for sig: Signal in [client.message, client.ended]:
			for link: Dictionary in sig.get_connections():
				sig.disconnect(link.callable)
	p.log.clear()
	p.ends.clear()

func test_net_two_guests_play() -> void:
	var p: Party = await _party(PORT)
	var a: NetClient = _guest(p, "Anna")
	var b: NetClient = _guest(p, "Anna")
	ok(await _run(p, func() -> bool: return p.state(p.host).get("players", []).size() == 3 and p.state(b).get("players", []).size() == 3), "three players see each other")
	var names: Array = p.state(a)["players"].map(func(r: Dictionary) -> String: return r["name"])
	ok(names.has("Host") and names.has("Anna") and names.has("Anna 2"), "names stay unique: %s" % [names])
	eq(p.state(a)["host"], p.host.my_id, "the host leads")
	a.send({"t": "start"})
	await _run(p, func() -> bool: return false, 0.4)
	eq(p.state(a)["phase"], "lobby", "a guest cannot start")
	p.host.send({"t": "start"})
	ok(await _run(p, func() -> bool: return p.state(b).get("phase") == "play" and a.snaps.serial > 0 and a.snaps.sample(a.now(), 0.016)), "everybody is in the game and gets snapshots")
	await _run(p, func() -> bool: return false, 1.2)
	var start: Vector3 = p.events(a, "tp")[0]["pos"]
	a.send({"t": "i", "pos": start + Vector3(0.5, 0, 0), "yaw": 1.0, "pitch": 0.0, "f": 4})
	ok(await _run(p, func() -> bool:
		b.snaps.sample(b.now(), 0.016)
		return b.snaps.b.get("p", []).any(func(r: Array) -> bool: return r[0] == a.my_id and absf(r[1].x - start.x - 0.5) < 0.01)), "B sees A move")
	a.send({"t": "chat", "m": "hello <b>"})
	ok(await _run(p, func() -> bool: return not p.events(b, "chat").is_empty()), "chat arrives")
	_done(p)

func test_net_kick_and_host_leaves() -> void:
	var p: Party = await _party(PORT + 1)
	var a: NetClient = _guest(p, "Kicked")
	var b: NetClient = _guest(p, "Stays")
	await _run(p, func() -> bool: return p.state(p.host).get("players", []).size() == 3)
	p.host.send({"t": "kick", "id": a.my_id})
	ok(await _run(p, func() -> bool: return p.ends.get(a) == "kicked"), "kicked hears why: %s" % p.ends.get(a))
	ok(await _run(p, func() -> bool: return p.state(b).get("players", []).size() == 2), "and is gone for the others")
	p.server.shutdown()
	ok(await _run(p, func() -> bool: return p.ends.get(b) == "host_left", 3.0), "guest hears that the host left: %s" % p.ends.get(b))
	_done(p)

func test_net_reconnect_keeps_seat() -> void:
	var p: Party = await _party(PORT + 2)
	var a: NetClient = _guest(p, "Wobbly")
	await _run(p, func() -> bool: return a.in_game)
	p.host.send({"t": "start"})
	await _run(p, func() -> bool: return p.state(a).get("phase") == "play")
	var id: int = a.my_id
	var seen: Array[String] = []
	a.lost.connect(func() -> void: seen.append("lost"))
	a.back.connect(func() -> void: seen.append("back"))
	(a.link as WsLink)._ws.close(-1) # the cable, not a goodbye
	ok(await _run(p, func() -> bool: return seen.has("lost")), "notices")
	ok(await _run(p, func() -> bool: return seen.has("back"), 8.0), "comes back by itself")
	eq(a.my_id, id, "same seat")
	_done(p)

func test_net_refuses() -> void:
	var p: Party = await _party(PORT + 3)
	var old: NetClient = _guest(p, "Old")
	old._join["v"] = 0
	ok(await _run(p, func() -> bool: return p.ends.get(old) == "version"), "other version: %s" % p.ends.get(old))
	for i: int in 8:
		_guest(p, "P%d" % i)
	ok(await _run(p, func() -> bool: return p.ends.values().has("full")), "the ninth is told it is full")
	eq(p.server.stats()["people"], 8, "eight play")
	_done(p)

func test_net_garbage_is_harmless() -> void:
	var p: Party = await _party(PORT + 4)
	var good: NetClient = _guest(p, "Good")
	var ws := WebSocketPeer.new()
	ws.connect_to_url("ws://127.0.0.1:%d" % p.server.port)
	await _run(p, func() -> bool:
		ws.poll()
		return ws.get_ready_state() == WebSocketPeer.STATE_OPEN and good.in_game)
	ws.send(Protocol.encode({"t": "join", "v": Protocol.VERSION, "name": "Bad"}))
	var bomb := PackedByteArray([1, 0, 0, 0, 127, 1, 2, 3, 4, 5, 6])
	var junk: Array = [PackedByteArray([0]), PackedByteArray([9, 9, 9, 9, 9, 9, 9, 9, 9, 9]), bomb,
		Protocol.encode({"t": "i", "pos": Vector3(NAN, 0, 0), "yaw": 0.0, "pitch": 0.0, "f": 0}), Protocol.encode({"t": "@gone"}), Protocol.encode({"t": 5}),
		Protocol.encode({"t": "i", "pos": "here", "yaw": [], "pitch": {}, "f": "x"}), Protocol.encode({"t": "use", "id": {}}), Protocol.encode({"t": "hit", "w": 3, "h": "all"}),
		Protocol.encode({"t": "kick", "id": "me"}), Protocol.encode({"t": "set", "map": "../../secret"}), Protocol.encode({"t": "revive", "id": -5, "on": true})]
	p.host.send({"t": "start"})
	for j: PackedByteArray in junk:
		ws.send(j, WebSocketPeer.WRITE_MODE_BINARY)
		ws.poll()
	ws.send_text("{\"t\":\"join\"}")
	await _run(p, func() -> bool:
		ws.poll()
		return false, 0.6)
	eq(p.state(good).get("phase"), "play", "the game runs on")
	eq(p.state(good)["players"].size(), 3, "nobody was thrown out by it")
	eq(int(p.server.stats().get("errors", 0)), 0, "no errors in the sim")
	_done(p)

func test_net_guest_churn_during_horde() -> void:
	var p := await _party(PORT + 8)
	ok(await _run(p, func() -> bool: return p.host.in_game), "host connected")
	p.host.send({"t": "start"})
	ok(await _run(p, func() -> bool: return p.state(p.host).get("phase") == "play"), "running")
	p.host.send({"t": "dev", "cmd": "god"})
	p.host.send({"t": "dev", "cmd": "spawn", "ty": "walker", "n": 100})
	var before: int = p.server.stats().ticks
	for i in 20:
		var guest := _guest(p, "Guest %d" % i)
		var joined := await _run(p, func() -> bool:
			return guest.in_game and guest.snaps.sample(guest.now(), 0.016) and p.state(p.host).get("players", []).size() == 2)
		ok(joined, "guest %d received live snapshots" % i)
		guest.send({"t": "quit"})
		ok(await _run(p, func() -> bool: return p.state(p.host).get("players", []).size() == 1 and p.ends.has(guest)), "seat released")
		p.guests.erase(guest)
		guest.quit()
	var info := p.server.stats()
	ok(info.ticks > before and info.zombies >= 90 and info.errors == 0, "host kept simulating the horde")
	_done(p)
