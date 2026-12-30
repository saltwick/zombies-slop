extends TestCase
## Hit shapes against numbers from the browser game's own targets(), and what they cost.

func _world() -> GunsRig.FakeCtx:
	return GunsRig.FakeCtx.new()

func _z(ctx: GunsRig.FakeCtx, id: int, r: Dictionary) -> ZView:
	var z := ZView.new()
	z.id = id
	z.type = r["type"]
	z.pos = Vector3(r["pos"][0], r["pos"][1], r["pos"][2])
	z.yaw = r["yaw"]
	z.height = r["h"]
	z.radius = r["r"]
	z.scale = r["s"]
	ctx.zombies[id] = z
	return z

func test_same_as_browser() -> void:
	var g: Dictionary = Data.read_json("res://tests/fixtures/guns_hits.json")
	ok(not g.is_empty(), "fixture is there")
	var ctx := _world()
	var i: int = 0
	for r: Dictionary in g["zombies"]:
		_z(ctx, i, r)
		i += 1
	var t := HitTest.new(ctx)
	var bad: int = 0
	var found: int = 0
	for ray: Dictionary in g["rays"]:
		var o := Vector3(ray["o"][0], ray["o"][1], ray["o"][2])
		var d := Vector3(ray["d"][0], ray["d"][1], ray["d"][2])
		t.gather(o, d, ray["len"], 0.0, ray["pad"])
		var got: Array[Dictionary] = t.along(o, d, ray["len"], ray["pad"])
		var want: Array = ray["hits"]
		found += want.size()
		var same: bool = got.size() == want.size()
		for k: int in mini(got.size(), want.size()):
			same = same and got[k]["id"] == int(want[k][0]) and absf(got[k]["dist"] - float(want[k][1])) < 0.002 and int(got[k]["head"]) == int(want[k][2])
		bad += 0 if same else 1
	eq(bad, 0, "rays that differ of %d" % (g["rays"] as Array).size())
	ok(found > 100, "the fixture hits something: %d" % found)

func test_pick_and_reach() -> void:
	var ctx := _world()
	var row := {"type": "walker", "yaw": 0.0, "h": 1.8, "r": 0.45, "s": 1.0}
	_z(ctx, 1, row.merged({"pos": [0, 0, -2]}))
	_z(ctx, 2, row.merged({"pos": [0.3, 0, -1.6]}))
	_z(ctx, 3, row.merged({"pos": [0, 0, 2]}))
	_z(ctx, 4, row.merged({"pos": [0, 0, -9]}))
	var t := HitTest.new(ctx)
	var o := Vector3(0, 1.65, 0)
	eq(t.reach(o, Vector3.FORWARD, 2.4).map(func(h: Dictionary) -> int: return h["id"]), [2, 1], "knife: in front, nearest first")
	eq(t.pick(o, Vector3.FORWARD, 40.0, 0.9).id, 1, "pick: closest to the line of aim")
	ctx.grid.wall_z = -1.0
	eq(t.pick(o, Vector3.FORWARD, 40.0, 0.9), null, "not through walls")
	eq(t.reach(o, Vector3.FORWARD, 2.4).size(), 0, "no knife through walls")

func test_shotgun_into_horde_speed() -> void:
	var ctx := _world()
	for i: int in 150:
		_z(ctx, i, {"type": "walker", "pos": [randf_range(-20, 20), 0, randf_range(-40, -2)], "yaw": 0.0, "h": 1.8, "r": 0.45, "s": 1.0})
	var t := HitTest.new(ctx)
	var o := Vector3(0, 1.65, 0)
	var t0: int = Time.get_ticks_usec()
	for n: int in 100:
		t.gather(o, Vector3.FORWARD, 60.0, 0.1)
		for p: int in 12:
			t.along(o, Vector3(randf_range(-0.1, 0.1), 0, -1).normalized(), 60.0)
	var us: float = (Time.get_ticks_usec() - t0) / 100.0
	print("  12 pellets into 150 zombies: %.0f us" % us)
	ok(us < 1500.0, "a shot takes %.0f us" % us)
