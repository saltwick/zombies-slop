class_name SurfacePools
extends RefCounted
## The map's own water (`waters` of a map) and what elements do to it. The module is sim/surfaces.gd.
## Water is always there: nobody owns it, it needs no patch and clients know it from the map. Lightning, ice and fire make ordinary patches in it,
## at the height of the water, cut off at its edge (`pool`, `clip` in the row) and no bigger than what caused them.

const SHARE := 10              # one zombie in this many is looked at per tick
const WET := 4.0
const DEEP := 0.4               # less water than this over the floor: a hole stays on the floor
const SMALL := 0.8             # smallest patch

static func read(m: Surfaces) -> void:
	m.pools.clear()
	var g: MapGrid = m.sim.grid
	for i: int in g.waters.size():
		var w: Dictionary = g.waters[i]
		var s := SurfacePatch.new()
		s.kind = "water"
		s.home = "water"
		s.def = m.kinds["water"]
		s.pool = i
		s.clip = Rect2(float(w["x0"]) * MapGrid.CELL, float(w["z0"]) * MapGrid.CELL, (float(w["x1"]) - float(w["x0"]) + 1.0) * MapGrid.CELL, (float(w["z1"]) - float(w["z0"]) + 1.0) * MapGrid.CELL)
		var mid: Vector2 = s.clip.get_center()
		s.pos = Vector3(mid.x, float(w["level"]), mid.y)
		s.r = s.clip.size.length() * 0.5
		s.ttl = INF
		s.end = INF
		s.up = 0.0
		s.low = 3.0 # as MapGrid.water_at
		s.shape()
		m.pools.append(s)

## Kinds that are something else in water.
static func changes(kind: String) -> bool:
	return kind == "ice" or kind == "fire" or kind == "water" or kind == "live_water" or kind == "hole"

## The pool below (or at most `reach` next to) a point, null = none.
static func under(m: Surfaces, pos: Vector3, reach: float) -> SurfacePatch:
	for s: SurfacePatch in m.pools:
		if pos.y < s.pos.y + 1.5 and pos.y > s.pos.y - s.low and s.edge(pos) <= reach and is_finite(_spot(m, s, pos).x):
			return s
	return null

## Where a look meets water that conducts: a pool without ice on it, or a puddle. INF = nowhere.
static func aim(m: Surfaces, o: Vector3, d: Vector3, reach: float) -> Vector3:
	var at: Vector3 = AbilityRules.water_aim(m.sim.grid, o, d, reach)
	if at.is_finite():
		return at if _on(m, at, "ice") == null else Vector3.INF
	if m.patches.is_empty():
		return at
	var hit: Dictionary = m.sim.grid.ray_hit(o, d, reach)
	if hit.is_empty() or (m.kind_at(hit["pos"], "water") == null and m.kind_at(hit["pos"], "live_water") == null):
		return Vector3.INF
	return hit["pos"]

## The point of the pool closest to pos, at water height. INF when a pillar or an island is there.
static func _spot(m: Surfaces, s: SurfacePatch, pos: Vector3) -> Vector3:
	var at := Vector3(clampf(pos.x, s.clip.position.x + 0.05, s.clip.end.x - 0.05), s.pos.y, clampf(pos.z, s.clip.position.y + 0.05, s.clip.end.y - 0.05))
	return at if m.sim.grid.water_at(at) == s.pos.y else Vector3.INF

## The pool somebody stands in with wet feet. Ice on top keeps them dry.
static func bathing(m: Surfaces, pos: Vector3) -> SurfacePatch:
	var level: float = m.sim.grid.water_at(pos)
	if level <= pos.y or _on(m, pos, "ice") != null:
		return null
	for s: SurfacePatch in m.pools:
		if s.pos.y == level and s.edge(pos) <= 0.0:
			return s
	return null

static func _on(m: Surfaces, pos: Vector3, kind: String) -> SurfacePatch:
	for s: SurfacePatch in m.patches.values():
		if s.pool >= 0 and s.kind == kind and s.holds(pos):
			return s
	return null

## A patch is about to be laid in the water. True = lay it (it was fitted to the pool), false = nothing is left to lay.
static func lay(m: Surfaces, s: SurfacePatch, pool: SurfacePatch, quiet: bool) -> bool:
	if s.kind == "water":
		return false
	if s.kind == "hole": # a hole at the bottom of a pool would be out of sight, so it opens where the swimmers are
		var top: Vector3 = _spot(m, pool, s.pos)
		if top.is_finite() and top.y - s.pos.y > DEEP:
			_fit(m, s, pool, top)
		return true
	if s.kind != "ice":
		if not quiet:
			SurfaceReact.touch(m, s.pos, s.r, "fire" if s.kind == "fire" else "shock", s.by)
		return false
	var at: Vector3 = _spot(m, pool, s.pos)
	if not at.is_finite():
		return true
	var known: bool = _on(m, at, "ice") != null
	_fit(m, s, pool, at)
	if not known and not quiet and _on(m, at, "live_water") == null: # with lightning in it the ordinary reaction does the talking
		var rx: Array = m.meet["ice"]["water"]
		SurfaceReact.announce(m, rx[0], at, s.r, s.by, rx[1], [])
		SurfaceReact.burst(m, at, s.r, rx[1]["burst"], s.by)
	return true

