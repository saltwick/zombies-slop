class_name SpellsToon
extends RefCounted
## Toon: Pocket Hole, Anvil, Boxing Glove. The gamble: abilities_luck.gd.

static func check(m: Abilities, c: SpellCast) -> String:
	if c.spell == "boxing_glove":
		c.at = Vector3.INF
		return ""
	if not c.linked:
		c.at = m.spot(c, c.n("range"))
	return "" if c.at.is_finite() else "aim"

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"anvil":
			drop(m, c)
		"pocket_hole":
			dig(m, c)
		"boxing_glove":
			m.start(Glove.new(m, c))

# ---- things from above ----
static func drop(m: Abilities, c: SpellCast) -> void:
	var thing: String = "anvil"
	if c.p.stats.value("anvil_random", 0.0) > 0.0:
		thing = m.sim.pick(Data.row("abilities", "things")["order"])
	var more: Dictionary = (c.row.get("things", {}) as Dictionary).get(thing, {})
	var at: Vector3 = c.at
	var r: float = c.n("r") * float(more.get("r_mul", 1.0))
	var high: float = AbilityRules.headroom(m.sim.grid, at)
	m.sim.ev("spell", {"a": "tell", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": r, "secs": c.n("delay"), "what": thing, "height": high})
	m.sim.later(c.n("delay"), func() -> void:
		var k: float = c.n("k") + minf(high * c.n("k_per_height"), c.n("k_height_max"))
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": r, "what": thing})
		SpellKit.blast(m, c, at + Vector3.UP * 0.6, r, k)
		SpellKit.arrive(m, c, at, r, k)
		_leave(m, c, more, at))

## What the thing leaves behind.
static func _leave(m: Abilities, c: SpellCast, more: Dictionary, at: Vector3) -> void:
	var summons: Summons = m.sim.module("summons")
	if more.has("coins") and summons != null:
		for i: int in int(more["coins"]):
			summons.drop("coins", at)
	if more.has("surface"):
		SpellKit.patch(m, c, str(more["surface"]), at, {"r": float(more["patch_r"]), "ttl": float(Data.row("abilities", "things")["fridge_ttl"])})
		for z: Zom in m.sim.near(at + Vector3.UP * 0.6, float(more["patch_r"])):
			if SpellKit.fair(z):
				m.sim.status.call("add", z, str(more["status"]), float(more["secs"]), 1.0, c.p, c.linked)
	if more.has("cutout_secs") and summons != null:
		summons.add(c.p, at, {"what": "cutout", "secs": float(more["cutout_secs"]), "r": float(more["cutout_r"]), "max": 1}, "spell:cow")

# ---- holes ----
static func dig(m: Abilities, c: SpellCast) -> void:
	var heavy: bool = c.p.stats.value("hole_heavy", 0.0, c.tags) > 0.0
	var opts: Dictionary = {"r": c.n("r"), "ttl": c.n("ttl"), "most": int(c.n("most")), "wait": c.n("delay"), "exit": _behind(m, c), "pull": c.n("pull"), "pull_v": c.n("pull_speed"), "cast": c, "raw": true, "heavy": heavy, "boss": c.n("boss")}
	if heavy:
		opts["heavy_mul"] = 1.0 # damage_to_heavy is in the player's stats and the resolver reads it with our tags
	var s: SurfacePatch = SpellKit.patch(m, c, str(c.row["surface"]), c.at, opts)
	SpellKit.touch(m, c, c.at, c.n("r"))
	if s != null and not c.linked:
		var link := ExitPick.new(m, c)
		link.hole = s
		m.start(link)

## A spot behind the caster, as far as there is room.
static func _behind(m: Abilities, c: SpellCast) -> Vector3:
	var back: Vector3 = -c.flat()
	var from: Vector3 = c.p.pos + Vector3.UP * 1.0
	var l: float = maxf(0.0, m.sim.grid.ray(from, back, c.n("exit_default")) - 0.6)
	while l > 0.0:
		var at: Vector3 = AbilityRules.floor_under(m.sim.grid, from + back * l, 6.0)
		if at.is_finite() and m.sim.grid.room_at(at) != "":
			return at
		l -= 0.5
	return Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z)

## For some seconds a second press puts the way out somewhere else.
class ExitPick extends SpellRun:
	var hole: SurfacePatch

	func tick(_dt: float) -> bool:
		return m.sim.now - born < c.n("link") and (m.sim.surfaces.get("patches") as Dictionary).has(hole.id)

	func press(msg: Dictionary) -> bool:
		c.at = msg["at"]
		var to: Vector3 = m.spot(c, c.n("exit_range"), hole.pos)
		if to.is_finite() and Vector2(to.x - hole.pos.x, to.z - hole.pos.z).length() <= c.n("exit_range") + float(m.net()["reach_slack"]):
			hole.exit = to
			m.sim.surfaces.call("tell", hole, "add")
			m.sim.ev("spell", {"a": "exit", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": to, "surf": hole.id})
			born = -99.0
		else:
			m.sim.ev_to(c.p, "nocast", {"pid": c.p.id, "spell": c.spell, "why": "aim", "mana": 0.0})
		return true

	func row(out: Dictionary) -> void:
		out["link"] = snappedf(maxf(0.0, c.n("link") - (m.sim.now - born)), 0.1)

## A friend wants to go through: only ever because they said so.
static func jump_in(m: Abilities, p: SimPlayer, id: int) -> void:
	var s: SurfacePatch = (m.sim.surfaces.get("patches") as Dictionary).get(id)
	var h: Dictionary = Data.row("abilities", "hole")
	if s == null or s.kind != "hole" or not s.exit.is_finite() or absf(p.pos.y - s.pos.y) > 2.0 or s.edge(p.pos) > float(h["reach"]) or m.sim.now < float(p.cds.get("hole", -1.0)):
		return
	var to: Vector3 = m.sim.grid.free_spot(s.exit, AbilityRules.RADIUS)
	if not AbilityRules.stands(m.sim.grid, to) or not AbilityRules.through_start_gate(m.sim.grid, p.pos + Vector3.UP * 1.65, to):
		return
	p.cds["hole"] = m.sim.now + float(h["gap"])
	var from: Vector3 = p.pos
	m.sim.teleport(p, to, p.yaw)
	m.sim.ev("spell", {"a": "pop", "id": s.id, "pid": p.id, "spell": "pocket_hole", "pos": to, "from": from, "up": float(h["up"])})

# ---- the glove ----
class Glove extends SpellRun:
	var dir: Vector3
	var o: Vector3
	var far: float
	var at: float = 0.0
	var hit: Dictionary = {}

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		dir = c.d if absf(c.d.y) < 0.9 else c.flat()
		o = c.o - Vector3.UP * 0.5
		far = m.sim.grid.ray(o, dir, c.n("range"))

	func tick(dt: float) -> bool:
		var before: float = at
		at = minf(far, at + c.n("range") / c.n("travel") * dt)
		var mid: Vector3 = o + dir * (before + at) * 0.5
		SpellKit.touch(m, c, Vector3(mid.x, m.sim.grid.floor_at(mid), mid.z), c.n("width") * 0.5 + 0.6)
		for z: Zom in m.sim.near(mid, (at - before) * 0.5 + c.n("width")):
			if hit.has(z.id) or not SpellKit.fair(z):
				continue
			var t: float = clampf((z.chest() - o).dot(dir), before - 0.5, at)
			if Sim.body_dist(z, o + dir * t) > c.n("width") * 0.5:
				continue
			hit[z.id] = true
			if not SpellKit.strike(m, c, z, c.n("k"), {"dir": c.flat()}):
				m.sim.status.call("remove", z, "shocked")
				SpellKit.fling(m, c, z, c.flat(), c.n("knock"), 0.5, [["shocked", c.n("stun")]])
		if at < far - 0.001:
			return true
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": o + dir * far, "wall": far < c.n("range") - 0.05, "n": hit.size()})
		return false
