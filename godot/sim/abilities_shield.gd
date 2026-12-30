class_name SpellsShield
extends RefCounted
## Shield: Bubble Shield (and the Hamster Ball), Shield Charge, Return to Sender. The Ward: abilities_ward.gd. The dome itself is a patch, see surface_work.gd.

static func check(m: Abilities, c: SpellCast) -> String:
	if c.spell == "bubble" and not c.linked and c.at.is_finite() and Vector2(c.at.x - c.p.pos.x, c.at.z - c.p.pos.z).length() > 1.0:
		c.at = m.spot(c, c.n("range")) # out there, over somebody who needs it. INF = where I stand
	elif not c.linked or c.spell != "shove_it":
		c.at = Vector3.INF
	if c.spell == "bubble" and not c.linked and m.run_of(c.p, "bubble") != null:
		return "cooldown"
	return ""

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"bubble":
			bubble(m, c)
		"shove_it":
			m.start(Plate.new(m, c))
		"return_to_sender":
			m.start(Stance.new(m, c))

# ---- domes ----
static func bubble(m: Abilities, c: SpellCast) -> void:
	var rolls: bool = c.p.stats.value("bubble_rolls", 0.0, c.tags) > 0.0 and not c.linked
	var at: Vector3 = c.at if c.at.is_finite() and not rolls else Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z)
	var s: SurfacePatch = SpellKit.patch(m, c, str(c.row["surface"]), at, {"r": c.n("r"), "ttl": c.n("ttl"), "hits": int(c.n("hits")), "cast": c, "raw": true, "quiet": true, "follow": c.p if rolls else null, "spikes": c.row.has("sting_k")})
	if s != null and not c.linked:
		var b := Bubble.new(m, c)
		b.dome = s
		b.rolls = rolls
		if rolls:
			c.p.mem["ball"] = true
		m.start(b)

## The spiky shell gives a blow back to whoever hit it.
static func sting(m: Abilities, s: SurfacePatch, z: Zom) -> void:
	var c: SpellCast = s.cast
	m.sim.ev("spell", {"a": "sting", "id": c.id, "pid": c.p.id, "spell": c.spell, "z": z.id, "pos": z.chest()})
	SpellKit.strike(m, c, z, c.n("sting_k"), {"dir": Hooks.flat_dir(s.pos, z.pos), "knock": c.n("sting_knock")})

## Called when the patch has ended, however it did.
static func bubble_over(m: Abilities, s: SurfacePatch, how: String) -> void:
	m.sim.ev("spell", {"a": "end", "id": s.cast.id, "pid": s.cast.p.id, "spell": "bubble", "how": how, "pos": s.pos, "r": s.r})
	for r: SpellRun in m.runs:
		if r is Bubble and (r as Bubble).dome == s:
			(r as Bubble).over = true
			if (r as Bubble).rolls:
				s.cast.p.mem["ball"] = false
	if not s.cast.linked:
		m.cool(s.cast.p, "bubble")

class Bubble extends SpellRun:
	var dome: SurfacePatch
	var rolls: bool = false
	var over: bool = false
	var fast_t: float = 0.0   # on ice it goes twice as fast until then

	func tick(_dt: float) -> bool:
		if over:
			return false
		if rolls:
			_bump()
		return true

	func _bump() -> void:
		var b: Dictionary = Data.row("abilities", "ball")
		if m.sim.surfaces.call("kind_at", dome.pos, "ice") != null:
			if m.sim.now > fast_t:
				var ice: SurfacePatch = m.sim.surfaces.call("kind_at", dome.pos, "ice")
				m.sim.surfaces.call("announce", "speed_ball", dome.pos, dome.r, c.p, Data.row("reactions", "speed_ball"), [ice.by] if ice.by != null and ice.by != c.p else [])
				m.sim.touch_state(false)
			fast_t = m.sim.now + float(b["ice_secs"])
		if Vector2(c.p.vel.x, c.p.vel.z).length() < float(b["bump_speed"]) or not Hooks.heard(c.p, "bump"):
			return
		for z: Zom in m.sim.near(dome.pos + Vector3.UP * 0.8, dome.r + 0.35):
			if z.heavy or z.outside() or not SpellKit.fair(z) or m.sim.now <= float(z.data.get("bump_t", 0.0)):
				continue
			z.data["bump_t"] = m.sim.now + 1.0 # the same clock as sim/hooks.gd
			Hooks.fire(m.sim, "bump", c.p, {"z": z, "pos": z.pos, "dir": Hooks.flat_dir(dome.pos, z.pos), "tags": c.tags})

	func stop(why: String) -> void:
		if rolls: # surfaces ends a ball without a driver by itself
			c.p.mem["ball"] = false
		elif why != "leave":
			m.runs.append(self)

	func row(out: Dictionary) -> void:
		out["bubble"] = {"surf": dome.id, "hits": dome.hits, "left": snappedf(maxf(0.0, dome.end - m.sim.now), 0.1)}
		if rolls:
			var b: Dictionary = Data.row("abilities", "ball")
			out["ball"] = float(b["ice_speed"]) if m.sim.now < fast_t else float(b["speed"])

## A blow from outside on somebody in a dome lands on the dome. True = it did.
static func dome_takes(m: Abilities, p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray) -> bool:
	if (m.sim.surfaces.get("patches") as Dictionary).is_empty():
		return false
	var s: SurfacePatch = m.sim.surfaces.call("dome_at", p.pos)
	if s == null or s.cast == null or s.covers(from) and not tags.has("spit"):
		return false
	var by: Zom = null
	for z: Zom in m.sim.near(from + Vector3.UP * 0.5, 0.6):
		by = z
	SurfaceWork.blow(m.sim.surfaces, s, by, amount, from, tags.has("boss") or (tags.has("slam") and (by == null or by.big)))
	return true

