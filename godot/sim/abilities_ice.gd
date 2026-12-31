class_name SpellsIce
extends RefCounted
## Ice: Ice Patch (and the slide it becomes), Giant Snowball, Ice Lance. Walls of ice: ice_walls.gd.

static func check(m: Abilities, c: SpellCast) -> String:
	if c.spell == "ice_wall":
		return m.sim.module("ice_walls").call("check", c)
	if c.spell == "frost_shot":
		c.row["pts"] = IceRules.strip(m.sim.grid, c.at if c.linked and c.at.is_finite() else c.p.pos, c.flat(), c.n("len"), 0.0 if c.linked else c.n("front"))
		c.at = Vector3.INF
		return "" if not (c.row["pts"] as Array).is_empty() else "aim"
	c.at = Vector3.INF
	if c.spell == "slip_n_slay" and (c.linked or m.sim.module("ice_ride") == null):
		return "busy"
	return ""

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"frost_shot":
			breath(m, c)
			if c.row.has("slide_after") and not c.linked:
				m.start(Slide.new(m, c))
		"ice_wall":
			m.sim.module("ice_walls").call("raise", m, c)
		"snowball":
			m.start(Roll.new(m, c))
		"ice_lance":
			lance(m, c)
		"slip_n_slay":
			m.sim.module("ice_ride").call("start", c.p, c.n("secs"))
			m.start(Ride.new(m, c))

# ---- a breath of frost along the floor ----
static func breath(m: Abilities, c: SpellCast) -> void:
	var pts: Array[Vector3] = c.row["pts"]
	var ends: Array[Vector3] = IceRules.bends(pts)
	var n: int = maxi(1, ends.size() - 1)
	var half: float = c.n("width") * 0.5
	for i: int in n:
		var a: Vector3 = ends[i]
		var b: Vector3 = ends[mini(i + 1, ends.size() - 1)]
		var way := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var l: float = way.length()
		if l > half * 1.5: # patches have round ends: they do not stick out behind the caster or past the last point
			if i == 0:
				a = a.lerp(b, half * 0.6 / l)
			if i == n - 1:
				b = b.lerp(a, half * 0.6 / l)
		var opts: Dictionary = {"r": half, "ttl": c.n("ttl"), "len": Vector2(b.x - a.x, b.z - a.z).length(), "yaw": atan2(a.x - b.x, a.z - b.z) if l > 0.01 else atan2(-c.d.x, -c.d.z), "strip": {"id": c.id, "i": i, "n": n}, "slope": snappedf((b.y - a.y) / maxf(0.1, Vector2(b.x - a.x, b.z - a.z).length()), 0.01)}
		var s: SurfacePatch = SpellKit.patch(m, c, str(c.row["surface"]), (a + b) * 0.5, opts)
		if s != null:
			half = s.r
	m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": ends[0], "pts": ends, "width": snappedf(half * 2.0, 0.01), "secs": c.n("spread"), "solid": c.row.get("solid", false)})
	SpellKit.arrive(m, c, ends[-1], half, c.n("k"))
	var w := SpellKit.Wave.new(m, c)
	w.speed = c.n("len") / maxf(0.05, c.n("spread"))
	var got: Dictionary = {}
	for i: int in range(0, pts.size(), 2):
		for z: Zom in m.sim.near(pts[i] + Vector3.UP * 0.8, half + 0.5):
			if got.has(z) or not SpellKit.fair(z) or absf(z.pos.y - pts[i].y) > 1.6 or Vector2(z.pos.x - pts[i].x, z.pos.z - pts[i].z).length() > half + z.radius or not m.sim.sees(pts[i] + Vector3.UP * 0.9, z):
				continue
			got[z] = true
			w.list.append([i * 0.5, z])
	w.each = func(z: Zom) -> void: SpellKit.strike(m, c, z, c.n("k"), {"dir": c.flat()})
	if w.tick(m.sim.dt):
		m.start(w)

