extends TestCase
## Fire on the ground, decoys, blinded and tiny zombies.

const Rig := preload("res://tests/ai_rig.gd")

func _wall_of_fire(r: Rig, from: Vector3, to: Vector3) -> void:
	var n: int = ceili(from.distance_to(to) / 1.5)
	for i: int in n + 1:
		r.sim.surfaces.call("add", "fire", from.lerp(to, float(i) / n), {"r": 1.0, "ttl": 40.0})

func _burning(r: Rig, z: Zom) -> bool:
	return float(r.sim.surfaces.call("avoid_cost", z.node)) > 0.0

func test_goes_around_fire() -> void:
	var yard: Dictionary = Data.map("classic").duplicate()
	yard["bodies"] = false
	yard["test"] = true
	yard["colliders"] = [] # this fixture needs a clear yard without the gallows plinth
	var r := Rig.new("classic", 1, 11, MapGrid.compile(yard))
	r.player().god = true
	r.put(r.player(), 17, 23)
	_wall_of_fire(r, r.at(21, 22), r.at(21, 25)) # short, the yard is wide
	r.sim.surfaces.call("tick", 0.05)
	ok(r.sim.surfaces.call("avoiding"), "the fire kind is not marked as something to avoid")
	var z: Zom = r.sim.add_zombie("runner", r.at(25, 23), 0.0)
	var burnt := [0]
	var there: bool = r.until(12.0, func() -> bool:
		burnt[0] += 1 if _burning(r, z) else 0
		return not z.atk.is_empty())
	ok(there or z.gone, "never arrived: %s" % z.pos)
	# the diagonal back to the normal way may cut the corner of a half burning cell: a quarter second at most
	print("      %d ticks in the fire on the way around" % burnt[0])
	ok(burnt[0] <= 5, "%d ticks in the fire although there is a way around" % burnt[0])
	r.done()

func test_waits_then_runs_through() -> void:
	var r := Rig.new()
	r.player().god = true
	r.open_all()
	# fire fills the only doorway between two rooms: d_court, cells 21..22 / 26..27
	r.put(r.player(), 21, 31)
	for x: int in [21, 22]:
		for y: int in [26, 27]:
			r.sim.surfaces.call("add", "fire", r.at(x, y), {"r": 1.2, "ttl": 60.0})
	for id: String in r.sim.grid.doors: # no other way
		if id != "d_court":
			r.sim.grid.set_open(id, false)
	r.sim.nav.refresh()
	var z: Zom = r.sim.add_zombie("runner", r.at(21, 22), 0.0)
	z.hp = 100000.0
	z.max_hp = z.hp
	var entered := [-1.0]
	var edge := [-1.0]
	r.until(14.0, func() -> bool:
		if edge[0] < 0.0 and r.z.brain_of(z).fire_t > 0.0:
			edge[0] = r.sim.now
		if _burning(r, z):
			entered[0] = r.sim.now
		return entered[0] >= 0.0)
	ok(edge[0] >= 0.0, "did not stop at the edge")
	ok(entered[0] >= 0.0, "never went through, stands at %s" % z.pos)
	near(entered[0] - edge[0], 3.6, 1.0, "patience")
	r.until(6.0, func() -> bool: return not z.atk.is_empty())
	ok(z.gone or z.pos.z > 55.0, "stuck half way: %s" % z.pos)
	r.done()

func test_decoy_lures() -> void:
	var r := Rig.new()
	var p: SimPlayer = r.player()
	r.put(p, 16, 20)
	var hp: float = p.hp
	var list: Array[Zom] = []
	for i: int in 6:
		list.append(r.sim.add_zombie("runner", r.at(24 + i % 3, 18 + i / 3), 0.0))
	r.z.add_decoy(r.at(27, 20), 3.0)
	r.step(50)
	var fooled: int = 0
	for z: Zom in list:
		if z.pos.distance_to(r.at(27, 20)) < 3.0:
			fooled += 1
	ok(fooled >= 5, "only %d of 6 went for the decoy" % fooled)
	near(p.hp, hp, 0.1, "player hp while they are fooled")
	ok(r.until(8.0, func() -> bool: return p.hp < hp), "they never came back to the player")
	r.done()

func test_blind_ones_wander() -> void:
	var r := Rig.new()
	r.put(r.player(), 20, 20)
	var hp: float = r.player().hp
	for i: int in 4:
		var z: Zom = r.sim.add_zombie("runner", r.at(22 + i, 20), 0.0)
		r.step()
		ok(r.sim.status.call("add", z, "blinded", 5.0), "status refused")
	r.step(60)
	near(r.player().hp, hp, 0.1, "blind zombies hit nobody")
	r.done()
