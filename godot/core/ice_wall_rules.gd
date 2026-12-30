class_name IceWallRules
extends RefCounted
## Ice Wall: where its blocks stand, how they rise, and how a grid learns that they are solid. The host and every client do the same with their own
## grid, so walking, bullets, sight and Blips all see the ice without knowing about it. Numbers: data/spells.json, ice_wall.

const GAP := 0.05               # seconds between two blocks
const LEAST := 0.7              # a gap narrower than this gets no wall
const WIDE := 1.4               # a block is about that wide
const RADIUS := 0.42            # a person, as in AbilityRules. Written again: the map tools load this file before Data is there
const HEIGHT := 1.8
const DROP := 1.2               # the row ends where the floor jumps more than this

static func normal(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

static func along(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))

## The row of blocks for a wall with its middle at `at`: [{i, pos, w, h, y}], [] = no room. heads = feet of people who will be lifted: they need air above.
static func fit(grid: MapGrid, at: Vector3, yaw: float, len: float, height: float, thick: float, most: int, heads: Array = []) -> Array:
	if not at.is_finite() or grid.node_at(at + Vector3.UP * 0.3) < 0:
		return []
	var side: Vector3 = along(yaw)
	var right: float = _reach(grid, at, side, len * 0.5)
	var left: float = _reach(grid, at, -side, len * 0.5)
	var all: float = left + right
	if all < LEAST:
		return []
	var n: int = clampi(ceili(all / WIDE - 0.01), 1, most)
	var w: float = all / n
	var out: Array = []
	var y: float = at.y
	for i: int in n:
		var mid: Vector3 = at + side * (-left + w * (i + 0.5))
		var low: float = INF
		var top: float = INF
		var foot: float = -INF
		for u: float in [-0.45, 0.0, 0.45]:
			for v: float in [-0.5, 0.5]:
				var p: Vector3 = mid + side * w * u + normal(yaw) * thick * v
				p.y = y + 0.6
				if grid.node_at(p) < 0:
					continue
				var f: float = grid.floor_at(p, DROP)
				if absf(f - y) > DROP:
					continue
				low = minf(low, f)
				foot = maxf(foot, f)
				if not grid.is_sky(Vector3(p.x, f + 0.1, p.z)):
					top = minf(top, grid.ceil_at(Vector3(p.x, f + 0.1, p.z)))
		if low == INF:
			continue
		var here: float = grid.floor_at(Vector3(mid.x, y + 0.6, mid.z), DROP)
		if absf(here - y) > DROP:
			here = foot
		var h: float = minf(height, top - here - 0.03)
		for q: Vector3 in heads:
			if inside(mid, yaw, w, thick, q, RADIUS) and absf(q.y - here) < 2.0:
				h = minf(h, top - here - HEIGHT - 0.15)
		if h < 0.4:
			continue
		out.append({"i": i, "pos": Vector3(mid.x, here, mid.z), "w": w, "h": h, "y": here - low + 0.1})
		y = here
	return out

## How far the row goes this way before something solid, a hole in the floor or a ledge.
static func _reach(grid: MapGrid, at: Vector3, dir: Vector3, most: float) -> float:
	var free: float = most
	for h: float in [0.45, 1.3]:
		free = minf(free, grid.ray(at + Vector3.UP * h, dir, most))
	var y: float = at.y
	var l: float = 0.0
	while l < free:
		var next: float = minf(free, l + 0.25)
		var p: Vector3 = at + dir * (next - 0.02)
		p.y = y + 0.6
		if grid.node_at(p) < 0 or absf(grid.floor_at(p, 0.6) - y) > DROP * 0.5:
			break
		y = grid.floor_at(p, 0.6)
		l = next
	return l + (0.12 if l >= free - 0.01 and free < most else 0.0) # into the wall it ends at, so that no crack stays open

## Is a point (with some size) over this block?
static func inside(mid: Vector3, yaw: float, w: float, thick: float, p: Vector3, r: float = 0.0) -> bool:
	return gap(mid, yaw, w, thick, p) <= r

## Flat distance from a point to a block, 0 inside.
static func gap(mid: Vector3, yaw: float, w: float, thick: float, p: Vector3) -> float:
	var to := Vector3(p.x - mid.x, 0.0, p.z - mid.z)
	return Vector2(maxf(0.0, absf(to.dot(along(yaw))) - w * 0.5), maxf(0.0, absf(to.dot(normal(yaw))) - thick * 0.5)).length()

## Does a flat way cross this block?
static func crosses(mid: Vector3, yaw: float, w: float, thick: float, a: Vector3, b: Vector3) -> bool:
	var s: Vector3 = along(yaw)
	var n: Vector3 = normal(yaw)
	var p := Vector2((a - mid).dot(s), (a - mid).dot(n))
	var q := Vector2((b - mid).dot(s), (b - mid).dot(n))
	var lo: float = 0.0
	var hi: float = 1.0
	for k: int in 2:
		var half: float = (w if k == 0 else thick) * 0.5
		var d: float = q[k] - p[k]
		if absf(d) < 0.0001:
			if absf(p[k]) > half:
				return false
			continue
		var t0: float = (-half - p[k]) / d
		var t1: float = (half - p[k]) / d
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
	return lo <= hi

## 0..1 how far block i is out of the ground.
static func risen(i: int, age: float, rise: float) -> float:
	var t: float = clampf((age - i * GAP) / maxf(0.05, rise - 4.0 * GAP), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# ---- in a grid ----
## Makes the blocks solid, still in the ground. Returns the prim of each.
static func put(grid: MapGrid, yaw: float, thick: float, blocks: Array) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var where: Dictionary = {}
	for b: Dictionary in blocks:
		var p: Vector3 = b["pos"]
		# an OBB turns the other way round: lx = dx cos - dz sin, so cos and sin of the yaw make lx run along the row
		var id: int = grid.add_prim(PackedFloat32Array([p.x, p.z, float(b["w"]) * 0.5 + 0.02, thick * 0.5, cos(yaw), sin(yaw), p.y - float(b["y"]), p.y]))
		out.append(id)
		var r: float = Vector2(float(b["w"]), thick).length() * 0.5 + 0.05
		for cz: int in range(floori((p.z - r) * 0.5), floori((p.z + r) * 0.5) + 1):
			for cx: int in range(floori((p.x - r) * 0.5), floori((p.x + r) * 0.5) + 1):
				if cx >= 0 and cz >= 0 and cx < grid.width and cz < grid.depth and grid.cell_count[cz * grid.width + cx] > 0:
					(where.get_or_add(cz * grid.width + cx, []) as Array).append(id)
	grid.link_prims(where)
	return out

static func lift(grid: MapGrid, prim: int, b: Dictionary, k: float) -> void:
	grid.prim_f[prim * 8 + 7] = (b["pos"] as Vector3).y + float(b["h"]) * k

static func gone(grid: MapGrid, prim: int) -> void:
	grid.prim_on[prim] = 0
