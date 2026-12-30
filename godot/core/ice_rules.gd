class_name IceRules
extends RefCounted
## Slip 'n Slay: the rules of riding ice, shared by the client (moves you) and the sim. Port of ../shared/ice.js.

const RING: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

class Ride:
	var pos: Vector3
	var yaw: float
	var slope: float
	var turn: float
	var v: float

static func cfg() -> Dictionary:
	return Data.t("ice_ride")["ride"]

## Ice Patch: the way of the breath over the floor from in front of the feet, a point every half metre, as far as the ground goes on. [] = no floor.
static func strip(grid: MapGrid, feet: Vector3, dir: Vector3, len: float, front: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var p: Vector3 = AbilityRules.floor_under(grid, feet + dir * front + Vector3.UP * 0.6, 4.6)
	if front > 0.0 and p.is_finite() and grid.ray(feet + Vector3.UP * 0.7, dir, front) < front - 0.01:
		p = Vector3.INF
	if not p.is_finite():
		p = AbilityRules.floor_under(grid, feet + Vector3.UP * 0.6, 4.6)
	if not p.is_finite():
		return out
	out.append(p)
	for i: int in int(len * 2.0):
		p = AbilityRules.paint_step(grid, p, p + dir * 0.5)
		if not p.is_finite():
			break
		out.append(p)
	return out

## Only the points where that way bends up or down: between two of them lies one flat or sloping piece of ice.
static func bends(pts: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = [pts[0]]
	var from: int = 0
	for to: int in range(2, pts.size()):
		var bad: bool = absf(pts[to].y - pts[from].y) > 2.2
		for k: int in range(from + 1, to):
			bad = bad or absf(pts[k].y - lerpf(pts[from].y, pts[to].y, float(k - from) / (to - from))) > 0.2
		if bad:
			from = to - 1
			out.append(pts[from])
	if pts.size() > 1:
		out.append(pts[-1])
	return out

static func new_ride(pos: Vector3, yaw: float, v: float = 0.0) -> Ride:
	var r := Ride.new()
	var c: Dictionary = cfg()
	r.pos = pos
	r.yaw = yaw
	r.v = clampf(v, float(c["min_speed"]), float(c["speed"]))
	return r

## A column with no floor the rider could reach: inside a wall.
static func _solid(grid: MapGrid, p: Vector3) -> bool:
	return grid.node_at(p + Vector3(0.0, 1.2, 0.0)) < 0

## Highest place for your feet at x,z: under every ceiling the body touches.
static func roof_at(grid: MapGrid, at: Vector3) -> float:
	var c: Dictionary = cfg()
	var radius: float = float(c["radius"])
	var height: float = float(c["height"])
	var m: float = INF
	for o: Vector2 in RING:
		var p := Vector3(at.x + o.x * radius, at.y, at.z + o.y * radius)
		if _solid(grid, p):
			continue
		var f: float = grid.floor_at(p, float(c["climb"]))
		var probe := Vector3(p.x, f + 0.1, p.z)
		var ceil_y: float = grid.ceil_at(probe)
		var h: float = ceil_y - height - 0.2
		if grid.is_sky(probe): # no lid: never higher than max_up above the room's floor
			var base: float = float(grid.rooms.get(grid.room_at(probe), {}).get("h", f))
			h = base + minf(ceil_y - base - 1.9, float(c["max_up"]))
		if _in_door(grid, p):
			h = minf(h, f + float(c["door_top"]) - height)
		m = minf(m, h)
	return m

## Doors that fill whole cells (the browser maps) have a frame to duck under.
static func _in_door(grid: MapGrid, p: Vector3) -> bool:
	if grid.doors.is_empty():
		return false
	var x: int = floori(p.x / MapGrid.CELL)
	var z: int = floori(p.z / MapGrid.CELL)
	for d: Dictionary in grid.doors.values():
		if d.has("x0") and x >= int(d["x0"]) and x <= int(d["x1"]) and z >= int(d["z0"]) and z <= int(d["z1"]):
			return true
	return false

static func floor_under(grid: MapGrid, at: Vector3) -> float:
	var c: Dictionary = cfg()
	var radius: float = float(c["radius"])
	var m: float = -INF
	for o: Vector2 in RING:
		var p := Vector3(at.x + o.x * radius, at.y, at.z + o.y * radius)
		if not _solid(grid, p):
			m = maxf(m, grid.floor_at(p, float(c["climb"])))
	return m

static func _fits(grid: MapGrid, r: Ride, to: Vector3) -> bool:
	var c: Dictionary = cfg()
	if grid.blocked(to, float(c["radius"]), float(c["height"]), 0.5):
		return false
	var a: float = roof_at(grid, to)
	# started above the limit: no lower ceiling, but you may move on
	return a >= floor_under(grid, to) - 0.03 and (a >= r.pos.y - 0.03 or a >= roof_at(grid, r.pos))

## side: -1..1 strafe, slow: brake held. Moves r and leaves it somewhere a player fits, always. Returns metres moved on the flat.
static func step(grid: MapGrid, r: Ride, dt: float, yaw: float, pitch: float, side: float = 0.0, slow: bool = false) -> float:
	var c: Dictionary = cfg()
	var turn_max: float = float(c["turn"])
	var gap: float = float(c["gap"])
	var want: float = clampf(wrapf(yaw - side * 0.6 - r.yaw, -PI, PI) * 6.0, -turn_max, turn_max)
	r.turn += (want - r.turn) * minf(1.0, dt * 9.0)
	r.yaw += r.turn * dt
	var s: float = 0.0 if absf(pitch) < 0.1 else clampf((pitch - signf(pitch) * 0.1) * 1.2, -0.8, 0.75)
	r.slope += (s - r.slope) * minf(1.0, dt * 5.5)
	r.v += (float(c["speed"]) * (float(c["slow"]) if slow else 1.0) - r.v) * minf(1.0, dt * 4.0)
	var n: int = maxi(1, ceili(r.v * dt / 0.14))
	var h: float = r.v * dt / n
	var cs: float = cos(r.slope)
	var dx: float = -sin(r.yaw)
	var dz: float = -cos(r.yaw)
	var up: float = sin(r.slope) * h
	var moved: float = 0.0
	for i: int in n:
		var mx: float = dx * cs * h
		var mz: float = dz * cs * h
		var ox: float = r.pos.x
		var oz: float = r.pos.z
		var both: Vector3 = r.pos + Vector3(mx, 0.0, mz)
		var only_x: Vector3 = r.pos + Vector3(mx, 0.0, 0.0)
		var only_z: Vector3 = r.pos + Vector3(0.0, 0.0, mz)
		if _fits(grid, r, both):
			r.pos = both
		elif (_fits(grid, r, only_x) if absf(mx) > absf(mz) else not _fits(grid, r, only_z) and _fits(grid, r, only_x)):
			r.pos = only_x
		elif _fits(grid, r, only_z):
			r.pos = only_z
		moved += Vector2(r.pos.x - ox, r.pos.z - oz).length()
		# Look ahead: duck in time for low ceilings, ride up over anything up to chest height.
		var hi: float = roof_at(grid, r.pos)
		var lo: float = floor_under(grid, r.pos) + gap
		var d: float = 0.4
		while d <= 2.8001:
			var p := Vector3(r.pos.x + dx * d, r.pos.y, r.pos.z + dz * d)
			if _solid(grid, p):
				break
			var a: float = roof_at(grid, p)
			var b: float = floor_under(grid, p) + gap
			if b - r.pos.y > float(c["climb"]) or b > a:
				break
			hi = minf(hi, a + (d - 0.4) * 0.9)
			lo = maxf(lo, b - (d - 0.4) * 1.1)
			d += 0.4
		var y: float = minf(maxf(r.pos.y + up, lo), maxf(hi, floor_under(grid, r.pos)))
		r.pos.y += clampf(y - r.pos.y, -h * 1.5 - 0.004, h * 1.5 + 0.004)
		var f: float = floor_under(grid, r.pos) + 0.02
		if r.pos.y < f:
			r.pos.y = f
	var flat: float = r.v * cs * dt
	if flat > 0.0 and moved < flat * 0.35:
		r.v = maxf(2.5, r.v * (1.0 - dt * 4.0)) # nose against a wall
	return moved
