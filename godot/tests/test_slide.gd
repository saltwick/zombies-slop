extends TestCase
## The water slide of Soggy Bottom Resort: world/slide_path.gd, sim/slides.gd, client/slide_ride.gd.

const Rig := preload("res://tests/ai_rig.gd")

func _picks(more: Dictionary) -> Dictionary:
	return more.merged({"slide": "runs", "pool": "drained", "bridge": "whole", "closed": "none", "rules": []})

func _grid(picks: Dictionary = {}) -> MapGrid:
	return MapGrid.compile(Layout.roll(MapLoader.read("resort"), 5, _picks(picks)).patched())

func _rig(picks: Dictionary = {}, players: int = 1) -> Rig:
	var r := Rig.new("resort", players, 7)
	r.sim.layout_picks = _picks(picks)
	r.sim.start()
	r.sim.hold_rounds = true
	r.open_all()
	for p: SimPlayer in r.sim.active():
		p.god = true
	return r

func _put(r: Rig, p: SimPlayer, at: Vector3) -> void:
	p.pos = at
	var n: int = r.sim.grid.node_at(at)
	if n >= 0:
		p.node = n

# ---- the curve
func test_curve_is_smooth() -> void:
	var q: SlidePath = _grid().slides[0]
	ok(q.length > 55.0 and q.length < 80.0, "%.1f m" % q.length)
	near(q.floor_at(0.0).y, 8.0, 0.02, "starts on the tower")
	near(q.floor_at(q.length).y, 0.0, 0.02, "ends on the ground floor")
	ok(q.r * 2.0 >= 2.5, "taller than a player")
	var turned: float = 0.0
	for i: int in range(1, q.spots.size()):
		near(q.spots[i].distance_to(q.spots[i - 1]), SlidePath.DS, 0.02, "even steps at %d" % i)
		ok(q.spots[i].y < q.spots[i - 1].y, "always down at %d" % i)
		ok(q.dirs[i].angle_to(q.dirs[i - 1]) < 0.09, "no kink at %d: %.2f" % [i, q.dirs[i].angle_to(q.dirs[i - 1])])
		turned += absf(q.bends[i]) * SlidePath.DS
	ok(turned > TAU * 2.0, "%.2f turns" % (turned / TAU))
	for s: float in [0.0, 3.3, 20.0, 41.7, 60.2, q.length]:
		for a: float in [-0.8, 0.0, 0.6]:
			near(q.nearest(q.floor_at(s, a)).x, s, 0.3, "found again at %.1f" % s)
			near(q.angle(s, q.floor_at(s, a)), a, 0.03, "angle at %.1f" % s)

func test_curve_is_in_free_space() -> void:
	for picks: Dictionary in [{}, {"bridge": "broken", "pool": "flooded"}, {"bridge": "fallen"}, {"pool": "frozen", "closed": "skybridge"}]:
		var g: MapGrid = _grid(picks)
		var q: SlidePath = g.slides[0]
		var out: float = q.r + SlidePath.WALL
		var bad: Dictionary = {}
		for i: int in q.spots.size():
			for a: int in 12:
				var p: Vector3 = q.at(i * SlidePath.DS) - q.up(i * SlidePath.DS, a * TAU / 12.0) * out
				var cell: int = floori(p.z * 0.5) * g.width + floori(p.x * 0.5)
				if g.cell_count[cell] == 0:
					bad["rock at %s" % p.snapped(Vector3.ONE)] = true
				for n: int in range(g.cell_first[cell], g.cell_first[cell] + g.cell_count[cell]):
					var h: float = g.node_floor(n, p.x, p.z)
					# the mouth of the tube lies on the deck it starts from and on the pool side
					if p.y < h - (0.35 if i > 230 or i < 8 else 0.0) and p.y > h - 0.4:
						bad["in a floor at %s" % p.snapped(Vector3.ONE)] = true
					if h > p.y and h - 0.3 < p.y and i <= 230 and i >= 8:
						bad["in a slab at %s" % p.snapped(Vector3.ONE)] = true
				if not g.is_sky(p) and g.span_ceil[g.cell_first[cell] + g.cell_count[cell] - 1] < p.y:
					bad["through the roof at %s" % p.snapped(Vector3.ONE)] = true
		eq(bad.size(), 0, "%s: %s" % [picks, bad.keys().slice(0, 6)])
		# never closer to itself than the two shells
		for i: int in q.spots.size():
			for k: int in range(i + 40, q.spots.size(), 2):
				ok(q.spots[i].distance_to(q.spots[k]) > out * 2.0, "turns touch at %d and %d" % [i, k])

