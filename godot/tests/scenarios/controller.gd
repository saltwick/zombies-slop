extends Scenario
## tools/run.sh --scenario=controller --seed=14
const Pad := preload("res://tests/pad_events.gd")
var ui: UiRoot

func needs_game() -> bool:
	return false

func tap(button: JoyButton, secs: float = 0.0) -> void:
	Pad.button(button, true)
	if secs > 0.0:
		await wait(secs)
	Pad.button(button, false)
	await frames(3)

func next() -> void:
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await frames(2)

func focus() -> Control:
	return get_viewport().gui_get_focus_owner()

func choose(label: String) -> bool:
	for i: int in 35:
		if focus() is Button and focus().text == Data.text(label):
			await tap(JOY_BUTTON_A)
			return true
		await next()
	check(false, "find " + label)
	return false

func picture(id: String) -> void:
	await wait(0.25)
	check(focus() != null and focus().is_visible_in_tree(), id + " has focus")
	await shot(id)

func run(_c: Ctx) -> void:
	ui = App.ui
	await frames(8)
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_DPAD_UP)
	await picture("main")
	await choose("pad_feedback")
	await picture("feedback")
	await tap(JOY_BUTTON_B)
	await choose("menu_settings")
	if ui.stack.is_empty():
		return
	var screen: SettingsScreen = ui.stack.back()
	for t: String in SettingsScreen.TABS:
		if t != "game":
			await tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(screen._tab == t, "tab " + t)
		await picture(t)
		if t == "game":
			await choose("online_address")
			await picture("address")
			await tap(JOY_BUTTON_B)
		if t == "pad":
			var turn: int = Settings.value("pad_x")
			await tap(JOY_BUTTON_DPAD_RIGHT)
			check(Settings.value("pad_x") > turn, "adjust slider")
			await tap(JOY_BUTTON_DPAD_LEFT)
			Pad.axis(JOY_AXIS_LEFT_Y, 0.9)
			await wait(0.55)
			Pad.axis(JOY_AXIS_LEFT_Y, 0.0)
			check(focus() != screen.first, "stick repeat")
			for i: int in 25:
				if focus() == screen._keys[1]._slots[0]:
					break
				await tap(JOY_BUTTON_DPAD_DOWN)
			check(focus() == screen._keys[1]._slots[0], "jump binding")
			await tap(JOY_BUTTON_A)
			await tap(JOY_BUTTON_Y)
			check(Controls.bindings("jump", true) == ["y"], "remap jump to Y")
			await picture("remap")
			await tap(JOY_BUTTON_A)
			await tap(JOY_BUTTON_A)
			check(Controls.bindings("jump", true) == ["a"], "jump back on A")
	await tap(JOY_BUTTON_B)
	await choose("menu_how")
	await picture("how")
	await tap(JOY_BUTTON_B)
	await choose("menu_credits")
	await picture("credits")
	await tap(JOY_BUTTON_B)
	await choose("menu_solo")
	await picture("solo")
	Args.all["dev"] = true # enable fixture commands for the host alone
	await tap(JOY_BUTTON_A)
	Args.all.erase("dev")
	if ui.base is WaitScreen:
		await picture("loading")
	if not await until(func() -> bool: return App.ctx != null and App.ctx.playing() and not App.ctx.me.is_empty(), 60.0):
		check(false, "solo started")
		return
	ctx = App.ctx
	check(await until(func() -> bool: return get_window().has_focus() and ctx.player.locked(), 20.0), "play has focus")
	await wait(1.0)
	dev("god")
	dev("break", {"n":300})
	dev("points", {"n":50000})
	dev("power")
	var start: Vector3 = ctx.player.pos
	var yaw: float = ctx.player.yaw
	Pad.axis(JOY_AXIS_LEFT_Y, -0.7)
	Pad.axis(JOY_AXIS_RIGHT_X, 0.45)
	await wait(0.45)
	Pad.axis(JOY_AXIS_LEFT_Y, 0)
	Pad.axis(JOY_AXIS_RIGHT_X, 0)
	check(start.distance_to(ctx.player.pos) > 0.1, "walk")
	check(yaw != ctx.player.yaw, "look")
	var mag: int = ctx.weapons.ammo.mag
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.15)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(ctx.weapons.ammo.mag < mag, "shoot")
	await tap(JOY_BUTTON_X)
	check(ctx.weapons.reloading, "tap reload")
	await shot("play")
	await wait(1.8)
	await _magic()
	await _cards()
	await _shop()
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, true)
	await tap(JOY_BUTTON_BACK)
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, false)
	await picture("chat")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_START)
	await picture("pause")
	check(App.paused, "solo clock paused")
	await choose("pause_leave")
	await picture("leave")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_A)
	dev("over")
	if await until(func() -> bool: return App.state == "over"):
		await picture("over")
		await choose("pause_leave")
	else:
		check(false, "game over")
	check(App.state == "menu", "back to menu")

