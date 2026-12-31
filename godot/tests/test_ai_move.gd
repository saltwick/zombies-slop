extends TestCase
## Zombies on the real maps: doors, ledges, windows, crowds, being stuck, spitters, attack slots.

const Rig := preload("res://tests/ai_rig.gd")

func test_reaches_player_through_doors() -> void:
	var r := Rig.new()
	r.put(r.player(), 20, 32)
	r.player().god = true
	r.open_all()
	var z: Zom = r.sim.add_zombie("runner", r.at(20, 20), 0.0) # courtyard, the player sits in the first room
	var ok_: bool = r.until(25.0, func() -> bool: return not z.atk.is_empty())
	ok(ok_, "runner never attacked, ended at %s, target %s" % [z.pos, r.player().pos])
	r.done()

func test_closed_door_stops_it() -> void:
	var r := Rig.new()
	r.put(r.player(), 20, 32)
	r.player().god = true
	var z: Zom = r.sim.add_zombie("runner", r.at(20, 20), 0.0)
	var first: Vector3 = z.pos
	r.step(60)
	ok(z.pos.distance_to(first) < 2.5, "walked although the door is shut: %s" % z.pos)
	r.done()

func test_climbs_ledge() -> void:
	var r := Rig.new()
	r.player().god = true
	r.put(r.player(), 19, 31) # on a table, 0.9 m high
	ok(r.player().pos.y > 0.8, "player is not on the table: %s" % r.player().pos)
	var z: Zom = r.sim.add_zombie("runner", r.at(23, 33), 0.0)
	z.speed = 4.0
	var b: AiBrain = r.z.brain_of(z)
	b.reach = 0.5 # so it has to come up
	ok(r.until(20.0, func() -> bool: return not z.climb.is_empty()), "never climbed: %s" % z.pos)
	ok(r.until(5.0, func() -> bool: return z.climb.is_empty() and z.pos.y > 0.8), "not up there: %s" % z.pos)
	r.done()

func test_stairs_to_the_balcony() -> void:
	var r := Rig.new()
	r.player().god = true
	r.open_all()
	r.put(r.player(), 21, 2)
	var list: Array[Zom] = []
	for i: int in 12:
		list.append(r.sim.add_zombie("runner", r.at(18 + i % 6, 6), 0.0))
	var up: Array[int] = [0]
	r.until(14.0, func() -> bool:
		up[0] = 0
		for z: Zom in list:
			up[0] += 1 if z.pos.y > 3.0 else 0
		return up[0] == 12)
	ok(up[0] >= 11, "only %d of 12 are on the balcony" % up[0])
	r.done()

func test_window_and_boards() -> void:
	var r := Rig.new()
	r.player().god = true
	r.put(r.player(), 21, 32)
	var z: Zom = r.sim.add_zombie("walker", r.at(20, 32), 0.0)
	var sp := r.sim.module("spawner") as SpawnerModule
	sp._build()
	sp.place(z, sp._windows[0])
	var id: String = z.win["id"]
	eq(z.state, E.ZS.WINDOW, "state at the window")
	eq(int(r.sim.G["boards"][id]), 6, "boards at the start")
	ok(r.until(12.0, func() -> bool: return z.win.is_empty()), "never came through, boards %s" % r.sim.G["boards"][id])
	eq(int(r.sim.G["boards"][id]), 0, "boards at the end")
	near(r.sim.now - z.born, 6 * 1.3 + 0.8, 0.6, "time to get in")
	ok(r.until(20.0, func() -> bool: return not z.atk.is_empty()), "came in but never attacked")
	r.done()

func test_corner_crowd_does_not_explode() -> void:
	var r := Rig.new()
	r.player().god = true
	r.put(r.player(), 21, 34)
	var list: Array[Zom] = []
	for i: int in 60:
		var a: Zom = r.sim.add_zombie("runner", r.at(21, 34) + Vector3(sin(i * 1.7) * 3.0, 0, cos(i * 1.3) * 3.0), 0.0)
		list.append(a)
	var jump: float = 0.0
	var last: Array[Vector3] = []
	for i: int in 200:
		last.clear()
		for a: Zom in list:
			last.append(a.pos)
		r.step()
		if i > 40:
			for k: int in list.size():
				jump = maxf(jump, last[k].distance_to(list[k].pos))
	var tight: int = 0
	var solid: int = 0
	for i: int in list.size():
		ok(list[i].pos.is_finite(), "position lost")
		if r.sim.grid.blocked(list[i].pos, 0.3):
			solid += 1
		for k: int in i:
			if Vector2(list[i].pos.x - list[k].pos.x, list[i].pos.z - list[k].pos.z).length() < 0.5:
				tight += 1
	ok(jump < 1.2, "a body jumped %.2f m in one tick" % jump)
	ok(tight <= 6, "%d pairs still inside each other" % tight)
	eq(solid, 0, "bodies in walls")
	print("      crowd of 60: %.2f ms average, %.2f worst" % [r.total / 1000.0 / r.ticks, r.worst / 1000.0])
	r.done()

