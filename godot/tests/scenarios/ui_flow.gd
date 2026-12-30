extends Scenario
## Menu -> lobby -> game -> menu through the real App and the real UI root. Use an own --port.

func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	var root := App.ui as UiRoot
	check(root != null, "the UI root is running")
	if root == null:
		return
	await wait(0.8)
	check(root.base is MainMenu, "starts in the menu")
	await shot("ui_flow_menu")
	if Args.dev():
		await _dev_panel(root, "main menu")
	App.join("no-such-place-at-all")
	await until(func() -> bool: return App.state == "menu" and root.base is MainMenu, 12.0)
	await wait(0.4)
	await shot("ui_flow_join_failed")
	App.host({"closed": true})
	check(await until(func() -> bool: return App.state == "lobby", 8.0), "hosting leads to the lobby")
	await wait(0.6)
	check(root.base is LobbyScreen, "lobby screen is up")
	App.add_bot()
	check(str(App.lobby.get("difficulty")) == "normal", "a new lobby is on Normal")
	check(await until(func() -> bool: return int(App.lobby.get("seed", 0)) != 0, 3.0), "the lobby rolls a layout")
	await wait(0.6)
	await shot("ui_flow_lobby")
	for r: Dictionary in App.lobby.get("players", []): # alone I lose sooner, see _again
		if r.get("bot", false):
			App.kick(int(r["id"]))
	await wait(0.4)
	App.start()
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null, 20.0), "the game starts")
	await wait(1.5)
	check(root.base == null, "no menu over the game")
	await shot("ui_flow_game")
	if Args.dev():
		root.push("pause")
		await _dev_panel(root, "pause menu")
		root.pop()
	await _again(root)
	App.leave()
	await wait(0.4)
	check(root.base is MainMenu, "back in the menu")

## Loses on purpose, looks at the end screen and starts over: that has to be another evening, not the same one.
func _again(root: UiRoot) -> void:
	var before: int = int(App.lobby.get("seed", 0))
	check(await until(func() -> bool: return App.state == "over" and root.base is OverScreen, 90.0), "standing still and losing leads to the end screen")
	await wait(1.0)
	await shot("ui_flow_over")
	if not root.base is OverScreen:
		return
	(root.base as OverScreen)._again()
	check(await until(func() -> bool: return App.state == "game" and root.base == null and str(App.ctx.G.get("phase")) == "play", 25.0), "again starts a new game")
	check(int(App.lobby.get("seed", 0)) != before, "with another layout")
	await wait(1.0)
	await shot("ui_flow_again")

func _dev_panel(root: UiRoot, where: String) -> void:
	await wait(0.3)
	var page: Node = root.stack.back() if not root.stack.is_empty() else root.base
	var b: Node = page.find_child("dev", true, false)
	var host: Node = get_tree().get_first_node_in_group("dev_panel")
	check(b is Button and host != null, "dev button in the " + where)
	if not (b is Button and host != null):
		return
	await shot("ui_flow_dev_" + where.get_slice(" ", 0))
	(b as Button).pressed.emit()
	await wait(0.4)
	check(host.get("is_open"), "it opens the dev panel")
	(b as Button).pressed.emit()
	await wait(0.2)
	check(not host.get("is_open"), "and closes it")
