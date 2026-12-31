extends TestCase
## What tools/maps and the validator learned for maps with real storeys (Soggy Bottom Resort).

func _two(edge_low: String = "rail", edge_high: String = "rail") -> Dictionary:
	return {"size": [12, 8], "rooms": {"low": {"h": 0, "ceil": 3.7, "rects": [[1, 1, 10, 6]]},
		"deck": {"h": 4, "ceil": 9, "edge": edge_low, "rects": [[1, 1, 5, 6]]}, "top": {"h": 8, "ceil": 5, "edge": edge_high, "rects": [[6, 1, 10, 6]]}, "far": {"h": 4, "ceil": 3.7, "rects": [[6, 1, 10, 6]]}},
		"edges": [{"kind": "open", "line": [6, 1, 6, 7], "y": 4}], "spawns": {"players": [[2, 2]]}}

## Two floors with rails next to each other: the rail belongs on the upper one. It used to stand on the lower one, across an open arch.
func test_rail_on_the_upper_floor() -> void:
	var g := MapGrid.compile(_two())
	ok(not g.blocked(Vector3(12, 4, 5), 0.4), "the arch on the first floor is open")
	ok(g.ray(Vector3(11, 4.5, 5), Vector3.RIGHT, 3.0) > 2.9, "nothing at knee height either")
	ok(g.ray(Vector3(15, 8.5, 5), Vector3.LEFT, 6.0) < 3.0, "the rail is up there")

func test_nav_and_bodies_agree() -> void:
	for id: String in ["classic", "big", "resort"]:
		var v := MapValidator.new()
		var w := MapWalk.new()
		w.setup(Layout.roll(MapLoader.read(id), 4).patched())
		v._check_steps(w)
		eq(v.errors.keys(), [], id)

## 1.6 stored in 32 bits is a little more than 1.6: a drop counted as a climb and nobody could get off a ledge.
func test_drops_are_ways() -> void:
	var m: Dictionary = {"size": [8, 4], "rooms": {"a": {"h": 0, "ceil": 8, "rects": [[1, 1, 6, 2]]}}, "plats": [{"x0": 1, "z0": 1, "x1": 2, "z1": 2, "h": 3}], "spawns": {"players": [[1, 1]]}}
	var w := MapWalk.new()
	w.setup(m)
	var low: int = w.grid.node_at(Vector3(11, 0, 3))
	ok(w.there[low] == 1, "down is walking")
	ok(w.back[low] == 0, "up is not, for people")
	m["links"] = [{"kind": "ladder", "from": [7, 0, 3], "to": [5, 3, 3], "who": "zombies"}]
	w = MapWalk.new()
	w.setup(m)
	ok(w.back[low] == 0, "a ladder for zombies is none for people")
	m["links"][0]["who"] = "all"
	w = MapWalk.new()
	w.setup(m)
	ok(w.back[low] == 1, "a ladder for all is")

func test_harmless() -> void:
	var w := MapWalk.new()
	w.setup({"size": [9, 5], "rooms": {"a": {"h": 0, "ceil": 5, "rects": [[1, 1, 3, 3], [4, 2, 4, 2], [5, 1, 7, 3]]}}, "spawns": {"players": [[1, 1]]}})
	ok(w.harmless(w.grid.node_at(Vector3(5, 0, 3))), "there is room round it")
	ok(not w.harmless(w.grid.node_at(Vector3(9, 0, 5))), "the only way through")

## 13 groups: a roll must not try every combination before it finds out that two picks do not go together.
func test_roll_speed() -> void:
	var m: Dictionary = MapLoader.read("resort")
	var t: int = Time.get_ticks_msec()
	for s: int in 100:
		Layout.roll(m, s, {"pool": "frozen"})
	ok(Time.get_ticks_msec() - t < 3000, "100 rolls took %d ms" % (Time.get_ticks_msec() - t))