static func _fit(m: Surfaces, s: SurfacePatch, pool: SurfacePatch, at: Vector3) -> void:
	s.low = clampf(at.y - m.sim.grid.floor_at(at), 0.0, 3.0) + 0.5
	s.up = 0.5
	s.pos = at
	s.len = 0.0
	s.r = maxf(s.r, SMALL)
	s.pool = pool.pool
	s.clip = pool.clip

## Shock, ice and fire on open water. `done` = reactions the patches there already had with this touch.
static func touch(m: Surfaces, pos: Vector3, r: float, element: String, by: SimPlayer, done: Array[String]) -> void:
	if element != "shock" and element != "ice" and element != "fire":
		return
	var pool: SurfacePatch = under(m, pos, r)
	if pool == null:
		return
	var at: Vector3 = _spot(m, pool, pos)
	if element != "fire" and not done.is_empty(): # it already met something here: that was it
		return
	var there: SurfacePatch = _on(m, at, "ice") # ice does not conduct, and does not freeze twice
	if there != null:
		return
	match element:
		"shock":
			var rx: Array = m.meet["shock"]["water"]
			there = _on(m, at, "live_water")
			var fresh: SurfacePatch = _put(m, "live_water", at, r, float(rx[1]["ttl"]), by, pool)
			if there == null and fresh != null:
				done.append(rx[0])
				SurfaceReact.announce(m, rx[0], at, fresh.r, by, rx[1], [])
				SurfaceReact.burst(m, at - Vector3(0.0, minf(fresh.low * 0.5, 1.0), 0.0), fresh.r, rx[1]["burst"], by)
		"ice":
			done.append(m.meet["ice"]["water"][0])
			m.add("ice", at, {"r": r, "ttl": float(m.meet["ice"]["water"][1]["ttl"]), "by": by, "raw": true})
		"fire":
			if _on(m, at, "steam") == null and done.is_empty():
				var rx: Array = m.meet["fire"]["ice"]
				done.append(rx[0])
				SurfaceReact.announce(m, rx[0], at, maxf(r, SMALL), by, {}, []) # no thank you for hot water
				SurfaceReact.burst(m, at, maxf(r, SMALL), rx[1]["burst"], by)
				_put(m, "steam", at, r, float(rx[1]["result"][0]["ttl"]), by, pool)

## Wind over open water: who is near its edge on the far side gets a puddle, who stands in the way gets wet. The pool stays as it is.
static func splash(m: Surfaces, from: Vector3, ahead: Vector3, wide: float, r: float, by: SimPlayer, rx: Array) -> void:
	var g: MapGrid = m.sim.grid
	var first := Vector3.INF
	var thrown: int = 0
	var fans: int = 5 if wide < 360.0 else 9
	for i: int in fans:
		var dir: Vector3 = ahead.rotated(Vector3.UP, deg_to_rad(wide) * ((i + 0.5) / fans - 0.5))
		var way: float = 0.5
		var wet := Vector3.INF
		while way <= r:
			var at: Vector3 = from + dir * way
			var level: float = g.water_at(at)
			if level > -INF and absf(level - from.y) < 2.0 and _on(m, Vector3(at.x, level, at.z), "ice") == null:
				wet = Vector3(at.x, level, at.z)
				break
			way += 0.5
		if not wet.is_finite() or g.ray(from + Vector3.UP * 1.2, dir, way) < way - 0.05:
			continue
		if not first.is_finite():
			first = wet
		SurfaceReact.burst(m, wet, 2.4, rx[1]["burst"], by)
		for far: float in [2.2, 4.2]: # what lands in the water again is just water
			var to: Vector3 = wet + dir * (far + m.sim.rng.randf_range(-0.4, 0.4))
			var up: Vector3 = wet + Vector3.UP * 0.6
			if g.ray(up, dir, far + 0.5) < far + 0.45 or g.node_at(to + Vector3.UP * 0.5) < 0 or thrown >= 8:
				continue
			if m.add("water", to, {"r": 1.3, "by": by, "ttl": float(rx[1]["ttl"]), "quiet": true, "raw": true}) != null:
				thrown += 1
	if first.is_finite():
		SurfaceReact.announce(m, rx[0], first, 2.0, by, rx[1], [])

static func _put(m: Surfaces, kind: String, at: Vector3, r: float, ttl: float, by: SimPlayer, pool: SurfacePatch) -> SurfacePatch:
	var s := SurfacePatch.new()
	s.kind = kind
	s.def = m.kinds[kind]
	s.by = by
	s.r = minf(r, float(m.limits["r_max"]))
	s.r0 = s.r
	s.ttl = ttl
	s.end = m.sim.now + ttl
	_fit(m, s, pool, at)
	return m.place(s, true)

## Zombies in the water get wet, a tenth of them each tick.
static func soak(m: Surfaces) -> void:
	var turn: int = m.sim.ticks % SHARE
	for id: int in m.sim.zombies:
		if id % SHARE == turn:
			var z: Zom = m.sim.zombies[id]
			if m.sim.grid.water_at(z.pos) > z.pos.y and z.state != E.ZS.SPAWN and bathing(m, z.pos) != null:
				m.sim.status.call("add", z, "wet", WET)

## The map's own patch was something else for a while and is itself again.
static func settle(m: Surfaces, s: SurfacePatch) -> void:
	s.r = s.r0
	s.by = null
	m.morph(s, s.home, 1.0, INF)
