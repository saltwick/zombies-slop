class_name LidRules
extends RefCounted
## Bin Lid of Justice: the rules of the flight, shared by the sim (decides) and the client (draws the first leg at once).
## A flight is a list of corners. Between two corners it goes straight, so corners are all that ever goes over the wire.
## Port of ../shared/shield.js; walls are met with grid rays, so any grid shape works.

enum V { THROW, HIT, WALL, BACK, CAUGHT, GONE, COURSE }

class Body:
	var id: int
	var pos: Vector3 # feet
	var r: float
	var h: float
	var shy: bool    # bounced off but never aimed at
	var dead: bool

	static func make(id_: int, pos_: Vector3, r_: float, h_: float, shy_: bool = false) -> Body:
		var b := Body.new()
		b.id = id_
		b.pos = pos_
		b.r = r_
		b.h = h_
		b.shy = shy_
		return b

class Lid:
	var pos: Vector3
	var dir: Vector3
	var cfg: Dictionary        # data/lid.json base or pap
	var rules: Dictionary      # data/lid.json flight
	var pap: bool
	var t: float
	var wait: float
	var hits: int
	var walls: int
	var stuck: int
	var last: int = -1
	var tgt: int = -1
	var seen: Dictionary = {}  # body id -> flight time it was hit
	var back: Dictionary = {}  # {at, dur} once it is on the way home
	var end: float
	var planned: Vector3       # direction of the last corner
	var out: Array = []        # [[kind, t, from, to, duration, body id], ...]

static func new_lid(o: Vector3, d: Vector3, pap: bool) -> Lid:
	var s := Lid.new()
	var all: Dictionary = Data.t("lid")
	s.pos = o
	s.dir = d.normalized()
	s.cfg = all["pap"] if pap else all["base"]
	s.rules = all["flight"]
	s.pap = pap
	return s

static func _side(d: Vector3) -> Vector3:
	var p := Vector3(-d.z, 0.0, d.x)
	return Vector3.RIGHT if p.length_squared() < 0.001 else p.normalized()

## Moves s along its direction, at most len metres, and stops in front of the first solid thing.
## {moved, hit: bool, normal, sky: bool}
static func march(grid: MapGrid, s: Lid, length: float) -> Dictionary:
	var sky: bool = false
	if s.dir.y > 0.0 and grid.is_sky(s.pos): # nothing up there
		var room: float = maxf(0.0, (grid.ceil_at(s.pos) + float(s.rules["sky_up"]) - s.pos.y) / s.dir.y)
		if length > room:
			length = room
			sky = true
	var r: float = float(s.rules["r"])
	var side: Vector3 = _side(s.dir) * r
	var best: float = length
	var normal := Vector3.ZERO
	var hit: bool = false
	# the middle, both edges and both faces of the disc; an edge already inside something is not asked
	var probes: Array = [[Vector3.ZERO, r], [side, r * 0.5], [-side, r * 0.5], [Vector3(0.0, float(s.rules["half"]), 0.0), 0.03], [Vector3(0.0, -float(s.rules["half"]), 0.0), 0.03]]
	for probe: Array in probes:
		var off: Vector3 = probe[0]
		if off != Vector3.ZERO and grid.ray(s.pos, off.normalized(), off.length()) < off.length():
			continue
		var h: Dictionary = grid.ray_hit(s.pos + off, s.dir, length + r)
		if h.is_empty():
			continue
		var stop: float = maxf(0.0, float(h["dist"]) - float(probe[1]))
		if stop < best:
			best = stop
			normal = h["normal"]
			hit = true
	var frame: Array = _door_frame(grid, s, best)
	if not frame.is_empty():
		best = frame[0]
		normal = frame[1]
		hit = true
	s.pos += s.dir * best
	return {"moved": best, "hit": hit, "normal": normal, "sky": sky and not hit}

## Doors that fill whole cells have a frame: nothing flies through above door_top. [metres, normal] of the first one within length, or [].
static func _door_frame(grid: MapGrid, s: Lid, length: float) -> Array:
	var out: Array = []
	for d: Dictionary in grid.doors.values():
		var mid: Vector3 = d["pos"]
		if not d.has("x0") or Vector2(mid.x - s.pos.x, mid.z - s.pos.z).length() > length + 8.0:
			continue
		for x: int in range(int(d["x0"]), int(d["x1"]) + 1):
			for z: int in range(int(d["z0"]), int(d["z1"]) + 1):
				var hit: Array = _under_frame(grid, s, x, z, mid.y, length)
				if not hit.is_empty():
					length = hit[0]
					out = hit
	return out

