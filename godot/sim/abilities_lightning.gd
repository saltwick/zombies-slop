class_name SpellsLightning
extends RefCounted
## Lightning: Chain Lightning (and the ball it may leave), Rush, Thunderclap, Lightning Sprint.

static func check(m: Abilities, c: SpellCast) -> String:
	c.at = Vector3.INF
	if c.spell == "chain_lightning":
		var z: Zom = lock(m, c)
		if z == null:
			c.target = 0
			return "" if c.row.get("seek", false) else "aim"
		c.target = z.id
	return ""

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"chain_lightning":
			if c.linked:
				pass_on(m, c)
			else:
				c.row["late"] = true
				m.start(Stream.new(m, c))
		"rush":
			rush(m, c)
		"thunderclap":
			if not c.linked and c.p.airborne() and c.p.pos.y - m.sim.grid.floor_at(c.p.pos) > 0.6:
				c.row["late"] = true
				m.start(Slam.new(m, c))
			else:
				clap(m, c, 0.0)
		"lightning_sprint":
			m.start(Sprint.new(m, c))

## The zombie the client named, if it can be; else the one closest to the crosshair.
static func lock(m: Abilities, c: SpellCast) -> Zom:
	var slack: Dictionary = m.net()
	var z: Zom = m.sim.zombies.get(c.target)
	if SpellKit.fair(z) and c.o.distance_to(z.chest()) <= c.n("range") + float(slack["reach_slack"]) and (c.linked or SpellKit.off(c.o, c.d, z.chest()) <= c.n("cone") + float(slack["cone_slack"]) or c.o.distance_to(z.chest()) < 3.0) and m.sim.sees(c.o, z):
		return z
	var best: Zom = null
	var least: float = c.n("cone")
	for q: Zom in m.sim.near(c.o, c.n("range")):
		var off: float = SpellKit.off(c.o, c.d, q.chest())
		if off < least and SpellKit.fair(q) and m.sim.sees(c.o, q):
			least = off
			best = q
	return best

static func pass_on(m: Abilities, c: SpellCast, targets: Array[int] = []) -> void:
	var z: Zom = m.sim.zombies[c.target]
	var at: Vector3 = z.chest()
	var pos: Vector3 = z.pos
	var stun: Array = [["shocked", c.n("stun"), 1.0]]
	var sustained: bool = not targets.is_empty()
	if not sustained:
		m.sim.ev("chain", {"pts": [c.o, at], "look": "", "by": c.p.id})
	var cap: float = c.n("boss") * (c.mul if sustained else 1.0)
	SpellKit.strike(m, c, z, c.n("k"), {"statuses": stun, "dir": c.flat(), "boss": cap, "no_points": sustained})
	SpellKit.touch(m, c, pos, c.n("touch_r"))
	var opts: Dictionary = {"tags": c.tags, "skip": [z], "fade": c.n("fade"), "statuses": stun, "how": "power", "no_tier": true, "boss_cap": cap, "linked": c.linked, "cast": null if c.linked else c.bill}
	if sustained:
		opts["targets"] = targets
	m.sim.module("combat").call("chain", c.p, at, int(c.n("n")), c.n("jump"), Hooks.rh(m.sim) * c.n("k") * c.mul * c.n("fade"), opts)

static func _has_ball(m: Abilities, p: SimPlayer) -> bool:
	for r: SpellRun in m.runs:
		if r is Ball and r.c.p == p:
			return true
	return false

