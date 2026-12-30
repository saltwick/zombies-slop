extends TestCase
## The diving board of the resort: how high and how far, rhythm, valid landings in every pool, and what the others get to know.

const Rig := preload("res://tests/ai_rig.gd")
const DT := 1.0 / 60.0

static func resort(picks: Dictionary) -> MapGrid:
	return MapGrid.compile(Layout.roll(MapLoader.read("resort"), 5, picks).patched())

func _mover(g: MapGrid, at: Vector3, yaw: float = -PI * 0.5) -> Mover: # facing +x
	var m := Mover.new()
	m.grid = g
	m.stats = Stats.new()
	m.extra = MapMotion.of(g)
	m.yaw = yaw
	m.place(at)
	return m

## Runs to the tip, jumps there. {up, far, at, top speed}
func _leap(g: MapGrid, spring: bool, sprint: bool, side: float = 0.0) -> Dictionary:
	var b: Springboards.Board = Springboards.read(g)[0]
	var m: Mover = _mover(g, b.root + Vector3(-1.4, 0, side))
	if not spring:
		m.extra = null
	m.fwd = 1.0
	m.want_sprint = sprint
	var top: float = m.pos.y
	var from := Vector3.INF
	for i: int in 400:
		if from == Vector3.INF and m.pos.x > b.rect.end.x - (0.95 if spring else 0.2):
			m.press_jump()
			from = m.pos
		m.step(DT)
		top = maxf(top, m.pos.y)
		if from != Vector3.INF and m.on_ground and m.pos.y < 3.0:
			break
	return {"up": top - b.y, "far": m.pos.x - from.x, "at": m.pos, "down": m.on_ground}

func test_fun_board_beats_a_jump() -> void:
	var g: MapGrid = resort({"pool": "flooded", "bridge": "whole"})
	for sprint: bool in [false, true]:
		var a: Dictionary = _leap(g, false, sprint)
		var b: Dictionary = _leap(g, true, sprint)
		print("  board, %s: jump %.2f m up %.1f m far, board %.2f m up %.1f m far, lands %s" % ["sprint" if sprint else "walk", a["up"], a["far"], b["up"], b["far"], b["at"]])
		ok(b["up"] > a["up"] * 2.2 and b["up"] < 3.6, "clearly higher")
		ok(b["far"] > a["far"] * 1.25, "clearly further")
		ok(g.water_at(b["at"]) > b["at"].y, "into the water")

func test_fun_board_rhythm_has_a_cap() -> void:
	var g: MapGrid = resort({"pool": "flooded"})
	var b: Springboards.Board = Springboards.read(g)[0]
	for how: String in ["rhythm", "held"]:
		var m: Mover = _mover(g, b.root + Vector3(3.4, 0, 0))
		var tops: Array[float] = []
		m.hold_jump = how == "held"
		m.press_jump()
		var top: float = 0.0
		var up: bool = false
		for i: int in 1200:
			m.step(DT)
			top = maxf(top, m.pos.y - b.y)
			if up and m.on_ground:
				tops.append(snappedf(top, 0.01))
				top = 0.0
				if how == "rhythm":
					m.press_jump()
			up = not m.on_ground
			if tops.size() == 7:
				break
		print("  %s: %s" % [how, tops])
		if how == "rhythm":
			ok(tops[1] > tops[0] + 0.3 and tops[3] > tops[2], "it builds up")
			near(tops[6], tops[4], 0.05, "and stops")
			ok(tops[6] < 5.9, "below the ceiling")
		else:
			near(tops[6], tops[0], 0.05, "just holding the key builds nothing")

