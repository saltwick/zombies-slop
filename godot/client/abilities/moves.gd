class_name SpellMoves
extends RefCounted
## What spells do to my own body: running with a plate, rolling in a ball, coming down like a hammer, being slow or very fast.
## Hangs on the hooks of client/mover.gd. The ice ride brings its own drive, see ride.gd.

signal landed_slam

const WARD_WALK := 6.0           # the walking speed sim/abilities_ward.gd reckons with

enum { NONE, PLATE, BALL, SLAM, RIDE, WARD, GUEST }

var ab: SpellCasting
var ctx
var mode: int = NONE
var show: SpellShow = null
var ride: Callable               # func(dt, side, fwd, can) -> bool, while mode is RIDE
var guest: Callable              # the same while mode is GUEST: somebody else's ribbon, guest_ride.gd
var ward_v: float = 5.0          # how fast the host lets me walk with my ward, below 0 = I am pushed back
var ward_yaw: float = 0.0        # where it looks: a little behind my eyes
var ice_floor: Callable          # func(pos) -> float: somebody's ice path
var slow: float = 1.0            # charge and stance
var fast: float = 1.0            # Lightning Sprint
var air_left: float = 0.0        # metres I may still run across nothing
var ball_v := Vector2.ZERO
var bumped: float = 0.0          # how hard the ball just hit a wall, the shield school listens
var gone: float = 0.0            # metres the plate has run
var _air_y: float = -INF
var _yaw: float = 0.0
var _last := Vector3.ZERO

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	ctx.player.mover.drive = _drive
	ctx.player.mover.extra_floor = _floor
	ctx.player.mover.landed.connect(_landed)

func let_go() -> void:
	if ctx and ctx.player and ctx.player.mover:
		ctx.player.mover.drive = Callable()
		ctx.player.mover.extra_floor = Callable()

func start(what: int, s: SpellShow = null) -> void:
	mode = what
	show = s
	gone = 0.0
	_yaw = ctx.player.yaw
	ward_yaw = _yaw
	ward_v = WardRules.speed(0.0, WARD_WALK)
	ball_v = Vector2(ctx.player.vel.x, ctx.player.vel.z)

func stop() -> void:
	mode = NONE
	show = null
	slow = 1.0
	fast = 1.0
	air_left = 0.0

## I moved myself with a Blip: what depends on running a line is over.
func blipped() -> void:
	if mode == RIDE and ride.is_valid():
		ride.call(0.0, 0.0, -99.0, false)
	_air_y = -INF

func tick(_dt: float) -> void:
	ctx.player.mover.boost = slow * fast

func _landed(_speed: float) -> void:
	if mode == SLAM:
		mode = NONE
		landed_slam.emit()

## Ice somebody left in the air, or nothing at all under feet that are too late to care.
func _floor(p: Vector3) -> float:
	var y: float = ice_floor.call(p) if ice_floor.is_valid() else -INF
	if air_left > 0.0:
		var m: Mover = ctx.player.mover
		if m.on_ground:
			var g: float = ctx.grid.ground_at(p, 0.4, 0.6)
			if g > p.y - 0.5:
				_air_y = g
				_last = p
			elif _air_y > -INF and m.flat_speed() > 4.0:
				air_left -= Vector2(p.x - _last.x, p.z - _last.z).length()
				_last = p
				y = maxf(y, _air_y)
	return y

func _drive(dt: float, side: float, fwd: float, can: bool) -> bool:
	match mode:
		SLAM:
			var m: Mover = ctx.player.mover
			m.vel = Vector3(m.vel.x * 0.97, minf(m.vel.y, -show.n("slam_speed", 24.0)), m.vel.z * 0.97)
		PLATE:
			return _plate(dt)
		BALL:
			return _ball(dt, side, fwd, can)
		RIDE:
			return ride.is_valid() and bool(ride.call(dt, side, fwd, can))
		GUEST:
			return guest.is_valid() and bool(guest.call(dt, side, fwd, can))
		WARD:
			return _ward(dt, side, fwd, can)
	return false

