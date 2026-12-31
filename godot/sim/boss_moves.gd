class_name BossMoves
extends RefCounted
## What THE ROTFATHER does to people: rings to jump, circles to leave, charges, beams, the pull, the rain.
## All numbers in data/boss.json. Warned first (event with `wait`), resolved here.

class Ring: # runs outward over the floor, jump over it
	extends RefCounted
	var pos: Vector3
	var at: float
	var v: float
	var r: float
	var dmg: float
	var hit: Dictionary[int, bool] = {}

class Charge:
	extends RefCounted
	var dir: Vector3
	var left: float
	var at: float
	var v: float
	var more: int
	var hit: Dictionary[int, bool] = {}

class Beams:
	extends RefCounted
	var ang: float
	var w: float
	var n: int
	var at: float
	var end: float
	var again: Dictionary[int, float] = {}

class Pull:
	extends RefCounted
	var at: float
	var end: float
	var again: Dictionary[int, float] = {}

var next: float = 0.0         # no new big attack before
var cast: float = 0.0         # busy until
var force: String = ""        # dev: the next attack
var rings: Array[Ring] = []
var charge: Charge = null
var beams: Beams = null
var pull: Pull = null

var _m: BossModule
var _c: Dictionary
var _last: String = ""
var _run: int = 0             # goes up when attacks are cancelled: their delayed parts stop

func setup(m: BossModule, c: Dictionary) -> void:
	_m = m
	_c = c

func clear() -> void:
	charge = null
	beams = null
	pull = null
	rings.clear()
	cast = 0.0
	_run += 1
	if _m != null and _m.boss != null:
		_m.boss.atk = {}
		_m.boss.stun_t = 0.0

func busy(seconds: float) -> void:
	cast = maxf(cast, _m.sim.now + seconds)

## Later, if this attack was not cancelled and he still lives.
func after(seconds: float, fn: Callable) -> void:
	var run: int = _run
	_m.sim.later(seconds, func() -> void:
		if run == _run and _m.up() and not _m.dying:
			fn.call())

func _hurt(p: SimPlayer, dmg: float, tags: PackedStringArray = BossModule.BODY) -> void:
	_m.sim.damage_player(p, dmg * _m.scale(), _m.boss.pos, tags)

func ring(pos: Vector3, wait: float, r: float, v: float, dmg: float) -> void:
	var w := Ring.new()
	w.pos = pos
	w.at = _m.sim.now + wait
	w.v = v
	w.r = r
	w.dmg = dmg
	rings.append(w)
	_m.say("wave", {"pos": pos, "v": v, "r": r, "wait": wait})

# Negative wait puts a moving ring or beam partway through its course.
func resume(out: Array) -> void:
	var now := _m.sim.now
	for w: Ring in rings:
		out.append({"a": "wave", "pos": w.pos, "v": w.v, "r": w.r, "wait": w.at - now})
	if beams:
		out.append({"a": "sweep", "ang": beams.ang, "w": beams.w, "n": beams.n, "wait": beams.at - now, "dur": beams.end - beams.at, "len": _c["sweep"]["len"]})
	if pull:
		out.append({"a": "pull", "wait": pull.at - now, "dur": pull.end - pull.at, "r": _c["pull"]["r"]})
	if charge:
		out.append({"a": "charge", "pos": _m.boss.pos, "dir": charge.dir, "len": charge.left, "wait": maxf(0.0, charge.at - now)})

func _prey() -> Array[SimPlayer]:
	var out: Array[SimPlayer] = []
	for p: SimPlayer in _m.sim.standing():
		if _m.sim.targetable(p, _m.boss):
			out.append(p)
	return out

