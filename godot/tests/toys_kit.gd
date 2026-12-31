extends RefCounted
## Shared rig for test_toys_*: a real Sim with only the toy modules and what they lean on, on a flat fake floor with box walls.

class Grid extends MapGrid:
	var walls: Array[AABB] = []
	var ceil_y: float = 6.0
	var sky: bool = false

	func _init() -> void:
		width = 64
		depth = 64

	func _solid_column(x: float, z: float) -> bool:
		if x <= 0.0 or z <= 0.0 or x >= width * 2.0 or z >= depth * 2.0:
			return true
		for w: AABB in walls:
			if x >= w.position.x and x <= w.end.x and z >= w.position.z and z <= w.end.z and w.position.y <= 0.0 and w.size.y >= ceil_y:
				return true
		return false

	func node_at(pos: Vector3) -> int:
		return -1 if _solid_column(pos.x, pos.z) else 1

	func floor_at(_pos: Vector3, _step: float = 0.6) -> float:
		return 0.0

	func ceil_at(_pos: Vector3) -> float:
		return ceil_y

	func is_sky(_pos: Vector3) -> bool:
		return sky

	func room_at(_pos: Vector3) -> String:
		return "hall"

	func blocked(pos: Vector3, radius: float, height: float = 1.8, step: float = 0.6) -> bool:
		if pos.x - radius <= 0.0 or pos.z - radius <= 0.0 or pos.x + radius >= width * 2.0 or pos.z + radius >= depth * 2.0:
			return true
		for w: AABB in walls:
			if pos.x + radius > w.position.x and pos.x - radius < w.end.x and pos.z + radius > w.position.z and pos.z - radius < w.end.z and pos.y + step < w.end.y and pos.y + height > w.position.y:
				return true
		return false

	func ray_hit(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
		var best: float = max_dist
		var normal := Vector3.ZERO
		if dir.y < -0.000001 and -from.y / dir.y >= 0.0 and -from.y / dir.y < best:
			best = -from.y / dir.y
			normal = Vector3.UP
		if not sky and dir.y > 0.000001 and (ceil_y - from.y) / dir.y >= 0.0 and (ceil_y - from.y) / dir.y < best:
			best = (ceil_y - from.y) / dir.y
			normal = Vector3.DOWN
		for axis: int in [0, 2]: # the outer walls
			var edge: float = (width if axis == 0 else depth) * 2.0
			if absf(dir[axis]) > 0.000001:
				var t: float = ((edge if dir[axis] > 0.0 else 0.0) - from[axis]) / dir[axis]
				if t >= 0.0 and t < best:
					best = t
					normal = Vector3.ZERO
					normal[axis] = -signf(dir[axis])
		for w: AABB in walls:
			var t0: float = 0.0
			var t1: float = best
			var n := Vector3.ZERO
			var ok: bool = true
			for axis: int in 3:
				if absf(dir[axis]) < 0.000001:
					ok = ok and from[axis] >= w.position[axis] and from[axis] <= w.end[axis]
					continue
				var a: float = (w.position[axis] - from[axis]) / dir[axis]
				var b: float = (w.end[axis] - from[axis]) / dir[axis]
				if minf(a, b) > t0:
					t0 = minf(a, b)
					n = Vector3.ZERO
					n[axis] = -signf(dir[axis])
				t1 = minf(t1, maxf(a, b))
			if ok and t0 <= t1 and t0 < best:
				best = t0
				normal = n
		return {} if best >= max_dist else {"dist": best, "pos": from + dir * best, "normal": normal, "kind": "wall"}

	func ray(from: Vector3, dir: Vector3, max_dist: float) -> float:
		var h: Dictionary = ray_hit(from, dir, max_dist)
		return max_dist if h.is_empty() else float(h["dist"])

class Flat extends Nav:
	func clear(_a: Vector3, _b: Vector3, _r: float) -> bool:
		return true

const MODULES: Array[String] = ["players", "status", "surfaces", "drops", "cards", "gum", "lid", "flame", "cold_ray", "wonder", "ice_ride"]

var sim: Sim
var grid: Grid
var events: Array = []

static func make(round_: int = 10, grid_: MapGrid = null) -> RefCounted:
	var kit: RefCounted = load("res://tests/toys_kit.gd").new()
	kit.build(round_, grid_)
	return kit

func build(round_: int, grid_: MapGrid) -> void:
	sim = Sim.new()
	if grid_ == null:
		grid = Grid.new()
		sim.grid = grid
		sim.nav = Flat.new()
		sim.nav.grid = grid
	else:
		sim.grid = grid_
		sim.nav = Nav.new()
		sim.nav.setup(grid_)
	sim.rng.seed = 7
	sim.load_difficulty()
	for key: String in MODULES:
		sim.add_module((load("res://sim/%s.gd" % key) as GDScript).new(), key)
	sim.reset("play")
	sim.G["round"] = round_

## A player looking down -Z (yaw 0) unless told otherwise.
func player(pos: Vector3 = Vector3(40, 0, 60)) -> SimPlayer:
	var p: SimPlayer = sim.module("players").call("_new_player")
	p.online = true
	p.pos = pos
	p.name = "P%d" % p.id
	sim.touch_standing()
	return p

func arm(p: SimPlayer, id: String, pap: bool = false) -> Dictionary:
	sim.give_weapon(p, id)
	p.weapons[p.cur]["pap"] = pap
	return p.weapons[p.cur]

## A zombie that stands where it is put and is done rising.
func zombie(pos: Vector3, ty: String = "walker", hp: float = -1.0) -> Zom:
	var z: Zom = sim.add_zombie(ty, pos, 0.0)
	z.state = E.ZS.CHASE
	z.ok_pos = z.pos
	if hp > 0.0:
		z.hp = hp
		z.max_hp = hp
	return z

func crowd(center: Vector3, n: int, ty: String = "walker", hp: float = -1.0) -> Array[Zom]:
	var out: Array[Zom] = []
	for i: int in n:
		out.append(zombie(center + Vector3((i % 4) * 1.0 - 1.5, 0.0, (i / 4) * 1.0 - 0.5), ty, hp))
	return out

## Run the game for so many seconds. Events pile up in `events`.
func run(seconds: float) -> void:
	for i: int in maxi(1, roundi(seconds / 0.05)):
		sim.dt = 0.05
		sim.now += 0.05
		sim.rehash()
		sim._run_timers()
		for m: SimModule in sim.modules:
			m.tick(0.05)
	drain()

func send(p: SimPlayer, m: Dictionary) -> void:
	sim.rehash()
	sim.message(p, m)
	drain()

func drain() -> void:
	for o: Array in sim.take_outbox():
		if o[2].get("t") == "e":
			events.append(o[2])

func of(kind: String, a: String = "") -> Array:
	drain()
	return events.filter(func(e: Dictionary) -> bool: return e["k"] == kind and (a == "" or str(e.get("a", "")) == a))

func hp() -> float:
	return float(sim.diff.call("zombie_hp", int(sim.G["round"])))

func done() -> void:
	sim.dispose()