# ---- the plate ----
class Plate extends SpellRun:
	var from: Vector3
	var carried: Array[Zom] = []
	var done: bool = false
	var touch_t: float = 0.0

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		from = c.p.pos

	func ahead() -> Vector3:
		return Vector3(-sin(c.p.yaw), 0.0, -cos(c.p.yaw))

	func tick(_dt: float) -> bool:
		var dir: Vector3 = ahead()
		var ran: float = Vector2(c.p.pos.x - from.x, c.p.pos.z - from.z).length()
		if c.linked: # nobody runs: only the slam
			return _slam()
		_collect(dir)
		var wall: bool = m.sim.now - born > 0.2 and m.sim.grid.ray(c.p.pos + Vector3.UP, dir, 1.1) < 1.0
		if done or wall or ran >= c.n("range") - 0.3 or m.sim.now - born > c.n("range") / c.n("speed") + 0.35:
			return _slam()
		if m.sim.now >= touch_t:
			touch_t = m.sim.now + 0.15
			SpellKit.touch(m, c, c.p.pos + dir * 1.2, c.n("width") * 0.5)
		return true

	func _collect(dir: Vector3) -> void:
		var side := Vector3(-dir.z, 0.0, dir.x)
		var half: float = c.n("width") * 0.5
		var mid: Vector3 = c.p.pos + dir * 1.1
		for z: Zom in m.sim.near(mid + Vector3.UP * 0.8, half + 0.3):
			var to: Vector3 = z.pos - c.p.pos
			if z.heavy or z.outside() or not SpellKit.fair(z) or to.dot(dir) < -0.3 or absf(to.dot(side)) > half + z.radius or carried.has(z) or carried.size() >= int(c.n("carry")) or z.data.has("stuck"):
				continue
			z.data["stuck"] = c.id
			carried.append(z)
		var i: int = 0
		for z: Zom in carried:
			if z.gone:
				continue
			var across: float = clampf((z.pos - c.p.pos).dot(side), -half, half)
			var want: Vector3 = c.p.pos + dir * (1.1 + 0.35 * (i / 4)) + side * across
			var way := Vector3(want.x - z.pos.x, 0.0, want.z - z.pos.z)
			z.stun_t = m.sim.now + 0.25
			z.atk = {}
			z.climb = {}
			z.knock_t = 0.0
			z.pos = m.sim.grid.slide(z.pos, way.limit_length(2.0), minf(z.radius, 0.4), minf(z.height, 1.9))
			z.node = m.sim.grid.node_at(z.pos)
			i += 1

	func _slam() -> bool:
		var dir: Vector3 = c.flat() if c.linked else ahead()
		var at: Vector3 = c.at if c.linked and c.at.is_finite() else c.p.pos + dir * 1.2 # a free one slams where it is needed
		_free()
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": c.n("r"), "n": carried.size()})
		SpellKit.arrive(m, c, at, c.n("r"), c.n("k"))
		for z: Zom in SpellKit.blast(m, c, at + Vector3.UP * 0.8, c.n("r"), c.n("k"), {"knock": 0.0}):
			if not z.gone:
				SpellKit.fling(m, c, z, dir, c.n("knock"), 0.4, [["shocked", c.n("stun")]])
		return false

	func _free() -> void:
		for z: Zom in carried:
			z.data.erase("stuck")

	func release(_msg: Dictionary) -> void:
		done = true

	func stop(_why: String) -> void:
		_free()
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell})

	func guard(amount: float, at: Vector3, tags: PackedStringArray) -> bool:
		var to: Vector3 = Hooks.flat_dir(c.p.pos, at)
		if to != Vector3.ZERO and rad_to_deg(ahead().angle_to(to)) > c.n("guard") * 0.5:
			return false
		SpellsShield.took(m, c, amount, at, tags)
		return true

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id}

# ---- the stance ----
class Stance extends SpellRun:
	var hits: int = 0
	var done: bool = false

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true

	func tick(_dt: float) -> bool:
		if not done and not c.linked and m.sim.now - born < c.n("secs"):
			return true
		var k: float = minf(c.n("k") + c.n("k_per_hit") * hits, c.n("k_max"))
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.p.pos, "r": c.n("r"), "n": hits, "k": k})
		SpellKit.arrive(m, c, c.p.pos, c.n("r"), k)
		var at: Vector3 = c.p.pos
		SpellKit.wave(m, c, at + Vector3.UP * 0.8, c.n("r"), func(z: Zom) -> void: SpellKit.strike(m, c, z, k, {"dir": Hooks.flat_dir(at, z.pos), "knock": c.n("knock")}))
		return false

	func press(_msg: Dictionary) -> bool:
		done = true
		return true

	func stop(_why: String) -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell})

	func guard(amount: float, at: Vector3, tags: PackedStringArray) -> bool:
		hits += 1
		m.sim.touch_state(false)
		SpellsShield.took(m, c, amount, at, tags)
		return true

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id, "n": hits, "left": snappedf(maxf(0.0, c.n("secs") - (m.sim.now - born)), 0.1)}

static func took(m: Abilities, c: SpellCast, amount: float, from: Vector3, _tags: PackedStringArray) -> void:
	m.sim.ev("spell", {"a": "block", "id": c.id, "pid": c.p.id, "spell": c.spell, "from": from, "n": roundi(amount)})
	if not c.linked:
		var by: Zom = null
		for z: Zom in m.sim.near(from + Vector3.UP * 0.5, 0.6):
			by = z
		Hooks.fire(m.sim, "absorb", c.p, {"z": by, "pos": from, "tags": c.tags, "n": amount, "dir": Hooks.flat_dir(c.p.pos, from)})
