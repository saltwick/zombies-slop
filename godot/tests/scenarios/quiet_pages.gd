extends Scenario
## The pages of the quiet, opened the way a person does: hold F at a station, F behind the Tab screen. tools/run.sh --dev --scenario=quiet_pages --map=resort
## Then a round starts and they must close by themselves. Pictures .shots/quiet_pages/.

var keys := PlayKeys.new()
var bad: int = 0

func options() -> Dictionary:
	return {"map": "resort", "seed": 5}

func is_(what: bool, text: String) -> void:
	print("[quiet] %s %s" % ["ok  " if what else "BAD ", text])
	bad += int(not what)

func run(_c: Ctx) -> void:
	add_child(keys)
	dev("god")
	dev("freeze", {"on": true})
	dev("power")
	dev("points", {"n": 60000})
	await wait(1.5)
	await _at("altar_c")
	ctx.send({"t": "use", "id": "altar_c", "spot": 0})
	dev("give", {"w": "ak"})
	dev("break", {"n": 60})
	await wait(1.0)
	is_(Rules.quiet(ctx.G), "it is quiet")
	for id: String in ["bench0", "tutor"]:
		await _at(id)
		keys.put("interact", true)
		await wait(0.55)
		keys.put("interact", false)
		await wait(0.5)
		is_(ctx.hud.shop.visible, "holding F opened the page of " + id)
		await shot("page_" + id)
		await keys.tap("interact")
		await wait(0.3)
		is_(not ctx.hud.shop.visible, "F closes it")
	await _at("altar_b")
	keys.put("interact", true)
	await wait(0.55)
	keys.put("interact", false)
	is_(not ctx.hud.shop.visible, "an altar has no page")
	keys.put("score", true)
	await wait(0.5)
	await shot("tab")
	await keys.tap("interact")
	keys.put("score", false)
	await wait(0.5)
	is_(ctx.hud.shop.visible and ctx.hud.shop.page is Planner, "F behind Tab opens the planner")
	var b: Control = ctx.hud.shop.page.find_child("up_decoy", true, false)
	if b:
		await keys.click(b)
	await wait(0.6)
	is_((ctx.me.get("plan", []) as Array).has("decoy"), "a click marks an upgrade")
	var guns: Array = (ctx.me["weapons"] as Array).map(func(w: Dictionary) -> String: return w["id"])
	for i: int in 2:
		await keys.click(ctx.hud.shop.page.find_child("gun_%d" % i, true, false))
		await wait(0.3)
	var after: Array = (ctx.me["weapons"] as Array).map(func(w: Dictionary) -> String: return w["id"])
	is_(guns.size() == 2 and after == [guns[1], guns[0]], "two clicks and the guns changed places: %s, then %s" % [guns, after])
	await shot("planner")
	keys.put("move_forward", false)
	dev("break", {"n": 0.5})
	await until(func() -> bool: return not Rules.quiet(ctx.G), 12.0)
	await wait(0.3)
	is_(not Rules.quiet(ctx.G) and not ctx.hud.shop.visible and not ctx.menu_open(), "the round starts, the page is gone")
	is_(ctx.player.locked(), "and the mouse is mine again")
	print("[quiet] %d bad" % bad)

func _at(id: String) -> void:
	var it: Dictionary = ctx.grid.items[id]
	await tp(it["pos"] + it["facing"] * 1.5)
	look_at(it["pos"] + Vector3.UP * 1.5)
	await wait(0.6)
