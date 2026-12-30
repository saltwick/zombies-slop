extends SimModule
## The slot machines. A pull costs next to nothing and gives nothing, except for a very rare jackpot that spits real drops across the floor.
## The result is known when the lever is pulled; the clients let the reels stop at the times in the event. Numbers: data/slots.json.
## Any map item of kind "slots" is a machine. State g.reels {item id: {s: idle|spin|spit|rest, show: [three symbols], t: seconds since s began, left: seconds until it ends, by, win}}.
## Events: slot{a: pull, id, pid, show, stops, near, win} | {a: lose|jackpot|spit|end, id, pid}. A pull is no `buy`: nothing that pays for purchases may hear it.

var rigged: bool = false            # dev and tests: the next pull wins
var _plan: Dictionary = {}          # item id -> {queue: loot kinds still to come, at: next time, powerups: what is left of the table}

func _cfg() -> Dictionary:
	return Data.t("slots")

func reset(_phase: String) -> void:
	_plan.clear()
	rigged = false
	var list: Dictionary = {}
	for id: String in sim.grid.items:
		if str(sim.grid.items[id].get("kind", "")) == "slots":
			list[id] = {"s": "idle", "show": _lose(false), "t": 0.0, "left": 0.0, "by": 0, "win": false}
	sim.G["reels"] = list

func _symbols() -> Array:
	return _cfg().get("symbols", ["a", "b", "c"])

## Three that do not match. A near miss shows the same one twice and stops the third late.
func _lose(near: bool) -> Array:
	var a: String = str(sim.pick(_symbols()))
	var others: Array = _symbols().filter(func(k: String) -> bool: return k != a)
	var b: String = a if near else str(sim.pick(others))
	return [a, b, str(sim.pick(others))]

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "slots":
		return false
	var id: String = str(item["id"])
	var m: Dictionary = sim.G["reels"].get(id, {})
	if m.is_empty() or m["s"] != "idle":
		return false
	var cfg: Dictionary = _cfg()
	var win: bool = sim.chance(float(cfg.get("chance", 0.002))) or rigged
	rigged = false
	var near: bool = win or sim.chance(float(cfg.get("near_miss", 0.35)))
	var show: Array = _lose(near)
	if win:
		show[2] = show[0]
	var stops: Array = (cfg.get("stops", [1.0, 1.6, 2.3]) as Array).duplicate()
	if near: # two the same: the last one takes its time, winning or not
		stops[2] = float(stops[2]) + float(cfg.get("near_wait", 0.9))
	_state(m, "spin", float(stops[2]))
	m.merge({"show": show, "by": p.id, "win": win, "near": near, "stops": stops}, true)
	sim.ev("slot", {"a": "pull", "id": id, "pid": p.id, "show": show, "stops": stops, "near": near, "win": win})
	return true

func _state(m: Dictionary, s: String, secs: float) -> void:
	m["s"] = s
	m["t"] = 0.0
	m["left"] = secs
	sim.touch_state()

func tick(dt: float) -> void:
	for id: String in sim.G["reels"]:
		var m: Dictionary = sim.G["reels"][id]
		if m["s"] == "idle":
			continue
		m["t"] = float(m["t"]) + dt
		m["left"] = maxf(0.0, float(m["left"]) - dt)
		if m["s"] == "spit":
			_spit(id, m)
		elif float(m["left"]) > 0.0:
			continue
		elif m["s"] == "spin" and m["win"]:
			_jackpot(id, m)
		elif m["s"] == "spin":
			sim.ev("slot", {"a": "lose", "id": id, "pid": m["by"]})
			_state(m, "sad", float(_cfg().get("sad", 0.9)))
		else: # sad or rest is over
			_state(m, "idle", 0.0)

func _jackpot(id: String, m: Dictionary) -> void:
	var cfg: Dictionary = _cfg()["jackpot"]
	var queue: Array = []
	for kind: String in cfg["loot"]: # fixed numbers in random order, so no jackpot can be bigger than the table says
		for i: int in int(cfg["loot"][kind]):
			queue.insert(sim.rng.randi() % (queue.size() + 1), kind)
	_plan[id] = {"queue": queue, "at": sim.now + float(cfg["wait"]), "powerups": (cfg["powerups"] as Dictionary).duplicate()}
	sim.ev("slot", {"a": "jackpot", "id": id, "pid": m["by"]})
	_state(m, "spit", float(cfg["wait"]) + float(cfg["every"]) * queue.size())

