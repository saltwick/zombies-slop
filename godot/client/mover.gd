class_name Mover
extends RefCounted
## The body: walking, hopping, sliding, falling. No nodes, no input, no camera, so tests can run it at any frame rate.
## Port of the movement part of client/player.js. Runs in small substeps, so 60 and 240 fps end up in the same place.

signal jumped(from_slide: bool)
signal air_jumped
signal slid
signal landed(speed: float)
signal stepped(running: bool)
signal fell_out

const MAX_STEP := 1.0 / 240.0

# wishes, set by Player every frame
var fwd: float = 0.0
var side: float = 0.0
var yaw: float = 0.0
var want_sprint: bool = false
var hold_jump: bool = false
var hold_slide: bool = false
var can: bool = true                  # false: menu open, not playing
var down: bool = false
var aiming: bool = false
var guard: bool = false               # shield up: slower, no sprint, no slide
var gear: float = 1.0                 # speed factor from what is in the hands
var boost: float = 1.0                # speed factor from my spells (client/abilities/moves.gd)
var drive: Callable                   # func(dt, side, fwd, can) -> bool. True = it moved the body itself (ice ride, hamster ball)
var extra_floor: Callable             # func(pos) -> float. Somebody's ice path counts as floor
var bounce: Callable                  # func(landing speed) -> float upward speed (pickle slippers)

var tube: SlideRide                   # water slides: in there it alone moves me (client/slide_ride.gd)
var extra: MapMotion                  # springboards and currents of the map (client/fun/map_motion.gd)

# state
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var safe := Vector3.ZERO              # last ground we stood on
var on_ground: bool = true
var sprint: bool = false
var sliding: bool = false
var step_off: float = 0.0             # height the camera still has to catch up after a step
var fall_top: float = 0.0             # highest point since leaving the ground, for slams
var air_jumps_left: int = 0
var hops: int = 0
var surface: Dictionary = {}          # row of the patch we stand on

var grid: MapGrid
var ground: GroundPatches
var stats: Stats

var _b: Dictionary
var _a: Dictionary
var _h: Dictionary
var _s: Dictionary
var _j: Dictionary
var _m: Dictionary
var _radius: float
var _height: float
var _su: float
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _land_t: float = 9.0
var _slide_t: float = -1.0
var _slide_cd: float = 0.0
var _slide_y: float = 0.0
var _slide_arm: bool = false
var _slide_was: bool = false
var _mantle_y: float = -INF           # climbing up to this height
var _ground_y: float = 0.0
var _step_dist: float = 0.0
var _fling_to: Variant = null

func _init() -> void:
	var t: Dictionary = Data.t("movement")
	_b = t["body"]
	_a = t["accel"]
	_h = t["hop"]
	_s = t["slide"]
	_j = t["jump"]
	_m = t["mantle"]
	_radius = _b["radius"]
	_height = _b["height"]
	_su = _b["step_up"]

## Call on the key press, not while held.
func press_jump() -> void:
	_jump_buf = _j["buffer"]

func step(dt: float) -> void:
	var n: int = maxi(1, ceili(dt / MAX_STEP - 0.001))
	for i: int in n:
		_sub(dt / n)

func flat_speed() -> float:
	return Vector2(vel.x, vel.z).length()

func end_slide() -> void:
	_slide_t = -1.0
	sliding = false

func place(p: Vector3, keep_speed: float = 0.0) -> void:
	if tube and tube.riding():
		tube.drop()
	pos = p
	safe = p
	vel = Vector3(vel.x * keep_speed, 0.0, vel.z * keep_speed)
	step_off = 0.0
	_ground_y = p.y
	fall_top = p.y
	_mantle_y = -INF
	_fling_to = null
	end_slide()

## Speeds from an explosion or a grab. up/flat limits are the caller's.
func launch(v: Vector3, to: Variant = null) -> void:
	if tube and tube.riding():
		tube.nudge(v)
		return
	vel = v
	fall_top = pos.y if on_ground else fall_top
	on_ground = false
	_coyote = 0.0
	_jump_buf = 0.0
	_fling_to = to