## Behind the wall of light: slower the more press against it, and backwards when there are too many. Never through something solid, never over an edge.
func _ward(dt: float, side: float, fwd: float, can: bool) -> bool:
	var m: Mover = ctx.player.mover
	m.end_slide()
	m.sprint = false
	ward_yaw = WardRules.turn(ward_yaw, m.yaw, dt)
	var walk: float = float(Data.t("movement")["body"]["walk"])
	if m.stats:
		walk = m.stats.value("move_speed", walk)
	walk *= float(WardRules.cfg()["walk"])
	var sn: float = sin(m.yaw)
	var cs: float = cos(m.yaw)
	var want := Vector2(-sn * fwd + cs * side, -cs * fwd - sn * side).limit_length(1.0) * walk if can else Vector2.ZERO
	var f3: Vector3 = WardRules.forward(ward_yaw)
	var ahead := Vector2(f3.x, f3.z)
	var along: float = want.dot(ahead)
	var most: float = ward_v * walk / (WARD_WALK * float(WardRules.cfg()["walk"])) if ward_v > 0.0 else ward_v
	want += ahead * (minf(along, most) - along)
	ball_v = ball_v.lerp(want, 1.0 - exp(-dt * 14.0)) # not from m.vel: the mover has just sped that up for walking
	var v: Vector2 = ball_v
	m.vel.x = v.x
	m.vel.z = v.y
	var was: Vector3 = m.pos
	m.move_flat(v.x * dt, v.y * dt)
	if m.on_ground and along > most: # pushed, not walking: feet stay on the floor
		var g: float = ctx.grid.ground_at(m.pos, 0.1, 0.6)
		if g < was.y - 0.7:
			m.pos = was
			m.vel.x = 0.0
			m.vel.z = 0.0
			ball_v = Vector2.ZERO
	m._vertical(dt)
	return true

func _plate(dt: float) -> bool:
	var p = ctx.player
	var m: Mover = p.mover
	var most: float = deg_to_rad(show.n("steer", 40.0)) * dt
	_yaw += clampf(wrapf(p.yaw - _yaw, -PI, PI), -most, most)
	p.yaw = _yaw
	m.yaw = _yaw
	var v: float = show.n("speed", 12.0)
	var was: Vector3 = m.pos
	m.vel = Vector3(-sin(_yaw) * v, m.vel.y, -cos(_yaw) * v)
	m.move_flat(m.vel.x * dt, m.vel.z * dt)
	m._vertical(dt)
	gone += Vector2(m.pos.x - was.x, m.pos.z - was.z).length()
	return true

## A heavy ball: slow to start, slow to turn, and walls throw it back.
func _ball(dt: float, side: float, fwd: float, can: bool) -> bool:
	var m: Mover = ctx.player.mover
	var top: float = float(ctx.me.get("ball", 12.0))
	var sn: float = sin(m.yaw)
	var cs: float = cos(m.yaw)
	var want := Vector2(-sn * fwd + cs * side, -cs * fwd - sn * side).limit_length(1.0) * top if can else Vector2.ZERO
	var rate: float = 2.4 if want != Vector2.ZERO else 0.7
	ball_v += (want - ball_v) * (1.0 - exp(-dt * rate))
	var was: Vector3 = m.pos
	m.vel.x = ball_v.x
	m.vel.z = ball_v.y
	m.move_flat(ball_v.x * dt, ball_v.y * dt)
	var k: float = float((Data.row("spells", "bubble").get("ball", {}) as Dictionary).get("bounce", 0.6))
	for axis: int in 2:
		var asked: float = ball_v[axis] * dt
		var got: float = m.pos.x - was.x if axis == 0 else m.pos.z - was.z
		if absf(asked) > 0.004 and absf(got) < absf(asked) * 0.2:
			bumped = maxf(bumped, absf(ball_v[axis]))
			ball_v[axis] *= -k
	m.vel.x = ball_v.x
	m.vel.z = ball_v.y
	m._vertical(dt)
	return true
