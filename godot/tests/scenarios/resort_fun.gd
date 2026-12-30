extends Scenario
## The rooftop bar and the slot machines, played with real key presses. Pictures in .shots/resort_fun.
## tools/run.sh --scenario=resort_fun --port=8281 [--part=bar|slots]     with --guests=1 it waits for tests/scenarios/resort_fun_guest.gd before the jackpot.

func options() -> Dictionary:
	return {"map": "resort", "difficulty": "normal", "seed": 5, "round": 1}

func _bar() -> Dictionary:
	return ctx.G["bar"]["roof_bar"]

func _reel(id: String) -> Dictionary:
	return ctx.G["reels"][id]

func run(_c: Ctx) -> void:
	ctx.player.auto = true
	dev("calm", {"on": true})
	dev("god")
	dev("points", {"n": 20000})
	dev("doors")
	dev("power")
	await wait(1.0)
	if Args.text("part", "bar") == "bar":
		await _the_bar()
	if Args.text("part", "slots") == "slots":
		await _the_slots()

func _the_bar() -> void:
	dev("drink", {"id": "sea_legs"})
	await tp(Vector3(71, 8, 41.2), 0.0)
	look_at(Vector3(71, 9.7, 39.05))
	await wait(1.2)
	check(ctx.interact.target.get("id", "") == "roof_bar", "the bar is what F would use: %s" % [ctx.interact.target.get("id", "")])
	await shot("1_bar_offer")
	var had: int = int(ctx.me["points"])
	await press("interact")
	await wait(0.35)
	await shot("2_glass_in_hand")
	await wait(0.4)
	await shot("3_drinking")
	await wait(2.4)
	check(int(ctx.me["points"]) == had - 750, "750 paid (%d)" % (had - int(ctx.me["points"])))
	check(str(_bar()["drink"]) != "sea_legs", "the bar turned to %s" % _bar()["drink"])
	near_check(ctx.stats.value("move_speed", 1.0), 1.3, "my client moves faster too")
	await shot("4_after_buying")
	dev("drink", {"id": "nightcap"})
	await wait(2.2)
	await press("interact")
	await wait(3.6)
	check((ctx.me["drinks"] as Array).size() == 2, "two drinks at once: %s" % [ctx.me["drinks"]])
	await shot("5_two_drinks")
	hold("score", true)
	await wait(0.6)
	await shot("6_tab")
	hold("score", false)
	dev("drink", {"id": "sea_legs"})
	await wait(2.2)
	await _on_the_run(Vector3(72.6, 8, 41.2), Vector3(71, 9.7, 39.05), "drinking")
	await tp(Vector3(71, 8, 41.2), 0.0)
	for id: String in Data.t("drinks"):
		dev("drink", {"id": id})
		await wait(0.1)
	await wait(2.2)
	camera(Vector3(72.6, 10.5, 41.4), Vector3(71, 9.4, 39.05), 45.0)
	await wait(0.3)
	await shot("7_turntable")
	camera(Vector3.INF)

## One press while running past: I keep my speed and no page opens.
func _on_the_run(from: Vector3, at: Vector3, what: String) -> void:
	await tp(from, 0.0)
	look_at(at)
	await wait(0.4)
	hold("move_left", true)
	await wait(0.12)
	var sold: Array = []
	for ev: String in ["bar", "slot"]:
		ctx.on(ev, func(e: Dictionary) -> void:
			if e.get("a", "pull") == "pull":
				sold.append(e))
	print("[scenario] target ", ctx.interact.target.get("id", ""))
	await press("interact")
	var a: Vector3 = ctx.player.pos
	await wait(0.4)
	var went: float = a.distance_to(ctx.player.pos)
	hold("move_left", false)
	check(sold.size() == 1, "%s: bought on the run" % what)
	check(went > 1.2, "%s: %.1f m on in 0.4 s" % [what, went])
	check(not ctx.menu_open(), "%s: no page" % what)

