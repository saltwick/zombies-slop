class_name Summons
extends SimModule
## Everything effects put into the world: decoys, geese, bees, storms, piles of coins, candy. Numbers that are not in the effect: data/progress.json.
## Hits made here are linked: they pay for kills but set off no hooks.
## Events: summon{a: add, id, what, pid, pos, secs, r} | {a: end, id}, pets{v: [[id, pos, yaw]]} for the ones that move, coins{pid, n}, candy{pid}.

class Summon:
	var id: int
	var what: String
	var p: SimPlayer
	var source: String
	var pos: Vector3
	var yaw: float
	var end: float = INF
	var r: float
	var k: float
	var every: float
	var act_t: float = 0.0
	var follow: bool = false
	var target: int = -1
	var decoy: Dictionary = {}   # the row in sim/zombies.gd, so that it can end early

var pals: Array[Summon] = []
var loot: Array[Dictionary] = []   # {id, kind, pos, t, n, reach}: like the rows of drops.gd, but coins must not fly to a magnet
var _tell_t: float = 0.0

func _cfg(part: String) -> Dictionary:
	return Data.row("progress", part)

func reset(_phase: String) -> void:
	pals.clear()
	loot.clear()
	_tell_t = 0.0

# ---- making them ----
func add(p: SimPlayer, pos: Vector3, e: Dictionary, source: String) -> void:
	var what: String = str(e["what"])
	var mine: Array[Summon] = pals.filter(func(q: Summon) -> bool: return q.p == p)
	var same: Array[Summon] = mine.filter(func(q: Summon) -> bool: return q.source == source and q.what == what)
	var secs: float = float(e.get("secs", 5.0))
	if secs <= 0.0 and not same.is_empty():
		return # the one for the whole game is already here
	if same.size() >= int(e.get("max", 1)):
		_end(same[0])
	elif mine.size() >= int(SimActions.limits()["summons"]):
		_end(mine[0])
	var a := Summon.new()
	a.id = sim.new_id()
	a.what = what
	a.p = p
	a.source = source
	a.pos = Vector3(pos.x, sim.grid.floor_at(pos), pos.z)
	a.yaw = p.yaw
	a.end = sim.now + secs if secs > 0.0 else INF
	a.r = float(e.get("r", 3.0))
	a.k = float(e.get("k", 0.0))
	a.every = float(e.get("every_s", 0.5))
	a.act_t = sim.now + a.every
	a.follow = e.get("follow", false)
	pals.append(a)
	if what == "cutout" or what == "bread":
		_lure(a, secs)
	if e.get("hide", false):
		p.hidden_t = maxf(p.hidden_t, sim.now + secs)
	sim.ev("summon", _row(a))

func _lure(a: Summon, secs: float) -> void:
	var brains: SimModule = sim.module("zombies")
	if brains == null or not brains.has_method("add_decoy"):
		return
	brains.call("add_decoy", a.pos, secs, a.r)
	a.decoy = (brains.get("decoys") as Array)[-1]
	for z: Zom in sim.near(a.pos, a.r): # they look right now, not at their next turn to think
		z.tgt_t = minf(z.tgt_t, sim.now)

func _row(a: Summon) -> Dictionary:
	return {"a": "add", "id": a.id, "what": a.what, "pid": a.p.id, "pos": a.pos, "secs": snappedf(a.end - sim.now, 0.1) if a.end < INF else 0.0, "r": a.r}

func _end(a: Summon) -> void:
	pals.erase(a)
	if not a.decoy.is_empty():
		a.decoy["end"] = 0.0
	sim.ev("summon", {"a": "end", "id": a.id})

func can_target(p: SimPlayer, _z: Zom) -> bool:
	return sim.now >= p.hidden_t

func join_events(_p: SimPlayer) -> Array:
	return pals.map(func(a: Summon) -> Dictionary: return {"t": "e", "k": "summon"}.merged(_row(a)))

