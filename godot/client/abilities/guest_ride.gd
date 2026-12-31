class_name GuestRide
extends RefCounted
## Somebody else's Ice Slide carries me: I stand on their ribbon and go where it goes, until I jump or it ends, also when they have long hopped off. The host says when it starts
## (`ice guest`); where the ribbon lies is what ride.gd has drawn of it.

var ab: SpellCasting
var ctx
var by: int = 0
var _at: int = -1                # the piece I am on my way to
var _v: float = 0.0
var _yaw: float = 0.0

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	ab.moves.guest = _drive
	ctx.on("ice", _on_ice)

func reset() -> void:
	by = 0
	if ab.moves.mode == SpellMoves.GUEST:
		ab.moves.mode = SpellMoves.NONE

func _on_ice(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", 0))
	if pid != ctx.my_id:
		return
	match str(e.get("a", "")):
		"guest":
			if ab.moves.mode == SpellMoves.NONE:
				by = int(e.get("by", 0))
				_at = -1
				_v = maxf(4.0, ctx.player.mover.flat_speed())
				ab.moves.start(SpellMoves.GUEST)
			else:
				ctx.send({"t": "ice", "off": true})
		"off":
			_off(0.0, false)

func _off(up: float, tell: bool) -> void:
	if by == 0:
		return
	by = 0
	if ab.moves.mode == SpellMoves.GUEST:
		ab.moves.mode = SpellMoves.NONE
	var m: Mover = ctx.player.mover
	m.vel = Vector3(-sin(_yaw) * _v, up, -cos(_yaw) * _v)
	m.on_ground = false
	m.fall_top = m.pos.y
	if tell:
		ctx.send({"t": "ice", "off": true})
	if up > 0.0:
		m.jumped.emit(false)

func tick(_dt: float) -> void:
	if by != 0 and ab.moves.mode != SpellMoves.GUEST: # a spell of my own took over
		by = 0
		ctx.send({"t": "ice", "off": true})

## Called by the mover for every piece of a frame.
func _drive(dt: float, _side: float, _fwd: float, can: bool) -> bool:
	var ride: SpellRide = ab.schools["ice"].get("ride")
	var m: Mover = ctx.player.mover
	if by == 0 or ride == null or m.down:
		_off(0.0, true)
		return false
	if can and m._jump_buf > 0.0:
		m._jump_buf = 0.0
		_off(float(Data.t("movement")["body"]["jump"]), true)
		return false
	if _at < 0 or ride.gone(_at, by):
		_at = ride.nearest(by, m.pos)
		if _at < 0:
			_off(0.0, true)
			return false
	var left: float = float(IceRules.cfg()["speed"]) * dt
	var speed: float = float(IceRules.cfg()["speed"])
	_v += (speed - _v) * minf(1.0, dt * 4.0)
	left = _v * dt
	for i: int in 4:
		var to: Vector3 = ride.spot(_at) + Vector3.UP * 0.05
		var way: Vector3 = to - m.pos
		var l: float = way.length()
		if l > 4.0:
			_off(0.0, true)
			return false
		if l > left:
			_yaw = atan2(-way.x, -way.z) if Vector2(way.x, way.z).length() > 0.02 else _yaw
			_step(m, way / l * left)
			break
		_step(m, way)
		left -= l
		var next: int = ride.after(_at, by)
		if next < 0 and not ride.riders.has(by): # the end of it
			_off(2.0, true)
			return false
		if next < 0: # right behind the rider: wait for more ice
			_v = minf(_v, 6.0)
			break
		_at = next
	m.vel = Vector3(-sin(_yaw) * _v, 0.0, -cos(_yaw) * _v)
	m.on_ground = false
	m.fall_top = m.pos.y
	m.sprint = false
	return true

## Never into something solid: the rider went through there, but a wall of ice may have come up since.
func _step(m: Mover, by_: Vector3) -> void:
	var to: Vector3 = m.pos + by_
	if ctx.grid.blocked(to, 0.35, 1.7, 0.5):
		m.move_flat(by_.x, by_.z)
	else:
		m.pos = to