func test_attack_slots() -> void:
	var r := Rig.new()
	r.player().god = true
	r.put(r.player(), 20, 20)
	for i: int in 24:
		r.sim.add_zombie("runner", r.at(20, 20) + Vector3(sin(i * 0.26 * TAU), 0, cos(i * 0.26 * TAU)) * 4.0, 0.0)
	var most: int = 0
	var swings: int = 0
	for i: int in 200:
		r.step()
		var n: int = 0
		for z: Zom in r.sim.zombies.values():
			if not z.atk.is_empty() and not z.atk["done"]:
				n += 1
				if is_equal_approx(float(z.atk["at"]), r.sim.now + 0.42):
					swings += 1
		most = maxi(most, n)
	ok(most <= 5, "%d raise an arm at one player at once" % most)
	ok(most >= 3, "only %d dare to swing" % most)
	print("      swings per second at one surrounded player: %.1f" % (swings / 10.0))
	r.done()

func test_spitter_hits_and_can_be_dodged() -> void:
	var r := Rig.new()
	var p: SimPlayer = r.player()
	r.put(p, 20, 20)
	var z: Zom = r.sim.add_zombie("spitter", p.pos + Vector3(8, 0, 0), 0.0)
	ok(r.until(6.0, func() -> bool: return p.hp < p.max_hp), "never hit a standing player, %d spits" % r.count("spit"))
	ok(r.count("spit") > 0, "no spit event")
	var hp: float = p.hp
	var n: int = r.count("spit")
	r.until(6.0, func() -> bool: return r.count("spit") > n)
	r.move(p, p.pos + Vector3(0, 0, 4))
	r.step(30)
	ok(p.hp >= hp, "hit although the player moved away")
	ok(not z.gone, "spitter lives")
	r.done()

func test_relocates_when_stuck() -> void:
	var r := Rig.new()
	r.player().god = true
	r.put(r.player(), 20, 32)
	# courtyard is shut: this one can never arrive
	var z: Zom = r.sim.add_zombie("walker", r.at(20, 16), 0.0)
	ok(r.until(12.0, func() -> bool: return not z.win.is_empty() or z.pos.distance_to(r.at(20, 16)) > 8.0), "still stands at %s" % z.pos)
	r.done()

func test_throw_does_not_leave_the_map() -> void:
	var r := Rig.new()
	r.put(r.player(), 20, 32)
	r.player().god = true
	var bad: int = 0
	for i: int in 40:
		var z: Zom = r.sim.add_zombie("walker", r.at(19 + i % 4, 31 + i % 3), 0.0)
		r.step(2)
		r.sim.shove(z, Vector3(sin(i), 0, cos(i)), 17.0, 0.8, 1.0)
	r.step(30)
	for z: Zom in r.sim.zombies.values():
		if r.sim.grid.node_at(z.pos) < 0:
			bad += 1
	eq(bad, 0, "zombies inside walls after a throw")
	r.done()

## Attacks, not just path lengths. Feet at the far end of a ramp, in the
## cellar bend, on props, the glass overhang and the rooftop bar.
func test_runners_reach_the_new_landings() -> void:
	for route: Array in [
		["classic", "library", Vector3(37, 4, 27), Vector3(43, 0, 43)],
		["classic", "westhall", Vector3(39, -4, 41), Vector3(17, 0, 45)],
		["classic", "courtyard", Vector3(49, 2, 29), Vector3(39, 0, 49)],
		["classic", "tavern", Vector3(39, 1, 63), Vector3(43, 0, 47)],
		["big", "walk", Vector3(77, 4, 33), Vector3(77, 0, 49)],
		["big", "powerhouse", Vector3(15, -4, 31), Vector3(21, 0, 47)],
		["big", "arcade", Vector3(77, 2, 69), Vector3(65, 0, 65)],
		["big", "wheel", Vector3(31, 0, 17), Vector3(49, 0, 45)],
		["resort", "roof", Vector3(69, 9.2, 39), Vector3(63, 8, 49)],
		["resort", "mezz", Vector3(29, 4, 47), Vector3(53, 0, 53)],
		["resort", "tower2", Vector3(17, 8, 29), Vector3(13, 4, 21)]
	]:
		var r := Rig.new(route[0], 1, 12)
		r.open_all()
		var p := r.player()
		p.god = true
		r.move(p, route[2])
		var label: String = route[0] + " / " + route[1]
		eq(r.sim.grid.room_at(p.pos), route[1], label)
		ok(AbilityRules.stands(r.sim.grid, p.pos), label + " has room to stand at " + str(p.pos))
		var z := r.sim.add_zombie("runner", route[3], 0.0)
		ok(r.until(25.0, func() -> bool: return not z.atk.is_empty()), "%s runner stopped at %s before %s" % [label, z.pos, p.pos])
		r.done()
