class_name SimRig
extends RefCounted
## A real Sim with every module on one empty 80 x 80 m room, for tests. Zombies are placed by hand; the round never moves on by itself.

var sim: Sim
var p: SimPlayer
var log: Array = []             # every message sent so far

static func flat_map() -> Dictionary:
	return {"id": "test", "name": "Test", "test": true, "size": [40, 40], "rooms": {"hall": {"name": "Hall", "h": 0, "ceil": 12, "sky": true, "rects": [[1, 1, 38, 38]]}},
		"doors": [], "windows": [], "spawns": {"players": [[20, 20], [21, 20], [22, 20], [23, 20]], "ground": [{"x": 5, "z": 5, "room": "hall"}, {"x": 34, "z": 34, "room": "hall"}]}, "items": []}

func _init(players: int = 1, map: Dictionary = {}) -> void:
	sim = Sim.new().setup({"grid": MapGrid.compile(map if not map.is_empty() else flat_map()), "seed": 7, "dev": true})
	for i: int in players:
		join("P%d" % i)
	p = sim.players[1]
	sim.message(p, {"t": "start"})
	sim.G["round"] = 1
	sim.G["inter"] = 9999.0
	read()

func join(name: String, token: String = "") -> SimPlayer:
	return sim.join({"t": "join", "name": name, "color": 0, "token": token})

## Collects what the sim wants to send; returns only the new messages.
func read() -> Array:
	var fresh: Array = []
	for o: Array in sim.take_outbox():
		fresh.append(o[2])
	log.append_array(fresh)
	return fresh

func run(seconds: float) -> Array:
	var out: Array = []
	for i: int in roundi(seconds / 0.05):
		sim.step(0.05)
		out.append_array(read())
	return out

static func events(list: Array, kind: String) -> Array:
	return list.filter(func(m: Dictionary) -> bool: return m["t"] == "e" and m["k"] == kind)

## A zombie that exists but does nothing: for tests that only look at damage.
func dummy(at: Vector3, hp: float = 1000.0, ty: String = "walker") -> Zom:
	var z: Zom = sim.add_zombie(ty, at, 0.0)
	z.hp = hp
	z.max_hp = hp
	z.state = E.ZS.CHASE
	sim.module("zombies").call("on_spawn", z) # other modules may have changed how it starts
	z.speed = 0.0
	return z

func at(x: float, z: float) -> Vector3:
	return p.pos + Vector3(x, 0, z)

## Extra effects for a player, without needing a real perk.
func grant(q: SimPlayer, effects: Array) -> void:
	q.stats._add = {}
	for e: Dictionary in effects:
		if e.has("hook"):
			(q.stats.hooks.get_or_add(e["hook"], []) as Array).append({"source": "test", "e": e})
		elif e.has("add"):
			(q.stats._add.get_or_add(e["stat"], []) as Array).append([e.get("tag", ""), float(e["add"])])
		else:
			(q.stats._mul.get_or_add(e["stat"], []) as Array).append([e.get("tag", ""), float(e["mul"])])
	q.stats._cache = {}

func done() -> void:
	sim.dispose()
