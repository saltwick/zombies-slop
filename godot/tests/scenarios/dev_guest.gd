extends Scenario
## Real client over localhost with a throwaway identity. No credential file needed.
const Host := preload("res://ui/dev/dev_host.gd")
var room := Room.new()
const Relay := preload("res://net/relay_link.gd")
var server := Relay.new()
var left: float = 0.0

func needs_game() -> bool:
	return false

func _process(dt: float) -> void:
	if room.sim == null:
		return
	server.poll()
	left -= dt
	if left <= 0.0:
		left = 0.05
		room.tick(0.05)
	for row: Array in room.packets:
		if row[0] is PackedInt32Array:
			server.distribute(row[0], row[1], row[2], row.size() > 3 and row[3])
	server.flush()
	room.packets.clear()

func _tap(key: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = key
		k.physical_keycode = key
		k.pressed = down
		Input.parse_input_event(k)
		await frames(2)

func run(_c: Ctx) -> void:
	var prefix: String = Args.text("res") + "_"
	var host: CanvasLayer = Host.ensure(get_tree())
	await frames(6)
	check(get_tree().get_nodes_in_group("dev_panel").size() == 1, "one panel host")
	await _tap(KEY_F2)
	check(not host.is_open and host.window == null and not host._corner.visible, "no key, no panel")
	await shot(prefix + "friend_menu")
	await _tap(KEY_F6)
	check(await until(func() -> bool: return host.noting != null), "feedback available")
	await _tap(KEY_ESCAPE)
	var key := Crypto.new().generate_rsa(2048)
	var pub := CryptoKey.new()
	pub.load_from_string(key.save_to_string(true), true)
	if not Args.has("relay") or Relay.endpoint() == "":
		check(false, "run relay/local.js and pass --relay=ws://127.0.0.1:8405")
		return
	room.setup({"code": "TEST", "seed": 7, "map": Args.text("map", "big")})
	room.public_key = pub
	room.handle(1, {"t": "join", "name": "Friend"})
	server.received.connect(func(peer: int, m: Dictionary) -> void:
		if m.t == "join" and not room.pid_of.has(peer):
			room.handle(peer, {"t":"@relay", "room":server.context(), "seat":peer - Relay.PEER_BASE})
		room.handle(peer, m))
	server.hosting = true
	server.open(Relay.endpoint())
	if not await until(func() -> bool: return server.invite != ""):
		check(false, "local relay created a room")
		return
	Args.identity = key
	App.join(server.invite, {"name": "Tester"})
	check(await until(func() -> bool: return App.net != null and App.net.verified and App.state == "lobby"), "owner proof in lobby")
	await _tap(KEY_F2)
	check(host.is_open and not App.is_leader, "guest panel in lobby")
	host.close()
	room.handle(1, {"t": "start"})
	if await until(func() -> bool: return App.ctx != null, 60.0):
		ctx = App.ctx
		host.open("weapons")
		var win: Control = host.window
		win.select("ak")
		await frames(6)
		for it: TreeItem in win._table._buttons:
			if it.get_metadata(0) == "ak":
				win._table._buttons[it].get_child(0).pressed.emit()
		check(await until(func() -> bool: return ctx.me.weapons[ctx.me.cur].id == "ak"), "guest gun")
		win.bar._switches.god.button_pressed = true
		win.bar._switches.god.pressed.emit()
		check(await until(func() -> bool: return ctx.me.get("god", false)), "guest god")
		check(not App.paused and not App.is_leader and not room.sim.players[1].god, "host unaffected")
		await frames(8)
		await shot(prefix + "guest")
		host.close()
		await wait(0.3)
		await shot(prefix + "guest_hud")
		for i: int in 6:
			room.handle(3 + i, {"t": "join", "name": "Guest %d" % (i + 1)})
		check(await until(func() -> bool: return ctx.G.players.size() == 8), "eight seats")
		host.open("cheats")
		ctx.abilities.book.cds = {"blip": 3.0, "chain_lightning": 4.0}
		ctx.player.mana = 0
		win.page().send("rest")
		check(await until(func() -> bool: return ctx.abilities.book.cds.is_empty() and ctx.player.mana == ctx.player.max_mana), "Blip and Chain Lightning ready again")
		for cmd: String in ["freeze", "calm", "unlimited"]:
			win.page().send(cmd, {"on": true})
		host.close()
		await wait(0.6)
		await shot(prefix + "eight_hud")
	else:
		check(false, "guest loaded " + App.state + " " + App.last_why)
	Args.identity = null
	App.leave()
	server.close()
	room.dispose()
