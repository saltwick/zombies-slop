class_name SlideRide
extends RefCounted
## My own body in a water slide (world/slide_path.gd). Mover asks step() first in every substep: true = I am in the tube and it moved me.
## Two numbers say everything: how far along (s) and how high up the wall (ang), so no push, Blip or slow frame can put anybody through it.
## No nodes, so tests can run it. Numbers: data/slides.json "ride".

signal entered(q: SlidePath, from_top: bool)
signal left(q: SlidePath, speed: float)

const GRAVITY := 18.0

var q: SlidePath = null               # the slide I am in
var s: float = 0.0
var v: float = 0.0                    # m/s along it, + = down
var ang: float = 0.0
var turn: float = 0.0                 # how far the tube has turned under me since the last take_turn()
var time: float = 0.0                 # seconds in this ride
var weight: float = 0.0               # 0..1: how much of the camera belongs to the ride

var _w: float = 0.0
var _below: bool = false              # crept in at the lower end
var _wait: float = 0.0
var _r: Dictionary
var _wax: Dictionary
var _shift := Vector3.ZERO

func _init() -> void:
	_r = Data.row("slides", "ride")
	_wax = Data.row("slides", "waxed")

func riding() -> bool:
	return q != null

func step(m: Mover, dt: float) -> bool:
	_wait -= dt
	if q == null:
		if m.grid.slides.is_empty():
			return false
		_slip(m, dt)
		if not _enter(m):
			return false
		if q == null: # brought out of a jam
			return true
	elif q.is_jammed(m.grid):
		m.place(q.outside(m.grid, s))
		return true
	time += dt
	var wax: bool = q.row.get("waxed", false)
	var d: Vector3 = q.dir(s)
	var a: float = float(_r["pull"]) * (float(_wax["pull"]) if wax else 1.0) * -d.y - float(_r["drag"]) * (float(_wax["drag"]) if wax else 1.0) * v * absf(v)
	if v < 0.0: # nobody walks up running water
		a += float(_r["up_grip"])
	v = clampf(v + a * dt, -float(_r["up_max"]), float(_wax["max"] if wax else _r["max"]))
	if v >= 0.0 and time > 0.3:
		v = maxf(v, minf(float(_r["min"]), v + 12.0 * dt))
	var most: float = deg_to_rad(float(_r["swing_max"]))
	var want: float = clampf(-atan(v * v * q.bend(s) * float(_r["swing"]) / GRAVITY), -most, most)
	if m.can and not m.down:
		want += deg_to_rad(float(_r["steer"])) * m.side
	var wall: float = deg_to_rad(float(_r["wall_max"]))
	want = clampf(want, -wall, wall)
	var k: float = float(_r["swing_rate"])
	_w += ((want - ang) * k * k - _w * 1.3 * k) * dt
	ang += _w * dt
	var was: float = q.yaw(s)
	s += v * dt
	if s >= q.length:
		_leave(m)
		return true
	s = maxf(s, 0.05)
	turn += angle_difference(was, q.yaw(s))
	_put(m)
	return true

## Wet, round plastic: nobody stands on top of a tube, out of reach of everybody. The entry is fenced by its ring, so only what hangs free counts.
func _slip(m: Mover, dt: float) -> void:
	if not m.on_ground:
		return
	for each: SlidePath in m.grid.slides:
		if not each.box.grow(0.6).has_point(m.pos):
			continue
		var n: Vector2 = each.nearest(m.pos)
		var c: Vector3 = each.at(n.x)
		if n.y < each.r or n.y > each.r + 0.75 or m.pos.y < c.y + 0.35:
			continue
		var right: Vector3 = each.dir(n.x).cross(Vector3.UP).normalized()
		var side: float = signf((m.pos - c).dot(right) + 0.001)
		var push: Vector3 = right * side * float(_r["slip"]) * dt
		m.move_flat(push.x, push.z)

