class_name SpellsLuck
extends RefCounted
## Toon Trouble: one roll per cast, by the host, the same for everybody. An anvil (or a piano), a giant mallet, or a little flag.
## Never two fizzles in a row for the same player, and still as many as the table says over a long evening.

static func check(m: Abilities, c: SpellCast) -> String:
	if not c.linked: # the mallet needs no aim, so nothing is ever refused
		c.at = m.spot(c, c.n("range"))
	if not c.at.is_finite():
		c.at = AbilityRules.floor_under(m.sim.grid, SpellKit.eye(c.p) + c.flat() * 3.0, 6.0)
	if not c.at.is_finite():
		c.at = Vector3(c.p.pos.x, m.sim.grid.floor_at(c.p.pos), c.p.pos.z)
	return ""

## What it is this time. A forced one (dev panel, tests) waits in p.mem["luck_next"].
static func roll(m: Abilities, c: SpellCast) -> String:
	var mem: Dictionary = c.p.mem
	var what: String = str(mem.get("luck_next", ""))
	mem.erase("luck_next")
	var odds: Dictionary = c.row["odds"]
	if what == "":
		var share: float = c.n("fizzle_odds", float(odds["fizzle"])) / 100.0
		var due: float = share / (1.0 - share) # one is skipped after each: this much makes up for it
		if mem.get("luck_last", "") == "fizzle":
			due = 0.0
		what = "anvil" if c.linked else "fizzle" if m.sim.chance(due) else str(m.sim.weighted({"anvil": odds["anvil"], "mallet": odds["mallet"]}))
	if not c.linked:
		mem["luck_last"] = what
	return "piano" if what == "anvil" and c.row.get("piano", false) else what

static func begin(m: Abilities, c: SpellCast) -> void:
	var what: String = roll(m, c)
	var big: float = c.n("r") / float(Data.row("spells", c.spell)["r"]) # the glow-up that makes things bigger
	var e: Dictionary = {"a": "roll", "id": c.id, "pid": c.p.id, "spell": c.spell, "what": what, "pos": c.at, "yaw": atan2(-c.flat().x, -c.flat().z)}
	match what:
		"mallet":
			_mallet(m, c, e, big)
		"fizzle":
			_fizzle(m, c, e)
		_:
			_drop(m, c, e, big)

static func _drop(m: Abilities, c: SpellCast, e: Dictionary, big: float) -> void:
	var piano: bool = e["what"] == "piano"
	var r: float = c.n("piano_r") * big if piano else c.n("r")
	var k: float = c.n("piano_k") if piano else c.n("k")
	var at: Vector3 = c.at
	m.sim.ev("spell", e.merged({"secs": c.n("delay"), "r": r, "height": AbilityRules.headroom(m.sim.grid, at)}))
	m.sim.later(c.n("delay"), func() -> void:
		var got: Array[Zom] = SpellKit.blast(m, c, at + Vector3.UP * 0.6, r, k)
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "what": e["what"], "pos": at, "r": r, "n": got.size()})
		SpellKit.arrive(m, c, at, r, k)
		if piano:
			_music(m, c, at, got))

## A mallet swings over the shoulder and comes down in front of whoever cast it.
static func _mallet(m: Abilities, c: SpellCast, e: Dictionary, big: float) -> void:
	var d: Dictionary = c.row["mallet"]
	var dir: Vector3 = c.flat()
	var len: float = float(d["len"]) * big
	var wide: float = float(d["width"]) * big
	var feet: Vector3 = c.p.pos
	var more: Dictionary = {"pos": feet, "len": len, "width": wide}
	m.sim.ev("spell", e.merged(more, true).merged({"secs": d["secs"]}))
	m.sim.later(float(d["secs"]), func() -> void:
		var n: int = 0
		var eye: Vector3 = feet + Vector3.UP * 1.4
		for z: Zom in m.sim.near(feet + dir * len * 0.5 + Vector3.UP * 0.8, Vector2(len, wide).length() * 0.5 + 0.5):
			var to: Vector3 = z.pos - feet
			if not SpellKit.fair(z) or to.dot(dir) < -0.3 or to.dot(dir) > len + z.radius or absf(to.dot(Vector3(-dir.z, 0.0, dir.x))) > wide * 0.5 + z.radius or absf(to.y) > 2.6 or not m.sim.sees(eye, z):
				continue
			n += 1
			SpellKit.strike(m, c, z, float(d["k"]), {"dir": dir})
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "what": "mallet", "yaw": e["yaw"], "n": n}.merged(more))
		SpellKit.arrive(m, c, feet + dir * len * 0.6, wide * 0.5, float(d["k"])))