## Decks, doors and lanes next to it stay free for a standing body.
func test_lanes_stay_free() -> void:
	var g: MapGrid = _grid()
	for row: Array in [[Vector3(28, 0, 16), Vector3(28, 0, 34), "along the west wall of the hall"], [Vector3(27, 4, 13), Vector3(27, 4, 5), "gallery behind the door"],
			[Vector3(22, 4, 13), Vector3(22, 4, 36), "towel run"], [Vector3(12, 4, 13), Vector3(19, 4, 13), "tower, first floor"], [Vector3(31, 4, 14), Vector3(53, 4, 14), "duck bridge"], [Vector3(27, 8, 30), Vector3(57, 8, 30), "skybridge"]]:
		for i: int in 41:
			var p: Vector3 = (row[0] as Vector3).lerp(row[1], i / 40.0)
			ok(not g.blocked(p, 0.4), "%s is blocked at %s" % [row[2], p])

# ---- zombies
func _ride_time(r: Rig, z: Zom, at_end: Callable, most: float) -> float:
	var t: float = 0.0
	while t < most and not at_end.call(z):
		r.step()
		t += Rig.DT
	return t

func test_zombie_goes_down() -> void:
	var r: Rig = _rig()
	var q: SlidePath = r.sim.grid.slides[0]
	var p: SimPlayer = r.player()
	_put(r, p, Vector3(35, -1.6, 15))
	var z: Zom = r.sim.add_zombie("walker", Vector3(17, 8, 25), 0.0)
	var entered: bool = r.until(12.0, func() -> bool: return z.climb.has("tube"))
	ok(entered, "it takes the slide, stands at %s" % z.pos)
	var t: float = 0.0
	var last: Vector3 = z.pos
	while z.climb.has("tube") and t < 20.0:
		r.step()
		t += Rig.DT
		if z.climb.has("tube") and t > 0.6:
			near(q.nearest(z.pos).y, q.r, 0.05, "on the wall of the tube")
			ok(z.pos.distance_to(last) < 1.2, "no jumps")
		last = z.pos
	print("      a walker slides down in %.1f s" % t)
	ok(t > 4.0 and t < 9.0, "%.1f s" % t)
	r.step(12)
	ok(z.climb.is_empty() and z.pos.y < 0.2 and not r.sim.grid.blocked(z.pos, 0.3), "out and free at %s" % z.pos)
	ok(r.until(4.0, func() -> bool: return z.state == E.ZS.ATTACK or z.pos.distance_to(p.pos) < 2.0), "gets up and goes on, %s" % z.pos)
	r.done()

func test_zombie_crawls_up() -> void:
	var r: Rig = _rig()
	var p: SimPlayer = r.player()
	_put(r, p, Vector3(17, 8, 25))
	for ty: String in ["walker", "runner", "brute", "hound"]:
		var z: Zom = r.sim.add_zombie(ty, Vector3(37, -1.6, 17), 0.0)
		ok(r.until(12.0, func() -> bool: return z.climb.has("tube")), "%s crawls in, stands at %s" % [ty, z.pos])
		var t: float = _ride_time(r, z, func(q: Zom) -> bool: return not q.climb.has("tube"), 40.0)
		r.step(10)
		print("      %s crawls up in %.1f s" % [ty, t])
		ok(t > 10.0 and t < 34.0 and z.pos.y > 7.9, "%s: %.1f s, ends at %s" % [ty, t, z.pos])
		r.sim.remove_zombie(z)
	r.done()

