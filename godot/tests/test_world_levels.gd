extends TestCase
## Rooms over rooms, thin walls, rails, ramps, colliders, links. Map: tools/maps/src/example.map

var g: MapGrid
var nav: Nav

func _load(picks: Dictionary = {}) -> void:
	g = MapGrid.compile({"size": [1, 1], "rooms": {}, "spawns": {}})
	var m: Dictionary = MapLoader.read("res://tests/data/example_map.json")
	m["bodies"] = false # rays and heights of the map itself, test_world_bodies.gd has the machines
	Layout.roll(m, 1, {"bridge": "whole", "store": "shut", "rules": []}.merged(picks, true)).apply(g)
	nav = Nav.new()
	nav.setup(g)

func test_floors() -> void:
	_load()
	eq(g.room_at(Vector3(15, 0, 7)), "hall", "under the bridge")
	eq(g.room_at(Vector3(15, 4, 7)), "bridge", "on the bridge")
	near(g.floor_at(Vector3(15, 0, 7)), 0.0, 0.001, "floor under the bridge")
	near(g.floor_at(Vector3(15, 4.2, 7)), 4.0, 0.001, "floor on the bridge")
	near(g.ceil_at(Vector3(15, 0, 7)), 3.7, 0.001, "the bridge is the ceiling below it")
	near(g.floor_at(Vector3(15, 3.0, 7)), 0.0, 0.001, "falling next to the slab lands below")
	ok(g.node_at(Vector3(15, 0, 7)) != g.node_at(Vector3(15, 4, 7)), "two nodes")
	near(g.floor_at(Vector3(20, 2, 17)), 2.0, 0.001, "half way up the stairs")
	eq(g.ground_at(Vector3(22, 1.2, 11), 0.4), 1.2000000476837158, "you can stand on a barrel")

func test_blocking() -> void:
	_load()
	ok(g.blocked(Vector3(9.8, 0, 5), 0.4), "thin wall from the store side")
	ok(g.blocked(Vector3(10.5, 0, 5), 0.4), "thin wall from the hall side")
	ok(not g.blocked(Vector3(10.56, 0, 5), 0.4), "0.4 + 0.15 away is free")
	ok(g.blocked(Vector3(10, 0, 12), 0.4), "door shut")
	g.set_open("d_store")
	ok(not g.blocked(Vector3(10, 0, 12), 0.4), "door open")
	ok(g.blocked(Vector3(14, 4, 9.8), 0.4), "rail blocks walking")
	ok(not g.blocked(Vector3(14, 4.5, 9.8), 0.4), "rail can be jumped")
	ok(g.blocked(Vector3(15, 2.5, 5.8), 0.4), "head against the side of the bridge")
	ok(not g.blocked(Vector3(15, 0, 5.8), 0.4), "walking in under the bridge")
	ok(g.blocked(Vector3(22.9, 0, 11), 0.4), "barrel")
	ok(not g.blocked(Vector3(10, 4, 7), 0.4), "open edge between loft and bridge")

func test_rays() -> void:
	_load()
	near(g.ray(Vector3(20, 1.5, 5), Vector3.LEFT, 50), 20 - 10.15, 0.001, "thin wall")
	var contact := [g._hit_cell, g._hit_prim, g._hit_kind, g._hit_normal, g._hit_block]
	near(g.trace_ray(Vector3(15, 1.5, 7), Vector3.UP, 50, false), 2.2, 0.001, "worker distance")
	eq([g._hit_cell, g._hit_prim, g._hit_kind, g._hit_normal, g._hit_block], contact, "visibility workers leave the grid alone")
	var rail: Dictionary = g.ray_hit(Vector3(14, 4.6, 7), Vector3.BACK, 50)
	eq(rail.get("kind"), "rail", "under one metre the rail stops it")
	near(rail.get("dist", 0.0), 2.85, 0.001, "rail distance")
	near(g.ray(Vector3(14, 5.2, 7), Vector3.BACK, 50), 11.0, 0.001, "over the rail to the far wall")
	near(g.ray(Vector3(15, 1.5, 7), Vector3.UP, 50), 2.2, 0.001, "underside of the bridge")
	near(g.ray(Vector3(15, 5.5, 7), Vector3.DOWN, 50), 1.5, 0.001, "top of the bridge")
	var barrel: Dictionary = g.ray_hit(Vector3(18, 0.6, 11), Vector3.RIGHT, 50)
	near(barrel.get("dist", 0.0), 3.4, 0.001, "barrel")
	eq(barrel.get("kind"), "prop", "barrel kind")
	ok((barrel["normal"] as Vector3).is_equal_approx(Vector3.LEFT), "barrel normal")
	near(g.ray(Vector3(18, 1.3, 11), Vector3.RIGHT, 50), 12.0, 0.001, "over the barrel")
	var w: Dictionary = g.windows["w1"]
	var eye: Vector3 = w["into"] + Vector3(0, 1.5, 0)
	ok(g.ray(eye, ((w["out"] + Vector3(0, 1.2, 0)) - eye).normalized(), 3.5) >= 3.0, "through the window")
	ok(g.ray(eye + Vector3(0, 1.3, 0), -w["dir"], 5) < 1.01 + 0.001, "not above it")
	var stairs: Dictionary = g.ray_hit(Vector3(20, 6, 17), Vector3.DOWN, 50)
	near(stairs.get("dist", 0.0), 4.0, 0.001, "stairs from above")
	ok((stairs["normal"] as Vector3).y < 0.95, "stairs are steep")

