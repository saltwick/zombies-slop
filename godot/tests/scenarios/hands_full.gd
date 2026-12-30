extends Scenario
## Full hands and something new: a gift, the claw machine, the Gun Wash. What the prompt says, that one press is enough and that nothing opens.
## tools/run.sh --dev --scenario=hands_full --map=resort. Pictures .shots/hands_full/.

var keys := PlayKeys.new()

func options() -> Dictionary:
	return {"map": "resort", "seed": 5}

func guns() -> Array:
	return (ctx.me["weapons"] as Array).map(func(w: Dictionary) -> String: return w["id"])

func says() -> String:
	var p: Dictionary = ctx.interact.target.get("prompt", {})
	return str(p.get("text", "")) if p.has("text") else Data.text(str(p.get("key", "")), p.get("vars", {}))

func run(_c: Ctx) -> void:
	add_child(keys)
	dev("god")
	dev("power")
	dev("points", {"n": 60000})
	dev("give", {"w": "ak"})
	dev("round", {"n": 5})
	await wait(1.5)
	for w: String in ["smg", "sniper", "famas"]:
		if (ctx.me["weapons"] as Array).size() < ctx.me.get("slots", 2):
			dev("give", {"w": w})
			await wait(0.3)
	var room: Dictionary = ctx.grid.items["altar_c"]
	await tp(room["pos"] + room["facing"] * 5.0, room["yaw"])
	await wait(0.4)
	var had: Array = guns()
	dev("offer", {"w": "shotgun"})
	await wait(1.0)
	check(guns() == had, "a gift with full hands takes nothing: %s" % [had])
	var at: Vector3 = Vector3.INF
	for d: Dictionary in ctx.G["drops"]:
		if d["kind"] == "gun":
			at = d["pos"]
	check(at != Vector3.INF, "it lies there")
	if at != Vector3.INF:
		await shot("gift_as_it_lands")
		look_at(at + Vector3.UP * 0.7)
		await wait(0.4)
		await shot("gift_near")
		var back: Vector3 = at + (ctx.player.pos - at).normalized() * 5.0
		await tp(Vector3(back.x, ctx.grid.floor_at(back + Vector3.UP * 0.5), back.z))
		look_at(at + Vector3.UP * 0.7)
		await wait(0.4)
		await shot("gift_5m")
		await tp(at + (back - at).normalized() * 1.4)
		look_at(at + Vector3.UP * 0.7)
		await wait(0.3)
		print("[hands] gift: ", says())
		await _press("the gift", "shotgun")
	var b: Dictionary = ctx.grid.items[ctx.G["box"]["at"]]
	await tp(b["pos"] + b["facing"] * 1.6)
	look_at(b["pos"] + Vector3.UP * 1.2)
	await wait(0.4)
	print("[hands] claw: ", says())
	await keys.tap("interact")
	await until(func() -> bool: return ctx.G["box"]["state"] in ["ready", "moving"], 7.0)
	await wait(0.3)
	print("[hands] claw, done: ", says())
	await shot("claw_ready")
	await _press("the claw machine", str(ctx.G["box"]["weapon"]))
	var m: Dictionary = ctx.grid.items_of("pap")[0] if not ctx.grid.items_of("pap").is_empty() else ctx.grid.items_of("machine")[0]
	await tp(m["pos"] + m["facing"] * 1.7)
	look_at(m["pos"] + Vector3.UP * 1.2)
	await wait(0.4)
	print("[hands] wash: ", says())
	await shot("wash")
	await keys.tap("interact")
	check(await until(func() -> bool: return (ctx.me["weapons"] as Array).any(func(w: Dictionary) -> bool: return w.get("pap", false)), 1.5), "one press, washed, and still in my hands")
	check(not ctx.menu_open() and ctx.player.locked(), "nothing opened")

func _press(what: String, id: String) -> void:
	var had: Array = guns()
	await keys.tap("interact")
	var ok: bool = await until(func() -> bool: return guns().has(id), 1.0)
	check(ok and guns().size() == had.size() and not ctx.menu_open(), "one press at %s: %s, then %s" % [what, had, guns()])