# ---- choosing. True = busy, false = walk after somebody ----
func think(z: Zom, t: SimPlayer, d: float, dt: float) -> bool:
	var now: float = _m.sim.now
	if charge != null:
		z.state = E.ZS.CHASE if now >= charge.at else E.ZS.ATTACK
		return true
	if cast > now:
		z.state = E.ZS.ATTACK
		if beams == null:
			z.yaw += sin(atan2(t.pos.x - z.pos.x, t.pos.z - z.pos.z) - z.yaw) * minf(1.0, dt * 3.0)
		return true
	var s: Dictionary = _c["swipe"]
	var i: int = _m.stage - 1
	if now >= z.atk_t and d < float(s["near"]) and now < next:
		z.atk_t = now + float(s["again"][i])
		busy(float(s["busy"][i]))
		_m.say("swipe", {"wait": float(s["wait"][i])})
		after(float(s["wait"][i]), _swipe)
		z.state = E.ZS.ATTACK
		return true
	if now < next:
		return false
	var pool: Array = _c["pool"][i]
	var a: String = _m.sim.pick(pool)
	if a == _last:
		a = _m.sim.pick(pool)
	if force != "":
		a = force
		force = ""
	_last = a
	call("_do_" + a)
	z.state = E.ZS.ATTACK
	return true

func _done(seconds: float) -> void:
	busy(seconds)
	next = _m.sim.now + seconds + _m.at("cooldown") * (float(_c["rage_cooldown"]) if _m.raging() else 1.0)

func _swipe() -> void:
	var z: Zom = _m.boss
	var s: Dictionary = _c["swipe"]
	var front := Vector3(sin(z.yaw), 0.0, cos(z.yaw))
	for p: SimPlayer in _m.sim.standing().duplicate():
		var way := Vector3(p.pos.x - z.pos.x, 0.0, p.pos.z - z.pos.z)
		var k: float = maxf(way.length(), 0.01)
		if k < float(s["reach"]) and p.pos.y - z.pos.y < 3.0 and way.dot(front) / k > 0.1:
			_hurt(p, float(s["dmg"][_m.stage - 1]), ["zombie", "melee", "boss"])

func _do_wave() -> void:
	var w: Dictionary = _c["wave"]
	var n: int = _m.stage + (1 if _m.raging() else 0)
	var wait: float = float(w["wait"])
	_m.say("stomp", {"wait": wait})
	for i: int in n:
		after(i * float(w["gap"]), func() -> void: ring(_m.boss.pos, wait, float(w["r"]), float(w["v"]), float(w["dmg"])))
	_done(wait + (n - 1) * float(w["gap"]) + 0.3)

func _circle(p: SimPlayer, wait: float) -> void:
	var c: Dictionary = _c["circles"]
	AiAttacks.slam(_m.sim, p.pos, float(c["r"]), wait, float(c["dmg"]), _m.boss)

func _do_circles() -> void:
	var c: Dictionary = _c["circles"]
	for p: SimPlayer in _prey():
		_circle(p, float(c["wait"]))
		after(float(c["second"]), func() -> void:
			if p.alive():
				_circle(p, float(c["wait"]) - 0.1))
	_m.say("stomp", {"wait": float(c["wait"])})
	_done(2.0)

func _do_throw() -> void:
	var c: Dictionary = _c["throw"]
	var n: int = 1 + _m.stage
	_m.say("throw", {"wait": float(c["wait"])})
	for i: int in n:
		after(float(c["wait"]) + i * float(c["gap"]), func() -> void: _volley(i == 0))
	_done(0.9 + n * float(c["gap"]))

func _volley(rise: bool) -> void:
	var c: Dictionary = _c["throw"]
	var sim: Sim = _m.sim
	for p: SimPlayer in _prey():
		var at: Vector3 = p.pos
		AiAttacks.spit(sim, _m.boss, at, float(c["dmg"]) * _m.scale(), 5.0, float(c["r"]))
		if rise and sim.zombies.size() < int(c["cap"]) + sim.active().size() * int(c["cap_player"]):
			after(1.1, func() -> void: _get_up(at)) # the bodies get up again

