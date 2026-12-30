extends TestCase
## The rooftop bar: price, rotation, effects that start, refresh, stack and end, and what a late joiner sees.

func _rig(players: int = 1) -> SimRig:
	var map: Dictionary = SimRig.flat_map()
	map["items"] = [{"id": "bar1", "kind": "bar", "room": "hall", "at": [41, 0, 45], "yaw": 0}]
	return SimRig.new(players, map)

func _order(r: SimRig, p: SimPlayer) -> String:
	r.run(3.0)
	var d: String = r.sim.G["bar"]["bar1"]["drink"]
	p.pos = Vector3(41, 0, 46)
	r.sim.message(p, {"t": "use", "id": "bar1"})
	return d

func _has(p: SimPlayer, id: String) -> bool:
	return p.stats.sources.has("drink:" + id)

func test_buying_costs_and_starts_the_effect() -> void:
	var r := _rig()
	r.sim.G["bar"]["bar1"]["drink"] = "sea_legs"
	r.p.points = 749
	_order(r, r.p)
	ok(not _has(r.p, "sea_legs"), "too poor")
	eq(r.p.points, 749, "nothing taken")
	r.p.points = 2000
	_order(r, r.p)
	ok(_has(r.p, "sea_legs"), "it works")
	eq(r.p.points, 1250, "paid once")
	near(r.p.stats.value("move_speed", 1.0), 1.3, 0.001, "faster")
	r.run(88.0)
	ok(_has(r.p, "sea_legs"), "still there after 88 s")
	r.run(3.0)
	ok(not _has(r.p, "sea_legs"), "gone after 90 s")
	near(r.p.stats.value("move_speed", 1.0), 1.0, 0.001, "and no leftovers")
	eq(SimRig.events(r.log, "drink_end").size(), 1, "the player hears about it")
	r.done()

func test_the_bar_turns_and_never_repeats() -> void:
	var r := _rig(2)
	var q: SimPlayer = r.sim.players[2]
	r.p.points = 999999
	q.points = 999999
	var before: String = ""
	var seen: Dictionary = {}
	for i: int in 40:
		var got: String = _order(r, r.p if i % 2 == 0 else q)
		ok(got != before, "a different drink than before")
		ok(r.sim.G["bar"]["bar1"]["drink"] != got, "it turned")
		before = got
		seen[got] = true
	eq(seen.size(), Data.t("drinks").size(), "every drink comes round")
	r.done()

func test_nobody_buys_while_it_turns() -> void:
	var r := _rig(2)
	var q: SimPlayer = r.sim.players[2]
	r.p.points = 5000
	q.points = 5000
	_order(r, r.p)
	q.pos = r.p.pos
	r.sim.message(q, {"t": "use", "id": "bar1"})
	eq(q.points, 5000, "the second one keeps the money")
	eq(q.mem.get("drinks", {}).size(), 0, "and gets no surprise drink")
	r.done()

func test_the_same_again_starts_the_time_anew_and_a_third_pushes_one_out() -> void:
	var r := _rig()
	var bar: SimModule = r.sim.module("bar")
	bar.call("drink", r.p, "bottomless") # 75 s
	r.run(50.0)
	bar.call("drink", r.p, "bottomless")
	r.run(50.0)
	ok(_has(r.p, "bottomless"), "the time began again")
	near(r.p.stats.value("reload_time", 1.0), 0.4, 0.001, "but it does not count twice")
	bar.call("drink", r.p, "brolly")
	ok(_has(r.p, "bottomless") and _has(r.p, "brolly"), "two different ones work together")
	bar.call("drink", r.p, "nightcap")
	ok(not _has(r.p, "bottomless") and _has(r.p, "brolly") and _has(r.p, "nightcap"), "the third pushes out the one with the least time")
	r.done()

func test_round_end_and_death() -> void:
	var r := _rig()
	var bar: SimModule = r.sim.module("bar")
	bar.call("drink", r.p, "nightcap")
	near(r.p.max_hp, 200.0, 0.1, "more health")
	r.run(200.0)
	ok(_has(r.p, "nightcap"), "no clock on this one")
	for m: SimModule in r.sim.modules:
		m.on_round_end(1)
	ok(not _has(r.p, "nightcap"), "over with the round")
	near(r.p.max_hp, 100.0, 0.1, "health back to normal")
	bar.call("drink", r.p, "courage")
	bar.on_player_death(r.p)
	ok(not _has(r.p, "courage"), "death ends it")
	r.done()

func test_late_joiner_sees_the_same_bar() -> void:
	var r := _rig()
	r.p.points = 5000
	var got: String = _order(r, r.p)
	r.run(2.0)
	r.read()
	r.join("Late")
	r.sim.send_state()
	var g: Dictionary = r.read().filter(func(m: Dictionary) -> bool: return m["t"] == "g")[-1]
	eq(g["bar"]["bar1"]["drink"], r.sim.G["bar"]["bar1"]["drink"], "the drink on offer")
	var row: Dictionary = g["players"][0]
	eq(row["drinks"][0][0], got, "and what I had")
	ok(row["fx"].has("drink:" + got), "as an effect source")
	r.done()

func test_every_drink_changes_a_stat_or_reacts() -> void:
	for id: String in Data.t("drinks"):
		var d: Dictionary = Data.row("drinks", id)
		ok(not Effects.of("drink:" + id).is_empty(), id + " does something")
		ok(int(d["cost"]) >= 500 and int(d["cost"]) <= 1500, id + " price")
		ok(float(d["secs"]) == 0.0 or (float(d["secs"]) >= 45.0 and float(d["secs"]) <= 120.0), id + " time")
		ok(not UiData.fill(d).contains("{"), id + " text")
