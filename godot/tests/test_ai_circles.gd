extends TestCase
## Found by the balance bots: walkers went round a crate in the docks for minutes when somebody stood still upstairs, so the round never ended.

const Rig := preload("res://tests/ai_rig.gd")

func test_nobody_circles_a_crate_forever() -> void:
	var r := Rig.new("classic", 1, 1)
	r.open_all()
	var p: SimPlayer = r.player()
	p.god = true
	r.move(p, Vector3(30.0, 4.0, 18.0))
	p.pos.y = 4.0
	p.node = r.sim.grid.node_at(p.pos)
	var all: Array[Zom] = []
	for at: Vector3 in [Vector3(18.0, 0.0, 58.75), Vector3(19.2, 0.0, 58.8), Vector3(20.7, 0.0, 58.9)]:
		all.append(r.sim.add_zombie("walker", at, 0.0))
	var there: bool = r.until(60.0, func() -> bool: return all.all(func(z: Zom) -> bool: return z.pos.y > 2.0))
	ok(there, "walkers never got upstairs: %s" % [all.map(func(z: Zom) -> Vector3: return z.pos)])
	r.done()

## A pack bites one after the other: 30 dogs at once used to take 250 health in a second and a half.
func test_a_pack_leaves_time_to_react() -> void:
	var r := Rig.new("classic", 1, 3)
	var p: SimPlayer = r.player()
	r.sim.G["round"] = 25
	p.perks.append("jug")
	r.sim.refresh_stats(p)
	p.hp = p.max_hp
	p.safe_t = 0.0
	for i: int in 16:
		r.sim.add_zombie("hound", p.pos + Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)) * 2.5, 0.0)
	ok(r.until(5.0, func() -> bool: return p.hp < p.max_hp), "they bite")
	var t0: float = r.sim.now
	ok(r.until(8.0, func() -> bool: return p.down), "and get him in the end")
	ok(r.sim.now - t0 > 2.2, "250 health lasted %.1f s" % (r.sim.now - t0))
	ok(r.sim.now - t0 < 5.0, "still dangerous: %.1f s" % (r.sim.now - t0))
	r.done()
