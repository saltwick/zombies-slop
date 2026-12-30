class_name DangerMarks
extends Node3D
## Marks on the floor for everything the big ones announce: circles, lanes, fans, whirls, turning beams. A mark knows when it lands and goes by itself.

enum Kind { CIRCLE, LANE, FAN, WHIRL, BEAMS }

const SHADER := preload("res://client/boss/danger.gdshader")
const MANY := 36
const HIGH := 2.4

class Mark:
	extends RefCounted
	var node: MeshInstance3D
	var kind: int
	var pos: Vector3
	var r: float
	var turn: float
	var from: float
	var hit: float                # ctx.time it lands
	var end: float
	var more := Vector4.ZERO
	var spin: float = 0.0         # rad/s after `hit`
	var on: ZView = null          # moves and turns with him
	var done: Callable            # once, when it lands

var ctx: Ctx
var live: Array[Mark] = []
var _free: Array[MeshInstance3D] = []

func setup(c: Ctx) -> void:
	ctx = c
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 4
	var box := BoxMesh.new()
	for i: int in MANY:
		var m := MeshInstance3D.new()
		m.mesh = box
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_free.append(m)

func _add(kind: int, pos: Vector3, r: float, wait: float, stay: float = 0.0) -> Mark:
	if _free.is_empty():
		_drop(live[0])
	var m := Mark.new()
	m.node = _free.pop_back()
	m.kind = kind
	m.pos = pos
	m.r = r
	m.from = ctx.time
	m.hit = ctx.time + wait
	m.end = m.hit + stay
	live.append(m)
	m.node.visible = true
	m.node.scale = Vector3(r * 2.0 + 0.4, HIGH, r * 2.0 + 0.4)
	m.node.set_instance_shader_parameter("kind", float(kind))
	return m

func circle(pos: Vector3, r: float, wait: float, done: Callable = Callable()) -> Mark:
	var m: Mark = _add(Kind.CIRCLE, pos, r, wait)
	m.done = done
	return m

## A lane from pos towards dir. Stays while somebody still runs along it.
func lane(pos: Vector3, dir: Vector3, length: float, half: float, wait: float, stay: float) -> Mark:
	var m: Mark = _add(Kind.LANE, pos, length, wait, stay)
	m.turn = atan2(dir.x, dir.z)
	m.more = Vector4(half, 0, 0, 0)
	return m

func fan(z: ZView, r: float, wait: float) -> Mark:
	var m: Mark = _add(Kind.FAN, z.pos, r, wait, 0.08)
	m.on = z
	return m

func whirl(z: ZView, r: float, bite: float, wait: float, stay: float) -> Mark:
	var m: Mark = _add(Kind.WHIRL, z.pos, r, wait, stay)
	m.on = z
	m.more = Vector4(bite, 0, 0, 0)
	return m

func beams(z: ZView, length: float, half: float, n: int, ang: float, w: float, wait: float, stay: float) -> Mark:
	var m: Mark = _add(Kind.BEAMS, z.pos, length, wait, stay)
	m.on = z
	m.turn = ang
	m.spin = w
	m.more = Vector4(n, half, 0.0, signf(w))
	return m

func clear() -> void:
	for m: Mark in live.duplicate():
		_drop(m)

func drop(m: Mark) -> void:
	if m in live:
		_drop(m)

func _drop(m: Mark) -> void:
	m.node.visible = false
	_free.append(m.node)
	live.erase(m)

func _process(_dt: float) -> void:
	if live.is_empty():
		return
	var now: float = ctx.time
	for i: int in range(live.size() - 1, -1, -1):
		var m: Mark = live[i]
		if now >= m.hit and m.done.is_valid():
			var fn: Callable = m.done
			m.done = Callable()
			fn.call()
		if now >= m.end:
			_drop(m)
			continue
		var turn: float = m.turn
		if m.on:
			m.pos = m.on.pos
			if m.kind == Kind.FAN:
				turn = m.on.yaw
		if m.kind == Kind.BEAMS and now > m.hit:
			turn += m.spin * (now - m.hit)
			m.more.z = 1.0
		m.node.position = m.pos
		m.node.set_instance_shader_parameter("at", Vector4(m.pos.x, m.pos.y, m.pos.z, m.r))
		m.node.set_instance_shader_parameter("turn", turn)
		m.node.set_instance_shader_parameter("more", m.more)
		m.node.set_instance_shader_parameter("k", clampf((now - m.from) / maxf(0.05, m.hit - m.from), 0.0, 1.0))
