extends TestCase
## Layout rolls and the validator that guards them.

func _tiny() -> Dictionary:
	return {"size": [12, 6], "bodies": false, "rooms": {"a": {"h": 0, "ceil": 5, "rects": [[1, 1, 5, 4]]}, "b": {"h": 0, "ceil": 5, "rects": [[6, 1, 10, 4]]}},
		"doors": [{"id": "d", "a": "a", "b": "b", "line": [6, 2, 6, 3], "cost": 1000}],
		"windows": [{"id": "w1", "x": 5, "z": 1, "dx": 1, "dz": 0, "room": "b"}],
		"items": [{"id": "x", "kind": "box", "cx": 1, "cz": 1, "fx": 1, "fz": 0}], "spawns": {"players": [[2, 2]]},
		"variants": [
			{"id": "p", "options": [{"id": "one", "w": 1}, {"id": "two", "w": 1, "not": ["q.b"]}]},
			{"id": "q", "options": [{"id": "a", "w": 1}, {"id": "b", "w": 5}, {"id": "c", "w": 1, "needs": ["p.two"]}]}]}

func test_same_seed_same_layout() -> void:
	for id: String in ["classic", "big"]:
		var m: Dictionary = MapLoader.read(id)
		ok(m["variants"].size() >= 3, id + " has at least 3 groups")
		var kinds: Dictionary = {}
		for s: int in 40:
			var a := Layout.roll(m, s)
			var b := Layout.roll(m, s)
			eq(a.picks, b.picks, "%s seed %d" % [id, s])
			var c := Layout.roll(m, 999, a.picks)
			eq(c.picks, a.picks, "picks alone are enough")
			eq(c.flags, a.flags, "flags from picks")
			kinds[str(a.picks)] = true
		ok(kinds.size() > 30, "%s: 40 seeds give %d layouts" % [id, kinds.size()])

func test_needs_and_not() -> void:
	var m: Dictionary = _tiny()
	var seen: Dictionary = {}
	for s: int in 300:
		var p: Dictionary = Layout.roll(m, s, {"rules": []}).picks
		seen[p["p"] + p["q"]] = seen.get(p["p"] + p["q"], 0) + 1
	eq(seen.has("twob"), false, "two excludes b")
	eq(seen.has("onec"), false, "c needs two")
	for k: String in ["onea", "oneb", "twoa", "twoc"]:
		ok(seen.has(k), k + " happens")
	eq(Layout.roll(m, 1, {"q": "c"}).picks["p"], "two", "a fixed pick pulls its needs with it")

func test_original_stays_clean() -> void:
	var m: Dictionary = MapLoader.read("classic")
	var before: String = JSON.stringify(m)
	var g := MapGrid.compile(m)
	Layout.roll(m, 3, {"tunnels": "west", "yard": "scaffold", "first_door": "docks", "rules": ["fog"]}).apply(g)
	ok(JSON.stringify(m) == before, "the map file's dictionary was changed")

func test_edits() -> void:
	var m: Dictionary = MapLoader.read("classic")
	var g := MapGrid.compile(m)
	var off := {"rules": [], "power": "works", "first_door": "shut", "tunnels": "clear", "yard": "dry", "gunwash": "boiler", "altars": "a", "banana": "catwalk"}
	Layout.roll(m, 1, off).apply(g)
	eq(g.is_open("d_docks"), false, "door shut")
	var plain: int = g.items.size()
	Layout.roll(m, 1, off.merged({"first_door": "docks"}, true)).apply(g)
	ok(g.is_open("d_docks") and g.node_at(g.door("d_docks")["pos"]) >= 0, "door starts open")
	Layout.roll(m, 1, off.merged({"first_door": "crypt"}, true)).apply(g)
	eq(int(g.door("d_crypt")["cost"]), 500, "half price")
	Layout.roll(m, 1, off.merged({"tunnels": "west"}, true)).apply(g)
	eq(g.door("d_west"), {}, "a locked door is not for sale")
	ok(g.blockers.has("d_west") and g.blockers.has("bricks_west"), "blockers to draw")
	ok(g.blocked(Vector3(21, 0, 13), 0.4), "bricks are solid")
	g.set_open("bricks_west")
	ok(not g.blocked(Vector3(21, 0, 14), 0.4), "until something opens them")
	Layout.roll(m, 1, off.merged({"yard": "flooded"}, true)).apply(g)
	near(g.water_at(Vector3(39, 0, 45)), 0.3, 0.001, "water in the court")
	eq(g.water_at(Vector3(43, 0, 65)), -INF, "dry in the tavern")
	Layout.roll(m, 1, off.merged({"yard": "scaffold"}, true)).apply(g)
	ok(g.blocked(Vector3(48.4, 0, 47.6), 0.4) and g.decor.size() > 0, "colliders and decor")
	Layout.roll(m, 1, off.merged({"yard": "frozen"}, true)).apply(g)
	eq(g.surfaces.size(), 3, "ice patches")
	Layout.roll(m, 1, off.merged({"gunwash": "docks"}, true)).apply(g)
	eq(g.items.size(), plain + 1, "one more machine")
	eq(g.item("pap_x").get("room"), "docks", "in the docks")
	var works: Vector3 = g.item("power")["pos"]
	Layout.roll(m, 1, off.merged({"power": "ward"}, true)).apply(g)
	eq(g.item("power")["room"], "asylum", "lever moved")
	ok(works.distance_to(g.item("power")["pos"]) > 10.0, "far")
	Layout.roll(m, 1, off.merged({"rules": ["inflation", "power_on"]}, true)).apply(g)
	near(g.flags.get("price_mul", 0.0), 1.5, 0.001, "house rule flags")
	eq(g.flags.get("power_on"), true, "power on")

