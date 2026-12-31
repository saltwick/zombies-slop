extends TestCase
## Soggy Bottom Resort: every deliberate Blip line works with the reach it is meant for, with the client's own aiming (AbilityRules.blip_target).
## Cells are [x0, z0, x1, z1]. reach 14 = everybody, 18 = Longer Legs, 24 = both upgrades.

const LINES: Array[Dictionary] = [
	{"n": "deep end to the Lifeguard Deck", "from": ["hall", 17, 6, 19, 8], "to": ["gal_w", 13, 2, 14, 7]},
	{"n": "pool deck to the Towel Deck", "from": ["hall", 24, 10, 26, 16], "to": ["gal_e", 27, 5, 28, 16]},
	{"n": "pool side to the duck's back", "from": ["hall", 13, 8, 16, 12], "fh": 0.0, "to": ["hall", 20, 9, 21, 10], "h": 0.4},
	{"n": "over the hole in the Duck Bridge", "from": ["bridge", 15, 6, 18, 7], "to": ["bridge", 23, 6, 26, 7], "picks": {"bridge": "broken"}},
	{"n": "buffet to Staff Only", "from": ["buffet", 29, 19, 32, 23], "fh": 0.0, "to": ["staff", 29, 16, 32, 17]},
	{"n": "buffet to the extractor hood", "from": ["buffet", 34, 24, 39, 25], "to": ["buffet", 38, 26, 39, 27], "h": 4.0},
	{"n": "up through the skylight", "from": ["skylight", 30, 23, 31, 24], "to": ["roof", 29, 22, 32, 25]},
	{"n": "Slide Tower to the Neon Sign", "from": ["tower2", 5, 14, 12, 15], "to": ["sign", 2, 19, 12, 20]},
	{"n": "river bank to the Towel Run", "from": ["river", 3, 5, 12, 16], "to": ["catwalk", 10, 8, 11, 18]},
	{"n": "Duck Bridge to the Skybridge", "from": ["bridge", 15, 6, 26, 7], "to": ["skybridge", 13, 14, 28, 15], "reach": 18.0},
	{"n": "Towel Deck to the Skybridge", "from": ["gal_e", 27, 5, 28, 13], "to": ["skybridge", 13, 14, 28, 15]},
	{"n": "over the hole in the Skybridge", "from": ["skybridge", 13, 14, 17, 15], "to": ["skybridge", 22, 14, 28, 15], "picks": {"closed": "skybridge"}},
	{"n": "dance floor to the Balcony", "from": ["ball", 31, 4, 37, 8], "to": ["balcony", 29, 2, 39, 11]},
	{"n": "dance floor to the chandelier", "from": ["ball", 32, 4, 37, 9], "to": ["balcony", 34, 4, 35, 9], "picks": {"chandelier": "bridge"}},
	{"n": "rooftop over the wedding to the band loft", "from": ["roof", 29, 12, 39, 12], "to": ["balcony", 29, 2, 39, 3], "reach": 18.0, "far": true},
	{"n": "diving board across the hall to the Towel Deck", "from": ["gal_w", 15, 4, 15, 5], "to": ["gal_e", 27, 5, 28, 16], "reach": 24.0, "far": true},
	{"n": "deep end to the pool side under the Big Slide", "from": ["hall", 18, 8, 20, 12], "to": ["hall", 13, 9, 15, 14], "h": 0.0},
	{"n": "down the whole hall", "from": ["skybridge", 22, 14, 23, 15], "to": ["hall", 13, 2, 28, 5], "reach": 24.0, "far": true},
]

static var _grids: Dictionary = {}

static func grid(picks: Dictionary) -> MapGrid:
	var all: Dictionary = {"pool": "drained", "bridge": "whole", "lift": "shut", "slide": "runs", "chandelier": "up", "closed": "none", "cellar": "dry"}
	all.merge(picks, true)
	if not _grids.has(all):
		_grids[all] = MapGrid.compile(Layout.roll(MapLoader.read("resort"), 5, all).patched())
	return _grids[all]

static func _nodes(g: MapGrid, r: Array, h: float = INF) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for n: int in g.node_count():
		var x: int = g.span_cell[n] % g.width
		var z: int = g.span_cell[n] / g.width
		if g.node_room(n) == r[0] and x >= r[1] and z >= r[2] and x <= r[3] and z <= r[4] and (h == INF or absf(g.node_center(n).y - h) < 0.1):
			out.append(n)
	return out