# ---- running them ----
func tick(dt: float) -> void:
	_loot(dt)
	if pals.is_empty():
		return
	var moving: Array = []
	for a: Summon in pals.duplicate():
		if sim.now >= a.end or not a.p.online:
			_end(a)
			continue
		match a.what:
			"goose": _goose(a, dt)
			"bees": _bees(a, dt)
			"storm": _storm(a)
			_: continue
		moving.append([a.id, a.pos, snappedf(a.yaw, 0.01)])
	if not moving.is_empty() and sim.now >= _tell_t:
		_tell_t = sim.now + float(_cfg("summons")["tell_every"])
		sim.ev("pets", {"v": moving})

func _hurt(a: Summon, z: Zom, tags: PackedStringArray) -> void:
	var h: Hit = Hooks.hit_k(sim, z, a.p, a.k, tags)
	h.linked = true
	h.dir = Hooks.flat_dir(a.pos, z.pos)
	sim.hit(h)

static func _open(z: Zom) -> bool:
	return not z.gone and not z.outside() and z.state != E.ZS.SPAWN

## The closest zombie a goose may go for. One that follows hunts around its owner.
func _prey(a: Summon, leash: float) -> Zom:
	var best: Zom = null
	var least: float = INF
	for z: Zom in sim.near(a.p.pos if a.follow else a.pos, leash):
		var d: float = z.pos.distance_squared_to(a.pos)
		if d < least and _open(z) and sim.sees(a.pos + Vector3.UP * 0.6, z):
			least = d
			best = z
	return best

func _goose(a: Summon, dt: float) -> void:
	var c: Dictionary = _cfg("summons")["goose"]
	var z: Zom = sim.zombies.get(a.target)
	if z == null or sim.now >= a.act_t or not _open(z):
		z = _prey(a, float(c["leash"]))
		a.target = z.id if z != null else -1
	if a.follow and a.pos.distance_to(a.p.pos) > float(c["leash"]) * 2.0: # it always finds you
		a.pos = a.p.pos
	if z != null:
		_step(a, z.pos, z.radius + 0.5, float(c["speed"]) * dt)
	elif a.follow:
		_step(a, a.p.pos, float(c["home"]), float(c["speed"]) * dt)
	if z == null or sim.now < a.act_t or Sim.body_dist(z, a.pos + Vector3.UP * 0.5) > 1.2:
		return
	a.act_t = sim.now + a.every
	_hurt(a, z, ["goose"])
	if z.gone or z.big:
		return
	var brains: SimModule = sim.module("zombies")
	var b: AiBrain = brains.call("brain_of", z) if brains != null and brains.has_method("brain_of") else null
	if b != null: # it turns to the goose for a moment
		b.decoy = {"pos": a.pos, "end": sim.now + float(c["turn"]), "node": sim.grid.node_at(a.pos)}
		z.tgt_t = sim.now + float(c["turn"])

## Straight at it, never through a wall.
func _step(a: Summon, to: Vector3, stop: float, most: float) -> void:
	var dir: Vector3 = Hooks.flat_dir(a.pos, to)
	var d: float = Vector2(to.x - a.pos.x, to.z - a.pos.z).length() - stop
	if dir == Vector3.ZERO or d <= 0.0:
		return
	a.yaw = atan2(-dir.x, -dir.z)
	var len: float = minf(d, most)
	if sim.grid.ray(a.pos + Vector3.UP * 0.5, dir, len + 0.3) < len + 0.3:
		return
	a.pos += dir * len
	a.pos.y = sim.grid.floor_at(a.pos)

## A small cloud that drifts to the next zombie and stings everybody inside.
func _bees(a: Summon, dt: float) -> void:
	var c: Dictionary = _cfg("summons")["bees"]
	var z: Zom = sim.zombies.get(a.target)
	if z == null or not _open(z):
		z = _prey(a, float(c["seek"]))
		a.target = z.id if z != null else -1
	if z != null:
		var v: Vector3 = z.pos - a.pos
		a.pos += v.limit_length(float(c["speed"]) * dt)
	if sim.now < a.act_t:
		return
	a.act_t = sim.now + a.every
	for o: Zom in sim.near(a.pos + Vector3.UP * 0.8, a.r):
		if _open(o):
			_hurt(a, o, ["bees"])

