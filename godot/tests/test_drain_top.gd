extends TestCase
## Sam at the Drain in the wave pool, 2026-12-30: "why cant i jump onto this". You can, and it is no safe place.

const Rig := preload("res://tests/ai_rig.gd")

func test_jump_onto_the_drain() -> void:
	for id: String in ["classic", "big", "resort"]:
		var g := MapGrid.compile(Layout.roll(MapLoader.read(id), 5, {"pool": "drained"} if id == "resort" else {}).patched())
		var it: Dictionary = g.items_of("shrine")[0]
		var m := Mover.new()
		m.grid = g
		m.extra = MapMotion.of(g)
		m.tube = SlideRide.new()
		var from: Vector3 = it["pos"] + (it["facing"] as Vector3) * 2.2
		m.place(Vector3(from.x, g.floor_at(from + Vector3.UP * 0.5), from.z))
		m.yaw = atan2(from.x - it["pos"].x, from.z - it["pos"].z)
		m.fwd = 1.0
		m.press_jump()
		var best: float = -INF
		for i: int in 60:
			m.step(1.0 / 60.0)
			if m.on_ground and Vector2(m.pos.x - it["pos"].x, m.pos.z - it["pos"].z).length() < 0.8:
				best = maxf(best, m.pos.y)
				m.fwd = 0.0
		near(best, it["pos"].y + 1.25, 0.1, "%s: stands on the drain" % id)

func test_zombies_reach_you_there() -> void:
	var r := Rig.new("resort", 1, 7)
	r.sim.layout_picks = {"pool": "drained", "rules": []}
	r.sim.start()
	r.sim.hold_rounds = true
	r.open_all()
	var p: SimPlayer = r.sim.active()[0]
	var it: Dictionary = r.sim.grid.items_of("shrine")[0]
	for i: int in 4:
		r.sim.add_zombie("walker", it["pos"] + (it["facing"] as Vector3) * (4.0 + i * 1.2), 0.0)
	var hp: float = p.hp
	for i: int in 20 * 12:
		p.pos = it["pos"] + Vector3.UP * 1.25
		p.node = r.sim.grid.node_at(p.pos)
		r.step()
		if p.hp < hp:
			break
	ok(p.hp < hp, "they hit somebody who stands on the drain")
	r.done()
