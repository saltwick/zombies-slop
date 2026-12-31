extends Scenario
## Run with relay/local.js on loopback. No account, external traffic or owner key.
const Relay := preload("res://net/relay_link.gd")
var peers: Array[NetClient] = []
var heard := 0
var ends: Dictionary = {}

func needs_game() -> bool:
	return false

func _process(dt: float) -> void:
	for c: NetClient in peers:
		c.poll(dt)

func guest(code: String, player: String) -> NetClient:
	var c := NetClient.new()
	var index := peers.size()
	c.message.connect(func(m: Dictionary) -> void:
		if m.get("k") == "chat" and m.m == "testing":
			heard += 1)
	c.ended.connect(func(why: String) -> void: ends[index] = why)
	c.start_online(Relay.endpoint(), code, {"name":player})
	peers.append(c)
	return c

func run(_c: Ctx) -> void:
	await frames(6)
	var menu: MainMenu = App.ui.base
	menu.show_join(true)
	await wait(0.5)
	await shot("join")
	if not Args.has("relay"):
		menu._code.text = Relay.Address.copy_line("wss://private-zone.example.org:10000/relay", "K7MP-3R8X")
		menu._go_join()
		await frames(4)
		var dialog := menu.get_node_or_null("OnlineDialog")
		check(dialog != null and App.net == null and Relay.endpoint() == "", "new address requires confirmation before connecting or saving")
		if dialog:
			await shot("confirm")
			var dev := get_node("/root/DevHost")
			var image: Image = await dev._picture(true)
			image.save_png("res://.shots/online/private-feedback.png")
			dialog.queue_free()
			await frames(2)
		menu._code.clear()
	App.host({"name":"Host", "seed":472})
	if not await until(func() -> bool: return App.state == "lobby"):
		check(false, "local lobby")
		return
	check(App.server.port == 0, "no listener")
	await frames(6)
	await shot("lobby")
	if not Args.has("relay"):
		check(Relay.endpoint() == "", "offline default")
		var screen: LobbyScreen = App.ui.base
		screen._invite.pressed.emit()
		await frames(5)
		check(screen.has_node("OnlineDialog"), "host enters address")
		await shot("address")
		return
	App.invite_friends()
	if not await until(func() -> bool: return App.lobby.get("invite", "") != "", 10):
		check(false, "relay opened")
		return
	var code := Relay.clean(App.lobby.invite.to_lower().replace("-", " "))
	check(code.length() == 8 and App.server.port == 0, "eight characters and outbound only")
	var first := guest(code, "Guest")
	if not await until(func() -> bool: return first.in_game and App.lobby.players.size() == 2):
		check(false, "joined " + str(ends))
		return
	await frames(6)
	await shot("invite")
	App.lock_invites()
	check(await until(func() -> bool: return App.lobby.locked), "lock")
	guest(code, "Locked")
	check(await until(func() -> bool: return ends.get(1) == "locked"), "locked guest refused " + str(ends))
	App.lock_invites()
	check(await until(func() -> bool: return not App.lobby.locked), "unlocked")
	for i: int in 6:
		guest(code, "Guest%d" % (i + 2))
	check(await until(func() -> bool: return App.lobby.players.size() == 8), "all eight joined")
	guest(code, "Extra")
	check(await until(func() -> bool: return ends.get(8) == "full"), "full " + str(ends))
	first.send({"t":"chat","m":"testing"})
	check(await until(func() -> bool: return heard == 7), "chat reaches all guests")
	var old_id := first.my_id
	first.relay._ws.close(-1)
	check(await until(func() -> bool: return first.reconnecting), "guest lost")
	check(await until(func() -> bool: return not first.reconnecting and first.in_game and first.my_id == old_id), "guest restored")
	App.server.relay._ws.close(-1)
	check(await until(func() -> bool: return first.relay.waiting), "waiting for host")
	check(await until(func() -> bool: return not first.relay.waiting and App.server.relay.state == Link.OPEN), "host restored")
	first.send({"t":"chat","m":"testing"})
	check(await until(func() -> bool: return heard == 14), "chat after resume")
	App.kick(first.my_id)
	check(await until(func() -> bool: return ends.get(0) == "kicked" and App.lobby.players.size() == 7), "kick " + str(ends))
	var next := Relay.clean(App.lobby.invite)
	check(next != code, "invite rotated")
	guest(next, "Again")
	check(await until(func() -> bool: return ends.get(9) == "kicked"), "session ban")
	App.leave()
	check(await until(func() -> bool: return ends.get(2) == "host_left"), "host left " + str(ends))
	for c: NetClient in peers:
		c.quit()
	peers.clear()