func _stat(name: String, base: float) -> float:
	return stats.value(name, base) if stats else base

func wish_speed() -> float:
	if down:
		return _b["crawl"]
	var v: float = _stat("move_speed", _b["sprint"] if sprint else _b["walk"]) * gear * boost
	if aiming or guard:
		v *= float(_b["aim"])
	if fwd < 0.0:
		v *= float(_b["back"])
	return maxf(0.05, v * float(surface.get("speed", 1.0)) if on_ground else v)

func _sub(dt: float) -> void:
	if tube and tube.step(self, dt):
		return
	_jump_buf -= dt
	_coyote -= dt
	_slide_cd -= dt
	surface = ground.at(pos) if ground and on_ground else {}
	var f: float = fwd if can else 0.0
	var s: float = side if can else 0.0
	sprint = f > 0.0 and want_sprint and not aiming and not guard and not down
	var speed: float = wish_speed()
	var len: float = maxf(1.0, Vector2(f, s).length())
	var sn: float = sin(yaw)
	var cs: float = cos(yaw)
	var wish := Vector2(-sn * f + cs * s, -cs * f - sn * s) / len * speed
	var moving: bool = f != 0.0 or s != 0.0
	_land_t = _land_t + dt if on_ground else 0.0
	_slide_start(speed)
	if extra:
		extra.step(self, dt)
	_jump(speed, moving)
	_accelerate(dt, wish, speed, moving)
	if grid.blocked(pos, _radius * 0.9, _height, _su):
		_unstick()
	if not (drive.is_valid() and drive.call(dt, s, f, can)):
		if moving and not on_ground and not down:
			_mantle(wish / speed)
		move_flat(vel.x * dt, vel.z * dt)
		_vertical(dt)
	if on_ground:
		safe = pos
		_steps(dt)

func _slide_start(_speed: float) -> void:
	if hold_slide and not _slide_was:
		_slide_arm = true
	_slide_was = hold_slide
	if not on_ground:
		_slide_arm = hold_slide # hold it in the air and you land sliding
	var h: float = flat_speed()
	var ok: bool = hold_slide and can and not down and on_ground and not guard
	if _slide_t >= 0.0 and (not ok or h < float(_s["end"]) or _slide_t > _stat("slide_time", _s["time"])):
		end_slide()
	elif _slide_t < 0.0 and ok and _slide_arm and h > float(_s["min"]):
		_slide_arm = false
		_slide_t = 0.0
		_slide_y = pos.y
		sliding = true
		if _slide_cd <= 0.0:
			_scale_flat(maxf(h, minf(_s["max"], h + float(_s["push"]))) / h)
		_slide_cd = _s["cd"]
		slid.emit()

func _jump(speed: float, moving: bool) -> void:
	var fresh: bool = _jump_buf > 0.0
	if can and hold_jump and on_ground and _jump_buf < 0.0:
		_jump_buf = 0.001 # held jump keeps hopping
	if not can or down or _jump_buf <= 0.0:
		return
	if extra and on_ground:
		extra.fresh = fresh
		if extra.jump(self):
			_jump_buf = 0.0
			return
	if on_ground or _coyote > 0.0: # before ground friction, so a hop keeps its speed
		var h: float = flat_speed()
		var top: float = minf(_h["top"], speed * float(_h["max"]))
		hops = hops + 1 if on_ground and _land_t < float(_h["window"]) and moving and h > 4.0 else 0
		if hops > 0 and h < top:
			_scale_flat(minf(top, h + float(_h["add"])) / h)
		var from_slide: bool = _slide_t > 0.08
		if from_slide:
			h = flat_speed()
			_scale_flat(maxf(h, minf(_s["max"], h + float(_s["hop"]))) / h)
		if _slide_t >= 0.0:
			end_slide()
		vel.y = _stat("jump_speed", _b["jump"]) * (float(_s["up"]) if from_slide else 1.0)
		_leave_ground()
		air_jumps_left = int(_stat("extra_jumps", 0.0))
		jumped.emit(from_slide)
	elif air_jumps_left > 0 and _jump_buf > float(_j["buffer"]) - 0.02: # only a fresh press, never the held key
		air_jumps_left -= 1
		vel.y = _stat("jump_speed", _b["jump"])
		fall_top = pos.y
		_jump_buf = 0.0
		air_jumped.emit()

