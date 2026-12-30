class_name SpellFlight
extends RefCounted
## A ball of an element that flies straight from a hand. Aimed from the eye like the sim does it, but seen leaving the hand: the picture joins the true line
## within a few metres. Mine lands where this machine sees it land, the sim's word only corrects a big mistake. Size and tail grow with the ball.

class Shot:
	var s: SpellShow
	var orb: MeshInstance3D
	var tone: int
	var size: float              # radius in metres
	var far: float               # metres to the wall
	var gone: float = 0.0
	var off: Vector3             # hand minus eye
	var left: float = 0.0        # metres since the last bit of its tail
	var lamp: SpellVfx.Lamp
	var turn: int = 0

var ab: SpellCasting
var shots: Array[Shot] = []
var on_land: Callable            # func(s: SpellShow, at: Vector3, wall: bool)

func _init(a: SpellCasting, land: Callable) -> void:
	ab = a
	on_land = land

func fire(s: SpellShow, tone: int, size: float) -> void:
	var h := Shot.new()
	h.s = s
	h.tone = tone
	h.size = size
	h.orb = ab.looks.orb(tone)
	h.far = ab.ctx.grid.ray(s.o, s.d, s.n("range", 40.0))
	var from: Vector3 = ab.hand_at(s.pid)
	h.off = (from - s.o).limit_length(1.5) if from.is_finite() else Vector3.ZERO
	ab.vfx.whose(s.mine)
	h.lamp = ab.vfx.lamp(s.o, tone, 1.6 + size, 6.0 + size * 5.0, INF, 1.5)
	if h.lamp:
		h.turn = h.lamp.turn
	shots.append(h)
	_put(h)
	if from.is_finite(): # it tears itself out of the hand
		ab.vfx.blaze(from + s.d * 0.3, size * 1.3, tone, 6.0, 0.28)
		ab.vfx.sparks(from + s.d * 0.3, 0.8, tone, 8.0, s.d)

func _at(h: Shot) -> Vector3:
	return h.s.o + h.s.d * h.gone + h.off * exp(-h.gone * 0.42)

func _put(h: Shot) -> void:
	var at: Vector3 = _at(h)
	if h.orb:
		h.orb.position = at
		h.orb.scale = Vector3.ONE * h.size * (0.55 + 0.45 * minf(1.0, h.gone * 0.5)) * (1.0 + 0.06 * sin(ab.clock * 40.0))
	if h.lamp and h.lamp.turn == h.turn:
		h.lamp.node.position = at

func _tail(h: Shot, step: float) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(h.s.mine)
	h.left += step
	var each: float = clampf(h.size * 0.42, 0.12, 0.6) / maxf(0.4, v.many)
	var at: Vector3 = _at(h)
	while h.left > each:
		h.left -= each
		var p: Vector3 = at - h.s.d * (h.left + h.size * 0.3) + SpellVfx._ball() * h.size * 0.3
		v.bit(SpellVfx.FLAME, h.tone, p, h.s.d * randf_range(2.0, 6.0) + SpellVfx._ball() * h.size * 1.6 + Vector3.UP * 0.5, h.size * 0.85, h.size * randf_range(0.35, 1.1), randf_range(0.22, 0.45), 1.5, 3.0, 1.5, Color.WHITE, 0.7)
		if randf() < 0.55:
			v.bit(SpellVfx.SPARK, h.tone, p, h.s.d * 4.0 + SpellVfx._ball() * 2.4, 0.03 + h.size * 0.03, 0.01, randf_range(0.35, 0.8), -3.0, 1.5, 2.6, Color.WHITE, 0.3)
		if randf() < 0.5:
			v.bit(SpellVfx.SMOKE, 0, p + Vector3.UP * 0.1, Vector3(0, 0.6, 0) + SpellVfx._ball() * 0.3, h.size * 0.6, h.size * randf_range(1.3, 1.9), randf_range(0.7, 1.3), 0.5, 1.0, 1.0, Color(0.06, 0.045, 0.055, 0.36), 1.0, 0.06)

func _hits(h: Shot, from: float, to: float) -> bool:
	for id: int in ab.ctx.zombies:
		var z: ZView = ab.ctx.zombies[id]
		var mid: Vector3 = z.pos + Vector3.UP * z.height * 0.5
		var t: float = clampf((mid - h.s.o).dot(h.s.d), from, to)
		var p: Vector3 = h.s.o + h.s.d * t
		if Vector2(p.x - z.pos.x, p.z - z.pos.z).length() < z.radius + 0.3 and p.y > z.pos.y - 0.2 and p.y < z.pos.y + z.height + 0.2 and z.state != E.ZS.SPAWN:
			h.gone = t
			return true
	return false

func tick(dt: float) -> void:
	var i: int = shots.size() - 1
	while i >= 0:
		var h: Shot = shots[i]
		var was: float = h.gone
		h.gone = minf(h.far, h.gone + h.s.n("speed", 28.0) * dt)
		if h.s.over:
			_drop(i)
		elif h.s.mine and _hits(h, was, h.gone) or h.gone >= h.far - 0.01:
			var wall: bool = h.gone >= h.far - 0.01
			_put(h)
			_land(h.s, _at(h) - h.s.d * 0.1, wall)
			_drop(i)
		else:
			_put(h)
			_tail(h, h.gone - was)
		i -= 1

func _land(s: SpellShow, at: Vector3, wall: bool) -> void:
	if not s.landed:
		s.landed = true
		on_land.call(s, at, wall)

func _drop(i: int) -> void:
	var h: Shot = shots[i]
	ab.looks.orb_back(h.orb)
	if h.lamp and h.lamp.turn == h.turn:
		ab.vfx.lamp_off(h.lamp)
	h.s.over = true
	shots.remove_at(i)

## The sim says where it ended.
func heard(s: SpellShow, at: Vector3) -> void:
	if s == null:
		return
	if s.landed and at.distance_to(s.bag.get("at", at)) < 3.0:
		return
	s.landed = false
	_land(s, at, false)
	for i: int in shots.size():
		if shots[i].s == s:
			_drop(i)
			return

func reset() -> void:
	while not shots.is_empty():
		_drop(0)
