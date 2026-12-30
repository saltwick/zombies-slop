class_name SpellsHoly
extends RefCounted
## Holy: Holy Beam, Healing Halo, Guardian Angel.

static func check(m: Abilities, c: SpellCast) -> String:
	if c.spell == "guardian_angel":
		c.at = Vector3.INF
		var who: SimPlayer = c.p if c.linked else friend(m, c, [])
		c.target = who.id if who != null else c.p.id
		return ""
	if not c.linked:
		c.at = m.spot(c, c.n("range"))
	return "" if c.at.is_finite() else "aim"

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"smite":
			smite(m, c)
		"halo":
			m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.at, "r": c.n("r")})
			SpellKit.arrive(m, c, c.at, c.n("r"), 0.0)
			SpellKit.patch(m, c, str(c.row["surface"]), c.at, {"r": c.n("r"), "ttl": c.n("ttl"), "save": {"hp": c.n("save_hp"), "safe": c.n("safe")} if c.row.has("save_hp") else {}})
		"guardian_angel":
			angels(m, c)

# ---- pillars ----
static func smite(m: Abilities, c: SpellCast) -> void:
	pillar(m, c, c.at)
	if c.row.has("walk"):
		walk(m, c)
	var extra: int = int(c.n("extra"))
	if extra <= 0:
		return
	var pool: Array[Zom] = m.sim.near(c.at + Vector3.UP, c.n("extra_r")).filter(func(z: Zom) -> bool: return SpellKit.fair(z) and Hooks.flat_dir(c.at, z.pos) != Vector3.ZERO and Vector2(z.pos.x - c.at.x, z.pos.z - c.at.z).length() > c.n("r"))
	pool.sort_custom(func(a: Zom, b: Zom) -> bool: return a.pos.distance_squared_to(c.at) < b.pos.distance_squared_to(c.at))
	for z: Zom in pool.slice(0, extra):
		var one: SpellCast = c.part(c.n("extra_power"))
		one.id = m.sim.new_id()
		pillar(m, one, z.pos)

## Unhinged: rings of pillars walk outwards from the first one, over whatever floor is there.
static func walk(m: Abilities, c: SpellCast) -> void:
	var n: int = int(c.n("walk_n"))
	var turn: float = atan2(c.d.x, c.d.z)
	var eye: Vector3 = c.at + Vector3.UP * 1.2
	for step: int in range(1, int(c.n("walk")) + 1):
		for i: int in n:
			var a: float = turn + (i + (0.5 if step % 2 == 0 else 0.0)) * TAU / n
			var dir := Vector3(sin(a), 0.0, cos(a))
			var far: float = c.n("r") * 1.7 * step
			var at: Vector3 = AbilityRules.floor_under(m.sim.grid, eye + dir * far, 4.0)
			if not at.is_finite() or m.sim.grid.room_at(at) == "" or m.sim.grid.ray(eye, dir, far) < far - 0.1:
				continue
			var one: SpellCast = c.part(c.n("walk_k"))
			one.id = m.sim.new_id()
			m.sim.later(c.n("walk_gap") * step, pillar.bind(m, one, at, step))