func jump_speed() -> float:
	return _stat("jump_speed", _b["jump"])

## Thrown up by the map. Counts as a jump in every other way.
func spring(up: float) -> void:
	end_slide()
	vel.y = up
	hops = 0
	_leave_ground()
	air_jumps_left = int(_stat("extra_jumps", 0.0))
	jumped.emit(false)

func _leave_ground() -> void:
	on_ground = false
	_coyote = 0.0
	_jump_buf = 0.0
	fall_top = pos.y

func _scale_flat(k: float) -> void:
	vel.x *= k
	vel.z *= k

func _accelerate(dt: float, wish: Vector2, speed: float, moving: bool) -> void:
	var v := Vector2(vel.x, vel.z)
	var h: float = v.length()
	var grip: float = float(surface.get("grip", 1.0))
	if _slide_t >= 0.0: # on your backside: steering only bends it, downhill keeps it going
		_slide_t += dt
		sprint = false
		var drop: float = clampf(_slide_y - pos.y, -0.5, 0.5)
		_slide_y = pos.y
		if drop > 0.0:
			_slide_t = maxf(0.0, _slide_t - drop * 0.6)
		var long: float = _stat("slide_time", _s["time"]) / float(_s["time"]) # a longer slide brakes that much softer
		var want: float = clampf(h - float(_s["drag"]) / long * grip * dt * (0.5 + _slide_t / long) + drop * 3.0, 0.0, _s["max"])
		var bent: Vector2 = v + (wish / speed * float(_s["steer"]) * dt if moving else Vector2.ZERO)
		v = bent.normalized() * want
	elif not on_ground and not down and h > speed + 0.05 and (not moving or v.dot(wish) > -0.2 * h * speed): # faster than your legs: only turn it
		if moving:
			v = (v + wish / speed * float(_a["air_turn"]) * dt).normalized() * h
	else:
		var acc: float = (_a["ground"] if moving else _a["stop"]) if on_ground else (_a["air"] if moving else _a["air_idle"])
		if on_ground:
			acc *= grip
		var d: Vector2 = wish - v
		v += d * minf(1.0, acc * dt / maxf(d.length(), 0.0001))
	vel.x = v.x
	vel.z = v.y

## Walk by dx, dz with sliding along walls and slipping round corners.
func move_flat(dx: float, dz: float) -> void:
	var n: int = maxi(1, ceili(Vector2(dx, dz).length() / 0.15))
	dx /= n
	dz /= n
	var hit_x: bool = false
	var hit_z: bool = false
	for i: int in n:
		if dx != 0.0:
			if not _hit(dx, 0.0):
				pos.x += dx
			else:
				var a: float = absf(dx)
				if not _hit(dx, a) and not _hit(0.0, a):
					pos.z += a * 0.7
				elif not _hit(dx, -a) and not _hit(0.0, -a):
					pos.z -= a * 0.7
				else:
					hit_x = true
		if dz != 0.0:
			if not _hit(0.0, dz):
				pos.z += dz
			else:
				var a: float = absf(dz)
				if not _hit(a, dz) and not _hit(a, 0.0):
					pos.x += a * 0.7
				elif not _hit(-a, dz) and not _hit(-a, 0.0):
					pos.x -= a * 0.7
				else:
					hit_z = true
		if on_ground:
			_vertical(0.0) # follow ramps inside the substep
	if hit_x:
		vel.x *= 0.2
	if hit_z:
		vel.z *= 0.2

