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
	eq(kinds["altar"], 6, "six school altars")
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
	var out: Array = g.doors.values().filter(func(d: Dictionary) -> bool: return "lobby" in [d.a, d.b])
	eq(out.size(), 3, "arcade, pool and paid gallery")
	ok(out.filter(func(d: Dictionary) -> bool: return int(d["cost"]) <= 750).size() >= 2, "two of them cheap")

## The Laundry gate used to be at the end of a two-cell blind spur. Close the
## entrance to the spur and leave the collectible below its landing accessible.
func test_laundry_gate_guards_the_landing() -> void:
	var g := _roll(1, {"rules": [], "power": "pump"})
	var nav := Nav.new()
	nav.setup(g)
	var top := g.node_at(Vector3(5, 0, 39))
	var below := g.node_at(Vector3(5, -4, 39))
	eq(g.node_room(top), "stairs_w", "paid landing")
	eq(g.node_room(below), "laundry", "room for the rune below")
	g.set_open("d_arcade")
	nav.refresh()
	ok(not nav.reachable(top), "no dead end before buying the stairs")
	var cabinet := Vector3(13, 1.9, 43)
	var landing := Vector3(5, 0, 39)
	ok(not AbilityRules.blip_fair(g, cabinet, landing, 14.0), "no free Blip from a cabinet to the stairs")
	ok(not AbilityRules.blip_fair(g, landing, cabinet, 14.0), "no free Blip out of the Laundry")
	g.set_open("d_laundry")
	nav.refresh()
	ok(nav.reachable(top) and nav.reachable(below), "stairs reach both floors")
	g.set_open("d_pump_w")
	nav.refresh()
	ok(nav.reachable(nav.standing(g.items["power"].node)), "pump reached on the west route")
	eq(int(g.doors.d_arcade.cost + g.doors.d_laundry.cost + g.doors.d_pump_w.cost), 2500, "west route price")

## Nothing in this map is a way to the power for free, not even the lift shaft.
func test_power_has_a_price() -> void:
	for picks: Dictionary in [{"power": "pump", "lift": "open"}, {"power": "pump", "lift": "shut"}, {"power": "roof"}, {"power": "stage"}]:
		var g: MapGrid = _roll(3, picks)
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

## With every door shut even the open lift stays behind the paid gallery.
func test_doors_are_worth_their_money() -> void:
	var m: Dictionary = Layout.roll(MapLoader.read("resort"), 1, {"lift": "open", "bridge": "broken"}).patched()
	var ways: PackedStringArray = load("res://tools/maps/leaks.gd").find(m, 5.0)    # the tool itself looks at the whole 14 m, that takes half a minute
	ok(ways.is_empty(), "no free doorway or Blip: %s" % ways)

func test_lift_ladder() -> void:
	var g := _roll(5, {"lift": "open"})
	var m := Mover.new()
	m.grid = g
	m.stats = Stats.new()
	m.extra = MapMotion.of(g)
	m.place(Vector3(27, -4, 53))
	m.yaw = PI * 0.5
	m.fwd = 1.0
	for i: int in 140:
		m.step(1.0 / 60.0)
	eq(g.room_at(m.pos), "spa", "return to the spa without money or mana, at %s" % m.pos)
	ok(not g.is_open("d_lift"), "the Pump Room is still paid")
	eq(MapMotion.of(_roll(5, {"lift": "shut"})).ladders.size(), 0, "no ladder into a sealed ceiling")

## Somebody who gets in there anyway is not safe: the windows of that area wake up.
func test_no_hiding_behind_a_shut_door() -> void:
	var sim := Sim.new().setup({"map": "resort", "seed": 3, "dev": true})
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

func test_staff_and_slide_tickets() -> void:
	var map := MapLoader.read("resort")
	for route: Array in [
		[["d_pool", "d_ball"], "d_balcony", Vector3(73, 4, 21), Vector3(73, 4, 27)],
		[["d_pool", "d_kitchen"], "d_service", Vector3(63, 4, 39), Vector3(63, 4, 33)],
		[["d_pool", "d_staff"], "d_roof", Vector3(63, 4, 35), Vector3(77, 8, 35)],
		[["d_arcade", "d_arc_river"], "d_launch", Vector3(11, 7.5, 27), Vector3(41, 0, 35)]
	]:
		var m := Layout.roll(map, 5, {"bridge": "whole", "closed": "none", "slide": "runs", "rules": []}).patched()
		for d: Dictionary in m.doors:
			d.open = route[0].has(d.id)
		var w := MapWalk.new()
		w.setup(m, false)
		var gate: String = route[1]
		ok(w.there[w.grid.node_at(route[2])] == 1, "can approach " + gate)
		ok(w.there[w.grid.node_at(route[3])] == 0, "no way around " + gate)
		for d: Dictionary in m.doors:
			if gate == d.id:
				d.open = true
		w.setup(m, false)
		ok(w.there[w.grid.node_at(route[3])] == 1, "purchase connects both sides of " + gate)

func test_walk_through_bought_junctions() -> void:
	var sim := _sim({"closed": "none", "chandelier": "up"})
	var p: SimPlayer = sim.players.values()[0]
	for id: String in ["d_balcony", "d_service", "d_launch", "d_roof"]:
		var door: Dictionary = sim.grid.doors[id]
		var at: Vector3 = door.pos
		var dir: Vector3 = door.dir
		p.pos = at - dir
		p.pos.y = sim.grid.floor_at(p.pos)
		p.points = 5000
		sim.now += 1.0
		ok(sim.grid.blocked(at, 0.4), "closed " + id)
		sim.module("shop").call("use", p, id)
		eq(p.points, 5000 - int(door.cost), "charged once at " + id)
		for side: int in [-1, 1]:
			var m := Mover.new()
			m.grid = sim.grid
			m.stats = Stats.new()
			var start := at - dir * side * 1.5
			start.y = sim.grid.floor_at(start)
			m.place(start)
			m.yaw = atan2(-dir.x * side, -dir.z * side)
			m.fwd = 1.0
			for i: int in 44:
				m.step(1.0 / 60.0)
			ok((m.pos - at).dot(dir) * side > 0.5, "walked through %s from %s to %s" % [id, start, m.pos])
	sim.dispose()
