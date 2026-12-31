class_name SpawnerModule
extends SimModule
## Where zombies come from: windows, ground spawns, and thin air for hounds. Port of spawnPoint/place/relocate/spawnOne in ../server/game.js.
## A map row {pos, room, only: ["hound"], weight: 2} can keep a spot for certain types or make it busier.

## One way in.
class Spot:
	extends RefCounted
	var win: AiMap.Win = null
	var pos: Vector3
	var node: int = -1
	var room: String = ""
	var weight: float = 1.0
	var only: Array = []

var _z: ZombiesModule
var _quest: SimModule
var _c: Dictionary
var _ground: Array[Spot] = []
var _windows: Array[Spot] = []
var _arena: Array[Spot] = []
var _built_for: MapGrid = null

func setup() -> void:
	_c = Data.t("ai")["spawn"]

func reset(_phase: String) -> void:
	_built_for = null

func _build() -> void:
	_z = sim.module("zombies") as ZombiesModule
	_quest = sim.module("quest")
	if _built_for == sim.grid:
		return
	_built_for = sim.grid
	_ground.clear()
	_windows.clear()
	_arena.clear()
	var arena: String = _z.map.arena_room
	for row: Dictionary in _z.map.spawn_rows():
		var s := Spot.new()
		s.pos = row["pos"]
		s.node = int(row["node"])
		s.room = row["room"]
		s.weight = float(row.get("weight", 1.0))
		s.only = row.get("only", [])
		if s.node < 0:
			continue
		if s.room == arena:
			_arena.append(s)
		elif not _z.map.away(s.node):
			_ground.append(s)
	for w: AiMap.Win in _z.map.windows():
		var s := Spot.new()
		s.win = w
		s.pos = w.inside
		s.node = w.node
		s.room = w.room
		if s.node >= 0:
			_windows.append(s)

func in_arena() -> bool:
	return _quest != null and bool(_quest.call("fighting"))

## Players zombies can be sent after: those outside the machine room and the arena.
func _prey() -> Array[SimPlayer]:
	var out: Array[SimPlayer] = []
	for p: SimPlayer in sim.standing():
		if not _z.map.away(p.node):
			out.append(p)
	if out.is_empty():
		for p: SimPlayer in sim.active():
			if not p.dead and not _z.map.away(p.node):
				out.append(p)
	return out

func _close(at: Vector3, prey: Array[SimPlayer]) -> bool:
	var near: float = float(_c["near"])
	for p: SimPlayer in prey:
		if absf(p.pos.y - at.y) < float(_c["near_high"]) and Vector2(p.pos.x - at.x, p.pos.z - at.z).length_squared() < near * near:
			return true
	return false

## Null = nowhere right now (everybody is at the machine): try again later.
func spawn_point(ty: String) -> Spot:
	_build()
	if in_arena():
		return sim.pick(_arena) as Spot if not _arena.is_empty() else null
	var prey: Array[SimPlayer] = _prey()
	if prey.is_empty():
		return null
	var p: SimPlayer = prey[sim.rng.randi() % prey.size()]
	var goal: int = p.node
	if goal < 0:
		return null
	var g: AiSteer.Goal = _z.steer.goal_of(p)
	if g != null and g.node >= 0 and not _z.map.away(g.node):
		goal = g.node # its field is ready
	var map: AiMap = _z.map
	var astray: bool = not map.reachable(goal)     # blipped or jumped past a door nobody bought: then the holes in there wake up
	var list: Array[Spot] = []
	var weights: PackedFloat32Array = []
	var sum: float = 0.0
	if ty == "hound":
		for i: int in 60:
			var n: int = map.random_node(sim.rng)
			if n < 0 or map.away(n) or not (astray or map.reachable(n)):
				continue
			var d: float = map.dist(goal, n)
			var at: Vector3 = map.center(n)
			if d > float(_c["hound_min"]) and d < float(_c["hound_max"]) and not _close(at, prey) and sim.surfaces.call("dome_at", at) == null:
				var s := Spot.new()
				s.pos = at
				s.node = n
				return s
	var most: float = float(_c["max_path"])
	for s: Spot in _ground:
		if not s.only.is_empty() and not s.only.has(ty):
			continue
		if not astray and not map.reachable(s.node):
			continue
		var d: float = map.dist(goal, s.node)
		if d >= most or _close(s.pos, prey):
			continue
		var w: float = s.weight * (float(_c["brute_bias"]) if ty == "brute" else 1.0) / ((4.0 + d) * (4.0 + d))
		list.append(s)
		weights.append(w)
		sum += w
	for s: Spot in _windows:
		if not astray and not map.reachable(s.node):
			continue
		var d: float = map.dist(goal, s.node)
		if d >= most:
			continue
		var w: float = float(_c["window_bias"]) / ((4.0 + d) * (4.0 + d))
		list.append(s)
		weights.append(w)
		sum += w
	if list.is_empty():
		return _fallback()
	var t: float = sim.rng.randf() * sum
	for i: int in list.size():
		t -= weights[i]
		if t <= 0.0:
			return list[i]
	return list[0]

func _fallback() -> Spot: # a window of the first room, else any reachable way in
	var first: String = _z.map.start_room
	var some: Array[Spot] = []
	for s: Spot in _windows:
		if s.room == first:
			some.append(s)
	if some.is_empty():
		for s: Spot in _windows + _ground:
			if _z.map.reachable(s.node):
				some.append(s)
	return null if some.is_empty() else some[sim.rng.randi() % some.size()]

func place(z: Zom, s: Spot) -> void:
	_build()
	var b: AiBrain = _z.brain_of(z)
	_z.forget(z)
	var now: float = sim.now
	if s.win != null:
		var w: AiMap.Win = s.win
		var o: float = (sim.rng.randf() - 0.5) * 1.1
		b.win = w
		z.win = w.row
		z.pos = w.outside + Vector3(w.dir.z, 0.0, w.dir.x) * o
		z.yaw = w.yaw
		z.state = E.ZS.WINDOW
		z.node = w.node
		z.ok_pos = w.inside
	else:
		z.pos = s.pos + Vector3(sim.rng.randf() - 0.5, 0.0, sim.rng.randf() - 0.5)
		z.node = s.node
		_z.map.land(z, z.pos, s.node)
		z.state = E.ZS.SPAWN
		z.rise_t = now + float(_c["rise_hound" if z.ty == "hound" else "rise"])
		z.ok_pos = z.pos
	z.last_pos = z.pos
	z.stuck_t = now + 2.0
	z.far_t = now + 2.0

func relocate(z: Zom) -> void:
	var s: Spot = spawn_point(z.ty)
	if s != null:
		place(z, s)

func spawn_one(ty: String) -> Zom:
	var s: Spot = spawn_point(ty)
	if s == null:
		return null
	var z: Zom = sim.add_zombie(ty, s.pos)
	if z != null:
		place(z, s)
	return z