func _hit(dx: float, dz: float) -> bool:
	return grid.blocked(Vector3(pos.x + dx, pos.y, pos.z + dz), _radius, _height, _su)

func _floor() -> float:
	var g: float = grid.ground_at(pos, _radius, _su)
	return maxf(g, extra_floor.call(pos)) if extra_floor.is_valid() else g

func _vertical(dt: float) -> void:
	var g: float = _floor()
	if on_ground and vel.y <= 0.0:
		if is_finite(g) and g >= pos.y - 0.45:
			step_off += pos.y - g
			pos.y = g
			vel.y = 0.0
			_ground_y = g
			return
		on_ground = false
		_coyote = _j["coyote"]
		fall_top = pos.y
		air_jumps_left = int(_stat("extra_jumps", 0.0))
	if dt == 0.0:
		return
	var v0: float = vel.y
	vel.y = maxf(vel.y - _stat("gravity", _b["gravity"]) * dt, -float(_b["max_fall"]))
	if vel.y < 0.0 and hold_jump and stats and stats.has("glide"):
		vel.y = maxf(vel.y, -float(Data.t("movement")["glide"]["fall"]))
	if pos.y < _mantle_y:
		vel.y = maxf(vel.y, _m["rise"])
	else:
		_mantle_y = -INF
	var ny: float = pos.y + (v0 + vel.y) * 0.5 * dt # exact for constant gravity, whatever the frame rate
	_brake_at_target(ny, g)
	if vel.y > 0.0:
		if not grid.is_sky(pos) and ny + _height > grid.ceil_at(pos) - 0.05:
			vel.y = 0.0
			return
		pos.y = maxf(ny, g)
		fall_top = maxf(fall_top, pos.y)
		return
	if ny <= g:
		_land(g)
	else:
		pos.y = ny
	if pos.y < -30.0:
		fell_out.emit()
		place(safe)

func _land(g: float) -> void:
	var hard: float = -vel.y
	pos.y = g
	vel.y = 0.0
	on_ground = true
	_ground_y = g
	landed.emit(hard)
	fall_top = g # a bounce starts a new fall
	var up: float = bounce.call(hard) if bounce.is_valid() else 0.0
	if up > 0.0:
		vel.y = up
		on_ground = false

## A rocket aims at a ledge: brake there, or the leftover speed carries you off the far side. Holding jump keeps the speed.
func _brake_at_target(ny: float, g: float) -> void:
	if _fling_to == null:
		return
	var to: Vector3 = _fling_to
	if (vel.y <= 0.0 and ny <= g) or (to.x - pos.x) * vel.x + (to.z - pos.z) * vel.z <= 0.0:
		if not hold_jump:
			vel.x = 0.0
			vel.z = 0.0
		_fling_to = null

## Running or jumping at a rail or ledge you nearly clear: a small pull up, never higher than a jump from the ground would take you.
func _mantle(dir: Vector2) -> void:
	if _mantle_y > -INF or vel.y > 3.0:
		return
	var reach: float = _m["reach"]
	var there := Vector3(pos.x + dir.x * reach, pos.y, pos.z + dir.y * reach)
	if not grid.blocked(there, _radius, _height, _su):
		return
	var limit: float = _ground_y + float(_m["top"]) - _su # feet this high step over the top
	var y: float = pos.y
	while y < limit:
		y = minf(y + 0.1, limit)
		there.y = y
		if not grid.blocked(there, _radius, _height, _su) and not grid.blocked(Vector3(pos.x, y, pos.z), _radius, _height, _su):
			_mantle_y = y + 0.05
			return

func _unstick() -> void:
	var p: Vector3 = grid.free_spot(pos, _radius)
	if grid.blocked(p, _radius * 0.9, _height, _su):
		p = safe
	place(p, 0.25)

func _steps(dt: float) -> void:
	if sliding:
		return
	_step_dist += flat_speed() * dt
	if _step_dist > (2.6 if sprint else 2.1):
		_step_dist = 0.0
		stepped.emit(sprint)