## One press, one bill (including the ball). Only the opener makes a flash or triggers cast effects.
class Stream extends SpellRun:
	var heard: float
	var due: float
	var held: bool = false
	var struck: bool = false
	var targets: Array[int] = []
	var slot: int

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		heard = born
		due = born + c.n("pulse")
		slot = c.p.cur
		c.p.mem["channel"] = c.spell
		if c.target != 0:
			_open()

	func _open() -> void:
		struck = true
		c.at = m.sim.zombies[c.target].pos # an echo aims at the same spot
		SpellsLightning.pass_on(m, c)
		if c.row.has("ball_secs") and not SpellsLightning._has_ball(m, c.p):
			var ball := c.part(1.0)
			ball.target = c.target
			ball.id = m.sim.new_id() # its end cannot close the stream
			m.start(Ball.new(m, ball))
		m.paid(c)

	func hold(_msg: Dictionary) -> void:
		held = true
		heard = m.sim.now

	func tick(_dt: float) -> bool:
		var p: SimPlayer = c.p
		var gum: Dictionary = p.mem.get("gum", {})
		if not p.alive() or p.cur != slot or p.kout or (float(gum.get("t", 0.0)) > m.sim.now and gum["fists"]):
			stop("hands")
			return false
		if m.sim.now > heard + float(m.net()["hold_lost"]):
			stop("lost")
			return false
		var l: SpellLedger = m.ledger(p)
		var free: bool = m.sim.fx_on("zoomies") or p.mem.has("unlimited")
		if struck and not free and l.mana <= 0.001:
			stop("empty")
			return false
		if not held or m.sim.now + 0.001 < due:
			return true
		due = m.sim.now + c.n("pulse")
		c.o = SpellKit.eye(p)
		c.target = 0 # reacquire in the current cone, without the press's latency allowance
		var z: Zom = SpellsLightning.lock(m, c)
		targets = []
		if z != null:
			c.target = z.id
			targets.append(z.id)
			if not struck:
				_open()
			else:
				var full: float = c.n("mana_s") * c.n("pulse")
				var cost: float = full if free else minf(full, maxf(0.0, l.mana))
				if not free:
					l.take(cost)
					c.bill["mana"] += cost
				var part := c.part(cost / c.n("mana"))
				part.target = z.id
				SpellsLightning.pass_on(m, part, targets)
		m.sim.ev("spell", _path())
		if not free and l.mana <= 0.001:
			stop("empty")
			return false
		return true

	func _path() -> Dictionary:
		return {"a": "stream", "spell": c.spell, "id": c.id, "pid": c.p.id, "targets": targets, "spent": c.bill["mana"]}

	func catch_up(p: SimPlayer) -> void:
		m.sim.ev_to(p, "spell", _path())

	func release(_msg: Dictionary) -> void:
		m.runs.erase(self)
		stop("release")

	func stop(why: String) -> void:
		var l: SpellLedger = m.ledger(c.p)
		c.p.mem.erase("channel")
		if struck:
			var field: String = "cd_empty" if why == "empty" or l.mana <= 0.001 else "cd"
			l.cool(m.sim, c.p, c.spell, AbilityRules.cooldown(c.p.stats, c.spell, field))
		else: # only reserved the opener while looking for a target
			l.give(c.p, c.bill["mana"])
		var e: Dictionary = _path()
		e.merge({"a": "stream_end", "how": why, "hit": struck, "cd": float(l.ready.get(c.spell, m.sim.now)) - m.sim.now}, true)
		m.sim.ev("spell", e)

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id}

