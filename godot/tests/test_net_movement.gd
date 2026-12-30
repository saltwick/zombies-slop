extends TestCase
## The body against the browser game's numbers, and the same path at 60 and 240 fps.

func _mover() -> Mover:
	var m := Mover.new()
	m.grid = MapGrid.compile(Data.map("classic"))
	m.stats = Stats.new()
	m.place(_open_place(m.grid))
	return m

## A long straight flat run: the free floor cell with the furthest view north.
static var _spot: Vector3 = Vector3.INF
func _open_place(g: MapGrid) -> Vector3:
	if _spot.is_finite():
		return _spot
	var best: float = 0.0
	for x: int in g.width:
		for z: int in g.depth:
			var p := Vector3(x * 2.0 + 1.0, 0.0, z * 2.0 + 1.0)
			var n: int = g.node_at(p + Vector3(0, 0.5, 0))
			if n < 0 or absf(g.node_center(n).y - g.floor_at(p + Vector3(0, 1, 0))) > 0.01:
				continue
			p.y = g.floor_at(p + Vector3(0, 0.5, 0))
			var d: float = 0.0
			while d < 40.0 and not g.blocked(p - Vector3(0, 0, d), 0.5) and absf(g.ground_at(p - Vector3(0, 0, d), 0.4) - p.y) < 0.01:
				d += 0.5
			if d > best:
				best = d
				_spot = p
	return _spot

func _go(m: Mover, seconds: float, fps: int, each: Callable = Callable()) -> void:
	for i: int in int(seconds * fps):
		if each.is_valid():
			each.call(i / float(fps))
		m.step(1.0 / fps)

func test_net_move_speed_and_jump() -> void:
	for fps: int in [60, 144, 240]:
		var m: Mover = _mover()
		m.fwd = 1.0
		_go(m, 0.5, fps)
		near(m.flat_speed(), 5.2, 0.01, "walk at %d" % fps)
		m.want_sprint = true
		_go(m, 0.5, fps)
		near(m.flat_speed(), 8.0, 0.01, "sprint at %d" % fps)
		m.fwd = 0.0
		_go(m, 0.5, fps)
		near(m.flat_speed(), 0.0, 0.01, "stops at %d" % fps)
		var y: float = m.pos.y
		var top: Array[float] = [y]
		m.press_jump()
		_go(m, 0.9, fps, func(_t: float) -> void: top[0] = maxf(top[0], m.pos.y))
		near(top[0] - y, 6.4 * 6.4 / 36.0, 0.03, "jump height at %d" % fps)
		ok(m.on_ground, "lands again")

func test_net_move_slide() -> void:
	var far: Array[float] = []
	for fps: int in [60, 240]:
		var m: Mover = _mover()
		m.fwd = 1.0
		m.want_sprint = true
		_go(m, 0.3, fps)
		var from: Vector3 = m.pos
		m.hold_slide = true
		m.step(1.0 / fps)
		near(m.flat_speed(), 11.4, 0.1, "slide push at %d" % fps)
		var t: float = 0.0
		while m.sliding and t < 3.0:
			m.step(1.0 / fps)
			t += 1.0 / fps
		far.append(m.pos.distance_to(from))
		near(t, 1.3, 0.35, "slide time at %d" % fps)
	near(far[0], far[1], 0.15, "same slide at 60 and 240 fps (%.2f m)" % far[0])

func test_net_move_hop_cap() -> void:
	var tops: Array[float] = []
	for fps: int in [60, 240]:
		var m: Mover = _mover()
		m.fwd = 1.0
		m.want_sprint = true
		_go(m, 0.3, fps)
		m.hold_jump = true
		var start: Vector3 = m.pos
		var top: float = 0.0
		for i: int in fps * 20:
			m.step(1.0 / fps)
			if m.pos.distance_to(start) > 8.0: # stay on the runway
				m.pos = Vector3(start.x, m.pos.y, start.z)
			top = maxf(top, m.flat_speed())
		tops.append(top)
		ok(top > 9.0 and top <= 8.0 * 1.55 + 0.01, "hopping speeds up, never past the cap: %f" % top)
	near(tops[0], tops[1], 0.3, "same cap at 60 and 240 fps")

func test_net_move_same_path_any_fps() -> void:
	var ends: Array[Vector3] = []
	for fps: int in [60, 144, 240]:
		var m: Mover = _mover()
		m.want_sprint = true
		_go(m, 2.0, fps, func(t: float) -> void:
			m.fwd = 1.0
			m.side = 1.0 if t > 0.8 else 0.0
			m.yaw = t * 0.3
			m.hold_jump = t > 0.5 and t < 1.2)
		ends.append(m.pos)
	near(ends[0].distance_to(ends[2]), 0.0, 0.25, "60 and 240 fps end together %s %s" % [ends[0], ends[2]])
	near(ends[1].distance_to(ends[2]), 0.0, 0.25, "144 and 240 fps end together")

func test_net_move_never_in_walls() -> void:
	var m: Mover = _mover()
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var bad: int = 0
	for i: int in 60 * 40:
		if i % 25 == 0:
			m.fwd = r.randi_range(-1, 1)
			m.side = r.randi_range(-1, 1)
			m.yaw = r.randf() * TAU
			m.want_sprint = r.randf() < 0.8
			m.hold_jump = r.randf() < 0.5
			m.hold_slide = r.randf() < 0.3
		if i % 200 == 199:
			m.launch(Vector3(r.randf_range(-17, 17), 12, r.randf_range(-17, 17)))
		m.step(1.0 / 60.0)
		bad += 1 if m.grid.blocked(m.pos, 0.35, 1.8, 0.6) else 0
	eq(bad, 0, "frames inside something solid")