func test_tube_blocks_the_drop_to_the_lower_deck() -> void:
	for slide: String in ["runs", "jammed"]:
		var r: Rig = _rig({"slide": slide})
		var q: SlidePath = r.sim.grid.slides[0]
		var below: int = r.sim.grid.node_at(Vector3(17, 4, 19))
		var nav: Nav = r.sim.nav
		ok(below >= 0 and nav.dist(below, q.top_node) < INF, "walk around the slide")
		ok(nav.next(below, q.top_node) != below, "no drop through the tube on " + slide)
		ok(nav.next(q.top_node, below) != q.top_node, "no climb through the tube on " + slide)
		r.done()

func test_jam_blocks_both() -> void:
	for down: bool in [true, false]:
		var r: Rig = _rig({"slide": "jammed"})
		var q: SlidePath = r.sim.grid.slides[0]
		ok(q.is_jammed(r.sim.grid), "jammed")
		ok(r.sim.grid.blocked(Vector3(17, 8, 20), 0.4), "nobody walks in")
		var z: Zom = r.sim.add_zombie("runner", Vector3(17, 8, 25) if down else Vector3(37, -1.6, 17), 0.0)
		_put(r, r.player(), Vector3(35, -1.6, 15) if down else Vector3(17, 8, 25))
		var used: bool = r.until(12.0, func() -> bool: return z.climb.has("tube"))
		ok(not used, "no zombie in the tube, down %s" % down)
		r.done()

## A stun, a shove or a spell inside only makes it lose its grip.
func test_nothing_throws_them_through_the_wall() -> void:
	var r: Rig = _rig()
	var q: SlidePath = r.sim.grid.slides[0]
	_put(r, r.player(), Vector3(17, 8, 25))
	var m: Slides = r.sim.module("slides")
	for how: int in 3:
		var z: Zom = r.sim.add_zombie("walker", Vector3(37, -1.6, 17), 0.0)
		z.pos = q.floor_at(30.0)
		m.add(z, q, 30.0, true)
		r.step(12)
		ok(m.runs[z.id].up, "climbing")
		match how:
			0: r.sim.shove(z, Vector3.RIGHT, 9.0, 0.4, 1.0)
			1: z.stun_t = r.sim.now + 1.0
			2: z.climb = {}
		var t: float = 0.0
		while m.runs.has(z.id) and t < 12.0:
			r.step()
			t += Rig.DT
			if m.runs.has(z.id):
				near(q.nearest(z.pos).y, q.r, 0.06, "stays inside, case %d" % how)
		ok(t < 8.0, "slides out, case %d: %.1f s" % [how, t])
		r.sim.remove_zombie(z)
	r.done()

# ---- players in the sim
func test_rider_bowls_and_is_followed() -> void:
	var r: Rig = _rig()
	r.step(80) # just joined: far positions are ignored for a moment
	var q: SlidePath = r.sim.grid.slides[0]
	var p: SimPlayer = r.player()
	var m: Slides = r.sim.module("slides")
	var z: Zom = r.sim.add_zombie("walker", Vector3(37, -1.6, 17), 0.0)
	z.pos = q.floor_at(40.0)
	m.add(z, q, 40.0, true)
	r.step(20)
	var hp: float = z.hp
	var s: float = 0.5
	while s < q.length - 0.2:
		s += 12.0 * Rig.DT
		_message(r, p, q.floor_at(minf(s, q.length)))
		r.step()
		if s < q.length - 1.0:
			ok(m.in_tube(p), "the sim knows it at %.0f m" % s)
			eq(p.node, q.foot_node, "zombies wait at the exit")
	ok(z.hp < hp and z.hp > hp * 0.3, "bumped: %.0f of %.0f" % [z.hp, hp])
	ok(r.until(2.0, func() -> bool: return not z.climb.has("tube")), "and swept out")
	r.done()

func _message(r: Rig, p: SimPlayer, at: Vector3) -> void:
	r.sim.message(p, {"t": "i", "pos": at, "yaw": 0.0, "pitch": 0.0, "f": 2048})
	ok(p.pos.is_equal_approx(at), "the sim takes %s" % at)

