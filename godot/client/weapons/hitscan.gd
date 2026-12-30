class_name HitTest
extends RefCounted
## Where a straight line meets a zombie: a capsule for the body, a sphere for the head. Same shapes as targets() in the browser game.
## gather() throws out everything far from the line first, so 12 pellets into 150 zombies test a handful of them.

const DOG := "hound"

var ctx                            # Ctx, or a stand-in in tests

var _near: Array[ZView] = []
var _hits: Array[Dictionary] = []

func _init(ctx_) -> void:
	ctx = ctx_

## Distance along d (unit) to a sphere at c (relative to the start), INF when missed, 0 when inside.
static func sphere(c: Vector3, d: Vector3, r: float) -> float:
	var along: float = c.dot(d)
	var disc: float = along * along - c.length_squared() + r * r
	if disc < 0.0:
		return INF
	var root: float = sqrt(disc)
	return INF if along + root < 0.0 else maxf(0.0, along - root)

## Everything a line of this length could touch when it may stray by `spread` (tangent) from the middle.
func gather(o: Vector3, d: Vector3, length: float, spread: float = 0.0, pad: float = 0.0) -> Array[ZView]:
	_near.clear()
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		var h: float = z.height
		var r: float = maxf(h * 0.55, z.radius * 1.7) + pad   # bounding sphere, head and horns included
		var cx: float = z.pos.x - o.x
		var cy: float = z.pos.y + h * 0.5 - o.y
		var cz: float = z.pos.z - o.z
		var along: float = cx * d.x + cy * d.y + cz * d.z
		if along < -r or along > length + r:
			continue
		var reach: float = r + maxf(0.0, along) * spread
		if cx * cx + cy * cy + cz * cz - along * along > reach * reach:
			continue
		_near.append(z)
	return _near

## All zombies on the line, nearest first: [{id, dist, head, z}]. Uses the list of the last gather().
func along(o: Vector3, d: Vector3, length: float, pad: float = 0.0, near: Array[ZView] = _near) -> Array[Dictionary]:
	_hits.clear()
	for z: ZView in near:
		var c: Vector3 = z.pos - o
		c.y += z.height * 0.5
		var far: float = c.dot(d)
		var r: float = maxf(z.height * 0.55, z.radius * 1.7) + pad
		if c.length_squared() - far * far > r * r:
			continue
		var hit: Dictionary = test(z, o, d, length, pad)
		if not hit.is_empty():
			_hits.append(hit)
	if _hits.size() > 1:
		_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dist"] < b["dist"])
	return _hits

static func test(z: ZView, o: Vector3, d: Vector3, length: float, pad: float = 0.0) -> Dictionary:
	var c: Vector3 = z.pos - o
	var h: float = z.height
	var rad: float = z.radius
	var dog: bool = z.type == DOG
	var boss: bool = z.type == "boss" or z.type == "llama"
	var r: float = minf(rad * 1.08, h * 0.4) + pad
	var low: float = c.y + r - pad
	var high: float = c.y + maxf(r - pad, h * 0.83 - r + pad)
	var ahead: float = 0.38 * z.scale if dog else (0.64 if boss else 0.0)
	var head_at := Vector3(c.x + ahead * sin(z.yaw), c.y + h * (0.77 if dog else 0.9), c.z + ahead * cos(z.yaw))
	var head: float = sphere(head_at, d, rad * (0.68 if dog else (0.47 if boss else 0.59)) + pad)
	var body: float = minf(sphere(Vector3(c.x, low, c.z), d, r), sphere(Vector3(c.x, high, c.z), d, r))
	var a: float = d.x * d.x + d.z * d.z
	var b: float = c.x * d.x + c.z * d.z
	var q: float = c.x * c.x + c.z * c.z - r * r
	var disc: float = b * b - a * q
	if a > 1e-8 and disc >= 0.0:
		var t: float = maxf(0.0, (b - sqrt(disc)) / a)
		if (b >= 0.0 or q <= 0.0) and t * d.y >= low and t * d.y <= high:
			body = minf(body, t)
	var dist: float = minf(head, body)
	if dist >= length:
		return {}
	return {"id": z.id, "dist": dist, "head": head < length and head <= body + r * 0.48, "z": z}

## First thing on the line, for projectiles. {} when free.
func first(o: Vector3, d: Vector3, length: float, pad: float) -> Dictionary:
	gather(o, d, length, 0.0, pad)
	if _near.is_empty():
		return {}
	var best: Dictionary = {}
	for z: ZView in _near:
		var hit: Dictionary = test(z, o, d, length, pad)
		if not hit.is_empty() and (best.is_empty() or hit["dist"] < best["dist"]):
			best = hit
	return best

func wall(o: Vector3, d: Vector3, length: float) -> float:
	return ctx.grid.ray(o, d, length) if ctx.grid else length

## The point of a zombie one aims at from o.
static func center(z: ZView, o: Vector3) -> Vector3:
	return Vector3(z.pos.x, z.pos.y + clampf(o.y - z.pos.y, z.height * 0.42, z.height * 0.88), z.pos.z)

## The zombie closest to the line of aim, distance breaks ties. threshold = smallest cosine that counts. null when nobody.
func pick(o: Vector3, d: Vector3, reach: float, threshold: float) -> ZView:
	var best: ZView = null
	var score: float = -INF
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		var to: Vector3 = center(z, o) - o
		var dist: float = to.length()
		if dist > reach or dist < 0.001:
			continue
		to /= dist
		var dot: float = to.dot(d)
		var rank: float = dot - dist * 0.0001
		if dot < threshold or rank <= score or wall(o, to, dist) < dist:
			continue
		best = z
		score = rank
	return best

## Everybody a knife reaches: [{id, dist, at}], nearest first, `most` at most. arc = how far to the side, as the cosine: 1 straight ahead, 0 a half circle.
func reach(o: Vector3, d: Vector3, length: float, most: int = 3, arc: float = 0.52) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		var to: Vector3 = z.pos - o
		to.y += minf(1.45, z.height * 0.55)
		var dist: float = to.length()
		if dist > length + z.radius or dist < 0.001:
			continue
		to /= dist
		if to.dot(d) < arc or wall(o, to, dist) < dist:
			continue
		out.append({"id": id, "dist": dist, "at": o + to * maxf(0.1, dist - z.radius)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["dist"] < b["dist"])
	if out.size() > most:
		out.resize(most)
	return out