static func _fizzle(m: Abilities, c: SpellCast, e: Dictionary) -> void:
	var d: Dictionary = c.row["fizzle"]
	var back: float = float(c.bill.get("mana", 0.0)) * c.n("fizzle_back", float(d["back"]))
	m.sim.ev("spell", e.merged({"secs": d["secs"]}))
	if back > 0.0:
		m.ledger(c.p).give(c.p, back)
		m.sim.ev_to(c.p, "boon", {"pid": c.p.id, "what": "mana", "n": back, "why": "fizzle"})
	m.sim.later(float(d["secs"]), func() -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "what": "fizzle", "back": snappedf(back, 0.1)}))

# ---- the piano bursts ----
static func _music(m: Abilities, c: SpellCast, at: Vector3, got: Array[Zom]) -> void:
	var keys := Keys.new(m, c)
	for z: Zom in got: # the piano itself was enough for them
		keys.done[z.id] = true
	var n: int = int(c.n("keys"))
	var turn: float = m.sim.rng.randf() * TAU
	for i: int in n:
		keys.ways.append(_bounce(m.sim.grid, at + Vector3.UP * 0.7, turn + (i + m.sim.rng.randf_range(-0.3, 0.3)) * TAU / n, c.n("key_len")))
	m.sim.ev("spell", {"a": "keys", "id": c.id, "pid": c.p.id, "spell": c.spell, "keys": keys.ways, "speed": c.n("key_speed")})
	m.start(keys)
	for z: Zom in m.sim.near(at + Vector3.UP * 0.8, c.n("dance_r")):
		if SpellKit.fair(z) and not z.outside():
			m.sim.status.call("remove", z, "flattened") # up they get
			m.sim.status.call("add", z, "dancing", c.n("dance"), 1.0, c.p, c.linked)

## A flat way through the room that bounces off whatever it meets.
static func _bounce(grid: MapGrid, from: Vector3, turn: float, most: float) -> Array[Vector3]:
	var out: Array[Vector3] = [from]
	var dir := Vector3(sin(turn), 0.0, cos(turn))
	var left: float = most
	while left > 0.3 and out.size() < 12:
		var hit: Dictionary = grid.ray_hit(from, dir, left)
		var l: float = maxf(0.0, float(hit["dist"]) - 0.12) if not hit.is_empty() else left
		from += dir * l
		left -= maxf(l, 0.3)
		out.append(from)
		if hit.is_empty():
			break
		var n := Vector3((hit["normal"] as Vector3).x, 0.0, (hit["normal"] as Vector3).z)
		dir = dir.bounce(n.normalized()) if n.length_squared() > 0.01 else -dir
	return out

class Keys extends SpellRun:
	var ways: Array = []      # one list of points per key
	var far: float = 0.0
	var hit: Array[Dictionary] = []
	var done: Dictionary = {}

	func tick(dt: float) -> bool:
		var before: float = far
		far += c.n("key_speed") * dt
		var any: bool = false
		for i: int in ways.size():
			while hit.size() <= i:
				hit.append(done.duplicate())
			any = _fly(ways[i], hit[i], before) or any
		return any

	## The part of the way this key has flown since the last tick. False = it lies still.
	func _fly(pts: Array[Vector3], got: Dictionary, before: float) -> bool:
		var at: float = 0.0
		for k: int in pts.size() - 1:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[k + 1]
			var l: float = a.distance_to(b)
			var from: float = clampf(before - at, 0.0, l)
			var to: float = clampf(far - at, 0.0, l)
			at += l
			if to <= from or l < 0.01:
				continue
			var p: Vector3 = a.lerp(b, from / l)
			var q: Vector3 = a.lerp(b, to / l)
			for z: Zom in m.sim.near((p + q) * 0.5, p.distance_to(q) * 0.5 + c.n("key_width")):
				if not got.has(z.id) and SpellKit.fair(z) and not z.outside() and Sim.body_dist(z, Geometry3D.get_closest_point_to_segment(z.chest(), p, q)) <= c.n("key_width"):
					got[z.id] = true
					SpellKit.strike(m, c, z, c.n("key_k"), {"dir": (b - a) / l, "knock": 4.0, "statuses": []})
		return far < at

	func stop(why: String) -> void:
		if why != "leave":
			m.runs.append(self)
