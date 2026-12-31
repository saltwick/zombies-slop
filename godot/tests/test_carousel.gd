extends TestCase

const Rig := preload("res://tests/ai_rig.gd")

func _mover(g: MapGrid, pos: Vector3) -> Mover:
	var m := Mover.new()
	m.grid = g
	m.extra = MapMotion.of(g)
	m.place(pos)
	m.extra.sync_carousel(0.0, 0.0)
	return m

func test_step_and_shoot() -> void:
	for layout: String in ["runs", "crashed"]:
		var g := MapGrid.compile(Layout.roll(MapLoader.read("big"), 7, {"ride": layout}).patched())
		var deck := g.carousel
		for i: int in 12:
			var yaw := i * TAU / 12.0
			var at := deck.center + Vector3.BACK.rotated(Vector3.UP, yaw) * (deck.radius + 1.0)
			at.y = g.floor_at(at)
			var m := _mover(g, at)
			m.yaw = yaw
			m.fwd = 1.0
			m.step(0.6)
			ok(deck.holds(m.pos), "%s: walk on from %d" % [layout, i])
			m.fwd = -1.0
			m.step(0.9)
			near(m.pos.y, 0.0, 0.001, "walk off")
		var eye := deck.center + Vector3(2, 1.65, 0)
		ok(g.blocked(deck.center, 0.4), "solid centre")
		near(g.ray(eye, Vector3.LEFT, 6.0), 1.45, 0.01, "post stops a shot")
		near(g.ray(eye, Vector3.RIGHT, 5.0), 5.0, 0.01, "clear shot off the deck")
		var egg: Dictionary = g.quest.ducks.filter(func(d: Dictionary) -> bool: return d.id == "duck2").front()
		near(egg.pos.y - deck.center.y, 0.26, 0.001, "urn stands on deck")
		var shot: Vector3 = egg.pos - Vector3(37, 1.65, 47)
		near(g.ray(egg.pos - shot, shot.normalized(), shot.length()), shot.length(), 0.001, "can hit the urn")

func test_carry_and_jump() -> void:
	var g := MapGrid.compile(MapLoader.read("big"))
	var deck := g.carousel
	var at := deck.center + Vector3.RIGHT * 3.0
	for fps: int in [30, 240]:
		var m := _mover(g, at)
		var dt := 1.0 / fps
		for i: int in fps:
			m.extra.sync_carousel(deck.angle({"power": false}, i * dt), dt)
			m.step(dt)
		eq(m.pos, at, "still without power")
		for i: int in 5 * fps:
			m.extra.sync_carousel(deck.angle({"power": true, "power_at": 1.0}, 1.0 + (i + 1) * dt), dt)
			m.step(dt)
		var a := 5.0 * deck.speed
		var want := deck.center + Vector3(cos(a), 0, -sin(a)) * 3.0
		print("  %d fps: error %.5f m, yaw %.3f rad" % [fps, m.pos.distance_to(want), m.yaw])
		near(m.pos.distance_to(want), 0.0, 0.002, "rides with deck")
		near(m.yaw, a, 0.0001, "turns with deck")
		m.press_jump()
		m.step(Mover.MAX_STEP)
		ok(not m.on_ground, "jumped")
		near(m.vel.dot(deck.tangent(want).normalized()), 3.0 * deck.speed, 0.02, "jump keeps tangent")
		var yaw := m.yaw
		m.step(0.2)
		eq(m.yaw, yaw, "free in the air")

