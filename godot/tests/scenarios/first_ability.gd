extends "res://tests/scenarios/creatures_quest.gd"
## --dev --scenario=first_ability --map=classic --look=dark. --manual waits for 1 and F. With --pair, join after JOIN NOW.

func needs_game() -> bool:
	return not Args.has("to")

func run(_c: Ctx) -> void:
	if Args.has("to"):
		await _guest()
		return
	get_window().title = "Dead Silly - Spell pick"
	_clean()
	dev("round", {"n": 1})
	await wait(0.4)
	dev("break", {"n": 25})
	check(await until(func() -> bool: return ctx.hud.glow.open), "first draw opens")
	if DisplayServer.get_name() != "headless":
		await wait(1.8)
	var size_: String = str(get_window().size.x)
	await shot("cards_" + size_)
	print("PICK NOW ", ctx.hud.glow.offer)
	if not Args.has("manual"):
		await until(func() -> bool: return ctx.hud.glow.dealt())
		await press("card1")
	if not await until(func() -> bool: return ctx.me.has("first_spell"), 8.0):
		check(false, "first spell")
		return
	print("EQUIPPED ", ctx.me.spells)
	dev("calm", {"on": true})
	if DisplayServer.get_name() != "headless":
		await _shop(size_)
	if Args.has("pair"):
		await _late()

func _shop(size_: String) -> void:
	await wait(1.6)
	var peg: Dictionary = item("grenades")
	await stand(peg, 2.6)
	look_at(peg.pos + Vector3.UP * 1.55)
	await wait(0.6)
	await shot("peg_" + size_)
	print("BUY NOW ", ctx.me.grenades, " ", ctx.hud.part("HudPrompt")._p)
	if not Args.has("manual"):
		await press("interact")
	check(await until(func() -> bool: return ctx.me.grenades == 4), "wall purchase")
	print("POUCH ", ctx.me.grenades)

func _late() -> void:
	dev("round", {"n": 3})
	await wait(0.4)
	dev("break", {"n": 25})
	print("JOIN NOW")
	check(await until(func() -> bool:
		for p: Dictionary in ctx.G.players:
			if p.id != ctx.my_id and p.has("first_spell"):
				return true
		return false, 43.0), "late guest chose")
	await wait(2.8)

func _guest() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 1})
	if not await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0):
		check(false, "join")
		return
	ctx = App.ctx
	_clean()
	check(await until(func() -> bool: return ctx.hud.glow.open), "ability first")
	await wait(1.8)
	await shot("late")
	await until(func() -> bool: return ctx.hud.glow.dealt())
	await press("card2")
	check(await until(func() -> bool: return ctx.me.has("first_spell") and not ctx.hud.glow._ability), "glow next")
	print("LATE ", ctx.me.spells, " ", ctx.hud.glow.offer)
	await wait(1.5)
	await shot("glow")
	await press("card1")

func _clean() -> void:
	for l: CanvasLayer in ctx.crowd.find_children("*", "CanvasLayer", false, false):
		if l.get_script() == preload("res://client/crowd/perf_overlay.gd"):
			l.visible = false