## Ball lightning: stays where the bolt hit, hops around things in the room and zaps whoever is near.
class Ball extends SpellRun:
	var pos: Vector3
	var zap_t: float
	var hop_t: float

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		var z: Zom = m.sim.zombies.get(c.target)
		pos = _over(z.pos if z != null else c.o + c.flat() * 4.0)
		zap_t = born + 0.4
		hop_t = born + 0.9
		m.sim.ev("spell", _told(c.n("ball_secs")))

	func _told(secs: float) -> Dictionary:
		return {"a": "ball", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": pos, "secs": snappedf(secs, 0.1)}

	func _over(p: Vector3) -> Vector3:
		return Vector3(p.x, m.sim.grid.floor_at(p) + 1.2, p.z)

	func tick(_dt: float) -> bool:
		var now: float = m.sim.now
		if now - born >= c.n("ball_secs"):
			_end()
			return false
		if now >= zap_t:
			zap_t = now + c.n("ball_every")
			_zap()
		if now >= hop_t:
			_hop()
		return true

	func _zap() -> void:
		var list: Array[Zom] = m.sim.near(pos, c.n("ball_r")).filter(func(z: Zom) -> bool: return SpellKit.fair(z) and not z.outside() and m.sim.sees(pos, z))
		list.sort_custom(func(a: Zom, b: Zom) -> bool: return a.pos.distance_squared_to(pos) < b.pos.distance_squared_to(pos))
		for z: Zom in list.slice(0, int(c.n("ball_n"))):
			m.sim.ev("chain", {"pts": [pos, z.chest()], "look": "ball", "by": c.p.id})
			SpellKit.strike(m, c, z, c.n("ball_k"), {"statuses": [["shocked", c.n("stun"), 1.0]]})
		SpellKit.touch(m, c, pos - Vector3.UP * 1.2, 1.0)

	func _hop() -> void:
		var to: Vector3 = Vector3.INF
		var id: int = 0
		var near: Array[Zom] = m.sim.near(pos, c.n("ball_hop")).filter(func(z: Zom) -> bool: return SpellKit.fair(z) and not z.outside() and z.pos.distance_to(pos) > 1.8 and m.sim.sees(pos, z))
		if not near.is_empty():
			var z: Zom = m.sim.pick(near)
			to = _over(z.pos)
			id = z.id
		else: # nobody there: off a piece of furniture or a wall
			var turn: float = m.sim.rng.randf() * TAU
			var dir := Vector3(cos(turn), 0.0, sin(turn))
			var l: float = m.sim.grid.ray(pos, dir, c.n("ball_hop") * 0.6) - 0.6
			if l > 1.0 and AbilityRules.floor_under(m.sim.grid, pos + dir * l, 2.5).is_finite():
				to = _over(pos + dir * l)
		if not to.is_finite():
			hop_t = m.sim.now + 0.2
			return
		var secs: float = clampf(pos.distance_to(to) / 11.0, 0.2, 0.8)
		m.sim.ev("spell", {"a": "hop", "id": c.id, "pid": c.p.id, "spell": c.spell, "from": pos, "to": to, "secs": snappedf(secs, 0.01), "z": id})
		pos = to
		zap_t = maxf(zap_t, m.sim.now + secs)
		hop_t = m.sim.now + secs + m.sim.rng.randf_range(0.5, 1.0)

	func _end() -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": pos})

	func stop(why: String) -> void:
		if why == "leave":
			_end()
		else:
			m.runs.append(self)

	func catch_up(p: SimPlayer) -> void:
		m.sim.ev_to(p, "spell", _told(c.n("ball_secs") - (m.sim.now - born)))

# ---- everybody faster ----
const RUSH := {"move_speed": "run", "fire_rate": "gun", "reload_time": ""}

static func rush(m: Abilities, c: SpellCast) -> void:
	var run := Rush.new(m, c)
	var pids: Array[int] = []
	for q: SimPlayer in m.sim.standing():
		if q != c.p and (q.pos.distance_to(c.p.pos) > c.n("r") or not SpellKit.open(m, SpellKit.eye(c.p), SpellKit.eye(q)) and q.pos.distance_to(c.p.pos) > c.n("r") * 0.6):
			continue
		pids.append(q.id)
		run.with.append(q)
		var gun: float = c.n("gun")
		for stat: String in RUSH:
			var mul: float = c.n(RUSH[stat]) if RUSH[stat] != "" else 1.0 / gun
			Buffs.give(m.sim, q, "rush:" + stat, "spell:rush", "", {"stat": stat, "mul": mul, "secs": c.n("secs")})
		q.mem["rush"] = {"end": m.sim.now + c.n("secs"), "from": m.sim.now, "run": run, "mul": c.n("run")}
	m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.p.pos, "r": c.n("r"), "secs": c.n("secs"), "pids": pids})
	SpellKit.touch(m, c, c.p.pos, c.n("touch_r"))
	m.start(run)
	m.sim.touch_state(false)

## With the glow-up a kill of somebody who has it makes it last longer for everybody who got it from the same cast.
static func rush_on(m: Abilities, p: SimPlayer) -> void:
	var it: Dictionary = p.mem["rush"]
	var run: Rush = it["run"]
	if run.c.row.has("more"):
		for q: SimPlayer in run.with:
			var his: Dictionary = q.mem.get("rush", {})
			if his.get("run") == run:
				his["end"] = clampf(float(his["end"]) + run.c.n("more"), float(his["end"]), maxf(float(his["end"]), float(his["from"]) + run.c.n("most")))
				for stat: String in RUSH:
					if q.buffs.has("rush:" + stat):
						q.buffs["rush:" + stat]["end"] = his["end"]
		m.sim.touch_state(false)