func test_late_join() -> void:
	var r := Rig.new("big", 1, 4)
	ok(not r.sim.G.power, "power starts off")
	r.step(42)
	r.sim.G.power = true
	r.sim.ev("poweron")
	var first := WorldState.build(r.sim)
	var clock := SnapBuffer.new()
	clock.push(Snapshot.build(r.sim), 400.0)
	r.step(170)
	var late := WorldState.build(r.sim)
	var joined := SnapBuffer.new()
	joined.push(Snapshot.build(r.sim), 12.0)
	var deck := r.sim.grid.carousel
	var a := deck.angle(late, joined.server_now(12.0))
	near(a, deck.angle(first, clock.server_now(408.5)), 0.0001, "same angle on different local clocks")
	near(a, deck.speed * 8.5, 0.0001, "only powered seconds count")
	var c := Ctx.new()
	c.net = NetClient.new()
	c.grid = r.sim.grid
	c.G = late
	c.net.snaps.push(Snapshot.build(r.sim), c.net.now())
	var before := c.carousel_angle()
	c.net.snaps.resync()
	eq(c.carousel_angle(), before, "no lurch while unpausing")
	r.done()

func test_zombie_follows_on_and_off() -> void:
	var r := Rig.new("big", 1, 4)
	r.open_all()
	var p := r.player()
	var deck := r.sim.grid.carousel
	r.sim.G.power = true
	r.sim.ev("poweron")
	r.move(p, deck.center + Vector3.RIGHT * 2.0)
	var z: Zom = r.sim.add_zombie("walker", deck.center + Vector3.LEFT * 6.0, 0.0)
	for i: int in 400:
		r.move(p, deck.turn(p.pos, deck.speed * Rig.DT))
		r.step()
		if p.hp < p.max_hp:
			break
	print("  walker at %s, rider at %s, hp %.1f after %.2f s" % [z.pos, p.pos, p.hp, r.sim.now])
	ok(deck.holds(z.pos) and p.hp < p.max_hp, "walker reaches and hurts rider")
	r.move(p, deck.center + Vector3.RIGHT * 8.0)
	ok(r.until(18.0, func() -> bool: return z.pos.distance_to(p.pos) < 1.8 and z.pos.y < 0.01), "follows off")
	r.done()

func test_downed_riders_and_ground() -> void:
	var r := Rig.new("big")
	var deck := r.sim.grid.carousel
	var at := deck.center + Vector3.BACK * 2.5
	var bot: SimPlayer = r.sim.module("bots").call("add_bot")
	r.move(bot, at)
	bot.down = true
	bot.bleed = 20.0
	var m := _mover(r.sim.grid, at)
	m.down = true
	ok(r.sim.G.power and r.sim.G.has("power_at"), "powered from the start")
	for i: int in 20:
		r.step()
		m.extra.sync_carousel(deck.angle(r.sim.G, r.sim.now), Rig.DT)
		m.step(Rig.DT)
	near(m.pos.distance_to(deck.turn(at, deck.speed)), 0.0, 0.001, "downed rider turns")
	near(bot.pos.distance_to(m.pos), 0.0, 0.001, "downed bot turns too")
	r.sim.module("drops").call("drop_at", "coins", at + Vector3.UP)
	near(r.sim.G.drops[-1].pos.y, at.y, 0.001, "drop lands on deck")
	for kind: String in ["ice", "fire"]:
		var patch: SurfacePatch = r.sim.surfaces.call("add", kind, at + Vector3.UP)
		near(patch.pos.y, at.y, 0.001, kind + " on deck")
	r.done()

func test_rim() -> void:
	var g := MapGrid.compile(MapLoader.read("big"))
	var deck := g.carousel
	var at := deck.center + Vector3.RIGHT * (deck.radius + 0.18)
	at.y = g.ground_at(at, 0.4)
	var m := _mover(g, at)
	near(at.y, deck.center.y, 0.001, "feet are partly on deck")
	m.extra.sync_carousel(deck.speed, 1.0)
	m.step(1.0)
	near(m.pos.distance_to(deck.turn(at, deck.speed)), 0.0, 0.001, "rim carries too")
	m.side = 1.0
	m.press_jump()
	m.step(1.0)
	ok(m.on_ground and m.pos.y < 0.01 and not deck.over(m.pos), "jump clear and land outside")
