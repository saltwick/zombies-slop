extends TestCase
## Slip 'n Slay: the ride starts, leaves ice behind, chills what it meets and ends. And the steering keeps you out of walls.

const Kit := preload("res://tests/toys_kit.gd")

func _ride(k: Variant, p: SimPlayer, seconds: float, speed: float = 12.0) -> void:
	for i: int in roundi(seconds / 0.05):
		p.pos.z -= speed * 0.05
		k.run(0.05)

func test_start_path_end() -> void:
	var k := Kit.make()
	var p: SimPlayer = k.player()
	var ice: SimModule = k.sim.module("ice_ride")
	ice.start(p)
	ok(ice.riding(p), "riding")
	_ride(k, p, 1.0)
	var pts: Array = ice.strips[0]["pts"]
	ok(pts.size() >= 9 and pts.size() <= 21, "ice where the rider has been: %d points" % pts.size())
	var late: Array = ice.join_events(p)
	eq(late[0]["a"], "now", "late joiners get the ice")
	ok((late[0]["strips"][0]["q"] as Array).size() == pts.size(), "all of it")
	k.send(p, {"t": "ice", "off": true})
	ok(not ice.riding(p), "hopped off")
	eq(k.of("ice", "end").size(), 1, "end event")
	k.run(10.5)
	eq(ice.strips.size(), 0, "the ice melts after 10 s")
	k.done()

func test_time_and_teleport_end_it() -> void:
	var k := Kit.make()
	var p: SimPlayer = k.player()
	var ice: SimModule = k.sim.module("ice_ride")
	ice.start(p)
	k.run(7.2)
	ok(ice.riding(p), "a little slack")
	k.run(0.4)
	ok(not ice.riding(p), "over after 7.35 s")
	ice.start(p)
	p.pos += Vector3(20, 0, 0)
	k.run(0.05)
	ok(not ice.riding(p), "a jump of 20 m ends it")
	k.done()

func test_chills_and_freezes() -> void:
	var k := Kit.make()
	var p: SimPlayer = k.player(Vector3(40, 0, 60))
	var close: Zom = k.zombie(Vector3(41, 0, 54), "walker", 1000000.0)
	var near_by: Zom = k.zombie(Vector3(43.5, 0, 54), "walker", 1000000.0)
	var llama: Zom = k.zombie(Vector3(37, 0, 54), "llama", 1000000.0)
	var ice: SimModule = k.sim.module("ice_ride")
	ice.start(p)
	_ride(k, p, 0.8)
	ok(close.status.has("frozen"), "brushed: frozen")
	ok(near_by.status.has("chilled") and not near_by.status.has("frozen"), "nearby: chilled")
	ok(llama.status.has("chilled") and not llama.status.has("frozen"), "big: chilled only")
	var first: float = close.status["frozen"]["end"]
	_ride(k, p, 0.3, 0.0)
	eq(float(close.status["frozen"]["end"]), first, "not frozen again for 6 s")
	k.send(p, {"t": "ice", "off": true})
	var late: Zom = k.zombie(Vector3(40, 0, 57), "walker", 1000000.0)
	k.run(0.2)
	ok(late.status.has("chilled"), "walking on the old strip chills")
	k.done()

func test_steering_stays_out_of_walls() -> void:
	var k := Kit.make()
	k.grid.walls.append(AABB(Vector3(30, 0, 44), Vector3(20, 6, 1)))
	var r: IceRules.Ride = IceRules.new_ride(Vector3(40, 0.1, 60), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bad: int = 0
	for i: int in 900:
		var yaw: float = 0.0 if i < 100 else rng.randf_range(-3.0, 3.0) if i % 30 == 0 else r.yaw
		IceRules.step(k.grid, r, 1.0 / 60.0, yaw, 0.6 if (i / 90) % 2 == 0 else -0.6, 0.0)
		if k.grid.blocked(r.pos, 0.4, 1.8, 0.5) or r.pos.y > 6.0 - 1.8:
			bad += 1
	eq(bad, 0, "never inside anything")
	k.done()

## The real maps: random rides never end up inside a wall (like ../tools/ice.js).
func test_random_rides_on_the_maps() -> void:
	for id: String in ["classic", "big"]:
		var map: Dictionary = Data.map(id)
		if map.is_empty():
			continue
		var grid: MapGrid = MapGrid.compile(map)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var starts: Array = grid.spawns.get("players", [])
		ok(not starts.is_empty(), id + " has spawns")
		var bad: int = 0
		var travelled: float = 0.0
		for n: int in 12:
			var at: Vector3 = starts[n % starts.size()]
			at.y = grid.floor_at(at) + 0.1
			var r: IceRules.Ride = IceRules.new_ride(at, rng.randf() * TAU, 8.0)
			var yaw: float = r.yaw
			var pitch: float = 0.0
			for i: int in 420:
				if i % 40 == 0:
					yaw = rng.randf() * TAU
					pitch = rng.randf_range(-0.8, 0.8)
				travelled += IceRules.step(grid, r, 1.0 / 60.0, yaw, pitch)
				if grid.blocked(r.pos, 0.4, 1.8, 0.6):
					bad += 1
		eq(bad, 0, id + ": frames inside something")
		ok(travelled > 300.0, "%s: the rides go somewhere (%d m)" % [id, travelled])

func test_lid_on_the_maps() -> void:
	for id: String in ["classic", "big"]:
		var map: Dictionary = Data.map(id)
		if map.is_empty():
			continue
		var grid: MapGrid = MapGrid.compile(map)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var starts: Array = grid.spawns.get("players", [])
		var lost: int = 0
		var out_of_map: int = 0
		for n: int in 40:
			var home: Vector3 = starts[n % starts.size()]
			home.y = grid.floor_at(home) + 1.25
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1)).normalized()
			var s: LidRules.Lid = LidRules.new_lid(home, d, n % 2 == 1)
			var caught: bool = false
			for i: int in 220:
				caught = LidRules.step(grid, s, 0.05, [], home, func(_q: LidRules.Body, _s: LidRules.Lid) -> void: pass)
				if s.back.is_empty() and (s.pos.x < 0.0 or s.pos.z < 0.0 or s.pos.x > grid.width * 2.0 or s.pos.z > grid.depth * 2.0 or s.pos.y < -1.0):
					out_of_map += 1
					break
				if caught:
					break
			if not caught:
				lost += 1
		eq(lost, 0, id + ": every throw comes home")
		eq(out_of_map, 0, id + ": no lid leaves the map")
