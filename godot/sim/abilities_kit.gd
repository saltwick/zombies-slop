class_name SpellKit
extends RefCounted
## What all spells share: hitting, blasting, leaving patches, throwing things around and what happens to them on the way.

static func limits(part: String) -> Dictionary:
	return Data.row("abilities", part)

## The status this spell leaves on survivors, as a row for Hit.statuses.
static func leaves(m: Abilities, c: SpellCast) -> Array:
	var id: String = str(c.row.get("status", ""))
	if id == "":
		return []
	return [[id, c.n("secs", 3.0), Hooks.rh(m.sim) * c.n("dot") * c.mul if id == "burning" else c.n("power", 1.0)]]

## One zombie takes k walker healths. opts: dir, knock, knock_time, statuses (default: the spell's own), how, tags (more), boss, no_points. True = dead.
static func strike(m: Abilities, c: SpellCast, z: Zom, k: float, opts: Dictionary = {}) -> bool:
	if z.gone:
		return true
	var tags: PackedStringArray = c.tags
	if opts.has("tags"):
		tags = c.tags + PackedStringArray(opts["tags"])
	var h: Hit = Hooks.hit_k(m.sim, z, c.p, k * c.mul, tags, float(opts.get("boss", c.n("boss", 0.01))), str(opts.get("how", how_of(c))))
	h.linked = c.linked
	h.no_points = c.linked or opts.get("no_points", false)
	h.dir = opts.get("dir", Vector3.ZERO)
	h.knock = float(opts.get("knock", 0.0))
	h.knock_time = float(opts.get("knock_time", 0.3))
	h.statuses = opts["statuses"] if opts.has("statuses") else leaves(m, c)
	if z.big:
		h.statuses = mild(h.statuses, z.max_hp * h.boss_cap)
	if not c.linked:
		h.cast = c.bill
	return m.sim.hit(h)

## Big ones burn too, but all of the burning together takes no more than one hit may.
static func mild(list: Array, most: float) -> Array:
	return list.map(func(st: Array) -> Array: return [st[0], st[1], minf(float(st[2]), most / maxf(0.5, float(st[1])))] if st[0] == "burning" else st)

static func how_of(c: SpellCast) -> String:
	return "boom" if c.tags.has("explosive") else "crush" if c.tags.has("toon") else "shatter" if c.tags.has("ice") else "power"

## Everything in a ball: `edge` of the row is lost at the rim, `knock` pushes outward. opts as strike(), and only (filter), skip (Zom), knock.
static func blast(m: Abilities, c: SpellCast, pos: Vector3, r: float, k: float, opts: Dictionary = {}) -> Array[Zom]:
	var got: Array[Zom] = m.sim.near(pos, r)
	var edge: float = c.n("edge")
	var one: Dictionary = opts.duplicate()
	for z: Zom in got:
		if z == opts.get("skip") or (opts.has("only") and not (opts["only"] as Callable).call(z)):
			continue
		one["dir"] = Hooks.flat_dir(pos, z.pos)
		one["knock"] = float(opts.get("knock", c.n("knock")))
		strike(m, c, z, k * (1.0 - edge * Sim.body_dist(z, pos) / r), one)
	return got

## A big blast runs outward (`wave` m/s) instead of hitting a hundred at once: it looks better and no tick has to pay for all of it.
## It reaches those who stood in it when it started. each = func(z: Zom) -> void, called once for everybody.
static func wave(m: Abilities, c: SpellCast, pos: Vector3, r: float, each: Callable) -> void:
	var w := Wave.new(m, c)
	w.each = each
	for z: Zom in m.sim.near(pos, r):
		w.list.append([Sim.body_dist(z, pos), z])
	w.list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if w.tick(m.sim.dt):
		m.start(w)

class Wave extends SpellRun:
	var at: float = 0.0
	var list: Array = []      # [distance, zombie], nearest first
	var speed: float = float(Data.t("abilities")["wave"])
	var next: int = 0
	var each: Callable

	func tick(dt: float) -> bool:
		at += speed * dt
		while next < list.size() and list[next][0] <= at:
			next += 1
			if not list[next - 1][1].gone:
				each.call(list[next - 1][1])
		return next < list.size()

	func stop(why: String) -> void:
		if why != "leave":
			m.runs.append(self)

## An aimed thing arrived: effects that listen, and the element meets what lies there.
static func arrive(m: Abilities, c: SpellCast, pos: Vector3, r: float, k: float) -> void:
	touch(m, c, pos, r)
	if not c.linked:
		Hooks.fire(m.sim, "impact", c.p, {"pos": pos, "tags": c.tags, "spell": c.spell, "cast": c.bill, "amount": Damage.full(c.p, {}, Hooks.rh(m.sim) * k * c.mul, c.tags, true)})

static func touch(m: Abilities, c: SpellCast, pos: Vector3, r: float, key: String = "touch") -> void:
	if str(c.row.get(key, "")) != "":
		m.sim.surfaces.call("touch", pos, r, str(c.row[key]), c.p)