func test_blip_stays_inside() -> void:
	var g: MapGrid = _grid()
	var q: SlidePath = g.slides[0]
	for s: float in [3.0, 12.0, 30.0, 50.0, 63.0]:
		var feet: Vector3 = q.floor_at(s, 0.5)
		var eye: Vector3 = AbilityRules.blip_eye(feet, feet.y + 0.9)
		for look: Vector3 in [q.dir(s), -q.dir(s), Vector3.UP, Vector3.RIGHT]:
			var b: Dictionary = AbilityRules.blip_target(g, eye, look, 14.0)
			if b["ok"]:
				ok(q.inside(b["pos"]) >= 0.0, "from %.0f looking %s: %s" % [s, look, b["pos"]])

# ---- crowds: nobody gets stuck, wherever the player is
func _crowd(where: String) -> void:
	var r: Rig = _rig()
	var p: SimPlayer = r.player()
	var g: MapGrid = r.sim.grid
	var q: SlidePath = g.slides[0]
	var m: Slides = r.sim.module("slides")
	var spot: Vector3 = {"top": Vector3(15, 8, 25), "foot": Vector3(37, -1.6, 15), "far": Vector3(41, 0, 49)}.get(where, Vector3.ZERO)
	var ids: Array[Zom] = []
	for i: int in 70:
		var at: Vector3 = [Vector3(37, -1.6, 17), Vector3(17, 8, 26), Vector3(28, 0, 24)][i % 3] + Vector3((i % 5) * 0.5 - 1.0, 0.0, (i % 4) * 0.5 - 1.0)
		ids.append(r.sim.add_zombie(["walker", "runner", "runner", "brute", "hound"][i % 5], at, 0.0))
	var s: float = 0.0
	var used: Dictionary = {}
	var arrived: Dictionary = {}
	var bad: int = 0
	for t: int in (80 if where == "top" else 60) * 20: # the slowest ones walk round the whole hotel to the top
		if where == "tube": # up and down all the time, as long as it can
			s += 12.0 * Rig.DT
			if s > q.length + 14.0:
				s = 0.0
			_put_tube(p, q, minf(s, q.length))
			if s > q.length:
				_put(r, p, Vector3(37, -1.6, 15))
		else:
			_put(r, p, spot)
		r.step()
		# At the desk, the back rows can be moved to a new window once
		# the lobby fills. Count who reached us during the minute.
		if where == "far":
			for z: Zom in ids:
				if not z.gone and not z.outside() and z.pos.distance_to(p.pos) < 12.0:
					arrived[z.id] = true
		for id: int in m.runs:
			used[id] = true
			if q.nearest(m.runs[id].z.pos).y > q.r + 0.1 and m.runs[id].t > 0.6:
				bad += 1
	var stuck: int = 0
	for z: Zom in ids:
		if not z.gone and not z.outside() and g.blocked(z.pos, 0.25, 1.7) and z.climb.is_empty():
			stuck += 1
			print("      in a wall: %s %s %s" % [z.ty, z.pos, g.room_at(z.pos)])
	print("      player %s: %d of %d used the slide, longest %.1f s, %d inside at the end" % [where, used.size(), ids.size(), m.longest, m.runs.size()])
	eq(bad, 0, "%s: outside the tube while in it" % where)
	eq(stuck, 0, "%s: in a wall" % where)
	ok(m.longest < 45.0, "%s: %.1f s in the tube" % [where, m.longest])
	if where == "far":
		eq(arrived.size(), ids.size(), "each zombie reached the lobby crowd")
	elif where != "tube":
		var near_: int = 0
		for z: Zom in ids:
			var here: bool = not z.gone and z.pos.distance_to(p.pos) < 12.0
			near_ += 1 if here else 0
			if not here:
				print("      not there: %s %s %s%s" % [z.ty, z.pos.snappedf(0.1), g.room_at(z.pos), ", gone" if z.gone else ""])
		ok(near_ > 60, "%s: %d of 70 arrived" % [where, near_])
	r.done()

func _put_tube(p: SimPlayer, q: SlidePath, s: float) -> void:
	p.pos = q.floor_at(s)

func test_crowd_top() -> void:
	_crowd("top")