func _magic() -> void:
	var casts: Array[String] = []
	ctx.on("cast", func(e: Dictionary) -> void: casts.append(e.spell))
	dev("glow", {"id":"triple_major"})
	dev("spell", {"id":"fireball", "slot":0, "with":["charge"]})
	dev("spell", {"id":"frost_shot", "slot":1})
	dev("spell", {"id":"chain_lightning", "slot":2})
	await wait(0.6)
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, true)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.95)
	await wait(0.45)
	check(ctx.abilities.input.key == "cast", "charge spell one")
	await shot("charge")
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.6)
	dev("rest")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(0.45)
	dev("rest")
	Pad.button(JOY_BUTTON_LEFT_STICK, true)
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, false)
	await wait(0.4)
	check(ctx.abilities.input.channeling(), "channel after letting go of LB")
	Pad.button(JOY_BUTTON_LEFT_STICK, false)
	await wait(0.5)
	check(not ctx.abilities.input.channeling(), "channel ended")
	for spell: String in ["fireball","frost_shot","chain_lightning"]:
		check(casts.has(spell), "host saw " + spell)
	Pad.button(JOY_BUTTON_DPAD_LEFT, true)
	var yaw: float = ctx.player.yaw
	Pad.axis(JOY_AXIS_RIGHT_Y, -1.0)
	await wait(0.4)
	await shot("wheel")
	check(ctx.hud.part("HudWheel")._hot == 0 and ctx.player.yaw == yaw, "point wheel at first gun")
	Pad.button(JOY_BUTTON_DPAD_LEFT, false)
	Pad.axis(JOY_AXIS_RIGHT_Y, 0.0)
	Pad.button(JOY_BUTTON_BACK, true)
	await wait(0.4)
	await shot("score")
	await tap(JOY_BUTTON_X, 0.45)
	Pad.button(JOY_BUTTON_BACK, false)
	await picture("planner")
	check(ctx.hud.shop.visible, "planner from score")
	await tap(JOY_BUTTON_B)

func _cards() -> void:
	dev("break", {"n":300})
	await wait(0.4)
	var count: int = ctx.me.glow.size()
	dev("glow", {"rarity":"mild"})
	var g: GlowPicker = ctx.hud.glow
	if not await until(func() -> bool: return g.dealt()):
		check(false, "cards dealt")
		return
	if not g.open:
		await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(not g.open, "hide offer")
	await tap(JOY_BUTTON_DPAD_DOWN)
	await wait(0.2)
	await shot("cards")
	await tap(JOY_BUTTON_DPAD_UP)
	check(await until(func() -> bool: return ctx.me.glow.size() > count), "bought middle card")
	await wait(1.0)

func _shop() -> void:
	dev("break", {"n":300})
	await wait(0.4)
	# Stage a bench and a tutor within reach. All use, purchase and back actions are pad events.
	for kind: String in ["bench", "tutor"]:
		var found := false
		for item: Dictionary in ctx.grid.items.values():
			if item.kind != kind:
				continue
			var front := Player.facing_of(item)
			await tp(item.pos + front * 1.4, atan2(front.x, front.z))
			await wait(0.25)
			if str(ctx.interact.target.get("id", "")).get_slice("#", 0) == str(item.id):
				found = true
				break
		if not found:
			check(false, "in reach of " + kind)
			continue
		await shot(kind + "_prompt")
		await tap(JOY_BUTTON_X, 1.0)
		check(ctx.hud.shop.visible, "hold for " + kind)
		if ctx.hud.shop.visible:
			await picture(kind)
			if kind == "bench":
				var money: int = ctx.me.points
				for i: int in 12:
					if focus() and focus().name == "tier":
						break
					await next()
				await tap(JOY_BUTTON_A)
				check(await until(func() -> bool: return ctx.me.points < money), "buy a gun tier")
			await tap(JOY_BUTTON_B)