## A block of ice died. Whoever froze it may have the glow-up that takes the neighbours along; those who are ice themselves pass it on.
static func shatter(m: Abilities, z: Zom) -> void:
	var by: SimPlayer = z.status["iced"].get("p")
	if by == null or not AbilityRules.trick(by.stats, "frost_shot", "shatter"):
		return
	var c: SpellCast = m._make(by, "frost_shot")
	c.linked = true
	var pos: Vector3 = z.pos
	m.sim.later(0.08, func() -> void:
		m.sim.ev("spell", {"a": "shards", "id": c.id, "pid": by.id, "spell": c.spell, "pos": pos, "r": c.n("shard_r")})
		SpellKit.blast(m, c, pos + Vector3.UP * 0.8, c.n("shard_r"), c.n("shard_k")))

## The key is still down: after a moment the breath goes on under the feet, and its caster rides on it. The riding itself: sim/ice_ride.gd.
class Slide extends SpellRun:
	var heard: float
	var let_go: bool = false
	var on: bool = false
	var next: float = 0.0

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		heard = m.sim.now

	func hold(_msg: Dictionary) -> void:
		heard = m.sim.now

	func release(_msg: Dictionary) -> void:
		let_go = true

	func tick(dt: float) -> bool:
		var ride: SimModule = m.sim.module("ice_ride")
		if ride == null:
			return false
		if let_go or m.sim.now > heard + float(m.net()["hold_lost"]):
			_off()
			return false
		if not on:
			if m.sim.now - born < c.n("slide_after"):
				return true
			on = true
			ride.call("start", c.p, c.n("slide_secs"), {"id": c.id, "stay": c.n("ribbon_stay"), "ice": c.n("ribbon_ice")})
			return true
		if not ride.call("riding", c.p):
			_off()
			return false
		if not m.sim.fx_on("zoomies") and not m.ledger(c.p).take(c.n("slide_mana") * dt):
			_off()
			return false
		if m.sim.now >= next:
			next = m.sim.now + 0.25
			SpellKit.touch(m, c, Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z), 1.0)
		return true

	func _off() -> void:
		m.cool(c.p, c.spell)
		if on:
			m.sim.module("ice_ride").call("end", c.p)

	func stop(_why: String) -> void:
		_off()