func test_crowd_foot() -> void:
	_crowd("foot")

func test_crowd_far() -> void:
	_crowd("far")

func test_crowd_tube() -> void:
	_crowd("tube")

# ---- my own ride
func _mover(g: MapGrid, at: Vector3) -> Mover:
	var m := Mover.new()
	m.grid = g
	m.extra = MapMotion.of(g)
	m.tube = SlideRide.new()
	m.place(at)
	return m

## Walks into the entry, rides, flies out. fps: the result may not depend on it.
func _ride(picks: Dictionary, fps: float, note: bool = false) -> Dictionary:
	var g: MapGrid = _grid(picks)
	var q: SlidePath = g.slides[0]
	var m: Mover = _mover(g, Vector3(17.2, 8, 24))
	m.fwd = 1.0
	var out: Dictionary = {"in": -1.0, "out": -1.0, "top": 0.0, "low": INF, "ang": 0.0, "bad": 0}
	var t: float = 0.0
	while t < 14.0 and (out["out"] < 0.0 or t < out["out"] + 1.5):
		m.step(1.0 / fps)
		t += 1.0 / fps
		if m.tube.riding():
			if out["in"] < 0.0:
				out["in"] = t
			out["top"] = maxf(out["top"], m.tube.v)
			out["low"] = minf(out["low"], m.tube.v)
			out["ang"] = maxf(out["ang"], absf(m.tube.ang))
			out["bad"] += 1 if absf(q.nearest(m.pos).y - q.r) > 0.03 else 0
			m.side = sin(t * 3.0)
		elif out["in"] >= 0.0 and out["out"] < 0.0:
			out["out"] = t
			out["v"] = m.flat_speed()
			m.side = 0.0
			m.fwd = 0.0
	out["pos"] = m.pos
	out["stuck"] = g.blocked(m.pos, 0.36)
	out["time"] = out["out"] - out["in"]
	if note:
		print("      %s: %.2f s, %.1f to %.1f m/s, up to %.0f degrees up the wall, lands at %s" % [picks, out["time"], out["low"], out["top"], rad_to_deg(out["ang"]), m.pos.snapped(Vector3.ONE * 0.1)])
	return out

func test_ride_takes_its_time() -> void:
	for pool: String in ["drained", "flooded", "frozen"]:
		var a: Dictionary = _ride({"pool": pool}, 60.0, true)
		ok(a["in"] > 0.0 and a["out"] > 0.0, "in and out")
		ok(a["time"] > 4.0 and a["time"] < 6.2, "%.2f s" % a["time"])
		ok(a["top"] > 12.0 and a["top"] <= 16.6, "%.1f m/s" % a["top"])
		eq(a["bad"], 0, "always on the wall")
		ok(not a["stuck"] and a["pos"].y < 0.5, "lands free in the pool at %s" % a["pos"])
	var w: Dictionary = _ride({"slide": "waxed"}, 60.0, true)
	ok(w["time"] < 4.7 and w["time"] > 3.0, "waxed is faster: %.2f s" % w["time"])
	near(_ride({}, 240.0)["time"], _ride({}, 45.0)["time"], 0.12, "same at any frame rate")
	var j: Dictionary = _ride({"slide": "jammed"}, 60.0)
	ok(j["in"] < 0.0, "jammed: nobody gets in")

func test_ride_from_below() -> void:
	var g: MapGrid = _grid({"pool": "frozen"})
	var q: SlidePath = g.slides[0]
	var m: Mover = _mover(g, q.floor_at(q.length) + q.flat_dir(q.length) * 1.5)
	m.yaw = q.yaw(q.length) + PI
	m.fwd = 1.0
	m.want_sprint = true
	var deep: float = q.length
	var was_in: float = 0.0
	for i: int in 60 * 12:
		m.hold_jump = i % 40 < 3
		if i % 40 == 0:
			m.press_jump()
		m.step(1.0 / 60.0)
		if m.tube.riding():
			deep = minf(deep, m.tube.s)
			was_in += 1.0 / 60.0
	print("      from below: %.1f m deep at most, inside %.0f%% of the time" % [q.length - deep, was_in / 12.0 * 100.0])
	ok(was_in > 0.1, "you can get in")
	ok(q.length - deep < 7.0, "but not up: %.1f m" % (q.length - deep))
	ok(was_in < 8.0, "nobody stays inside")

