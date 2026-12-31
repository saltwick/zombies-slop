extends RefCounted
## A real Sim on a real map for tests/test_ai_*.gd: players that stand where they are told and helpers to run time.

const DT := 0.05

var sim: Sim
var z: ZombiesModule
var events: Array[Dictionary] = []   # every `e` message since the start
var worst: int = 0                   # usec, zombies module
var total: int = 0
var ticks: int = 0

func _init(map: String = "classic", players: int = 1, seed_: int = 11, grid: MapGrid = null) -> void:
	sim = Sim.new()
	var opts: Dictionary = {"map": map, "seed": seed_, "dev": true}
	if grid != null:
		opts["grid"] = grid
		grid.map["test"] = true # start() keeps this one instead of rolling a layout of its own
	sim.setup(opts)
	for i: int in players:
		add_player()
	sim.start()
	sim.hold_rounds = true # tests bring their own zombies
	z = sim.module("zombies") as ZombiesModule

func add_player() -> SimPlayer:
	var p: SimPlayer = sim.module("players").call("_new_player")
	p.online = true
	p.name = "P%d" % p.id
	sim.touch_standing()
	return p

func player(i: int = 0) -> SimPlayer:
	return sim.active()[i]

## Stand at the middle of a cell.
func put(p: SimPlayer, cx: int, cz: int) -> void:
	move(p, Vector3(cx * 2.0 + 1.0, 0.0, cz * 2.0 + 1.0))

func move(p: SimPlayer, at: Vector3) -> void:
	p.pos = Vector3(at.x, sim.grid.floor_at(at), at.z)
	var n: int = sim.grid.node_at(p.pos)
	if n >= 0:
		p.node = n

func at(cx: int, cz: int) -> Vector3:
	var v := Vector3(cx * 2.0 + 1.0, 0.0, cz * 2.0 + 1.0)
	v.y = sim.grid.floor_at(v)
	return v

func open_all() -> void:
	for id: String in sim.grid.doors:
		sim.grid.set_open(id)
		sim.G["doors"][id] = true
	sim.nav.refresh()

func step(n: int = 1) -> void:
	for i: int in n:
		sim.step(DT)
		ticks += 1
		total += z.last_usec
		worst = maxi(worst, z.last_usec)
		for m: Array in sim.take_outbox():
			if m[2].get("t") == "e":
				events.append(m[2])

## Runs until the condition holds; false when time ran out.
func until(secs: float, cond: Callable) -> bool:
	for i: int in int(secs / DT):
		step()
		if cond.call():
			return true
	return false

func count(kind: String, a: String = "") -> int:
	var n: int = 0
	for e: Dictionary in events:
		if e["k"] == kind and (a == "" or e.get("a") == a):
			n += 1
	return n

func done() -> void:
	sim.dispose()
