extends TestCase
## Sam, 2026-12-30: "i just blipped from the top of the wave pool through the pipe into the next area for free.
## shouldnt be able to leave the area without paying". No jump lands behind a shut door, on any map, whatever is bought so far.

static func _grid(id: String, layout: int, doors: Array) -> MapGrid:
	var g := MapGrid.compile(Layout.roll(MapLoader.read(id), layout, {}).patched())
	for d: String in doors:
		g.set_open(d)
	return g

## Blips from everywhere that is paid, standing, jumping and on top of things: where do they end?
func _fuzz(id: String, layout: int, some: int, tries: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + layout
	var g := _grid(id, layout, [])
	var area := PaidArea.of(g)
	var ids: Array = g.doors.keys()
	for i: int in some: # doors are bought one after the other, each from a side that is paid
		for tried: int in 40:
			var d: Dictionary = g.doors[ids[rng.randi() % ids.size()]]
			var n: Vector3 = d["dir"]
			if not g.is_open(d["id"]) and (area.paid(d["pos"] + n * 1.2) or area.paid(d["pos"] - n * 1.2)):
				g.set_open(d["id"])
				break
	var from: PackedInt32Array = []
	for n: int in g.node_count():
		if area.paid(g.node_center(n)) and not g.blocked(g.node_center(n), 0.4):
			from.append(n)
	var done: int = 0
	var bad: Dictionary = {}
	for i: int in tries:
		var feet: Vector3 = g.node_center(from[rng.randi() % from.size()]) + Vector3(rng.randf_range(-0.6, 0.6), [0.0, 0.0, 1.1][i % 3], rng.randf_range(-0.6, 0.6))
		if g.node_at(feet) < 0 or not area.paid(feet) or g.blocked(feet, 0.36):
			continue
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()).normalized()
		var q: Dictionary = AbilityRules.blip_target(g, AbilityRules.blip_eye(feet, feet.y + 1.65), dir, [14.0, 24.0][i % 2])
		if not q["ok"]:
			continue
		done += 1
		if SlidePath.of(g, q["pos"]) == null and not area.paid(q["pos"]) and not area.allows(feet, q["pos"]):
			bad["%s to %s %s" % [feet.snappedf(0.1), g.room_at(q["pos"]), (q["pos"] as Vector3).snappedf(0.1)]] = true
	ok(done > tries / 5, "%s: %d Blips" % [id, done])
	eq(bad.size(), 0, "%s, open %s: %s" % [id, g.open.keys(), bad.keys().slice(0, 5)])

func test_resort_few_doors() -> void:
	_fuzz("resort", 1, 1, 900)
	_fuzz("resort", 2, 3, 900)

func test_resort_more_doors() -> void:
	_fuzz("resort", 3, 5, 900)
	_fuzz("resort", 4, 8, 900)

func test_other_maps() -> void:
	for id: String in ["classic", "big"]:
		_fuzz(id, 1, 0, 500)
		_fuzz(id, 2, 2, 500)
		_fuzz(id, 3, 4, 500)

## High up the wall in a bend the eye is outside the plastic. That was Sam's way out.
func test_tube_keeps_you_in() -> void:
	var g := _grid("resort", 5, ["d_pool", "slide_jam"])
	var q: SlidePath = g.slides[0]
	var tried: int = 0
	var out: Dictionary = {}
	for s: int in range(2, int(q.length) - 1, 2):
		for ang: float in [-1.1, -0.7, 0.0, 0.7, 1.1]:
			var feet: Vector3 = q.floor_at(s, ang)
			for look: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(0.6, 0.6, 0.5).normalized()]:
				var b: Dictionary = AbilityRules.blip_target(g, AbilityRules.blip_eye(feet, feet.y + 1.65), look, 14.0)
				tried += 1
				if b["ok"] and q.inside(b["pos"]) < 0.0:
					out["%d m, %.1f: %s" % [s, ang, g.room_at(b["pos"])]] = true
	ok(tried > 300, "%d looks" % tried)
	eq(out.size(), 0, "out of the tube: %s" % [out.keys().slice(0, 6)])

func test_slide_is_no_free_lift() -> void:
	for paid: bool in [false, true]:
		var g := _grid("resort", 5, g_all("resort") if paid else ["d_pool"])
		var q: SlidePath = g.slides[0]
		g.set_open(q.jam) # seed 5 has a duck, test the paid route through an open slide
		var feet: Vector3 = q.floor_at(q.length - 3.0)
		var b: Dictionary = AbilityRules.blip_target(g, feet + Vector3.UP * 1.2, -q.dir(q.length - 3.0), 14.0)
		eq(b["ok"], paid, "up the tube, top paid %s" % paid)

static func g_all(id: String) -> Array:
	return MapGrid.compile(Layout.roll(MapLoader.read(id), 5, {}).patched()).doors.keys()

func test_shortcut_inside_paid_ground() -> void:
	var g := _grid("resort", 5, g_all("resort"))
	var area := PaidArea.of(g)
	for n: int in g.node_count():
		if g.node_room(n) in ["hall", "river", "ball"] and not g.blocked(g.node_center(n), 0.4):
			ok(area.allows(g.node_center(g.spawn_node), g.node_center(n)), "all paid: %s %s" % [g.node_room(n), g.node_center(n)])

func test_shut_again_and_quick() -> void:
	var g := _grid("resort", 5, ["d_pool"])
	var area := PaidArea.of(g)
	var pool: Vector3 = g.node_center(g.node_at(Vector3(29, 0.1, 27)))
	ok(area.paid(pool), "pool bought")
	g.set_open("d_pool", false)
	ok(not area.paid(pool), "pool shut")
	area.paid(pool)
	var t: int = Time.get_ticks_usec()
	for i: int in 1000:
		area.allows(g.node_center(g.spawn_node), pool)
	ok(Time.get_ticks_usec() - t < 30000, "%d us for 1000 questions" % (Time.get_ticks_usec() - t))