## The exact ray against a dumb fine march that only asks point questions.
func test_ray_against_march() -> void:
	_load({"store": "open"})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var off: int = 0
	for i: int in 400:
		var from: Vector3 = g.node_center(rng.randi() % g.node_count()) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.1, 2.5), rng.randf_range(-0.6, 0.6))
		if _solid(from):
			continue
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()).normalized()
		var got: float = g.ray(from, dir, 30.0)
		var want: float = 0.0
		while want < 30.0 and not _solid(from + dir * want):
			want += 0.01
		if want < got - 0.011 or (want > got + 0.011 and not _solid(from + dir * (got + 0.004)) and not _solid(from + dir * (got + 0.001))):
			off += 1
			ok(false, "ray %s %s: %f, march %f" % [from, dir, got, want])
	eq(off, 0, "rays that differ")

func _solid(p: Vector3) -> bool:
	var i: int = floori(p.z * 0.5) * g.width + floori(p.x * 0.5)
	if p.x < 0 or p.z < 0 or p.x >= g.width * 2.0 or p.z >= g.depth * 2.0 or g.cell_count[i] == 0:
		return not (g.cell_holes.get(i, []) as Array).any(func(b: AABB) -> bool: return b.has_point(p))
	var s: int = g._span_under(i, p.x, p.z, p.y)
	if p.y < g.node_floor(s, p.x, p.z) or p.y > g.span_ceil[s]:
		return true
	for k: int in range(g.cell_prim[i], g.cell_prim[i + 1]):
		var q: int = g.prim_ix[k]
		if g.prim_on[q] and g.prim_flags[q] & MapGrid.PF_SHOT and p.y > g.prim_f[q * 8 + 6] and p.y < g.prim_f[q * 8 + 7] and g._prim_gap2(q, p.x, p.z) <= 0.0:
			return true
	return false

func test_nav() -> void:
	_load()
	var up: int = g.node_at(Vector3(15, 4, 7))
	var under: int = g.node_at(Vector3(15, 0, 7))
	ok(nav.dist(up, under) > 8.0 and nav.dist(up, under) < 40.0, "up to the bridge over the stairs, not through the rail: %f" % nav.dist(up, under))
	var n: int = under
	var climbed: bool = false
	for i: int in 60:
		var to: int = nav.next(up, n)
		climbed = climbed or absf(g.node_center(to).y - g.node_center(n).y) > 1.1
		n = to
		if n == up:
			break
	eq(n, up, "following next arrives")
	ok(not climbed, "over stairs only")
	var store: int = g.node_at(Vector3(5, 0, 5))
	var hall: int = g.node_at(Vector3(13, 0, 13))
	var loft: int = g.node_at(Vector3(3, 4, 12.6))
	ok(nav.dist(hall, store) > 15.0, "door shut: the long way over the ladder")
	eq(nav.next(loft, g.node_at(Vector3(3, 0, 14.6))), loft, "ladder")
	eq(nav.link(g.node_at(Vector3(3, 0, 14.6)), loft).get("kind"), "ladder", "link row")
	eq(nav.link(loft, g.node_at(Vector3(3, 0, 14.6))).get("to"), Vector3(3, 0, 14.6), "way back is turned round")
	g.set_open("d_store")
	nav.refresh()
	ok(nav.dist(hall, store) < 10.0, "door open: straight")
	eq(nav.dist(g.node_at(Vector3(5, 0, 5)), store), 0.0, "goal")
	ok(not nav.clear(Vector3(8, 0, 5), Vector3(14, 0, 5), 0.4), "not clear through the wall")
	ok(nav.clear(Vector3(8, 0, 12), Vector3(14, 0, 12), 0.4), "clear through the door")
	ok(not nav.clear(Vector3(14, 4, 7), Vector3(14, 0, 14), 0.4), "not clear over the rail")
	var node: int = g.node_at(Vector3(19, 0, 5))
	var before: float = nav.dist(node, under)
	for x: int in range(5, 15):
		nav.set_cost(g.node_at(Vector3(x * 2 + 1.0, 0, 5)), 20.0)
	nav.costs_changed()
	ok(nav.dist(node, under) >= before, "fire makes a way dearer")

## Walk into every wall from every side for a while: never inside, never stuck on a corner.
func test_slide() -> void:
	_load({"store": "open"})
	var p := Vector3(13, 0, 12.9)
	for i: int in 80:                             # against the jamb of the door at an angle
		p = g.slide(p, Vector3(-0.09, 0, -0.03), 0.4)
	ok(p.x < 9.0, "slides round the jamb into the store: %s" % p)
	p = Vector3(20, 0, 11.3)
	for i: int in 60:
		p = g.slide(p, Vector3(0.09, 0, 0), 0.4)
	ok(p.x > 23.5, "slides round the barrel: %s" % p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k: int in 60:
		p = g.node_center(rng.randi() % g.node_count())
		if g.blocked(p, 0.4):
			continue
		var a: float = rng.randf() * TAU
		for i: int in 60:
			p = g.slide(p, Vector3(cos(a), 0, sin(a)) * 0.1, 0.4)
			p.y = maxf(g.ground_at(p, 0.4), g.floor_at(p))
			if g.blocked(p, 0.395):                 # dropped off a ledge it still touches: one push must free it
				p = g.push_out(p, 0.4)
			if not p.is_finite() or g.blocked(p, 0.395):
				ok(false, "stuck inside at %s" % p)
				break
	ok(g.push_out(Vector3(1, 0, 1), 0.4) == Vector3.INF, "inside a wall there is no way out")
	ok(not g.blocked(g.free_spot(Vector3(10, 0, 5), 0.4), 0.4), "free spot next to a wall")

func test_layout() -> void:
	_load({"bridge": "broken"})
	ok(g.node_at(Vector3(15, 4, 7)) < 0 or g.room_at(Vector3(15, 4, 7)) != "bridge" or g.span_shut[g.node_at(Vector3(15, 4, 7))] == 1, "gap in the bridge")