## The top of the tube is no place to stand, and wherever you fall down from it you can walk on.
func test_nobody_stands_on_top() -> void:
	var g: MapGrid = _grid({"pool": "drained"})
	var q: SlidePath = g.slides[0]
	var nav := Nav.new()
	nav.setup(g)
	nav.refresh()
	var goal: int = g.node_at(Vector3(41, 0, 33))
	for s: float in range(1, int(q.length), 3):
		for hold: float in [0.0, 1.0]:                # lets it happen, or runs against it
			var m: Mover = _mover(g, q.at(s) + Vector3.UP * (q.r + 0.4))
			m.yaw = q.yaw(s)
			m.fwd = hold
			var on: float = 0.0
			for i: int in 60 * 6:
				m.step(1.0 / 60.0)
				var n: Vector2 = q.nearest(m.pos)
				if m.on_ground and not m.tube.riding() and n.y > q.r and n.y < q.r + 0.7 and m.pos.y > q.at(n.x).y + 0.35:
					on += 1.0 / 60.0
			ok(on < 3.0, "from %.0f m: %.1f s on top, ends at %s" % [s, on, m.pos])
			var node: int = g.node_at(m.pos)
			ok(node >= 0 and nav.dist(goal, node) < 9999.0, "from %.0f m: zombies get to %s" % [s, m.pos])

func test_pushes_in_the_tube() -> void:
	var g: MapGrid = _grid()
	var q: SlidePath = g.slides[0]
	var m: Mover = _mover(g, Vector3(17, 8, 24))
	m.tube.begin(m, q, 20.0, 10.0)
	for i: int in 60:
		m.step(1.0 / 60.0)
		if i % 10 == 0:
			m.launch(Vector3(14, 14, -9).rotated(Vector3.UP, i))
		ok(m.tube.riding() and absf(q.nearest(m.pos).y - q.r) < 0.03, "a push keeps me inside")
	ok(m.tube.take(m, q.floor_at(50.0)), "a Blip along the tube")
	near(m.tube.s, 50.0, 0.3, "is there")
	m.place(Vector3(41, 0, 49))
	m.step(0.02)
	ok(not m.tube.riding() and m.pos.distance_to(Vector3(41, 0, 49)) < 0.1, "a teleport ends the ride")

func test_quit_in_tube() -> void:
	var r := _rig({}, 2)
	var p := r.player()
	var m: Slides = r.sim.module("slides")
	_put(r, p, r.sim.grid.slides[0].floor_at(12.0))
	r.step()
	ok(m.in_tube(p), "in the tube before leaving")
	r.sim.leave(p, true)
	r.step()
	ok(not m.in_tube(p), "no rider after leaving")
	r.done()