func _spit(id: String, m: Dictionary) -> void:
	var cfg: Dictionary = _cfg()["jackpot"]
	var plan: Dictionary = _plan.get(id, {})
	if plan.is_empty() or (plan["queue"] as Array).is_empty():
		_plan.erase(id)
		sim.ev("slot", {"a": "end", "id": id, "pid": m["by"]})
		_state(m, "rest", float(cfg["rest"]))
		return
	if sim.now < float(plan["at"]):
		return
	plan["at"] = sim.now + float(cfg["every"])
	var kind: String = str((plan["queue"] as Array).pop_back())
	var drops: SimModule = sim.module("drops")
	if drops == null or (sim.G["drops"] as Array).size() >= int(cfg["most_on_floor"]):
		return # the floor is full: this one is lost
	var item: Dictionary = sim.grid.items[id]
	var extra: Dictionary = {}
	match kind:
		"points":
			extra["n"] = int(str(sim.weighted(cfg["points"])))
		"gun":
			var box: SimModule = sim.module("box")
			var who: SimPlayer = sim.players.get(m["by"])
			if box == null or who == null:
				return
			extra["w"] = box.call("roll_weapon", who)
			extra["tier"] = box.call("roll_tier", who, extra["w"])
		"powerup":
			var got: Variant = sim.weighted(plan["powerups"])
			if got == null:
				return
			(plan["powerups"] as Dictionary).erase(got) # each of them once
			kind = str(got)
	var f: Vector3 = item["facing"]
	var mouth: Vector3 = WorldState.vec(cfg["mouth"])
	var from: Vector3 = WorldState.vec(item["pos"]) + Vector3(f.z, 0, -f.x) * mouth.x + Vector3.UP * mouth.y + f * mouth.z
	drops.call("toss", kind, from, landing(item), float(cfg["fly"]), extra)
	sim.ev("slot", {"a": "spit", "id": id, "pid": m["by"]})

## A place on the floor in front of the machine that one can walk to from it, not through a wall, not inside furniture, and with room between the things.
func landing(item: Dictionary) -> Vector3:
	var cfg: Dictionary = _cfg()["jackpot"]
	var stand: Vector3 = WorldState.vec(item["stand"])
	var home: int = sim.nav.standing(sim.grid.node_at(stand))
	var f: Vector3 = item["facing"]
	var best: Vector3 = Vector3(stand.x, sim.grid.floor_at(stand), stand.z)
	var room: float = 0.0
	for i: int in 24:
		var turn: float = deg_to_rad(sim.rng.randf_range(-1.0, 1.0) * float(cfg["side"]))
		var way: Vector3 = f.rotated(Vector3.UP, turn)
		var far: float = sim.rng.randf_range(float(cfg["near"]), float(cfg["far"]))
		var at: Vector3 = WorldState.vec(item["pos"]) + way * far
		at.y = sim.grid.floor_at(Vector3(at.x, stand.y, at.z))
		if absf(at.y - stand.y) > 0.5 or sim.grid.blocked(at, 0.4):
			continue
		var node: int = sim.grid.node_at(at)
		if node < 0 or sim.nav.standing(node) != node or sim.nav.dist(home, node) > float(cfg["walk"]):
			continue
		var eye: Vector3 = stand + Vector3.UP * 2.0
		var over: Vector3 = at + Vector3.UP * 2.0
		if eye.distance_to(over) > 0.2 and sim.grid.ray(eye, (over - eye).normalized(), eye.distance_to(over)) < eye.distance_to(over) - 0.05:
			continue
		var gap: float = 99.0
		for d: Dictionary in sim.G["drops"]:
			gap = minf(gap, at.distance_to(d["pos"]))
		if gap > room:
			room = gap
			best = at
		if gap >= float(cfg["apart"]):
			break
	return best

func world_state(g: Dictionary) -> void:
	for id: String in g["reels"]:
		var m: Dictionary = g["reels"][id]
		m["t"] = snappedf(float(m["t"]), 0.05)
		m["left"] = snappedf(float(m["left"]), 0.05)

## {cmd: "jackpot"}: the next pull of anybody wins, and no machine is out of order any more.
func dev(_p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("cmd", "")) != "jackpot":
		return false
	rigged = m.get("on", true) == true
	for id: String in sim.G["reels"]:
		if sim.G["reels"][id]["s"] == "rest":
			_state(sim.G["reels"][id], "idle", 0.0)
	return true
