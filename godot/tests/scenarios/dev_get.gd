extends Scenario
## Start from the menu, drive the actual buttons, and inspect each list with the sim paused.
const Host := preload("res://ui/dev/dev_host.gd")
const LISTS := ["weapons", "gear", "perks", "glowups", "magic", "ground", "mods", "zombies", "loot", "difficulty", "maps", "cheats"]

var host: CanvasLayer
var win: Control
var prefix: String

func needs_game() -> bool:
	return false

func _click(b: Button) -> void:
	var at: Vector2 = b.get_global_rect().get_center()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		get_viewport().push_input(e, true)
		await frames(2)

func row(id: String, index: int = 0) -> Button:
	for it: TreeItem in win._table._buttons:
		if it.get_metadata(0) == id:
			return win._table._buttons[it].get_child(index)
	return null

func run(_c: Ctx) -> void:
	prefix = Args.text("res", "window") + "_"
	host = Host.ensure(get_tree())
	await frames(4)
	await shot(prefix + "title")
	host.open("weapons")
	win = host.window
	await frames(8)
	check(row("pistol").disabled, "disabled without a game")
	await shot(prefix + "menu")
	win.bar._map = Args.text("map", "classic")
	win.bar._field.text = "7"
	win.bar._go()
	if not await until(func() -> bool: return App.ctx != null and App.ctx.G.round == 7 and App.paused, 30):
		check(false, "test game started paused on round 7")
		return
	ctx = App.ctx
	check(ctx.me.god and not ctx.me.get("unlimited", false) and ctx.G.power and not ctx.G.doors.is_empty(), "test defaults")
	var t: float = ctx.time
	for page: String in LISTS:
		win.show_page(page)
		if page == "weapons":
			win.select("raygun")
		await frames(8)
		if page == "weapons":
			await _click(row("raygun"))
			check(await until(func() -> bool: return win._answer.text.contains("Got"), 2.0), "row click confirmed")
		if page == "zombies":
			await _click(row("walker", 1))
			check(await until(func() -> bool: return ctx.zombies.size() == 10, 2.0), "spawned ten while paused")
		await shot(prefix + page)
		if page == "weapons":
			win._table._on_title(0, 1)
			var last: TreeItem = win._table.get_root().get_child(-1)
			var id: String = last.get_metadata(0)
			win._table.scroll_to_item(last)
			await frames(5)
			await _click(row(id))
			check(await until(func() -> bool: return ctx.me.weapons[ctx.me.cur].id == id, 2.0), "sorted and scrolled row")
	win._search.text = "ray"
	win._search.text_changed.emit("ray")
	await frames(6)
	await _click(row("%d:raygun" % win.PAGES.find("weapons")))
	check(await until(func() -> bool: return ctx.me.weapons[ctx.me.cur].id == "raygun", 2.0), "search click")
	await shot(prefix + "search")
	check(t == ctx.time, "simulation stayed paused")
	win.bar._field.text = "12"
	win.bar._go()
	check(await until(func() -> bool: return ctx.G.round == 12, 2.0), "jump while paused")
	ctx.weapons.slots.grenades = 0
	await _click(win.bar._switches.unlimited)
	await _click(win.bar._switches.calm)
	check(await until(func() -> bool: return ctx.me.get("unlimited", false) and ctx.G.get("dev", {}).get("calm", false)), "switches")
	ctx.weapons.slots.active().mag = 0
	ctx.weapons.slots.active().reserve = 0
	ctx.abilities.book.cds.fireball = 9.0
	ctx.player.mana = 0
	host.close()
	await wait(0.5)
	check(ctx.weapons.grenades > 0 and ctx.weapons.slots.active().mag > 0 and ctx.weapons.slots.active().reserve > 0, "ammo and grenades ready")
	check(ctx.abilities.book.cds.is_empty() and ctx.player.mana == ctx.player.max_mana, "spells ready")
	check(not App.paused and ctx.time > t, "resumed")
	await shot(prefix + "hud")
	host.open("magic")
	await frames(5)
	check(win.bar._switches.god.button_pressed and win.bar._switches.unlimited.button_pressed, "switches after reopening")
	host.close()