func test_net_move_stats() -> void:
	var m: Mover = _mover()
	m.stats._mul["move_speed"] = [["", 1.25]]
	m.stats._add["extra_jumps"] = [["", 1.0]]
	m.fwd = 1.0
	_go(m, 0.5, 60)
	near(m.flat_speed(), 6.5, 0.01, "faster legs")
	m.fwd = 0.0
	_go(m, 0.4, 60)
	var y: float = m.pos.y
	m.press_jump()
	_go(m, 0.35, 60)
	m.press_jump()
	var top: Array[float] = [0.0]
	_go(m, 0.6, 60, func(_t: float) -> void: top[0] = maxf(top[0], m.pos.y - y))
	ok(top[0] > 1.9, "second jump in the air: %.2f m" % top[0])

## The names in data/stats.json, as glow-ups and perks write them. A typo here meant a reward that did nothing.
func test_net_move_stat_names() -> void:
	var tall: Array[float] = []
	var slid: Array[float] = []
	for more: bool in [false, true]:
		var m: Mover = _mover()
		if more:
			m.stats.rebuild(["perk:bounce", "glow:bum_rush"])
		var y: float = m.pos.y
		var top: Array[float] = [0.0]
		m.press_jump()
		_go(m, 1.2, 60, func(_t: float) -> void: top[0] = maxf(top[0], m.pos.y - y))
		tall.append(top[0])
		m.fwd = 1.0
		m.want_sprint = true
		_go(m, 0.6, 60)
		m.hold_slide = true
		var secs: Array[float] = [0.0]
		_go(m, 4.0, 60, func(_t: float) -> void: secs[0] += 1.0 / 60.0 if m.sliding else 0.0)
		slid.append(secs[0])
	ok(tall[1] > tall[0] * 1.3, "Spring Soup jumps higher: %.2f against %.2f m" % [tall[1], tall[0]])
	ok(slid[1] > slid[0] * 1.6, "Bum Rush slides longer: %.2f against %.2f s" % [slid[1], slid[0]])

func test_net_move_ice() -> void:
	var m: Mover = _mover()
	m.ground = GroundPatches.new()
	m.ground.on_surf({"a": "add", "id": 4, "kind": "ice", "pos": m.pos, "r": 30.0})
	m.fwd = 1.0
	_go(m, 0.1, 60)
	ok(m.flat_speed() < 3.0, "slow to get going on ice: %.1f" % m.flat_speed())
	_go(m, 0.9, 60)
	near(m.flat_speed(), 5.2 * 1.3, 0.05, "but faster in the end")
	m.fwd = 0.0
	_go(m, 0.2, 60)
	ok(m.flat_speed() > 2.0, "and it slides on: %.1f" % m.flat_speed())
	m.ground.on_surf({"a": "end", "ids": [4]})
	_go(m, 0.3, 60)
	near(m.flat_speed(), 0.0, 0.01, "plain floor stops again")

func test_net_move_fall_height() -> void:
	var m: Mover = _mover()
	var fell: Array[float] = []
	m.landed.connect(func(_s: float) -> void: fell.append(m.fall_top - m.pos.y))
	m.bounce = func(_s: float) -> float: return 6.0 if fell.size() == 1 else 0.0
	m.launch(Vector3(0, 9, 0))
	_go(m, 3.0, 60)
	eq(fell.size(), 2, "a fall, a bounce")
	if fell.size() == 2:
		near(fell[0], 81.0 / 36.0, 0.05, "first fall")
		near(fell[1], 1.0, 0.05, "the bounce counts from its own top")

## A ledge too high to step on, low enough to climb: jumping at it gets you up there.
func test_net_move_mantle() -> void:
	for id: String in ["classic", "big"]:
		var m: Mover = _mover()
		m.grid = MapGrid.compile(Data.map(id))
		var tried: int = 0
		var up: int = 0
		var walked: int = 0
		for x: int in range(1, m.grid.width - 1):
			for z: int in range(2, m.grid.depth - 2):
				var p := Vector3(x * 2.0 + 1.0, 0.0, z * 2.0 + 1.0)
				p.y = m.grid.floor_at(p + Vector3(0, 0.5, 0))
				if tried >= 12 or not is_finite(p.y) or m.grid.blocked(p, 0.5):
					continue
				var q: Vector3 = p - Vector3(0, 0, 2.0)
				var top: float = m.grid.ground_at(q + Vector3(0, 1.1, 0), 0.4, 0.05)
				var rise: float = top - p.y
				if rise < 0.7 or rise > 1.05 or m.grid.blocked(Vector3(q.x, top, q.z), 0.4) or m.grid.blocked(p - Vector3(0, 0, 0.3), 0.4):
					continue
				var ramp: bool = false
				for k: int in 9: # a ledge has one height below and one on top, a ramp has some in between
					var h: float = m.grid.ground_at(p - Vector3(0, -0.6, k * 0.25), 0.05, 0.6) - p.y
					ramp = ramp or (h > 0.05 and h < rise - 0.05)
				if ramp:
					continue
				tried += 1
				m.place(p)
				m.yaw = 0.0
				m.fwd = 1.0
				_go(m, 0.5, 60)
				walked += 1 if m.pos.y > p.y + rise - 0.1 else 0
				m.press_jump() # pressed against it, no run-up
				var stood: Array[bool] = [false]
				_go(m, 1.0, 60, func(_t: float) -> void: stood[0] = stood[0] or (m.on_ground and absf(m.pos.y - p.y - rise) < 0.1))
				up += 1 if stood[0] else 0
		print("%s: %d ledges, climbed %d" % [id, tried, up])
		ok(tried > 2, "found ledges")
		eq(walked, 0, "nobody walks up without a jump")
		ok(up == tried, "%s: climbs %d of %d ledges" % [id, up, tried])
