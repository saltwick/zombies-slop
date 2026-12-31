extends TestCase
## The wave button, the steam room and the pumps that feed them.

const Rig := preload("res://tests/ai_rig.gd")
const Board := preload("res://tests/test_fun_board.gd")
const USUAL := {"rules": [], "pool": "drained", "bridge": "whole", "closed": "none", "power": "pump", "cellar": "dry"}

func _rig(players: int = 1, picks: Dictionary = {}, ready: bool = true) -> Rig:
	var r := Rig.new("resort", players, 5, Board.resort(USUAL.merged(picks, true)))
	r.open_all()
	if ready:
		r.sim.G["power"] = true
		r.sim.module("pumps").call("dev", r.player(), {"cmd": "pumps"})
	for i: int in players:
		r.player(i).points = 5000
	r.step(2)
	r.events.clear()
	return r

func _use(r: Rig, p: SimPlayer, id: String) -> void:
	r.move(p, r.sim.grid.items[id]["stand"])
	p.mem.erase("shop")
	r.sim.message(p, {"t": "use", "id": id})

func _key(r: Rig, id: String, p: SimPlayer = null) -> String:
	return str(Rules.prompt(r.sim.grid.items[id], r.sim.G, r.sim.module("shop").call("row_of", p if p else r.player()), Data.tables).get("key", ""))

func _hold(r: Rig, p: SimPlayer, id: String, secs: float) -> void:
	r.move(p, r.sim.grid.items[id]["stand"])
	r.sim.message(p, {"t": "crank", "id": id, "on": true})
	r.step(int(secs / 0.05))
	r.sim.message(p, {"t": "crank", "on": false})

func _pack(r: Rig, n: int, area: Rect2, tys: Array, y: float = 0.5) -> Array[Zom]:
	var out: Array[Zom] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	while out.size() < n:
		var q := Vector3(rng.randf_range(area.position.x, area.end.x), y, rng.randf_range(area.position.y, area.end.y))
		if r.sim.grid.node_at(q) < 0:
			continue
		q.y = r.sim.grid.floor_at(q)
		if not r.sim.grid.blocked(q, 0.4) and (y > 2.0 or q.y < 2.0): # not on the stairs
			out.append(r.sim.add_zombie(tys[out.size() % tys.size()], q, 0.0))
	return out

## Patches in the hall.
func _floor(r: Rig) -> int:
	var z: SurgeZone = SurgeZone.of(r.sim.grid, r.sim.grid.items["wave"])
	return r.sim.surfaces.patches.values().filter(func(s: SurfacePatch) -> bool: return z.holds(s.pos, 3.0)).size()

const HALL := Rect2(27, 5, 30, 32)