func test_fun_board_lands_well_everywhere() -> void:
	for picks: Dictionary in [{"pool": "drained", "bridge": "whole"}, {"pool": "drained", "bridge": "broken"}, {"pool": "drained", "bridge": "fallen"}, {"pool": "flooded", "bridge": "fallen"}, {"pool": "frozen", "bridge": "whole"}, {"pool": "flooded", "bridge": "whole", "closed": "skybridge"}]:
		var g: MapGrid = resort(picks)
		var b: Springboards.Board = Springboards.read(g)[0]
		var nav := Nav.new()
		nav.setup(g)
		for id: String in g.doors:
			g.set_open(id)
		nav.refresh()
		var goal: int = g.node_at(Vector3(43, 0, 37))
		for deg: int in range(-60, 61, 15):
			for speed: String in ["stand", "walk", "sprint"]:
				var m: Mover = _mover(g, b.root + Vector3(3.2, 0, 0.0), -PI * 0.5 - deg_to_rad(deg))
				m.press_jump()
				m.fwd = 0.0 if speed == "stand" else 1.0
				m.want_sprint = speed == "sprint"
				var left: bool = false
				for i: int in 400:
					m.step(DT)
					left = left or not m.on_ground
					if left and m.on_ground:
						break
				var n: int = g.node_at(m.pos)
				ok(m.on_ground and n >= 0 and not g.blocked(m.pos, 0.36), "%s %d %s stands at %s" % [picks, deg, speed, m.pos])
				ok(n >= 0 and nav.dist(goal, n) < 9999.0 and nav.dist(n, goal) < 9999.0, "%s: zombies get to %s and away" % [picks, m.pos])

func test_fun_board_server_takes_it_and_tells() -> void:
	var g: MapGrid = resort({"pool": "flooded", "bridge": "whole"})
	var r := Rig.new("resort", 2, 5, g)
	r.open_all()
	var p: SimPlayer = r.player(0)
	var m: Mover = _mover(g, Springboards.read(g)[0].root + Vector3(-1.4, 0, 0))
	r.move(p, m.pos)
	r.step(2)
	r.events.clear()
	m.fwd = 1.0
	m.want_sprint = true
	var sent: Array[bool] = [false]
	m.extra.thrown.connect(func(b: Springboards.Board, k: float, l: int) -> void:
		sent[0] = true
		p.pos = m.pos
		r.sim.message(p, {"t": "spring", "id": b.id, "k": k, "l": l}))
	var jumped: bool = false
	for i: int in 150: # 20 packets a second
		if not jumped and m.pos.x > 35.0:
			jumped = true
			m.press_jump()
		for k: int in 3:
			m.step(DT)
		r.sim.message(p, {"t": "i", "pos": m.pos, "yaw": 0.0, "pitch": 0.0, "f": 0, "mana": 100.0})
		r.step()
		ok(p.pos.distance_to(m.pos) < 0.01, "the host believes %s, has %s" % [m.pos, p.pos])
		if jumped and m.on_ground and m.pos.y < 3.0:
			break
	ok(sent[0], "the board threw")
	eq(r.count("spring"), 1, "one event for the others")
	eq(r.count("tp"), 0, "nobody was pulled back")
	r.move(p, Vector3(35, 4.2, 9))
	var walker: Zom = r.sim.add_zombie("walker", Vector3(34.6, 4.2, 9.2), 0.0)
	r.step()
	r.sim.message(p, {"t": "spring", "id": "diving_board", "k": 1.0, "l": 0})
	r.move(p, Vector3(45, 0, 40))
	r.step(20)
	ok(walker.pos.y < -1.0, "the walker on the board went for a swim: %s" % walker.pos)
	r.sim.message(p, {"t": "spring", "id": "diving_board", "k": 1.0, "l": 0})
	r.step()
	eq(r.count("spring"), 2, "not from down here")
	r.sim.message(p, {"t": "spring", "id": 5, "k": "x"})
	r.sim.message(p, {"t": "spring"})
	r.done()

## Zombies come up to you out there, and nobody climbs thin air to do it.
func test_fun_board_is_no_hiding_place() -> void:
	var g: MapGrid = resort({"pool": "drained", "bridge": "whole"})
	var r := Rig.new("resort", 1, 5, g)
	r.open_all()
	var p: SimPlayer = r.player(0)
	p.god = true if "god" in p else false
	r.move(p, Vector3(35, 4.2, 9))
	near(p.pos.y, 4.0, 0.01, "on the board")
	var z: Zom = r.sim.add_zombie("runner", Vector3(43, -1, 21), 0.0)
	ok(r.until(30.0, func() -> bool: return z.pos.distance_to(p.pos) < 1.6), "it came: %s" % z.pos)
	r.done()