static func _under_frame(grid: MapGrid, s: Lid, x: int, z: int, y: float, length: float) -> Array:
	var r: float = float(s.rules["r"])
	var c: float = MapGrid.CELL
	var floor_y: float = grid.floor_at(Vector3((x + 0.5) * c, y, (z + 0.5) * c), 2.0) # some doorways are stairs
	var lo := Vector3(x * c - r, floor_y + float(s.rules["door_top"]) - float(s.rules["half"]), z * c - r)
	var hi := Vector3((x + 1) * c + r, lo.y + 20.0, (z + 1) * c + r)
	var near: float = -INF
	var far: float = INF
	var normal := Vector3.ZERO
	for a: int in 3:
		if absf(s.dir[a]) < 1e-6:
			if s.pos[a] <= lo[a] or s.pos[a] >= hi[a]:
				return []
			continue
		var t: float = ((lo[a] if s.dir[a] > 0.0 else hi[a]) - s.pos[a]) / s.dir[a]
		if t > near:
			near = t
			normal = Vector3.ZERO
			normal[a] = -signf(s.dir[a])
		far = minf(far, ((hi[a] if s.dir[a] > 0.0 else lo[a]) - s.pos[a]) / s.dir[a])
	if near < -0.001 or near >= far or near >= length: # already inside: let it out
		return []
	return [maxf(near - 0.001, 0.0), normal]

## First body on a straight line. {} or {q: Body, d: metres}
static func sweep(s: Lid, length: float, list: Array, skip: int) -> Dictionary:
	var best: Body = null
	var bd: float = length
	var radius: float = float(s.rules["r"])
	for q: Body in list:
		if q.id == skip or q.dead:
			continue
		var x: float = q.pos.x - s.pos.x
		var z: float = q.pos.z - s.pos.z
		var rad: float = q.r + radius
		var along: float = x * s.dir.x + z * s.dir.z
		var c: float = x * x + z * z - rad * rad
		var t: float = 0.0
		if c <= 0.0:
			if along < 0.0:
				continue # inside: only if it is not already on its way out
		else:
			var a: float = s.dir.x * s.dir.x + s.dir.z * s.dir.z
			var disc: float = along * along - a * c
			if a < 0.000001 or disc < 0.0 or along <= 0.0:
				continue
			t = (along - sqrt(disc)) / a
		if t > bd:
			continue
		var y: float = s.pos.y + s.dir.y * t
		if y < q.pos.y - 0.1 or y > q.pos.y + q.h + 0.12:
			continue
		bd = t
		best = q
	return {} if best == null else {"q": best, "d": bd}

static func aim_point(q: Body, y: float) -> Vector3:
	var h: float = clampf(y, q.pos.y + q.h * 0.45, q.pos.y + q.h * 0.8)
	if q.h > 3.0:
		h = maxf(q.pos.y + 1.0, minf(q.pos.y + 3.4, y))
	return Vector3(q.pos.x, h, q.pos.z)

## A straight way there, for the whole lid.
static func _clear(grid: MapGrid, s: Lid, q: Body) -> bool:
	var v: Vector3 = aim_point(q, s.pos.y) - s.pos
	var d: float = maxf(0.001, v.length())
	var end: float = d - q.r - float(s.rules["r"])
	return end <= 0.0 or grid.ray(s.pos, v / d, end) >= end

## Next one: the nearest it can see and has not hit lately. If all of them were hit lately: any but the last. cone = only roughly ahead.
static func pick_next(grid: MapGrid, s: Lid, list: Array, cone: float = -2.0) -> Body:
	var c: Array = []
	var seek: float = float(s.rules["seek"])
	var recent: float = float(s.rules["recent"])
	for q: Body in list:
		if q.id == s.last or q.dead or q.shy:
			continue
		var v: Vector3 = aim_point(q, s.pos.y) - s.pos
		var d: float = v.length()
		if d - q.r > seek or v.dot(s.dir) / maxf(d, 0.0001) < cone:
			continue
		var at: float = float(s.seen.get(q.id, -1.0))
		var penalty: float = 1000.0 - (s.t - at) * 50.0 if at >= 0.0 and s.t - at < recent else 0.0
		c.append([d - q.r + penalty, q])
	c.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i: int in mini(c.size(), 14):
		if _clear(grid, s, c[i][1]):
			return c[i][1]
	return null

static func _point(s: Lid, q: Body) -> void:
	var v: Vector3 = aim_point(q, s.pos.y) - s.pos
	if v.length() > 0.01:
		s.dir = v.normalized()