## Running up to a gun on the floor: one press, no question.
func _a_gun() -> void:
	dev("give", {"w": "ak"})
	dev("give", {"w": "smg"})
	await wait(0.6)
	var mine: Array = (ctx.me["weapons"] as Array).map(func(w: Dictionary) -> String: return str(w["id"]))
	var guns: Array = (ctx.G["drops"] as Array).filter(func(d: Dictionary) -> bool: return d["kind"] == "gun" and not mine.has(d["w"]))
	check(not guns.is_empty(), "a gun to pick up")
	if guns.is_empty():
		return
	var g: Dictionary = guns[0]
	await tp(g["pos"] + (Vector3(24, 0, 44) - g["pos"]).normalized() * 1.6, 0.0)
	look_at(g["pos"] + Vector3.UP * 0.5)
	await wait(0.5)
	check(ctx.interact.target.get("type", "") == "gun", "F would take it: %s" % [ctx.interact.target.get("prompt", {})])
	await shot("14_gun_on_the_floor")
	var want: String = str(ctx.interact.target.get("id", ""))
	await press("interact")
	await wait(0.5)
	check((ctx.G["drops"] as Array).all(func(d: Dictionary) -> bool: return "gun:%d" % int(d["id"]) != want), "one press took it, now holding %s" % ctx.me["weapons"][int(ctx.me["cur"])]["id"])
	check(not ctx.me.has("offer") and not ctx.menu_open(), "no menu")
	await shot("15_gun_taken")

func near_check(a: float, b: float, what: String) -> void:
	check(absf(a - b) < 0.01, "%s: %.2f" % [what, a])

func _the_slots() -> void:
	await tp(Vector3(23.1, 0, 40.7), 0.0)
	look_at(Vector3(23, 1.45, 38.6))
	await wait(1.0)
	await shot("8_slots_idle")
	check(str(ctx.interact.target.get("id", "")).begins_with("slots"), "a slot machine is in reach: %s" % ctx.interact.target.get("id", ""))
	var id: String = str(ctx.interact.target.get("id", "slots0"))
	var had: int = int(ctx.me["points"])
	await press("interact")
	await wait(0.75)
	await shot("9_spinning")
	check(await until(func() -> bool: return _reel(id)["s"] == "sad", 6.0), "it lost")
	await wait(0.35)
	await shot("10_lost")
	check(int(ctx.me["points"]) == had - 5, "five points gone, nothing back")
	check((ctx.G["drops"] as Array).is_empty(), "nothing on the floor")
	await wait(1.5)
	if Args.text("guests", "") != "":
		check(await until(func() -> bool: return ctx.players.size() > 0, 40.0), "the guest is here")
		await wait(4.0)
	dev("jackpot")
	look_at(Vector3(23, 1.45, 38.6))
	await wait(0.3)
	await press("interact")
	check(await until(func() -> bool: return _reel(id)["s"] == "spit", 8.0), "jackpot")
	await tp(Vector3(22.4, 0, 44.9) if Args.text("guests", "") == "" else Vector3(25.4, 0, 45.4), 0.0)
	look_at(Vector3(24, 1.2, 39.0))
	await wait(1.6)
	await shot("11_jackpot")
	await wait(2.4)
	camera(Vector3(19.6, 2.3, 43.4), Vector3(23.6, 1.25, 39.6), 70.0)
	await wait(0.4)
	await shot("12_jackpot_wide")
	camera(Vector3.INF)
	var most: int = (ctx.G["drops"] as Array).size()
	print("[scenario] on the floor: ", (ctx.G["drops"] as Array).map(func(d: Dictionary) -> String: return str(d["kind"])))
	check(most >= 8, "%d things lie about" % most)
	check(await until(func() -> bool: return _reel(id)["s"] == "rest", 9.0), "and then it is out of order")
	await _a_gun()
	dev("points", {"n": 100})
	await _on_the_run(Vector3(25.4, 0, 40.8), Vector3(25, 1.45, 38.6), "pulling")
	await tp(Vector3(23.1, 0, 40.7), 0.0)
	look_at(Vector3(23, 1.45, 38.6))
	await wait(0.8)
	await shot("13_out_of_order")