static func pillar(m: Abilities, c: SpellCast, at: Vector3, step: int = 0) -> void:
	var top: float = AbilityRules.pillar_top(m.sim.grid, at, c.n("height"))
	m.sim.ev("spell", {"a": "tell", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": c.n("r"), "secs": c.n("delay"), "top": top, "step": step})
	m.sim.later(c.n("delay"), func() -> void:
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": c.n("r"), "top": top, "step": step})
		var mid := Vector3(at.x, (at.y + top) * 0.5, at.z)
		for z: Zom in m.sim.near(mid, (top - at.y) * 0.5 + c.n("r")):
			var d: float = Vector2(z.pos.x - at.x, z.pos.z - at.z).length() - z.radius
			if d > c.n("r") or z.pos.y > top or z.pos.y + z.height < at.y - 0.5 or not SpellKit.fair(z):
				continue
			# marked ones take double from holy things anyway (statuses.json): elites get the same without a mark
			SpellKit.strike(m, c, z, c.n("k") * (c.n("vs_marked") if z.heavy and not z.status.has("marked") else 1.0))
		SpellKit.arrive(m, c, at, c.n("r"), c.n("k")))

# ---- angels ----
## Who is meant: the friend the client named, else the one closest to the crosshair, else whoever casts it.
static func friend(m: Abilities, c: SpellCast, not_these: Array[SimPlayer]) -> SimPlayer:
	var best: SimPlayer = null
	var least: float = c.n("cone")
	for q: SimPlayer in m.sim.active():
		if q == c.p or q.dead or not_these.has(q):
			continue
		var at: Vector3 = q.pos + Vector3.UP * (0.4 if q.down else 1.0)
		var off: float = SpellKit.off(c.o, c.d, at)
		if q.id == c.target:
			off = maxf(0.0, off - float(m.net()["cone_slack"]) - c.n("cone"))
		if off < least and c.o.distance_to(at) <= c.n("range") + (float(m.net()["reach_slack"]) if q.id == c.target else 0.0) and SpellKit.open(m, c.o, at):
			least = off
			best = q
	return best

static func angels(m: Abilities, c: SpellCast) -> void:
	var got: Array[SimPlayer] = [m.sim.players[c.target]]
	for i: int in int(c.n("extra")):
		var next: SimPlayer = null
		for q: SimPlayer in m.sim.active():
			if not q.dead and q != c.p and not got.has(q) and q.pos.distance_to(got[0].pos) <= c.n("range") and (next == null or q.pos.distance_squared_to(got[0].pos) < next.pos.distance_squared_to(got[0].pos)):
				next = q
		if next == null and not got.has(c.p):
			next = c.p
		if next != null:
			got.append(next)
	for q: SimPlayer in got:
		_give(m, c, q)

static func _give(m: Abilities, c: SpellCast, q: SimPlayer) -> void:
	if q.down:
		m.sim.get_up(q, c.p)
		q.hp = roundf(q.max_hp * c.n("save_hp"))
		if q != c.p:
			c.p.revives += 1
		m.sim.ev("angel", {"a": "up", "pid": q.id, "by": c.p.id, "pos": q.pos})
		m.sim.touch_state()
		return
	for r: SpellRun in m.runs.duplicate(): # one each: the new one takes over
		if r is Angel and (r as Angel).who == q:
			m.runs.erase(r)
	var a := Angel.new(m, c)
	a.who = q
	m.start(a)
	m.sim.ev("angel", {"a": "on", "pid": q.id, "by": c.p.id, "secs": c.n("secs"), "pos": q.pos})
	m.sim.touch_state(false)

class Angel extends SpellRun:
	var who: SimPlayer
	var used: bool = false

	func tick(_dt: float) -> bool:
		if used:
			return false
		if m.sim.now - born < c.n("secs") and who.alive():
			return true
		m.sim.ev("angel", {"a": "off", "pid": who.id, "by": c.p.id})
		m.sim.touch_state(false)
		return false

	func stop(_why: String) -> void:
		m.runs.append(self) # the caster went down: the angel stays with whoever has it

## Unhinged halo: nobody in it goes down, once each.
static func halo_saves(m: Abilities, p: SimPlayer, amount: float, from: Vector3) -> bool:
	if roundf(amount) < p.hp:
		return false
	for s: SurfacePatch in (m.sim.surfaces.get("patches") as Dictionary).values():
		if s.save.is_empty() or s.saved.has(p.id) or not SurfaceWork.inside(s, p.pos):
			continue
		s.saved[p.id] = true
		p.hp = roundf(p.max_hp * float(s.save["hp"]))
		p.hurt_t = m.sim.now
		p.safe_t = maxf(p.safe_t, m.sim.now + float(s.save["safe"]))
		m.sim.ev("angel", {"a": "save", "pid": p.id, "by": s.by.id if s.by != null else p.id, "secs": float(s.save["safe"]), "pos": p.pos, "from": from})
		m.sim.touch_state()
		return true
	return false

## The blow that would down somebody with an angel does not.
static func angel_saves(m: Abilities, p: SimPlayer, amount: float, from: Vector3) -> bool:
	if roundf(amount) < p.hp:
		return false
	for r: SpellRun in m.runs:
		if r is Angel and (r as Angel).who == p and not (r as Angel).used:
			var c: SpellCast = r.c
			(r as Angel).used = true
			p.hp = roundf(p.max_hp * c.n("save_hp"))
			p.hurt_t = m.sim.now
			p.safe_t = maxf(p.safe_t, m.sim.now + c.n("safe"))
			Buffs.give(m.sim, p, "guardian_angel", "spell:guardian_angel", "", {"stat": "glide", "add": 1, "secs": c.n("glide")})
			m.sim.ev("angel", {"a": "save", "pid": p.id, "by": c.p.id, "secs": c.n("glide"), "pos": p.pos, "from": from})
			m.sim.touch_state()
			return true
	return false

## Seconds an angel still watches over them, 0 = none.
static func angel_left(m: Abilities, p: SimPlayer) -> float:
	for r: SpellRun in m.runs:
		if r is Angel and (r as Angel).who == p and not (r as Angel).used:
			return maxf(0.0, r.c.n("secs") - (m.sim.now - r.born))
	return 0.0
