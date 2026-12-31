extends Toy
## One camera-facing ribbon per hand, fresh aim every frame for my own.
## The vapour, flakes, flash and splinters share the spell pools.

const FROST := SpellVfx.Pal8.FROST
const ICE := Color("9ff8ff")
const HOLD := 0.34

class Beam:
	var face: MeshInstance3D
	var pid: int
	var d: Vector3
	var reach: float
	var age: float
	var mist: float
	var snd: int = -1
	var contact: float = INF

var _active: Dictionary[int, Beam] = {}
var _free: Array[Beam] = []
var _paint := ShaderMaterial.new()
var _quad := QuadMesh.new()

func ready_up() -> void:
	_paint.shader = preload("res://client/toys/shaders/cold_ray.gdshader")
	_paint.render_priority = 2
	ctx.on("cold_local", _aim)
	ctx.on("cold_ray", _aim)
	ctx.on("cold_stop", func(e: Dictionary) -> void: _stop(e.pid))
	ctx.on("cold_snap", _snap)

func reset() -> void:
	for id: int in _active.keys():
		_stop(id, false)

func _make() -> Beam:
	var b := Beam.new()
	b.face = MeshInstance3D.new()
	b.face.mesh = _quad
	b.face.material_override = _paint
	b.face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b.face)
	return b

func _aim(e: Dictionary) -> void:
	var id: int = e.pid
	if not toys.known(id):
		return
	var b: Beam = _active.get(id)
	if b == null:
		b = _make() if _free.is_empty() else _free.pop_back()
		_active[id] = b
		b.pid = id
		b.mist = 0.0
		b.face.visible = true
		b.face.set_instance_shader_parameter(&"wash", 1.0 if e.pap else 0.0)
		var at := Vector3.INF if toys.mine(id) else toys.pos_of(id)
		toys.sound("freezer", at, 0.58)
		b.snd = toys.loop("freeze_loop", at, 0.85)
	b.d = e.d
	b.reach = e.reach
	b.age = 0.0
	# Only for the mist. No client hit or distance ever goes to the host.
	var hit: Dictionary = ctx.weapons.hits.first(toys.eye_of(id), b.d, b.reach, 0.12)
	b.contact = hit.get("dist", INF)

func _stop(id: int, tail: bool = true) -> void:
	var b: Beam = _active.get(id)
	if b == null:
		return
	_active.erase(id)
	b.face.visible = false
	b.snd = toys.loop_end(b.snd)
	if tail and toys.known(id):
		toys.sound("freeze_end", Vector3.INF if toys.mine(id) else toys.pos_of(id), 0.44)
	_free.append(b)

func tick(dt: float) -> void:
	if _active.is_empty():
		return
	for id: int in _active.keys():
		var b: Beam = _active[id]
		b.age += dt
		if b.age > HOLD or not toys.known(id):
			_stop(id)
			continue
		var mine := toys.mine(id)
		var d: Vector3 = ctx.weapons.aim() if mine else b.d
		var eye := toys.eye_of(id)
		var from := toys.hand_of(id) + d * 0.45
		if mine and ctx.weapons.view and ctx.weapons.view.visible:
			from = ctx.weapons.view.muzzle_world()
		if not mine:
			var remote := (ctx.players[id] as PView).body as RemotePlayer
			if remote and remote.body.hand:
				var muzzle := remote.body.hand.get_node_or_null("gun_freezer/muzzle") as Node3D
				if muzzle:
					from = muzzle.global_position
			toys.loop_at(b.snd, from)
		var dist: float = ctx.grid.ray(eye, d, b.reach) if ctx.grid else b.reach
		var to := eye + d * dist
		var way := to - from
		var along := way.normalized()
		var side := along.cross(ctx.camera.global_position - from)
		if side.length_squared() < 0.000001:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		b.face.visible = way.dot(d) > 0.01
		if not b.face.visible:
			continue
		b.face.transform = Transform3D(Basis(way, side * 0.31, along.cross(side)), (from + to) * 0.5)
		b.face.set_instance_shader_parameter(&"metres", way.length())
		b.face.set_instance_shader_parameter(&"now", ctx.time)
		b.mist -= dt
		if b.mist <= 0.0 and ctx.abilities is SpellCasting:
			b.mist = 0.045 if mine else 0.09
			var touch := minf(b.contact, dist)
			_spray(ctx.abilities.vfx, mine, from, eye + d * touch - from, touch < b.reach)

func _spray(v: SpellVfx, mine: bool, from: Vector3, way: Vector3, wall: bool) -> void:
	if not v.near(from, 32.0):
		return
	v.whose(mine)
	var d := way.normalized()
	var end := from + way
	var drift := SpellVfx._ball()
	var at := from + way * randf_range(0.04, 0.92)
	v.bit(SpellVfx.GLOW, FROST, from, Vector3.ZERO, 0.10, 0.17, 0.12, 0, 0, 1, ICE, 0.2)
	v.bit(SpellVfx.FLAKE, FROST, at + drift * 0.13, d * 1.7 + drift, 0.024, 0.012, 0.30, -2.0)
	v.bit(SpellVfx.SMOKE, 0, at, d * 1.6 + drift * 0.6, 0.11, 0.39, 0.42, -1.5, 1.6, 1.0, Color(0.36, 0.77, 1.0, 0.34))
	if wall:
		v.bit(SpellVfx.GLOW, FROST, end - d * 0.05, Vector3.ZERO, 0.13, 0.24, 0.14, 0, 0, 1, ICE, 0.2)
		v.bit(SpellVfx.SMOKE, 0, end - d * 0.08, drift - d, 0.14, 0.46, 0.47, -1.8, 1.4, 1.0, Color(0.48, 0.83, 1.0, 0.45))
		v.bit(SpellVfx.SPARK, FROST, end - d * 0.04, drift * 2.5 - d, 0.04, 0.01, 0.32, -6.0)

func _snap(e: Dictionary) -> void:
	var at: Vector3 = e.pos
	toys.sound("iceCrack", at, 0.85, 1.1)
	if not ctx.abilities is SpellCasting:
		return
	var v: SpellVfx = ctx.abilities.vfx
	if not v.near(at, 32.0):
		return
	v.whose(true)
	v.chips(at, 0.38, ICE, 8, 0.06, 0.6, 2.3)
	v.sparks(at, 0.54, FROST, 11)
	v.lamp(at, FROST, 2.2, 3.2, 0.25)
	v.bit(SpellVfx.GLOW, FROST, at, Vector3.ZERO, 0.23, 0.85, 0.22, 0, 0, 1, ICE, 0.25)
