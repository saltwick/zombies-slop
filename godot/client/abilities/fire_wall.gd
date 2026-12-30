class_name FireStream
extends RefCounted
## Fire Wall while the button is held: fire roars out of an open hand to where it burns. The burning end follows the aim with the same maths as the sim
## (core/fire_rules.gd), so the stream ends where the wall comes up. What stays behind is client/abilities/fire_lines.gd.

const TONE := SpellVfx.Pal8.FIRE

var ab: SpellCasting
var vfx: SpellVfx
var s: SpellShow
var stroke: FireRules.Stroke
var done: float = 0.0            # metres of length used
var over: bool = false           # nothing left: let go of the button
var _jet: MeshInstance3D
var _lamp: SpellVfx.Lamp
var _turn: int = 0
var _bend := Vector3.INF         # the middle of the stream lags behind when the aim swings
var _puff: float = 0.0
var _splash: float = 0.0
var _spark: float = 0.0
var _smoke: float = 0.0
var _was := Vector3.INF

func _init(a: SpellCasting, show: SpellShow) -> void:
	ab = a
	vfx = a.vfx
	s = show
	stroke = FireRules.Stroke.new(ab.ctx.grid, s.o, s.d, s.n("range"))
	_jet = ab.looks.jet()

func head() -> Vector3:
	return stroke.pos if stroke.on else stroke.o + stroke.d * stroke.reach * 0.8

func close() -> void:
	ab.looks.jet_back(_jet)
	_jet = null
	if _lamp and _lamp.turn == _turn:
		_lamp.life = 0.25
		_lamp.born = vfx.clock
	_lamp = null

## o, d: where they stand and look right now. False = over.
func tick(dt: float, o: Vector3, d: Vector3) -> void:
	var len: float = s.n("len")
	var used: float = 0.0
	for q: Array in stroke.run(o, d, minf(s.n("paint_speed") * dt, len - done)):
		used += float(q[2])
	var pay: float = minf(maxf(used, s.n("idle", 1.5) * dt), len - done)
	done += pay
	if s.mine and not ab.gratis():
		ab.ctx.player.mana = maxf(0.0, ab.ctx.player.mana - s.n("mana_per_m") * pay)
		over = ab.ctx.player.mana <= 0.01
	over = over or done >= len - 0.02
	_draw(dt, ab.hand_at(s.pid), head(), stroke.n if stroke.on else -d)

func _draw(dt: float, tip: Vector3, to: Vector3, n: Vector3) -> void:
	if not tip.is_finite():
		return
	vfx.whose(s.mine)
	var way: Vector3 = to - tip
	var l: float = maxf(way.length(), 0.3)
	var dir: Vector3 = way / l
	var mid: Vector3 = tip + way * 0.45 + Vector3.UP * minf(0.35, l * 0.035)
	_bend = mid if not _bend.is_finite() or _bend.distance_to(mid) > 6.0 else _bend.lerp(mid, 1.0 - exp(-dt * 13.0))
	var power: float = minf(1.0, s.t / 0.12)
	if _jet:
		_jet.visible = true
		_jet.set_instance_shader_parameter("from_", tip)
		_jet.set_instance_shader_parameter("mid_", _bend)
		_jet.set_instance_shader_parameter("to_", to)
		_jet.set_instance_shader_parameter("power_", power)
		_jet.set_instance_shader_parameter("tone_", float(TONE))
	var walk := Vector3.ZERO
	if _was.is_finite() and dt > 0.0:
		walk = ((tip - _was) / dt).limit_length(9.0)
	_was = tip
	var secs: float = clampf(l / 15.0, 0.16, 0.7)
	var brake: float = 1.6
	var push: float = brake / (1.0 - exp(-brake * secs))
	var fat: float = 0.16 + 0.045 * minf(l, 9.0)
	# rolling tongues along the whole way
	_puff += dt * 74.0 * vfx.many
	while _puff > 1.0:
		_puff -= 1.0
		var aim: Vector3 = _bend.lerp(to, 0.6) + (to - _bend) * 0.4 + SpellVfx._ball() * fat * 0.8
		var v: Vector3 = (aim - tip) * push
		vfx.bit(SpellVfx.FLAME, TONE, tip + dir * 0.05, v + walk * 0.4, 0.05, fat * randf_range(1.2, 2.1), secs * randf_range(0.95, 1.25), 1.6, brake, 1.7, Color.WHITE, 0.55)
	# it splashes along whatever it hits
	if stroke.on:
		_splash += dt * 40.0 * vfx.many
		while _splash > 1.0:
			_splash -= 1.0
			var out: Vector3 = SpellVfx._ball()
			out = (out - n * out.dot(n)).normalized() * randf_range(0.8, 2.6) + dir.slide(n) * 1.6 + n * randf_range(0.3, 1.0)
			vfx.bit(SpellVfx.FLAME, TONE, to + n * 0.12, out, 0.14, fat * randf_range(0.9, 1.6), randf_range(0.25, 0.5), 3.0, 2.0, 1.3, Color.WHITE, 0.55)
	_spark += dt * 34.0 * vfx.many
	while _spark > 1.0:
		_spark -= 1.0
		if randf() < 0.45 or not stroke.on:
			vfx.bit(SpellVfx.SPARK, TONE, tip + way * randf() * 0.6, dir * randf_range(5.0, 11.0) + SpellVfx._ball() * 1.4, 0.035, 0.012, randf_range(0.3, 0.7), -2.0, 1.4, 3.0, Color.WHITE, 0.3)
		else:
			vfx.bit(SpellVfx.SPARK, TONE, to + n * 0.1, n * randf_range(1.0, 3.5) + SpellVfx._ball() * 2.6, 0.04, 0.012, randf_range(0.35, 0.9), -6.0, 1.0, 3.0, Color.WHITE, 0.3)
	_smoke += dt * 7.0 * vfx.many
	while _smoke > 1.0:
		_smoke -= 1.0
		var k: float = randf_range(0.55, 1.0)
		vfx.bit(SpellVfx.SMOKE, 0, tip.lerp(to, k) + Vector3.UP * 0.35, dir * 1.0 + Vector3.UP * 1.5, 0.2, randf_range(0.6, 0.95), randf_range(0.9, 1.6), 0.4, 0.9, 1.0, Color(0.075, 0.055, 0.07, 0.34), 1.0)
	var at: Vector3 = tip.lerp(to, 0.55) + n * 0.5
	if _lamp == null:
		_lamp = vfx.lamp(at, TONE, 2.4, 9.0, INF, 2.0)
		if _lamp:
			_turn = _lamp.turn
			_lamp.flick = 0.28
	elif _lamp.turn == _turn:
		_lamp.node.position = at
	else:
		_lamp = null