func test_validator_notices() -> void:
	var breaks: Dictionary = {
		"box0 hangs in door": {"op": "set", "in": "items", "id": "box0", "v": {"room": "lobby", "cx": 21, "cz": 19, "fx": 0, "fz": 1}},
		"hangs in window w_lobby_2": {"op": "set", "in": "items", "id": "perk_revive", "v": {"room": "lobby", "cx": 24, "cz": 27, "fx": 0, "fz": -1}},
		"room sign: ": {"op": "add", "to": "edges", "rows": [{"kind": "wall", "line": [2, 19, 13, 19], "y": 8.4}, {"kind": "wall", "line": [13, 19, 13, 21], "y": 8.4}, {"kind": "wall", "line": [2, 21, 13, 21], "y": 8.4}]},
	}
	for want: String in breaks:
		var m: Dictionary = _first(MapLoader.read("resort"))
		Layout.new()._edit(m, breaks[want])
		var v := MapValidator.new()
		v.sample = 0
		var r: Dictionary = v.run(m)
		ok(r["errors"].keys().any(func(e: String) -> bool: return e.contains(want)), "should complain '%s', said %s" % [want, r["errors"].keys()])

static func _first(m: Dictionary) -> Dictionary:
	var fix := {"rules": []}
	for g: Dictionary in m["variants"]:
		fix[g["id"]] = g["options"][0]["id"]
	m = Layout.roll(m, 1, fix).patched()
	m["variants"] = []
	return m

func test_preview_has_storeys() -> void:
	eq(MapPreview.images(_first(MapLoader.read("resort"))).size(), 4, "cellar, ground, first floor, roof")

## A wall next to a ramp reaches down to the lower end of the ramp's slab: no slit to shoot or blip through.
func test_no_slit_next_to_a_ramp() -> void:
	var g := MapGrid.compile(Layout.roll(MapLoader.read("resort"), 1, {"doors": "shut"}).patched())
	for z: int in 20:                      # along the stairs to the balcony, from the ballroom side into the hall
		for y: float in [0.4, 0.8, 1.15, 1.4, 2.0, 2.6]:
			var from := Vector3(63.0, y, 8.2 + z * 0.4)
			ok(g.ray(from, Vector3(-1, 0, 0), 9.0) < 5.2, "from the ballroom at %s" % from)

## Sweep the seam even when it is several purchases away from spawn. Test a
## drop, a jump over a low guard and a gate on a floor above a second room.
func test_paid_boundaries() -> void:
	var m := {"size": [9, 7], "rooms": {
		"floor": {"h": 0, "ceil": 4, "rects": [[1, 1, 7, 5]]},
		"a": {"h": 4, "ceil": 4, "rects": [[1, 1, 3, 5]]},
		"b": {"h": 4, "ceil": 4, "rects": [[4, 1, 7, 5]]}},
		"doors": [{"id": "d", "a": "a", "b": "b", "cost": 1000, "line": [4, 2, 4, 3], "y": 4}],
		"edges": [], "spawns": {"players": [[2, 2, 0]]}}
	var v := MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	eq(v.errors.keys(), [], "a door with walls either side")
	for kind: String in ["open", "rail"]:
		m.edges = [{"kind": kind, "line": [4, 3, 4, 4], "y": 4}]
		v = MapValidator.new()
		v._check_junctions(MapGrid.compile(m))
		ok(str(v.errors.keys()).contains("free crossing"), kind + " beside an upstairs gate")
		eq(str(v.errors.keys()).contains("rail on level floor"), kind == "rail", "rail on level floor")
	m.doors.clear()
	m.rooms.b.access = "a"
	m.edges[0].kind = "open"
	v = MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	ok(str(v.errors.keys()).contains("unframed opening"), "a free route still wants an arch")
	m.edges[0].h = 2.8
	v = MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	eq(v.errors.keys(), [], "a framed free route")
	m.rooms.erase("b")
	m.rooms.floor.ceil = 8
	v = MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	ok(str(v.errors.keys()).contains("free crossing"), "drop from a into the unpaid room below")
	m.edges[0].kind = "rail"
	m.edges[0].h = 1.0
	v = MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	ok(str(v.errors.keys()).contains("free crossing"), "a low rail still allows a jump into the unpaid room")
	m.edges[0].h = 3.7
	v = MapValidator.new()
	v._check_junctions(MapGrid.compile(m))
	eq(v.errors.keys(), [], "the tall guard seals the drop")

func test_repair_window_depth() -> void:
	for id: String in ["classic", "big", "resort"]:
		var g := MapGrid.compile(MapLoader.read(id))
		for w: Dictionary in g.windows.values():
			if w.has("pocket"):
				var depth: float = (w.face - w.out).dot(w.dir)
				ok(depth > 0.5 and depth + 0.5 < w.pocket, "%s %s zombie fits inside pocket" % [id, w.id])