## A patch that belongs to this cast.
static func patch(m: Abilities, c: SpellCast, kind: String, pos: Vector3, opts: Dictionary) -> SurfacePatch:
	return m.sim.surfaces.call("add", kind, pos, {"by": c.p, "tags": c.tags, "linked": c.linked, "power": c.mul, "boss": c.n("boss", 0.002) if c.n("dot") > 0.0 else 0.002}.merged(opts, true))

## Can a spell find this one? Not in a hole, not still digging itself out.
static func fair(z: Zom) -> bool:
	return z != null and not z.gone and z.state != E.ZS.SPAWN

static func eye(p: SimPlayer) -> Vector3:
	return p.pos + Vector3.UP * float(Data.t("abilities")["eye"])

static func ok(v: Variant) -> bool:
	return v is Vector3 and (v as Vector3).is_finite() and (v as Vector3).length_squared() < 1.0e6

## Degrees between an aim and a point.
static func off(o: Vector3, d: Vector3, at: Vector3) -> float:
	var to: Vector3 = at - o
	return 0.0 if to.length_squared() < 0.01 else rad_to_deg(d.angle_to(to))

static func open(m: Abilities, a: Vector3, b: Vector3) -> bool:
	var l: float = a.distance_to(b)
	return l < 0.05 or m.sim.grid.ray(a, (b - a) / l, l) >= l - 0.05

## Throws one at full speed for `secs`, then lets it fall. A wall on the way costs `wall_k` more, a fall `fall_k` per metre (both from the row).
## after = statuses for when it has stopped: a zombie that is held does not fly.
static func fling(m: Abilities, c: SpellCast, z: Zom, dir: Vector3, speed: float, secs: float, after: Array = []) -> void:
	if z.gone or z.big or z.outside() or z.state == E.ZS.SPAWN:
		return
	var t: Dictionary = limits("throw")
	speed *= c.p.stats.ask("knockback", 1.0, c.tags) * (float(t["heavy"]) if z.heavy else 1.0)
	var f := Flight.new()
	f.z = z
	f.c = c
	f.v = dir * speed
	f.end = m.sim.now + secs
	f.top = z.pos.y
	f.last = z.pos
	f.after = after
	if c.row.has("wall_k"):
		var hit: Dictionary = m.sim.grid.ray_hit(z.pos + Vector3.UP * minf(1.0, z.height * 0.5), dir, float(t["wall"]))
		f.wall = float(hit.get("dist", INF)) if not hit.is_empty() and float(hit["dist"]) < float(t["wall"]) - 0.01 else INF
	m.sim.shove(z, dir, speed, secs, 0.3)
	for old: Flight in m.flights:
		if old.z == z:
			old.z = null
	m.flights.append(f)

class Flight:
	var z: Zom
	var c: SpellCast
	var v: Vector3
	var end: float
	var top: float            # highest point so far
	var last: Vector3
	var way: float = 0.0
	var wall: float = INF     # metres to a wall in its path
	var after: Array

## True = still in the air.
static func fly(m: Abilities, f: Flight) -> bool:
	var z: Zom = f.z
	if z == null or z.gone:
		return false
	var now: float = m.sim.now
	f.way += Vector2(z.pos.x - f.last.x, z.pos.z - f.last.z).length()
	f.last = z.pos
	f.top = maxf(f.top, z.pos.y)
	if f.wall < INF and f.way >= f.wall - z.radius - 0.7:
		f.wall = INF
		f.end = minf(f.end, now)
		z.knock_t = 0.0
		m.sim.ev("spell", {"a": "wall", "id": f.c.id, "pid": f.c.p.id, "spell": f.c.spell, "z": z.id, "pos": z.pos})
		if strike(m, f.c, z, f.c.n("wall_k"), {"statuses": []}):
			_wall(m, f, z)
			return false
		_wall(m, f, z)
	if now < f.end:
		z.knock_v = f.v / maxf(z.slow, 0.2) # chilled ones think slowly, but do not fly slowly
		z.knock_t = 0.15
		return true
	var drop: float = f.top - z.pos.y
	if z.pos.y - m.sim.grid.floor_at(z.pos) > 0.1 and now < f.end + float(limits("throw")["fall_wait"]):
		z.stun_t = maxf(z.stun_t, now + 0.2)
		return true
	if f.c.row.has("fall_k") and drop > 1.0 and strike(m, f.c, z, minf(drop * f.c.n("fall_k"), f.c.n("fall_k_max")), {"statuses": []}):
		return false
	for st: Array in f.after:
		m.sim.status.call("add", z, st[0], float(st[1]), 1.0, f.c.p, f.c.linked)
	return false

static func _wall(m: Abilities, f: Flight, z: Zom) -> void:
	if not f.c.linked:
		Hooks.fire(m.sim, "wall_hit", f.c.p, {"z": z, "pos": z.pos, "tags": f.c.tags, "cast": f.c.bill})