func _get_up(at: Vector3) -> void:
	var sim: Sim = _m.sim
	if sim.calm:
		return
	var z: Zom = sim.add_zombie("walker", at)
	if z == null:
		return
	z.max_hp = maxf(1.0, roundf(z.max_hp * float(_c["throw"]["walker_hp"])))
	z.hp = z.max_hp
	var s := SpawnerModule.Spot.new()
	s.pos = sim.grid.free_spot(at, 0.5)
	s.node = sim.grid.node_at(s.pos)
	if s.node >= 0:
		(sim.module("spawner") as SpawnerModule).place(z, s)

func _do_scream() -> void:
	var c: Dictionary = _c["scream"]
	_m.say("scream", {"wait": float(c["wait"])})
	after(float(c["wait"]), func() -> void:
		for p: SimPlayer in _m.sim.standing():
			_m.sim.ev("drain", {"pid": p.id, "n": int(c["drain"])})
		for i: int in int(c["runners"]) + _m.sim.active().size():
			_m.helper("runner", float(c["hp"])))
	_done(1.9)

func _do_charge() -> void:
	_start_charge(int(_c["charge"]["more"][_m.stage - 1]))
	next = _m.sim.now + 9.0

func _start_charge(more: int) -> void:
	var ps: Array[SimPlayer] = _prey()
	if ps.is_empty():
		return
	var c: Dictionary = _c["charge"]
	var z: Zom = _m.boss
	var way: Vector3 = ps[_m.sim.rng.randi() % ps.size()].pos - z.pos
	way.y = 0.0
	var d: float = maxf(way.length(), 0.01)
	var k := Charge.new()
	var wait: float = float(c["wait_rage" if _m.raging() else "wait"])
	k.dir = way / d
	k.left = minf(float(c["most"]), d + float(c["past"]))
	k.at = _m.sim.now + wait
	k.v = float(c["v_rage" if _m.raging() else "v"])
	k.more = more
	charge = k
	z.yaw = atan2(way.x, way.z)
	busy(wait + k.left / float(c["v"]) + 0.2)
	_m.say("charge", {"pos": z.pos, "dir": k.dir, "len": k.left, "wait": wait})

func _do_sweep() -> void:
	var c: Dictionary = _c["sweep"]
	var mad: bool = _m.raging()
	var b := Beams.new()
	b.n = int(c["n_rage" if mad else "n"])
	b.w = float(c["w_rage" if mad else "w"]) * (1.0 if _m.sim.chance(0.5) else -1.0)
	b.ang = _m.sim.rng.randf() * TAU
	b.at = _m.sim.now + float(c["wait"])
	b.end = b.at + float(c["dur_rage" if mad else "dur"])
	beams = b
	_m.say("sweep", {"ang": b.ang, "w": b.w, "n": b.n, "wait": float(c["wait"]), "dur": b.end - b.at, "len": float(c["len"])})
	_done(b.end - _m.sim.now + 0.3)

func _do_pull() -> void:
	var c: Dictionary = _c["pull"]
	var q := Pull.new()
	q.at = _m.sim.now + float(c["wait"])
	q.end = q.at + float(c["dur"])
	pull = q
	_m.say("pull", {"wait": float(c["wait"]), "dur": float(c["dur"]), "r": float(c["r"])})
	_done(q.end - _m.sim.now + 0.3)

func _do_rain() -> void:
	var c: Dictionary = _c["rain"]
	var n: int = int(c["n"]) + _prey().size() * int(c["per_player"]) + (int(c["rage"]) if _m.raging() else 0)
	_m.say("rain", {"wait": float(c["wait"])})
	for i: int in n:
		after(float(c["wait"]) + i * float(c["gap"]), func() -> void: _drop(i))
	_done(1.6)

func _drop(i: int) -> void:
	var ps: Array[SimPlayer] = _prey()
	if ps.is_empty():
		return
	var c: Dictionary = _c["rain"]
	var o: float = 9.0 if i % 3 else 0.0
	var rng: RandomNumberGenerator = _m.sim.rng
	var at: Vector3 = ps[i % ps.size()].pos + Vector3((rng.randf() - 0.5) * o, 0.0, (rng.randf() - 0.5) * o)
	AiAttacks.slam(_m.sim, at, float(c["r"]), float(c["fall"]), float(c["dmg"]), _m.boss, true)

