extends "res://tests/scenarios/controller.gd"
## A second player hosts on loopback in this process. Type the address with the pad.
var host := NetClient.new()
var server := GameServer.new()

func _process(dt: float) -> void:
	if host.link:
		host.poll(dt)

func run(_c: Ctx) -> void:
	ui = App.ui
	await frames(6)
	await tap(JOY_BUTTON_DPAD_DOWN)
	for i: int in 16:
		if focus() is LineEdit:
			break
		await next()
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_START)
	check(NameTag.current_name() != "", "name from on-screen keys")
	for i: int in 16:
		if focus() is LineEdit:
			break
		await next()
	await next()
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_A)
	check(Settings.value("color") == 1, "pick colour")
	await picture("colour")
	await choose("menu_host")
	check(await until(func() -> bool: return App.state == "lobby"), "host from menu")
	await picture("host")
	await tap(JOY_BUTTON_B)
	check(App.state == "lobby", "one press of B never ends the lobby")
	await tap(JOY_BUTTON_A)
	check(await until(func() -> bool: return App.state != "lobby"), "B, then A leaves")
	await choose("menu_join")
	await picture("join")
	await choose("invite_lan")
	await tap(JOY_BUTTON_A)
	await picture("type")
	for ch: String in "127.0.0.1:8382":
		for i: int in 46:
			if focus() is Button and focus().text == ch:
				await tap(JOY_BUTTON_A)
				break
			Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
			Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			await frames(1)
	await tap(JOY_BUTTON_START)
	if not ui.base is MainMenu:
		check(false, "address field")
		return
	check(ui.base._code.text == "127.0.0.1:8382", "type the LAN address")
	add_child(server)
	host.start_local(server.host_private({"map":"classic", "seed":3}), {"name":"Host","color":0})
	check(server.listen(8382, true), "LAN host")
	await choose("join_go")
	check(await until(func() -> bool: return App.state == "lobby" and App.lobby.players.size() == 2), "joined another player")
	if App.state == "lobby":
		await picture("guest")
		await tap(JOY_BUTTON_A)
		check(await until(func() -> bool: return App.lobby.players[1].ready), "guest ready")
		await tap(JOY_BUTTON_B)
	host.quit()
	server.shutdown()