func test_fun_wave_clears_the_hall_in_every_pool() -> void:
	for pool: String in ["drained", "flooded", "frozen"]:
		var r: Rig = _rig(1, {"pool": pool})
		var p: SimPlayer = r.player()
		var lesser: Array[Zom] = _pack(r, 60, HALL, ["walker", "runner", "hound", "spitter"])
		var brutes: Array[Zom] = _pack(r, 3, HALL, ["brute"])
		var deck: Zom = r.sim.add_zombie("walker", Vector3(56, 4.5, 24), 0.0)
		for z: Zom in lesser + brutes + [deck]: # else the quick ones are up on the deck with me before the wave comes
			z.speed = 0.0
		var patches: int = _floor(r)
		r.sim.surfaces.add("fire", Vector3(30, 0, 30), {"r": 1.5, "ttl": 60.0})
		p.god = true
		var before: int = p.points
		_use(r, p, "wave")
		eq(before - p.points, 1000, "it costs a thousand")
		eq(_key(r, "wave"), "prompt_wave_busy", "busy now")
		var alive_at_go: int = -1
		var worst: int = 0
		var most: int = 0
		var dead: int = 0
		for i: int in 240:
			r.step()
			worst = maxi(worst, r.sim.module("surges").get("last_usec"))
			var now: int = r.count("zdie")
			most = maxi(most, now - dead)
			dead = now
			if r.count("surge", "go") == 1 and alive_at_go < 0:
				alive_at_go = lesser.filter(func(z: Zom) -> bool: return not z.gone).size()
			if r.count("surge", "end") > 0:
				break
		eq(alive_at_go, 60, "a warning first")
		eq(lesser.filter(func(z: Zom) -> bool: return not z.gone).size(), 0, "%s: all of them gone" % pool)
		for z: Zom in lesser:
			if not z.gone:
				print("    alive: %s %s state %d hp %d" % [z.ty, z.pos, z.state, z.hp])
		eq(brutes.filter(func(z: Zom) -> bool: return not z.gone and z.hp < z.max_hp).size(), 3, "Big Lads live, a little wet")
		ok(not deck.gone, "nobody on the high deck is hit")
		ok(most <= 5, "at most five a tick: %d" % most)
		eq(p.points - (before - 1000), 800, "points, but never the price back")
		eq(p.hp, p.max_hp, "I am fine")
		eq(_floor(r), 0, "the floor is washed")
		print("  wave, %s: 60 dead, worst tick of the module %d us, at most 5 deaths a tick" % [pool, worst])
		eq(_key(r, "wave"), "prompt_wave_rest", "resting")
		r.step(21 * 20)
		eq(_floor(r), patches, "%s: ice comes back" % pool)
		r.done()

func test_fun_wave_rests_for_rounds() -> void:
	var r: Rig = _rig()
	_use(r, r.player(), "wave")
	ok(r.until(15.0, func() -> bool: return r.count("surge", "end") == 1), "it ends")
	var n: int = r.sim.G["round"]
	var said: Array = []
	for i: int in 4:
		said.append(_key(r, "wave"))
		r.sim.G["round"] = n + i + 1
		r.sim.module("surges").on_round_start(n + i + 1)
	eq(said, ["prompt_wave_rest", "prompt_wave_rest", "prompt_wave_rest_1", "prompt_wave"], "three rounds")
	r.player().points = 10
	_use(r, r.player(), "wave")
	eq(r.count("surge", "warn"), 1, "not without money")
	r.sim.G["round"] = n + 9
	r.player().points = 1000
	_use(r, r.player(), "wave")
	r.step()
	eq(r.count("surge", "warn"), 2, "and again")
	r.done()

func test_fun_wave_carries_a_player_and_lets_go() -> void:
	for picks: Dictionary in [{"pool": "drained"}, {"pool": "flooded"}, {"pool": "frozen"}, {"pool": "drained", "bridge": "fallen"}]:
		var g: MapGrid = Board.resort(USUAL.merged(picks, true))
		var z: SurgeZone = SurgeZone.of(g, g.items["wave"])
		for at: Vector3 in [Vector3(43, 0, 7), Vector3(42, -1.6, 20), Vector3(30, 0, 30), Vector3(43, 0, 36), Vector3(57, 0, 35), Vector3(27, 0, 35), Vector3(55, 0, 15), Vector3(33, 3, 7)]:
			var m := Mover.new()
			m.grid = g
			m.stats = Stats.new()
			m.extra = MapMotion.of(g)
			var spot: Vector3 = g.free_spot(at, 0.4)
			spot.y = g.floor_at(spot + Vector3(0, 0.3, 0))
			m.place(spot)
			var t: float = 0.0
			var ride := SurgeRide.new()
			while t < z.total() + 1.0:
				ride.step(z, m.pos, t, 1.0 / 60.0, 1.65)
				m.extra.wash = ride.pull
				m.step(1.0 / 60.0)
				t += 1.0 / 60.0
			ok(g.node_at(m.pos) >= 0 and not g.blocked(m.pos, 0.36) and m.on_ground, "%s: carried from %s to %s, a good place" % [picks, spot, m.pos])
			ok(ride.been < 2.8 and (spot.y > 1.5 or ride.been > 0.6), "%s: %.1f s under water" % [spot, ride.been])
			var stop: Vector3 = m.pos
			m.fwd = 1.0
			for i: int in 30:
				m.step(1.0 / 60.0)
			var went: float = m.pos.distance_to(stop)
			m.yaw = PI
			for i: int in 60:
				m.step(1.0 / 60.0)
			ok(maxf(went, m.pos.distance_to(stop)) > 0.8, "and free to walk again")