# ---- running attacks, every tick ----
func tick(dt: float) -> void:
	var ps: Array[SimPlayer] = _m.sim.standing().duplicate()
	var now: float = _m.sim.now
	_tick_rings(ps, now, dt)
	if beams != null and now >= beams.at:
		_tick_beams(ps, now)
	if pull != null and now >= pull.at:
		_tick_pull(ps, now)
	if charge != null and now >= charge.at:
		_tick_charge(ps, now, dt)

func _tick_rings(ps: Array[SimPlayer], now: float, dt: float) -> void:
	for i: int in range(rings.size() - 1, -1, -1):
		var w: Ring = rings[i]
		var r: float = w.v * (now - w.at)
		if r < 0.0:
			continue
		if r > w.r:
			rings.remove_at(i)
			continue
		for p: SimPlayer in ps:
			if not w.hit.has(p.id) and absf(AiAttacks.flat(p.pos, w.pos) - r) < w.v * dt * 0.5 + 0.4 and AiAttacks.grounded(_m.sim, p, float(_c["wave"]["jump"])):
				w.hit[p.id] = true
				_hurt(p, w.dmg)

func _tick_beams(ps: Array[SimPlayer], now: float) -> void:
	if now > beams.end:
		beams = null
		return
	var c: Dictionary = _c["sweep"]
	for i: int in beams.n:
		var a: float = beams.ang + beams.w * (now - beams.at) + i * TAU / beams.n
		var way := Vector2(sin(a), cos(a))
		for p: SimPlayer in ps:
			var v := Vector2(p.pos.x - _m.boss.pos.x, p.pos.z - _m.boss.pos.z)
			var along: float = v.dot(way)
			if along < 1.5 or along > float(c["len"]) or absf(v.cross(way)) > float(c["wide"]) or not AiAttacks.grounded(_m.sim, p, float(c["jump"])):
				continue
			if beams.again.get(p.id, 0.0) <= now:
				beams.again[p.id] = now + float(c["again"])
				_hurt(p, float(c["dmg"]))

## Whoever is dragged in gets chewed, and that heals him. The drag itself is done by the player's own client.
func _tick_pull(ps: Array[SimPlayer], now: float) -> void:
	if now > pull.end:
		pull = null
		return
	var c: Dictionary = _c["pull"]
	var z: Zom = _m.boss
	for p: SimPlayer in ps:
		if AiAttacks.flat(p.pos, z.pos) < float(c["bite"]) and pull.again.get(p.id, 0.0) <= now:
			pull.again[p.id] = now + float(c["again"])
			_hurt(p, float(c["dmg"]))
			z.hp = minf(z.max_hp, z.hp + z.max_hp * float(c["heal"]))
			_m._bar()

func _tick_charge(ps: Array[SimPlayer], now: float, dt: float) -> void:
	var c: Charge = charge
	var conf: Dictionary = _c["charge"]
	var z: Zom = _m.boss
	var step: float = c.v * dt
	var to: Vector3 = z.pos + c.dir * step
	var edge: bool = _m.sim.grid.node_at(to + c.dir * 1.9) < 0
	if edge or c.left <= 0.0:
		charge = null
		cast = 0.0
		if edge:
			z.stun_t = now + float(conf["wall_stun"])
			next = now + float(conf["wall_stun"]) + 0.4
			_m.say("slamwall", {"dur": float(conf["wall_stun"])})
			ring(z.pos, 0.0, 9.0, 10.0, 35.0)
		elif c.more > 0:
			_start_charge(c.more - 1)
		else:
			next = now + (1.0 if _m.raging() else 1.6)
		return
	_m._z.map.land(z, to)
	c.left -= step
	z.state = E.ZS.CHASE
	for p: SimPlayer in ps:
		if not c.hit.has(p.id) and AiAttacks.flat(p.pos, z.pos) < float(conf["reach"]) and p.pos.y - z.pos.y < 3.0:
			c.hit[p.id] = true
			_hurt(p, float(conf["dmg"]))
