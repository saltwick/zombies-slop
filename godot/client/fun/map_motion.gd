class_name MapMotion
extends RefCounted
## Springboards, currents, surges and the carousel. Mover calls step() in every substep
## and jump() before an ordinary jump. Numbers: data/attractions.json.

signal loaded(board: Springboards.Board, share: float)                    # the board starts to bend
signal thrown(board: Springboards.Board, share: float, level: int)

var boards: Array[Springboards.Board] = []
var ladders: Array[Dictionary] = []
var flow: WaterFlow
var wash := Vector2.ZERO              # m/s a surge drags me along with, set by client/fun/surge_view.gd
var level: int = 0                    # jumps in rhythm so far
var fresh: bool = false               # the jump key was pressed again, not just held

var _angle: float = -1.0
var _turn_rate: float = 0.0
var _c: Dictionary
var _w: Dictionary
var _on: Springboards.Board = null
var _load: float = -1.0
var _share: float = 0.0
var _down: float = 99.0               # seconds since these feet came back down on a board
var _was_up: bool = false
var _v := Vector2.ZERO                # current as felt right now

static func of(grid: MapGrid) -> MapMotion:
	var m := MapMotion.new()
	m.boards = Springboards.read(grid)
	for link: Dictionary in grid.links:
		if link.kind == "ladder" and link.get("who", "all") != "zombies":
			m.ladders.append(link)
	m.flow = WaterFlow.read(grid)
	m._c = Data.row("attractions", "springboard")
	m._w = Data.row("attractions", "current")
	return m

func busy() -> bool:
	return _load >= 0.0

## Spread the shared clock's advance across the movement substeps.
func sync_carousel(angle: float, dt: float) -> void:
	_turn_rate = (angle - _angle) / dt if _angle >= 0.0 and angle > 0.0 and dt > 0.0 else 0.0
	_angle = angle

func step(m: Mover, dt: float) -> void:
	var deck := m.grid.carousel
	if deck and _turn_rate != 0.0 and m.on_ground and deck.holds(m.pos, m._radius):
		var turn: float = _turn_rate * dt
		var to: Vector3 = deck.turn(m.pos, turn)
		to = m.grid.push_out(to, m._radius)
		if to.is_finite():
			m.pos = to
			m.yaw += turn
			m.vel = m.vel.rotated(Vector3.UP, turn)
	if not boards.is_empty():
		_board(m, dt)
	_carry(m, dt)
	# Push against the rungs to ascend. Gravity and collision still run, so
	# letting go drops the player and the lip stays solid until the top.
	for link: Dictionary in ladders:
		var foot: Vector3 = link.from
		var top: Vector3 = link.to
		var dir := Vector2(top.x - foot.x, top.z - foot.z).normalized()
		var delta := Vector2(m.pos.x - foot.x, m.pos.z - foot.z)
		if m.can and not m.down and m.pos.y >= foot.y - 0.1 and m.pos.y < top.y + 0.06 and absf(delta.cross(dir)) < 0.68 and absf(delta.dot(dir)) < 0.85:
			var ahead := Vector2(-sin(m.yaw), -cos(m.yaw))
			if (ahead * m.fwd + Vector2(-ahead.y, ahead.x) * m.side).dot(dir) > 0.3:
				m.vel.y = (top.y - foot.y) / float(link.secs)
				m.vel.x = dir.x * 2.6
				m.vel.z = dir.y * 2.6
				m.on_ground = false

func _board(m: Mover, dt: float) -> void:
	_down += dt
	if m.on_ground and _was_up:
		_down = 0.0
	_was_up = not m.on_ground
	if _load < 0.0:
		return
	_load += dt
	if m.down or not m.can:
		_load = -1.0
	elif _load >= float(_c["load"]) or not m.on_ground: # over the edge while it still bends: it throws anyway
		_throw(m)

## True: the board takes over, no ordinary jump.
func jump(m: Mover) -> bool:
	if _load >= 0.0:
		return true
	if _angle > 0.0 and m.grid.carousel and m.grid.carousel.holds(m.pos, m._radius):
		m.vel += m.grid.carousel.tangent(m.pos)
	for b: Springboards.Board in boards:
		var k: float = b.along(m.pos)
		if k < float(_c["from"]):
			continue
		level = mini(level + 1, int(_c["levels"])) if fresh and _on == b and _down < float(_c["rhythm"]) else 0
		_on = b
		_share = clampf(inverse_lerp(float(_c["from"]), float(_c["full"]), k), 0.0, 1.0)
		_load = 0.0
		loaded.emit(b, _share)
		return true
	return false

func _throw(m: Mover) -> void:
	_load = -1.0
	var base: float = m.jump_speed()
	var usual: float = float(m._b["jump"])
	var up: float = (float(_c["up"]) + level * float(_c["grow"])) * base / usual
	var h: float = m.flat_speed()
	if h > float(_c["push_from"]):
		var want: float = maxf(h, minf(h + float(_c["push"]) * _share, float(_c["push_max"])))
		m.vel.x *= want / h
		m.vel.z *= want / h
	m.spring(minf(lerpf(base, up, _share), maxf(base, float(_c["top"]))))
	thrown.emit(_on, _share, level)

func _carry(m: Mover, dt: float) -> void:
	var want := wash
	if not flow.empty() and m.on_ground and not m.down and float(m.surface.get("grip", 1.0)) > 0.9:
		want += flow.push(m.grid.node_at(m.pos), m.pos)
	if want == Vector2.ZERO and _v == Vector2.ZERO:
		return
	_v += (want - _v) * minf(1.0, float(_w["ease"]) * dt)
	if _v.length_squared() < 0.0004:
		_v = want
	if _v != Vector2.ZERO:
		m.move_flat(_v.x * dt, _v.y * dt)
