class_name FrostBreath
extends RefCounted
## Ice Patch: a long breath of frost out of an open hand. It rolls over the floor along `pts`, and what it has passed is ice. When the key stays down it does
## not stop: the same jet turns into the one that lays the ribbon under the rider's feet (client/abilities/ride.gd), so both are one move.

const TONE := SpellVfx.Pal8.FROST

class Blow:
	var s: SpellShow
	var pts: Array[Vector3] = []
	var far: PackedFloat32Array = []   # metres up to each point
	var wide: float = 3.5
	var secs: float = 0.45
	var t: float = 0.0
	var solid: bool = false
	var jet: MeshInstance3D
	var due: float = 0.0
	var flake: float = 0.0
	var edge: float = 0.0        # metres of edge that have their splinters
	var loop: int = 0
	var lamp: SpellVfx.Lamp
	var turn: int = 0
	var more: float = 0.0        # seconds it went on because the key is still down

var ab: SpellCasting
var vfx: SpellVfx
var blows: Array[Blow] = []

func _init(a: SpellCasting) -> void:
	ab = a
	vfx = a.vfx

## The way over the floor from in front of the feet, as far as the ground goes on.
func way(from: Vector3, dir: Vector3, len: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var p: Vector3 = AbilityRules.floor_under(ab.ctx.grid, from + dir * 0.8 + Vector3.UP * 0.6, 4.0)
	if not p.is_finite():
		p = from
	out.append(p)
	var done: float = 0.0
	while done < len:
		var q: Vector3 = AbilityRules.paint_step(ab.ctx.grid, p, p + dir * 0.5)
		if not q.is_finite():
			break
		done += 0.5
		p = q
		out.append(p)
	return out

func start(s: SpellShow, pts: Array, wide: float, secs: float, solid: bool) -> Blow:
	var b: Blow = null
	for q: Blow in blows:
		if q.s == s:
			b = q
	if b == null:
		b = Blow.new()
		b.s = s
		b.jet = ab.looks.jet()
		vfx.whose(s.mine)
		b.lamp = vfx.lamp(s.o + s.d, TONE, 1.7, 8.0, INF, 1.4)
		b.turn = b.lamp.turn if b.lamp else 0
		blows.append(b)
	b.pts.assign(pts)
	b.wide = wide
	b.secs = maxf(0.15, secs)
	b.solid = solid
	b.far = PackedFloat32Array([0.0])
	for i: int in range(1, b.pts.size()):
		b.far.append(b.far[i - 1] + b.pts[i].distance_to(b.pts[i - 1]))
	return b

func stop(s: SpellShow) -> void:
	for b: Blow in blows.duplicate():
		if b.s == s:
			_over(b)

func _over(b: Blow) -> void:
	ab.looks.jet_back(b.jet)
	if b.lamp and b.lamp.turn == b.turn:
		b.lamp.born = vfx.clock
		b.lamp.life = 0.3
	blows.erase(b)

## The ribbon takes over from here. Returns where the breath hits right now; `to` when there is none.
func hand_over(pid: int, to: Vector3) -> Vector3:
	for b: Blow in blows.duplicate():
		if b.s.pid == pid and not b.pts.is_empty():
			to = _at(b, b.far[-1] * clampf(b.t / b.secs, 0.0, 1.0)) + Vector3.UP * 0.25
			_over(b)
	return to

func _at(b: Blow, m: float) -> Vector3:
	for i: int in range(1, b.far.size()):
		if m <= b.far[i]:
			return b.pts[i - 1].lerp(b.pts[i], (m - b.far[i - 1]) / maxf(0.001, b.far[i] - b.far[i - 1]))
	return b.pts[-1]

func tick(dt: float) -> void:
	for b: Blow in blows.duplicate():
		b.t += dt
		if b.t > b.secs and ab.input.holds(b.s) and b.more <= 1.2: # the key stays down: it does not let up until the ribbon starts
			b.t = maxf(b.secs, b.t - dt)
			b.more += dt
		if b.pts.is_empty() or b.t > b.secs + 0.22 or b.more > 1.2:
			_over(b)
			continue
		_run(b, dt)

func _run(b: Blow, dt: float) -> void:
	vfx.whose(b.s.mine)
	var tip: Vector3 = ab.hand_at(b.s.pid)
	if not tip.is_finite():
		return
	var all: float = b.far[-1]
	var k: float = clampf(b.t / b.secs, 0.0, 1.0)
	var m: float = all * k
	var front: Vector3 = _at(b, m)
	var fade: float = 1.0 - clampf((b.t - b.secs) / 0.22, 0.0, 1.0)
	jet(b.jet, tip, front + Vector3.UP * 0.25, fade * 0.45)
	if b.lamp and b.lamp.turn == b.turn:
		b.lamp.node.position = tip.lerp(front, 0.6) + Vector3.UP * 0.7
	b.due += dt * 190.0 * vfx.many * fade
	while b.due > 1.0:
		b.due -= 1.0
		gust(tip, front, b.wide)
	# where the front has passed, splinters stand up along the ragged edge
	while b.edge < m:
		b.edge += 0.34 / maxf(0.5, vfx.many)
		var p: Vector3 = _at(b, b.edge)
		var q: Vector3 = _at(b, minf(all, b.edge + 0.3)) - _at(b, maxf(0.0, b.edge - 0.3))
		var side: Vector3 = q.cross(Vector3.UP).normalized() if q.length_squared() > 0.001 else Vector3.RIGHT
		var grow: float = smoothstep(0.0, 2.2, b.edge)
		for e: float in [-1.0, 1.0]:
			var at: Vector3 = p + side * e * b.wide * 0.5 * lerpf(0.45, 1.0, grow) * randf_range(0.75, 1.05)
			if randf() < 0.6:
				vfx.bit(SpellVfx.SMOKE, 0, at + Vector3.UP * 0.12, side * e * randf_range(0.6, 1.8) + Vector3.UP * 0.4, 0.14, randf_range(0.4, 0.7), randf_range(0.7, 1.3), 0.0, 2.6, 1.0, Color(0.62, 0.82, 0.94, 0.36), 1.0)
			vfx.chip(at + Vector3.UP * 0.1, side * e * randf_range(0.4, 1.6) + Vector3.UP * randf_range(1.0, 2.6), randf_range(0.04, 0.09), Color("bfeaff"), randf_range(0.6, 1.1), at.y, 1.8, 0.35)

## The body of the breath.
func jet(j: MeshInstance3D, tip: Vector3, to: Vector3, power: float) -> void:
	if j == null:
		return
	j.visible = power > 0.02
	j.set_instance_shader_parameter("from_", tip)
	j.set_instance_shader_parameter("mid_", tip.lerp(to, 0.5) + Vector3.UP * 0.1)
	j.set_instance_shader_parameter("to_", to)
	j.set_instance_shader_parameter("power_", power)
	j.set_instance_shader_parameter("tone_", float(TONE))

## One puff, streak or flake of it.
func gust(tip: Vector3, front: Vector3, wide: float) -> void:
	var side: Vector3 = (front - tip).cross(Vector3.UP).normalized()
	var to: Vector3 = front + side * randf_range(-0.45, 0.45) * wide + Vector3.UP * randf_range(0.0, 0.5)
	var l: float = tip.distance_to(to)
	var secs: float = clampf(l / 20.0, 0.12, 0.6)
	var v: Vector3 = (to - tip) * 1.5 / (1.0 - exp(-1.5 * secs))
	var u: float = randf()
	if u < 0.55:
		vfx.bit(SpellVfx.SMOKE, 0, tip, v, 0.06, 0.40 + 0.09 * l, secs * 2.2, 0.0, 1.5, 1.6, Color(0.62, 0.84, 1.0, 0.42), 1.0)
	elif u < 0.66:
		vfx.bit(SpellVfx.FLAME, TONE, tip, v, 0.04, 0.22 + 0.04 * l, secs * 1.2, 0.0, 1.5, 1.9, Color.WHITE, 0.35)
	elif u < 0.80:
		vfx.bit(SpellVfx.WISP, TONE, tip, v, 0.05, 0.20 + 0.03 * l, secs * 1.3, 0.0, 1.5, 3.0, Color.WHITE, 0.3)
	else:
		vfx.bit(SpellVfx.FLAKE, TONE, tip, v * randf_range(0.7, 1.1), 0.035, 0.05, secs * 2.4, -1.5, 1.5, 1.0, Color(0.85, 0.97, 1.1), 1.0)

func reset() -> void:
	while not blows.is_empty():
		_over(blows[0])
