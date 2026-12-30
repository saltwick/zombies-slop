class_name SlidePose
extends RefCounted
## How bodies lie in a water slide: riders sit along the tube, zombies crawl up it on all fours or tumble down. No state: everything follows from where they are.

const TURN := 0.9                        # how far a rider's body turns to where they look

## Turns a rider's body along the tube. Up = to the middle of it, front = down the slide.
static func rider(q: SlidePath, p: Vector3, yaw: float) -> Basis:
	var s: float = q.nearest(p).x
	var up: Vector3 = q.up(s, q.angle(s, p))
	var d: Vector3 = q.dir(s)
	return Basis(up, clampf(angle_difference(q.yaw(s), yaw), -TURN, TURN)) * Basis(up.cross(d), up, d)

## Writes the pose of a zombie over the upright one the batch has just stored. `down`: it slides, else it crawls.
static func zombie(q: SlidePath, batch: RefCounted, p: Vector3, size: float, scale: float, seed_: int, down: bool) -> void:
	var i: int = (batch.count - 1) * 20
	if i < 0 or i + 11 >= batch.data.size():
		return
	var s: float = q.nearest(p).x
	var up: Vector3 = q.up(s, q.angle(s, p))
	var d: Vector3 = q.dir(s)
	var long: Vector3 = -d                   # where the head is
	var front: Vector3 = -up                 # where the face looks
	var high: float = 0.34 * scale
	if down:
		scale *= 0.88                        # curled up: or fists and feet stick out through the wall
		size *= 0.88
		high = 0.5 * scale
		var way: float = s * 0.55 + seed_ * 1.7
		match seed_ % 3:
			0: # head over heels
				long = up * cos(way) + d * sin(way)
				front = d * cos(way) - up * sin(way)
				high = q.r * 0.97            # round the middle: arms and feet clear the wall
			1: # on the back, turning slowly
				long = (-d).rotated(up, sin(way * 0.5) * 0.55)
				front = up
			_: # on the belly, head first
				long = d.rotated(up, sin(way * 0.6) * 0.35)
	var mid: Vector3 = p + up * high
	var at: Vector3 = mid - long * size * 0.5
	var side: Vector3 = long.cross(front) * scale
	long *= scale
	front *= scale
	for row: int in 3:
		batch.data[i + row * 4] = side[row]
		batch.data[i + row * 4 + 1] = long[row]
		batch.data[i + row * 4 + 2] = front[row]
		batch.data[i + row * 4 + 3] = at[row]