## [feet, landing] of the shortest working Blip, empty when none. `every`: look at every so many starts and goals only.
static func best(g: MapGrid, l: Dictionary, reach: float, every: int = 1) -> Array:
	var goals: PackedInt32Array = _nodes(g, l["to"], l.get("h", INF))
	var pairs: Array = []
	for a: int in _nodes(g, l["from"], l.get("fh", INF)):
		var from: Vector3 = g.node_center(a)
		if g.blocked(from, 0.4):
			continue
		for b: int in goals:
			var far: float = from.distance_to(g.node_center(b))
			if b != a and far < reach + 1.5 and (a + b) % every == 0:
				pairs.append([far, from, g.node_center(b)])
	pairs.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for p: Array in pairs:
		var from: Vector3 = p[1]
		var c: Vector3 = p[2]
		var eye: Vector3 = AbilityRules.blip_eye(from, from.y + 1.65)
		for look: Vector2 in [Vector2(0.2, 0.0), Vector2(-0.3, 0.9), Vector2(-0.8, 0.9), Vector2(0.9, 0.0)]:       # height, and how far towards you
			var at: Vector3 = c + Vector3.UP * look.x - Vector3(c.x - from.x, 0, c.z - from.z).normalized() * look.y
			var q: Dictionary = AbilityRules.blip_target(g, eye, (at - eye).normalized(), reach)
			if q["ok"] and goals.has(g.node_at(q["pos"])):
				return [from, q["pos"]]
	return []

func test_glass_and_lift_seal_the_lobby() -> void:
	for line: Dictionary in [
		{"n": "through the lobby window into the Wave Pool", "from": ["lobby", 14, 19, 18, 21], "fh": 0.0, "to": ["hall", 13, 14, 22, 18]},
		{"n": "lobby floor to the Mezzanine", "from": ["lobby", 15, 21, 20, 26], "to": ["mezz", 13, 19, 28, 24]},
		{"n": "up the lift: lobby to Spa", "from": ["lobby", 15, 26, 17, 27], "to": ["spa", 9, 25, 12, 27], "picks": {"lift": "open"}},
		{"n": "back out of the lift shaft", "from": ["shaft", 13, 26, 14, 27], "to": ["lobby", 15, 26, 16, 27], "picks": {"lift": "open"}},
	]:
		var g := grid(line.get("picks", {}))
		var pair := best(g, line, 24.0)
		ok(pair.is_empty(), "sealed %s: %s" % [line.n, pair])

## Shortcuts between areas that are paid for. With a door in between shut there is none: tests/test_paid_blip.gd.
func test_every_line() -> void:
	var free: int = 0
	for l: Dictionary in LINES:
		var g: MapGrid = grid(l.get("picks", {}))
		for d: String in g.doors:
			g.set_open(d)
		var reach: float = l.get("reach", 14.0)
		var b: Array = best(g, l, reach)
		ok(not b.is_empty(), "%s: no Blip of %d m does it" % [l["n"], int(reach)])
		if b.is_empty():
			continue
		if OS.get_environment("SHOW") != "":
			print("  %-50s %4.1f m  %s -> %s" % [l["n"], b[0].distance_to(b[1]), b[0], b[1]])
		free += 1 if reach < 15.0 else 0
		ok(AbilityRules.blip_fair(g, b[0], b[1], reach), "%s: the sim takes it" % l["n"])
		if l.has("far"):
			ok(best(g, l, 14.0, 3).is_empty(), "%s: needs the upgrade" % l["n"])
	ok(free >= 12, "%d lines need no upgrade" % free)

## Thousands of Blips anywhere, in any direction: never into a wall, never outside, always a way back on foot and a way for zombies to follow.
func test_blip_fuzz() -> void:
	for picks: Dictionary in [{}, {"bridge": "broken", "lift": "open", "chandelier": "crashed", "closed": "skybridge", "pool": "flooded"}, {"bridge": "fallen", "chandelier": "bridge", "slide": "jammed"}]:
		var g: MapGrid = grid(picks)
		for d: String in g.doors:
			g.set_open(d)
		var nav := Nav.new()
		nav.setup(g)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var done: int = 0
		var bad: Dictionary = {}
		for i: int in 1200:
			var a: int = rng.randi() % g.node_count()
			if g.rooms[g.node_room(a)].get("apart", false) or nav.standing(a) != a:
				continue
			var from: Vector3 = g.node_center(a)
			var dir := Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()).normalized()
			var q: Dictionary = AbilityRules.blip_target(g, AbilityRules.blip_eye(from, from.y + 1.65), dir, 24.0)
			if not q["ok"]:
				continue
			done += 1
			var at: Vector3 = q["pos"]
			var n: int = nav.standing(g.node_at(at))
			var why: String = "in a wall" if g.blocked(at, 0.3) else ("nowhere" if n < 0 else ("no zombie follows" if nav.field(n).dist[g.spawn_node] == INF else ("no way out" if nav.field(g.spawn_node).dist[n] == INF else "")))
			if why != "":
				bad["%s: %s %s" % [why, g.room_at(at), at.snapped(Vector3.ONE)]] = true
		ok(done > 500, "%d Blips" % done)
		eq(bad.size(), 0, "%s: %s" % [picks, bad.keys().slice(0, 12)])