class Rush extends SpellRun:
	var with: Array[SimPlayer] = []

	func tick(_dt: float) -> bool:
		var any: bool = false
		for q: SimPlayer in with:
			var it: Dictionary = q.mem.get("rush", {})
			if it.get("run") != self:
				continue
			if m.sim.now >= float(it["end"]) or not q.alive():
				q.mem.erase("rush")
				continue
			any = true
			if c.row.has("bump_r") and Vector2(q.vel.x, q.vel.z).length() > 3.5:
				_bump(q)
		return any

	func _bump(q: SimPlayer) -> void:
		for z: Zom in m.sim.near(q.pos + Vector3.UP * 0.8, c.n("bump_r")):
			if SpellKit.fair(z) and not z.outside() and m.sim.now >= float(c.seen.get(z.id, 0.0)):
				c.seen[z.id] = m.sim.now + 1.2
				m.sim.ev("spell", {"a": "bump", "id": c.id, "pid": q.id, "spell": c.spell, "z": z.id, "pos": z.chest()})
				SpellKit.strike(m, c, z, c.n("bump_k"), {"statuses": [["shocked", c.n("bump_stun"), 1.0]], "dir": Hooks.flat_dir(q.pos, z.pos)})

	func stop(_why: String) -> void:
		m.runs.append(self) # the others keep theirs

## Everybody small flies away. fallen = metres it was slammed down.
static func clap(m: Abilities, c: SpellCast, fallen: float) -> void:
	var at := Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z)
	var r: float = c.n("r") + minf(fallen * c.n("fall_r"), c.n("fall_r_max"))
	c.at = at
	m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": r, "drop": snappedf(fallen, 0.1)})
	SpellKit.touch(m, c, at, r)
	SpellKit.touch(m, c, at, r, "touch2")
	SpellKit.wave(m, c, at + Vector3.UP * 0.8, r, func(z: Zom) -> void:
		if SpellKit.strike(m, c, z, c.n("k"), {"statuses": []}):
			return
		var dir: Vector3 = Hooks.flat_dir(at, z.pos)
		if z.heavy or z.outside(): # they only stand there and shake
			m.sim.status.call("add", z, "shocked", c.n("stun"), 1.0, c.p, c.linked)
		else:
			m.sim.status.call("remove", z, "shocked") # held ones do not fly
			SpellKit.fling(m, c, z, dir if dir != Vector3.ZERO else c.flat(), c.n("knock"), 0.4, [["shocked", c.n("stun")]]))

## Cast in the air: it goes off where and when the caster lands.
class Slam extends SpellRun:
	var top: float

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		top = c.p.pos.y

	func tick(_dt: float) -> bool:
		var high: float = c.p.pos.y - m.sim.grid.floor_at(c.p.pos)
		if high > 0.35 and c.p.airborne() and m.sim.now - born < 3.0:
			return true
		SpellsLightning.clap(m, c, maxf(0.0, top - c.p.pos.y))
		m.paid(c)
		return false

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id}

class Sprint extends SpellRun:
	var touch_t: float = 0.0

	func tick(_dt: float) -> bool:
		if m.sim.now - born >= c.n("secs") or not c.p.alive():
			_end()
			return false
		if Vector2(c.p.vel.x, c.p.vel.z).length() < 2.0:
			return true
		if m.sim.now >= touch_t:
			touch_t = m.sim.now + 0.2
			SpellKit.touch(m, c, c.p.pos, c.n("touch_r"))
		for z: Zom in m.sim.near(c.p.pos + Vector3.UP * 0.8, c.n("r")):
			if SpellKit.fair(z) and m.sim.now >= float(c.seen.get(z.id, 0.0)):
				c.seen[z.id] = m.sim.now + c.n("each")
				SpellKit.strike(m, c, z, c.n("k"), {"statuses": [["shocked", c.n("stun"), 1.0]], "dir": Hooks.flat_dir(c.p.pos, z.pos)})
		return true

	func release(_msg: Dictionary) -> void:
		born = -99.0

	func _end() -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell})

	func stop(_why: String) -> void:
		_end()

	func row(out: Dictionary) -> void:
		out["sprint"] = {"left": snappedf(c.n("secs") - (m.sim.now - born), 0.1), "mul": c.n("speed_mul")}