# ---- through everything on a line ----
static func lance(m: Abilities, c: SpellCast) -> void:
	var l: float = m.sim.grid.ray(c.o, c.d, c.n("range"))
	m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.o + c.d * l, "from": c.o})
	var broken: Array[Vector3] = []
	var hit: Array[Zom] = []
	var t: float = 0.0
	while t < l: # balls along the line, so far away crowds cost nothing
		for z: Zom in m.sim.near(c.o + c.d * minf(l, t + 2.0), 2.0 + c.n("width")):
			if hit.has(z) or not SpellKit.fair(z):
				continue
			var q: float = clampf((z.chest() - c.o).dot(c.d), 0.0, l)
			if Sim.body_dist(z, c.o + c.d * q) <= c.n("width"):
				hit.append(z)
		t += 4.0
	for z: Zom in hit:
		var ice: bool = z.status.has("frozen")
		var cold: bool = ice or z.status.has("chilled")
		var pos: Vector3 = z.pos
		if SpellKit.strike(m, c, z, c.n("k") * (c.n("vs_chilled") if cold else 1.0), {"dir": c.flat()}) and ice:
			broken.append(pos)
	for pos: Vector3 in broken:
		m.sim.ev("spell", {"a": "shards", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": pos, "r": c.n("shard_r")})
		SpellKit.blast(m, c, pos + Vector3.UP * 0.8, c.n("shard_r"), c.n("shard_k"))
	t = 1.0
	while t < l + 0.9:
		var under: Vector3 = AbilityRules.floor_under(m.sim.grid, c.o + c.d * minf(t, l - 0.1), 2.5)
		if under.is_finite():
			SpellKit.touch(m, c, under, 0.8)
		t += 1.6

# ---- a ball that picks them up ----
class Roll extends SpellRun:
	var pos: Vector3          # where it touches the floor
	var dir: Vector3
	var left: float           # seconds of rolling at normal speed
	var fall: float = 0.0     # m/s down
	var carried: Array[Zom] = []
	var spin: float = 0.0
	var tell_t: float = 0.0
	var cold_t: float = 0.0

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		dir = c.flat()
		var out: Vector3 = c.p.pos + dir * minf(0.8, m.sim.grid.ray(c.p.pos + Vector3.UP * 0.6, dir, 0.8) - 0.05)
		pos = Vector3(out.x, c.p.pos.y, out.z)
		left = c.n("range") / c.n("speed")

	func size() -> float: # diameter
		var all: float = c.n("range") / c.n("speed")
		return lerpf(c.n("size"), c.n("size_max"), clampf(maxf(1.0 - left / all, float(carried.size()) / maxf(1.0, c.n("carry"))), 0.0, 1.0))

	func tick(dt: float) -> bool:
		var g: MapGrid = m.sim.grid
		var half: float = size() * 0.5
		var v: float = c.n("speed")
		if m.sim.surfaces.call("kind_at", pos, "ice") != null:
			v *= c.n("on_ice")
		var ahead: float = g.floor_at(pos + dir * 0.6 + Vector3.UP * 0.3)
		if fall <= 0.0 and ahead < pos.y - 0.08 and ahead > pos.y - 0.9:
			v *= c.n("downhill")
		var step: float = v * dt
		var free: float = g.ray(pos + Vector3.UP * maxf(0.65, half), dir, step + half)
		var next: Vector3 = pos + dir * minf(step, maxf(0.0, free - half))
		if free < step + half - 0.01 or g.node_at(next + Vector3.UP * 0.6) < 0:
			return _burst()
		var y: float = g.floor_at(next + Vector3.UP * 0.6, 0.0)
		if y < pos.y - 0.5 or fall > 0.0:
			fall += 18.0 * dt
			next.y = maxf(y, pos.y - fall * dt)
			if next.y <= y:
				fall = 0.0
		else:
			next.y = y
		pos = next
		left -= dt
		spin += step / maxf(half, 0.2)
		if m.sim.now >= cold_t:
			cold_t = m.sim.now + 0.25
			SpellKit.touch(m, c, pos, half)
		if _pick(half):
			return _burst()
		_carry(half)
		if m.sim.now >= tell_t:
			tell_t = m.sim.now + 0.1
			m.sim.ev("spell", {"a": "at", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": pos, "r": half, "n": carried.size()})
		return left > 0.0 or _burst()

	## True = it ran into something it cannot carry.
	func _pick(half: float) -> bool:
		for z: Zom in m.sim.near(pos + Vector3.UP * half, half + 0.15):
			if not SpellKit.fair(z) or z.outside() or carried.has(z):
				continue
			if z.heavy:
				return true
			if carried.size() < int(c.n("carry")) and not z.data.has("stuck"):
				z.data["stuck"] = c.id
				carried.append(z)
		return false

	func _carry(half: float) -> void:
		for i: int in carried.size():
			var z: Zom = carried[i]
			if z.gone:
				continue
			var turn: float = spin + TAU * i / carried.size()
			z.stun_t = m.sim.now + 0.25
			z.atk = {}
			z.climb = {}
			z.knock_t = 0.0
			z.pos = pos + dir * cos(turn) * half * 0.6 + Vector3.UP * maxf(0.0, sin(turn) * half + half * 0.4)
			z.node = m.sim.grid.node_at(pos + Vector3.UP * 0.3)
			z.ok_pos = pos

	func _burst() -> bool:
		_free()
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": pos, "r": c.n("r"), "n": carried.size()})
		var mid: Vector3 = pos + Vector3.UP * 0.6
		SpellKit.blast(m, c, mid, c.n("r"), c.n("k"))
		SpellKit.arrive(m, c, pos, c.n("r"), c.n("k"))
		SpellKit.patch(m, c, str(c.row["surface"]), pos, {"r": c.n("patch_r"), "ttl": c.n("ttl")})
		return false

	func _free() -> void:
		for z: Zom in carried:
			z.data.erase("stuck")
			z.pos = pos

	func stop(why: String) -> void:
		if why == "leave":
			_free()
		else:
			m.runs.append(self) # it rolls on without its owner

# ---- riding: the module sim/ice_ride.gd does it all, this one makes cold what is under it ----
class Ride extends SpellRun:
	var next: float = 0.0

	func tick(_dt: float) -> bool:
		if not m.sim.module("ice_ride").call("riding", c.p):
			return false
		if m.sim.now >= next:
			next = m.sim.now + 0.25
			SpellKit.touch(m, c, Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z), 1.0)
		return true
