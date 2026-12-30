class_name WardRules
extends RefCounted
## Ward: the maths that the host (moves zombies) and the owner's client (moves its player) must agree on. Numbers: data/abilities.json, "ward".
## Local coordinates of the wall: `x` to the right of its owner, `f` straight ahead. It is a shallow arc, the ends bend back towards the owner.

static func cfg() -> Dictionary:
	return Data.row("abilities", "ward")

## How much one of them presses.
static func weight(ty: String, heavy: bool = false, big: bool = false) -> float:
	var w: Dictionary = cfg()["weights"]
	return float(w.get(ty, w["big"] if big else w["heavy"] if heavy else w["default"]))

## How fast the owner may walk towards the wall under this load, m/s. Below 0 = pushed back that fast.
static func speed(load: float, walk: float) -> float:
	var c: Dictionary = cfg()
	var hold: float = float(c["hold"])
	if load <= hold:
		return walk * float(c["walk"]) * (1.0 - load / hold)
	return -float(c["back"]) * minf(1.0, (load - hold) / (float(c["most"]) - hold))

static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## [x, f] of a point.
static func local(feet: Vector3, yaw: float, p: Vector3) -> Vector2:
	var dir: Vector3 = forward(yaw)
	var to := Vector3(p.x - feet.x, 0.0, p.z - feet.z)
	return Vector2(to.dot(Vector3(-dir.z, 0.0, dir.x)), to.dot(dir))

## How far ahead of the owner the wall stands at this x.
static func depth(x: float, width: float, front: float) -> float:
	var u: float = clampf(absf(x) / (width * 0.5), 0.0, 1.0)
	return front - float(cfg()["bend"]) * u * u

## Does the way from one point to another go through the wall from the front? feet, yaw = of the owner.
static func stops(feet: Vector3, yaw: float, width: float, height: float, front: float, from: Vector3, to: Vector3) -> bool:
	if absf(to.y - feet.y) > height or from.y - feet.y > height + 3.0 or from.y - feet.y < -2.0:
		return false
	var a: Vector2 = local(feet, yaw, from)
	var b: Vector2 = local(feet, yaw, to)
	if a.y <= depth(a.x, width, front) - 0.05 or b.y >= depth(b.x, width, front):
		return false
	var lo: float = 0.0
	var hi: float = 1.0
	for i: int in 8: # where the way meets the arc
		var mid: float = (lo + hi) * 0.5
		var q: Vector2 = a.lerp(b, mid)
		if q.y > depth(q.x, width, front):
			lo = mid
		else:
			hi = mid
	return absf(a.lerp(b, hi).x) <= width * 0.5

## The wall turns with its owner, a little slower than the head.
static func turn(yaw: float, want: float, dt: float) -> float:
	return wrapf(yaw + angle_difference(yaw, want) * minf(1.0, dt * float(cfg()["turn"])), -PI, PI)