func _put(m: Mover) -> void:
	m.pos = q.floor_at(s, ang)
	m.vel = q.dir(s) * v
	m.on_ground = true
	m.sliding = true
	m.sprint = false
	m.fall_top = m.pos.y
	m.step_off = 0.0
	m.safe = q.foot_at if m.grid.node_at(q.foot_at) < 0 else Vector3(q.foot_at.x, m.grid.floor_at(q.foot_at), q.foot_at.z)

func _enter(m: Mover) -> bool:
	for each: SlidePath in m.grid.slides:
		var at: float = each.inside(m.pos, 0.25)
		if at < 0.0 and not each.is_jammed(m.grid): # the lip at the lower end is a step up from the pool
			at = each.inside(m.pos + Vector3.UP * 0.45, 0.25)
			at = at if at > each.length * 0.5 else -1.0
		if at < 0.0:
			continue
		if each.is_jammed(m.grid):
			if not m.grid.blocked(m.pos, m._radius):
				continue # outside, e.g. on top of the shell
			m.place(each.outside(m.grid, at))
			return true
		if at >= each.length or _wait > 0.0:
			continue
		var top: bool = at < each.length * 0.5
		var along: float = m.vel.dot(each.dir(at))
		if top and at <= 0.0 and along < 0.5: # stands in the doorway, looking out
			continue
		begin(m, each, at, maxf(float((_wax if each.row.get("waxed", false) else _r)["start"]), along) if top else maxf(along, -float(_r["up_max"])))
		return true
	return false

func begin(m: Mover, each: SlidePath, at: float, speed: float) -> void:
	q = each
	s = at
	v = speed
	ang = clampf(each.angle(at, m.pos), -1.0, 1.0)
	_w = 0.0
	time = 0.0
	turn = 0.0
	_below = at > each.length * 0.5
	m.end_slide()
	_put(m)
	entered.emit(each, at < each.length * 0.5)

func _leave(m: Mover) -> void:
	var was: SlidePath = q
	var speed: float = maxf(v, float(_r["spit"]) if _below else 3.0)      # the water spits out whoever came the wrong way
	var d: Vector3 = q.flat_dir(q.length)
	drop()
	if _below:
		_wait = float(_r["spit_wait"])
	m.end_slide()
	m.place(was.floor_at(was.length) + d * 0.5 + Vector3.UP * 0.05)
	m.launch(d * speed * float(_r["out"]) + Vector3.UP * float(_r["out_up"]) * clampf(speed / 10.0, 0.3, 1.0))
	left.emit(was, speed)

## Out of the tube without the show: teleported, dead, a new game.
func drop() -> void:
	q = null
	_wait = 0.35

## An explosion or a fling in here only makes me faster or slower.
func nudge(push: Vector3) -> void:
	v = clampf(v + push.dot(q.dir(s)) * 0.5, -float(_r["up_max"]), float(_r["max"]) * 1.2)

## A Blip along the tube. False when the place is not in it.
func take(m: Mover, to: Vector3) -> bool:
	if q == null or q.is_jammed(m.grid):
		return false
	var at: float = q.inside(to)
	if at < 0.0:
		return false
	turn += angle_difference(q.yaw(s), q.yaw(at))
	s = at
	_put(m)
	return true

func take_turn() -> float:
	var t: float = turn
	turn = 0.0
	return t

## The camera sits on the rider's back, not above it: roll into the bend, eye towards the middle of the tube.
func feel(rig: CameraRig, dt: float, shake: float) -> void:
	weight = move_toward(weight, 1.0 if q != null else 0.0, dt * 4.0)
	if q != null:
		_shift = q.up(s, ang) * float(_r["eye"])
		rig.bank = ang * lerpf(float(_r["roll_low"]), float(_r["roll"]), clampf(shake, 0.0, 1.0))
		rig.fov_add = float(_r["fov"]) * clampf(absf(v) / float(_r["max"]), 0.0, 1.0) * shake
		rig.shake(float(_r["rumble"]) * clampf(absf(v) / float(_r["max"]), 0.0, 1.0) * dt * 60.0 * 0.6)
	elif weight > 0.0:
		rig.bank = 0.0
		rig.fov_add = 0.0
	rig.shift = (_shift - Vector3.UP * rig.eye) * weight if weight > 0.0 else Vector3.ZERO
