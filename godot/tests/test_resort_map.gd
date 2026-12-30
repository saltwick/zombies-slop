extends TestCase
## Soggy Bottom Resort: what docs/RESORT.md promises.

func _roll(seed_: int, picks: Dictionary = {}) -> MapGrid:
	return MapGrid.compile(Layout.roll(MapLoader.read("resort"), seed_, picks).patched())

func test_size_and_storeys() -> void:
	var g: MapGrid = _roll(1)
	ok(g.node_count() < 3500, "%d nodes" % g.node_count())
	var heights: Dictionary = {}
	for r: String in g.rooms:
		if not g.rooms[r].get("apart", false):
			heights[roundi(float(g.rooms[r]["h"]) / 4.0)] = true
	eq(heights.size(), 4, "cellar, ground, first floor, roof")
	var over: int = 0
	for i: int in g.cell_count.size():
		over += 1 if g.cell_count[i] > 1 else 0
	ok(over > 300, "%d cells have a floor over a floor" % over)

func test_everything_is_there() -> void:
	var g: MapGrid = _roll(1)
	var kinds: Dictionary = {}
	for it: Dictionary in g.items.values():
		kinds[it["kind"]] = kinds.get(it["kind"], 0) + 1
	for k: String in ["wallbuy", "perk", "altar", "box", "bench", "tutor", "machine", "power", "portal", "shrine", "dial", "goose", "toilet", "case", "banana", "exit", "bar", "slots"]:
		ok(kinds.has(k), "no " + k)
	eq(kinds["altar"], 6, "altars")
	eq(kinds["dial"], 4, "dials")
	eq(kinds["perk"], 9, "snack stalls")
	eq((g.quest["clues"] as Array).size(), 4, "clues")
	ok((g.quest["runes"] as Array).size() >= 10, "more places for flip-flops than flip-flops")

func test_variants() -> void:
	var m: Dictionary = MapLoader.read("resort")
	ok(m["variants"].size() >= 8, "%d groups" % m["variants"].size())
	var solid: Dictionary = {}
	var schools: Dictionary = {}
	for s: int in 400:
		var l := Layout.roll(m, s)
		ok(Layout.valid(m, l.picks), "seed %d" % s)
		var key: Dictionary = l.picks.duplicate()
		key.erase("rules")
		solid[str(key)] = true
		for sch: String in l.patched()["schools"]["offered"]:
			schools[sch] = schools.get(sch, 0) + 1
	ok(solid.size() > 390, "400 seeds, %d different resorts" % solid.size())
	eq(schools.size(), 6, "every school turns up")
	for sch: String in schools:
		eq(schools[sch], 400, sch + " is always somewhere")

## First door by round 2: 500 to start with, a solo player earned 735 to 910 in round 1 (tools/maps/playtest.gd --poor).
func test_first_door_is_cheap() -> void:
	var g: MapGrid = _roll(1)
	var out: Array = g.doors.values().filter(func(d: Dictionary) -> bool: return d["a"] in ["lobby", "mezz"] or d["b"] in ["lobby", "mezz"])
	ok(out.size() >= 4, "%d doors out of the lobby" % out.size())
	ok(out.filter(func(d: Dictionary) -> bool: return int(d["cost"]) <= 750).size() >= 2, "two of them cheap")

## Nothing in this map is a way to the power for free, not even the lift shaft.
func test_power_has_a_price() -> void:
	for picks: Dictionary in [{"power": "pump", "lift": "open"}, {"power": "pump", "lift": "shut"}, {"power": "roof"}, {"power": "stage"}]:
		var g: MapGrid = _roll(3, picks.merged({"doors": "shut"}))
		var nav := Nav.new()
		nav.setup(g)
		var power: int = nav.standing(g.items["power"]["node"])
		ok(not nav.reachable(power), "%s: shut away" % picks)

## A runner follows the flow field from every way in to every cell. The spawner never uses one more than 40 cells away.
func test_zombies_get_everywhere() -> void:
	for picks: Dictionary in [{}, {"bridge": "broken", "chandelier": "crashed", "closed": "skybridge", "pool": "flooded"}]:
		var g: MapGrid = _roll(2, picks)
		for d: String in g.doors:
			g.set_open(d)
		var nav := Nav.new()
		nav.setup(g)
		var ins: Array = g.windows.values().map(func(w: Dictionary) -> int: return w["node"])
		for r: Dictionary in g.spawns["ground"]:
			if not g.rooms[r["room"]].get("apart", false):
				ins.append(r["node"])
		for n: int in range(0, g.node_count(), 7):
			if g.rooms[g.node_room(n)].get("apart", false) or nav.standing(n) != n:
				continue
			var least: float = INF
			for i: int in ins:
				var d: float = nav.dist(n, nav.standing(i))
				if d == INF:
					ok(false, "no way from %s to %s" % [g.node_center(i), g.node_center(n)])
					break
				least = minf(least, d)
			# in path cost: a step is 1, a climb of 4 m is 15. The Neon Sign is off every path, that is its charm
			ok(least < (33.0 if g.node_room(n) == "sign" else 18.0), "%s %s: the nearest way in is %.0f steps off" % [g.node_room(n), g.node_center(n), least])