func test_fun_downed_player_survives_the_wave() -> void:
	var r: Rig = _rig(2)
	var p: SimPlayer = r.player(1)
	r.move(p, Vector3(43, 0, 34))
	r.sim.module("players").call("_go_down", p)
	_use(r, r.player(0), "wave")
	ok(r.until(12.0, func() -> bool: return r.count("surge", "end") == 1), "over")
	ok(p.down and not p.dead and p.bleed > 20.0, "still down, still there to be picked up")
	r.done()

const HOT := Rect2(4.5, 50.6, 5.0, 4.8)

func test_fun_steam_kills_a_few() -> void:
	var r: Rig = _rig(2)
	var p: SimPlayer = r.player(0)
	p.god = true
	r.player(1).god = true
	r.move(r.player(1), Vector3(7, 4.5, 53))
	var lesser: Array[Zom] = _pack(r, 20, HOT, ["walker", "runner"], 4.5)
	var brute: Zom = _pack(r, 1, HOT, ["brute"], 4.5)[0]
	for z: Zom in lesser + [brute]:
		z.speed = 0.0
	_use(r, p, "steam")
	r.step()
	eq(r.count("surge", "warn"), 0, "a tap is not enough")
	var before: int = p.points
	_hold(r, p, "steam", 1.0)
	eq(before - p.points, 500, "paid when the valve is open")
	ok(r.until(10.0, func() -> bool: return r.count("surge", "end") == 1), "it ends")
	eq(lesser.filter(func(z: Zom) -> bool: return z.gone).size(), 14, "only so many fit")
	ok(not brute.gone and brute.hp < brute.max_hp * 0.8, "a Big Lad is only hurt")
	ok(p.points - before + 500 <= 280, "a little money: %d" % (p.points - before + 500))
	r.done()

func test_fun_steam_downs_who_stays() -> void:
	var r: Rig = _rig(2)
	var friend: SimPlayer = r.player(0)
	var inside: SimPlayer = r.player(1)
	friend.god = true
	r.move(inside, Vector3(7, 4.5, 53))
	_hold(r, friend, "steam", 1.0)
	ok(r.until(10.0, func() -> bool: return inside.down), "full steam: down")
	ok(r.until(10.0, func() -> bool: return r.count("surge", "end") == 1), "over")
	ok(inside.bleed > 35.0, "%.0f s left to help" % inside.bleed)
	ok(friend.pos.distance_to(inside.pos) < 6.0, "a few steps: %.1f m" % friend.pos.distance_to(inside.pos))
	r.move(friend, inside.pos + Vector3(0.6, 0, 0))
	r.sim.message(friend, {"t": "revive", "id": inside.id, "on": true})
	ok(r.until(6.0, func() -> bool: return not inside.down), "picked up again")
	r.sim.module("surges").call("dev", friend, {"cmd": "surge", "id": "steam"})
	inside.hp = inside.max_hp
	inside.safe_t = 0.0
	_hold(r, friend, "steam", 1.0)
	r.until(5.0, func() -> bool: return r.count("surge", "go") == 2)
	r.step(30)
	r.move(inside, Vector3(20, 4.5, 40))
	r.step(80)
	ok(not inside.down and inside.hp > 0.0, "leaving early costs only a part")
	r.done()