func _storm(a: Summon) -> void:
	a.pos = a.p.pos + Vector3.UP * float(_cfg("summons")["storm"]["high"])
	if sim.now < a.act_t or not a.p.alive():
		return
	a.act_t = sim.now + a.every
	var eye: Vector3 = a.p.pos + Vector3.UP * 1.5
	var seen: Array[Zom] = sim.near(a.p.pos, a.r).filter(func(z: Zom) -> bool: return _open(z) and sim.sees(eye, z))
	if seen.is_empty():
		return
	var z: Zom = sim.pick(seen)
	var at: Vector3 = z.pos
	sim.ev("chain", {"pts": [a.pos, z.chest()], "look": "storm"})
	_hurt(a, z, ["shock"])
	if sim.surfaces != null:
		sim.surfaces.call("touch", at, 1.5, "shock", a.p)

# ---- drops ----
func drop(kind: String, pos: Vector3) -> void:
	var drops: SimModule = sim.module("drops")
	match kind:
		"coins":
			var c: Dictionary = _cfg("coins")
			var piles: Array[Dictionary] = loot.filter(func(d: Dictionary) -> bool: return d["kind"] == "coins")
			if piles.size() >= int(c["most"]):
				loot.erase(piles[0])
			_lay("coins", pos, c)
		"candy":
			_lay("candy", pos, _cfg("candy"))
		"powerup":
			if drops != null and int(drops.get("round_drops")) < int((drops.call("_cfg") as Dictionary).get("per_round", 4)):
				drops.set("round_drops", int(drops.get("round_drops")) + 1)
				sim.drop_at(str(drops.call("_from_bag")), pos)
		_:
			sim.drop_at(kind, pos)

func _lay(kind: String, pos: Vector3, c: Dictionary) -> void:
	var at := Vector3(pos.x, sim.grid.floor_at(pos), pos.z)
	loot.append({"id": sim.new_id(), "kind": kind, "pos": at, "t": float(c["life"]), "n": float(c.get("start", c.get("points", 0)))})
	sim.touch_state()

func _loot(dt: float) -> void:
	for i: int in range(loot.size() - 1, -1, -1):
		var d: Dictionary = loot[i]
		var coins: bool = d["kind"] == "coins"
		var c: Dictionary = _cfg(d["kind"])
		d["t"] = float(d["t"]) - dt
		if coins:
			d["n"] = minf(float(c["max"]), float(d["n"]) + float(c["grow"]) * dt)
		var by: SimPlayer = _walked(d["pos"], float(c["reach"]), not coins)
		if by == null and float(d["t"]) > 0.0:
			continue
		loot.remove_at(i)
		sim.touch_state()
		if by == null:
			continue
		if coins:
			sim.ev("coins", {"pid": by.id, "n": int(d["n"]), "pos": d["pos"]})
		else:
			sim.ev("candy", {"pid": by.id, "pos": d["pos"]})
			sim.module("players").call("heal", by, float(c["heal"]))
		sim.points(by, int(d["n"]), "bonus")

func _walked(at: Vector3, reach: float, magnet: bool) -> SimPlayer:
	for p: SimPlayer in sim.standing():
		var r: float = maxf(reach, p.stats.ask("pickup_radius", reach)) if magnet else reach
		if absf(p.pos.y - at.y) < 2.2 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length_squared() < r * r:
			return p
	return null

## They lie among the power-ups for the client. n grows on its own there: start + grow a second.
func world_state(g: Dictionary) -> void:
	for d: Dictionary in loot:
		(g["drops"] as Array).append({"id": d["id"], "kind": d["kind"], "pos": d["pos"], "t": snappedf(d["t"], 0.1), "n": int(d["n"])})

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("cmd", "")) != "summon":
		return false
	add(p, p.pos, {"what": str(m.get("what", "goose")), "secs": float(m.get("secs", 10)), "k": 0.3, "r": 8.0, "max": 6}, "dev")
	return true