func test_thin_window_and_door() -> void:
	var g := MapGrid.compile(_tiny())
	var eye := Vector3(15, 1.5, 3)
	near(g.ray(eye, Vector3.LEFT, 30), 13.0, 0.001, "through a window between two rooms")
	near(g.ray(Vector3(15, 3, 3), Vector3.LEFT, 30), 15 - 12.15, 0.001, "over the hole there is wall")
	ok(g.blocked(Vector3(12, 0, 3), 0.3), "nobody walks through it")
	near(g.ray(Vector3(15, 1, 5), Vector3.LEFT, 30), 15 - 12.15, 0.001, "door shut")
	eq(g.ray_hit(Vector3(15, 1, 5), Vector3.LEFT, 30).get("id"), "d", "which door")
	g.set_open("d")
	near(g.ray(Vector3(15, 1, 5), Vector3.LEFT, 30), 13.0, 0.001, "door open")
	near(g.ray(Vector3(15, 3.5, 5), Vector3.LEFT, 30), 15 - 12.15, 0.001, "wall over the door")

## Every pair of options on both maps. The full sample runs in tools/maps/validate.sh.
func test_maps_are_valid() -> void:
	for id: String in ["classic", "big"]:
		var v := MapValidator.new()
		v.sample = 0
		var r: Dictionary = v.run(MapLoader.read(id))
		ok(r["errors"].is_empty(), MapValidator.text(r))

## A validator that never complains proves nothing: break the map and see.
func test_validator_notices() -> void:
	var breaks: Dictionary = {
		"no power can be reached": {"op": "drop", "from": "items", "id": "power"},
		"cannot be reached on foot": {"op": "door", "id": "d_docks", "locked": true},
		"alt_ice: nowhere to stand": {"op": "add", "to": "colliders", "rows": [{"at": [21, 0, 44.4], "r": 0.7, "h": 2}]},
		"power is needed but can only be reached with Blip": {"op": "set", "in": "items", "id": "power", "v": {"cx": 28, "cz": 24, "blip": true}},
		"are in the same place": {"op": "set", "in": "items", "id": "power", "v": {"cx": 17, "cz": 33, "fx": 1, "fz": 0}},
		"way out with every door bought": {"op": "door", "id": "d_west", "locked": true},
		"zombies cannot reach the players": {"op": "add", "to": "blockers", "rows": [{"id": "b", "x0": 9, "z0": 13, "x1": 9, "z1": 13}, {"id": "b2", "x0": 8, "z0": 12, "x1": 8, "z1": 12}, {"id": "b3", "x0": 10, "z0": 12, "x1": 10, "z1": 12}]},
	}
	for want: String in breaks:
		var m: Dictionary = MapLoader.read("classic")
		var fix := {"rules": []}
		for g: Dictionary in m["variants"]:
			fix[g["id"]] = g["options"][0]["id"]
		m = Layout.roll(m, 1, fix).patched()
		m["variants"] = []
		var l := Layout.new()
		l._edit(m, breaks[want])
		if want.begins_with("cannot"):
			for d: String in ["d_works"]:
				l._edit(m, {"op": "door", "id": d, "locked": true})
		var v := MapValidator.new()
		v.sample = 0
		var r: Dictionary = v.run(m)
		ok(r["errors"].keys().any(func(e: String) -> bool: return e.contains(want)), "should complain '%s', said %s" % [want, r["errors"].keys()])