## Where will this leg end if nobody moves? Everybody draws the lid flying there.
static func corner(grid: MapGrid, s: Lid, kind: int, list: Array, id: int = 0) -> void:
	var g := Lid.new()
	g.pos = s.pos
	g.dir = s.dir
	g.rules = s.rules
	var speed: float = float(s.cfg["speed"])
	var length: float = maxf(0.1, (float(s.cfg["time"]) - s.t - s.wait) * speed)
	var h: Dictionary = sweep(g, length, list, s.last)
	if not h.is_empty():
		length = h["d"]
	var m: Dictionary = march(grid, g, length)
	var dur: float = s.wait + float(m["moved"]) / speed
	s.end = s.t + dur
	s.planned = s.dir
	s.out.append([kind, s.t, s.pos, g.pos, dur, id])

## Home, through anything, always within ret_max seconds.
static func turn_back(s: Lid, home: Vector3) -> void:
	if not s.back.is_empty():
		return
	var dur: float = clampf(s.pos.distance_to(home) / float(s.cfg["ret"]), float(s.rules["ret_min"]), float(s.rules["ret_max"]))
	s.back = {"at": s.t, "dur": dur}
	s.tgt = -1
	s.out.append([V.BACK, s.t, s.pos, home, dur, 0])

static func _find(list: Array, id: int) -> Body:
	for q: Body in list:
		if q.id == id and not q.dead:
			return q
	return null

## One tick. home = the owner's arm, hit = func(q: Body, s: Lid). True = caught.
static func step(grid: MapGrid, s: Lid, dt: float, list: Array, home: Vector3, on_hit: Callable) -> bool:
	var time: float = float(s.cfg["time"])
	var speed: float = float(s.cfg["speed"])
	var left: float = dt
	var n: int = 0
	while left > 0.000001:
		n += 1
		if not s.back.is_empty():
			s.t += left
			return s.t >= float(s.back["at"]) + float(s.back["dur"])
		if s.t >= time or n > int(s.rules["max_loops"]):
			turn_back(s, home)
			continue
		if s.wait > 0.0:
			var w: float = minf(left, s.wait)
			s.wait -= w
			s.t += w
			left -= w
			continue
		var length: float = minf(left, time - s.t) * speed
		if s.tgt >= 0:
			var q: Body = _find(list, s.tgt)
			if q != null: # it follows them
				_point(s, q)
				length = minf(length, float(s.rules["course_step"]))
				if s.dir.dot(s.planned) < 0.995:
					corner(grid, s, V.COURSE, list)
			else: # somebody else got it first
				var other: Body = pick_next(grid, s, list)
				s.tgt = other.id if other != null else -1
				if other != null:
					_point(s, other)
				elif s.hits > 0:
					turn_back(s, home)
					continue
				corner(grid, s, V.COURSE, list)
				continue
		var found: Dictionary = sweep(s, length, list, s.last)
		var m: Dictionary = march(grid, s, found["d"] if not found.is_empty() else length)
		var used: float = float(m["moved"]) / speed
		s.t += used
		left -= used
		s.stuck = 0 if float(m["moved"]) > 0.05 else s.stuck + 1
		if m["sky"]:
			turn_back(s, home)
			continue
		if m["hit"]:
			var normal: Vector3 = m["normal"]
			s.dir = -s.dir if normal == Vector3.ZERO else s.dir.bounce(normal)
			s.tgt = -1
			s.walls += 1
			if s.walls > int(s.cfg["walls"]) or s.stuck > 5:
				turn_back(s, home)
				continue
			var ahead: Body = pick_next(grid, s, list, float(s.rules["cone"]))
			if ahead != null:
				s.tgt = ahead.id
				_point(s, ahead)
			corner(grid, s, V.WALL, list)
		elif not found.is_empty():
			var q: Body = found["q"]
			s.hits += 1
			s.last = q.id
			s.seen[q.id] = s.t
			on_hit.call(q, s)
			var next: Body = null if s.hits >= int(s.cfg["hits"]) else pick_next(grid, s, list)
			if next == null:
				s.out.append([V.HIT, s.t, s.pos, s.pos, 0.0, q.id])
				turn_back(s, home)
				continue
			s.tgt = next.id
			_point(s, next)
			s.wait = float(s.rules["hold"])
			corner(grid, s, V.HIT, list, q.id)
		elif s.t > s.end + 0.05:
			corner(grid, s, V.COURSE, list) # whoever was in the way has moved
	return false