func test_field_speed() -> void:
	var g: MapGrid = _roll(1)
	for d: String in g.doors:
		g.set_open(d)
	var nav := Nav.new()
	nav.setup(g)
	var t: int = Time.get_ticks_usec()
	var n: int = 0
	for i: int in range(0, g.node_count(), 25):
		nav.field(i)
		n += 1
	var ms: float = (Time.get_ticks_usec() - t) / 1000.0 / n
	print("      %d nodes, a flow field takes %.2f ms" % [g.node_count(), ms])
	ok(ms < 6.0, "%.2f ms" % ms)

# ---- water, ice and fire that come with the map (sim/surfaces.gd, sim/surface_pools.gd)
func _sim(picks: Dictionary) -> Sim:
	var sim := Sim.new()
	sim.layout_picks = picks.merged({"rules": []})
	sim.setup({"map": "resort", "seed": 4, "dev": true})
	sim.join({"t": "join", "name": "A", "color": 0, "token": ""})
	sim.start()
	sim.hold_rounds = true
	return sim

func _wet_after(sim: Sim, at: Vector3) -> bool:
	var z: Zom = sim.add_zombie("brute", at, 0.0)
	z.stun_t = sim.now + 99.0
	for i: int in 14:
		sim.step(0.05)
	return sim.status.call("has", z, "wet")

func test_wet_places() -> void:
	var sim: Sim = _sim({"pool": "flooded", "cellar": "flooded"})
	for at: Vector3 in [Vector3(7, -0.5, 21), Vector3(43, -1.6, 23), Vector3(37, -4, 41), Vector3(67, 7.5, 45), Vector3(13, 3.5, 47)]:
		ok(_wet_after(sim, at), "%s in %s is wet" % [at, sim.grid.room_at(at)])
	for at: Vector3 in [Vector3(31, 0, 33), Vector3(41, 0, 51)]:
		ok(not _wet_after(sim, at), "%s is dry" % at)
	sim.dispose()

func test_start_patches() -> void:
	var sim: Sim = _sim({"slide": "waxed", "cellar": "fire", "pool": "frozen"})
	for row: Array in [[Vector3(17, 8.0, 23), "ice"], [Vector3(23, -4, 43), "fire"], [Vector3(37, -0.35, 15), "ice"]]:
		ok(sim.surfaces.call("kind_at", row[0], row[1]) != null, "%s at %s" % [row[1], row[0]])
	sim.dispose()

func test_lightning_in_the_river() -> void:
	var sim: Sim = _sim({})
	var p: SimPlayer = sim.players.values()[0]
	var at := Vector3(7, -0.5, 21)
	sim.surfaces.call("touch", at, 1.5, "shock", p)
	ok(sim.surfaces.call("kind_at", at, "live_water") != null, "a live patch")
	ok(sim.surfaces.call("kind_at", Vector3(7, -0.5, 9), "live_water") == null, "not the whole river")
	sim.dispose()

## With every door shut there is one way into the next area without paying: a Blip through the lobby windows. No rail to hop over, no slit.
func test_doors_are_worth_their_money() -> void:
	var m: Dictionary = Layout.roll(MapLoader.read("resort"), 1, {"lift": "open", "bridge": "broken", "doors": "shut"}).patched()
	var ways: PackedStringArray = load("res://tools/maps/leaks.gd").find(m, 5.0)    # the tool itself looks at the whole 14 m, that takes half a minute
	ok(ways.size() <= 2, "there and back: %s" % ways)
	for w: String in ways:
		ok(w.begins_with("Blip") and w.contains("hall") and w.contains("lobby"), w)

## Somebody who gets in there anyway is not safe: the windows of that area wake up.
func test_no_hiding_behind_a_shut_door() -> void:
	var sim := Sim.new().setup({"map": "resort", "seed": 3, "dev": true, "layout": {"doors": "shut"}})
	var p: SimPlayer = sim.join({"t": "join", "name": "Astray", "color": 0, "token": ""})
	sim.start()
	var spawner: Variant = sim.module("spawner")
	for at: Vector3 in [Vector3(69, 0, 9), Vector3(67, 8, 33), Vector3(9, -4, 51)]:
		p.pos = at
		p.node = sim.grid.node_at(at)
		ok(not sim.nav.reachable(p.node), "%s is behind a shut door" % at)
		for i: int in 10:
			var s: Variant = spawner.spawn_point("walker")
			ok(s != null and sim.nav.dist(p.node, s.node) < 40.0, "a zombie comes to %s" % at)
	sim.dispose()

## Furniture belongs to its own storey. The view hides rooms out of sight and used to hide the arcade's cabinets with the laundry below.
func test_furniture_is_on_its_storey() -> void:
	var g: MapGrid = _roll(1)
	var seen: Dictionary = {}
	for p: Dictionary in g.props:
		seen[g.node_room(g.node_at(p["pos"] + Vector3.UP * float(p["h"]))) + " " + str(p["kind"])] = true
	for want: String in ["arcade game", "spa vat", "lobby bar", "laundry washer", "buffet bar", "roof bar"]:
		ok(seen.has(want), "%s, there is %s" % [want, seen.keys()])