func test_fun_steam_never_ends_a_solo_game() -> void:
	var r: Rig = _rig(1)
	var p: SimPlayer = r.player()
	_hold(r, p, "steam", 1.0)
	r.move(p, Vector3(7, 4.5, 53))
	r.until(10.0, func() -> bool: return r.count("surge", "end") == 1)
	ok(not p.down and p.hp <= p.max_hp * 0.2 and p.hp >= p.max_hp * 0.1, "alone it stops at %d health" % p.hp)
	r.done()

func test_fun_pumps_first() -> void:
	for power: String in ["pump", "roof", "stage"]:
		var r: Rig = _rig(1, {"power": power}, false)
		var p: SimPlayer = r.player()
		r.sim.G["power"] = false # a house rule may start with the lights on
		for a: String in ["pump_blue", "boiler"]:
			ok(r.sim.grid.items[a]["pos"].distance_to(r.sim.grid.items["power"]["pos"]) > 3.0, "%s is not at the lever" % a)
		eq([_key(r, "pump_blue"), _key(r, "boiler"), _key(r, "wave"), _key(r, "steam")], ["prompt_pump_blue_off", "prompt_pump_boiler_off", "prompt_power_off", "prompt_power_off"], "no power")
		_hold(r, p, "pump_blue", 4.0)
		eq(r.count("pump"), 0, "nothing without power")
		r.sim.G["power"] = true
		eq([_key(r, "wave"), _key(r, "steam")], ["prompt_wave_dry", "prompt_steam_dry"], "says what is missing")
		_use(r, p, "wave")
		eq(p.points, 5000, "and costs nothing")
		_hold(r, p, "pump_blue", 1.5)
		eq(_key(r, "pump_blue"), "prompt_pump_blue", "let go too early")
		_hold(r, p, "pump_blue", 3.3)
		eq([_key(r, "pump_blue"), _key(r, "wave"), _key(r, "steam")], ["", "prompt_wave", "prompt_steam_dry"], "one of the two")
		eq(r.count("toast"), 2, "one line for everybody, and the one about the pressure")
		_hold(r, p, "boiler", 3.3)
		eq(_key(r, "steam"), "prompt_steam", "both")
		eq(r.sim.G["pumps"], {"pump_blue": true, "boiler": true}, "late joiners read it in the state")
		r.sim.reset("lobby")
		eq(r.sim.G["pumps"], {"pump_blue": false, "boiler": false}, "a new game starts without")
		r.done()

func test_fun_surge_late_join() -> void:
	var r: Rig = _rig()
	_use(r, r.player(), "wave")
	r.step(70)
	# Exercise the envelope too. The time used to replace the packet type.
	var room := Room.new()
	room.sim = r.sim
	room.handle(11, {"t": "join"})
	var found := 0
	for row: Array in room.packets:
		var e := Protocol.decode_server(row[1])
		if e.get("k") == "surge":
			found += 1
			eq(e["t"], "e", "the packet is an event")
			ok(e["a"] == "go" and e.get("dur", 0.0) > 0.5, "sees the wave where it is: %s" % [e])
	eq(found, 1, "somebody who comes in the middle")
	r.done()

func test_no_overlay_without_water() -> void:
	var c := Ctx.new()
	c.grid = MapGrid.compile({"size": [1, 1], "rooms": {}, "spawns": {}})
	var view := SurgeView.new()
	view.setup(c)
	ok(view.dive == null, "no orphan overlay on a map without surges")
	view.free()

func test_props_release_the_context() -> void:
	var c := Ctx.new()
	var previous: WeakRef = weakref(c)
	c.grid = MapGrid.compile({"size": [1, 1], "rooms": {}, "spawns": {}})
	var props := PropsView.new()
	props.setup(c, WorldMats.new())
	props._place({"id": "stash", "kind": "case", "pos": Vector3.ZERO, "facing": Vector3.FORWARD, "yaw": 0.0})
	c.dispose()
	props.free()
	c = null
	ok(previous.get_ref() == null, "a prop and its row must not keep a dead game alive")