func test_duck_stops_body_and_spells() -> void:
	var g := _grid({"slide": "jammed", "pool": "frozen"})
	var q: SlidePath = g.slides[0]
	var start := Vector3(17, 8, 24.2)
	for mode: String in ["walk", "jump", "slide"]:
		var m := _mover(g, start)
		m.fwd = 1.0
		m.want_sprint = mode != "walk"
		for i: int in 60:
			if i == 8:
				if mode == "jump":
					m.press_jump()
				m.hold_slide = mode == "slide"
			m.step(1.0 / 60.0)
		ok(m.pos.z > 22.5 and not m.tube.riding(), "%s stops in front of the beak: %s" % [mode, m.pos])
		m.fwd = -1.0
		for i: int in 30:
			m.step(1.0 / 60.0)
		ok(m.pos.z > 23.5, "%s can back away" % mode)
	var ice := IceRules.new_ride(start, 0.0)
	for i: int in 40:
		IceRules.step(g, ice, 1.0 / 30.0, 0.0, 0.0)
	ok(ice.pos.z > 22.5, "Ice Slide stops at %s" % ice.pos)
	var b := AbilityRules.blip_target(g, start + Vector3.UP * 1.65, Vector3.FORWARD, 14.0)
	ok(not b.ok or b.pos.z > 22.5, "Blip stops before the duck: %s" % b)
	for s: float in [0.2, q.length - 0.2]:
		var from := q.at(s)
		ok(not AbilityRules.blip_target(g, from, q.dir(s) if s < 1.0 else -q.dir(s), 14.0).ok, "no Blip through a jam at %.1f" % s)
		ok(g.blocked(q.floor_at(s), 0.4), "both ends shut at %.1f" % s)
	var low := _mover(g, q.floor_at(q.length) + q.flat_dir(q.length) * 1.6)
	low.yaw = q.yaw(q.length) + PI
	low.fwd = 1.0
	for i: int in 90:
		low.step(1.0 / 60.0)
		if low.tube.riding():
			break
	ok(not low.tube.riding() and q.inside(low.pos) < 0, "cannot enter from below: %s" % low.pos)
	g.set_open(q.jam)
	var open := _mover(g, start)
	open.fwd = 1.0
	for i: int in 60:
		open.step(1.0 / 60.0)
	ok(open.tube.riding(), "clearing the duck opens the same grid")

func test_duck_recovers_stranded_bodies() -> void:
	var g := _grid({"slide": "jammed"})
	var q: SlidePath = g.slides[0]
	for spot: Vector3 in [Vector3(17, 8, 20.87), Vector3(17, 8, 20.01), q.floor_at(12), q.floor_at(q.length - 3)]:
		var m := _mover(g, spot)
		m.can = false
		for i: int in 30:
			m.step(1.0 / 60.0)
		ok(not m.tube.riding() and q.inside(m.pos) < 0.0 and not g.blocked(m.pos, 0.4), "rescued from %s to %s" % [spot, m.pos])
		ok(m.pos.distance_to(q.top_at if spot.y > 6 else q.foot_at) < 4.0, "returned to the same end")
	g.set_open(q.jam)
	var stuck := _mover(g, q.floor_at(0.55))
	stuck.can = false
	for i: int in 60 * 9:
		stuck.step(1.0 / 60.0)
	ok(q.inside(stuck.pos) < 0 and not stuck.tube.riding() and not g.blocked(stuck.pos, 0.4), "a stranded rider gets out without input: %s" % stuck.pos)

func test_duck_recovers_sim_and_reopens() -> void:
	var r := _rig({"slide": "jammed"})
	var g := r.sim.grid
	var q: SlidePath = g.slides[0]
	var slides: Slides = r.sim.module("slides")
	var deck := g.node_at(Vector3(15, 8, 21))
	var beak := g.node_at(Vector3(17, 8, 23.2))
	var nav := r.sim.nav
	ok(g.blocked(Vector3(16, 8, 21), 0.4) and not nav.reachable(q.top_node), "no route into the duck across the deck")
	ok(nav.standing(beak) != beak and nav.dist(beak, deck) < INF, "can still chase somebody standing next to the beak")
	ok(nav.dist(deck, beak) < INF, "can leave the cell beside the beak")
	var p := r.player()
	_put(r, p, q.floor_at(0.6))
	var z := r.sim.add_zombie("runner", q.floor_at(q.length - 2.0), 0.0)
	slides.add(z, q, q.length - 2.0, true)
	r.step()
	ok(not slides.in_tube(p) and p.pos.z > 22.5 and not g.blocked(p.pos, 0.4), "server rescues stranded player at %s" % p.pos)
	ok(not slides.runs.has(z.id) and not z.climb.has("tube") and not g.blocked(z.pos, 0.4), "zombie back outside at %s" % z.pos)
	g.set_open(q.jam)
	r.sim.nav.refresh()
	ok(not g.blocked(Vector3(16, 8, 21), 0.4) and nav.next(q.top_node, deck) == q.top_node and nav.standing(beak) == beak, "walking route reopens with the duck")
	ok(r.until(12.0, func() -> bool: return z.climb.has("tube")), "zombie can use the cleared slide")
	r.done()
