class_name SpellAfflict
extends Node3D
## What magic does to a zombie, on its body: flames that lick up from the shoulders, frost that falls off, a crust of ice round frozen ones, sparks that
## crawl over shocked ones, stars round dancing ones. Only the ones near me, and never more than a fixed number of bits a second, however big the crowd is.
## The tint of the body itself belongs to the crowd shader.

const BURNING := 1
const CHILLED := 2
const FROZEN := 4
const SHOCKED := 16
const ICED := 1 << 11
const DANCING := 1 << 12
const PULLED := 1 << 13
const STUNNED := 1 << 14
const ANY := BURNING | CHILLED | FROZEN | SHOCKED | ICED | DANCING | PULLED | STUNNED
const REACH := 26.0
const MOST := 150.0              # bits a second for all of them together
const CRUSTS := 48

var ab: SpellCasting
var vfx: SpellVfx
var _hurt: Array[ZView] = []
var _creeping: bool = false
var _look: float = 0.0
var _spend: float = 0.0
var _turn: int = 0
var _crust := MultiMesh.new()
var _iced: Dictionary = {}       # zombie id -> when its crust began

func setup(a: SpellCasting) -> void:
	ab = a
	vfx = a.vfx
	name = "Afflict"
	_crust.transform_format = MultiMesh.TRANSFORM_3D
	_crust.use_custom_data = true
	_crust.mesh = _shell()
	_crust.instance_count = CRUSTS
	_crust.visible_instance_count = 0
	_crust.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var n := MultiMeshInstance3D.new()
	n.multimesh = _crust
	n.material_override = vfx.material("ice_solid")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Lumps of ice round a body 1 m high: a wide foot, a few plates up to the shoulders. Gaps, so the zombie in it stays a zombie.
static func _shell() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in 15:
		var a: float = i * 2.4
		var y: float = 0.02 if i < 8 else 0.10 + 0.075 * (i - 8)
		var out: float = 0.27 if i < 8 else 0.21
		var high: float = rng.randf_range(0.20, 0.42) if i < 8 else rng.randf_range(0.16, 0.26)
		# Each crystal's foot and order along the body, for gradual frost.
		st.set_uv2(Vector2(y, i * 0.058))
		SpellShapes.shard(st, Vector3(cos(a) * out, y, sin(a) * out), Vector3(cos(a) * (0.16 if i < 8 else 0.05), 1.0, sin(a) * (0.16 if i < 8 else 0.05)).normalized(), high, rng.randf_range(0.055, 0.10), rng.randf())
	st.generate_normals()
	return st.commit()

func tick(dt: float) -> void:
	_look -= dt
	if _look <= 0.0:
		_look = 0.12
		_hurt.clear()
		_creeping = false
		var eye: Vector3 = ab.ctx.camera.global_position
		for z: ZView in ab.ctx.zombies.values():
			if (z.status & ANY or z.cold > 0.0) and z.pos.distance_squared_to(eye) < REACH * REACH:
				_hurt.append(z)
				_creeping = _creeping or z.cold > 0.0
		_crusts()
	elif _creeping:
		_crusts()
	if _hurt.is_empty():
		return
	vfx.whose(true)
	_spend = minf(12.0, _spend + dt * minf(MOST, _hurt.size() * 20.0) * vfx._quality)
	while _spend >= 1.0:
		_spend -= 1.0
		_turn += 1
		_bit(_hurt[_turn % _hurt.size()])

func _bit(z: ZView) -> void:
	var h: float = z.height * z.scale
	var r: float = z.radius * z.scale
	var a: float = randf() * TAU
	var up: float = randf_range(0.25, 0.95)
	var on: Vector3 = z.pos + Vector3(cos(a) * r * 0.75, h * up, sin(a) * r * 0.75)
	var bits: int = z.status
	if bits & BURNING:
		var tone := SpellVfx.Pal8.HOLE if bits & Snapshot.VIOLET else SpellVfx.Pal8.FIRE
		on.y -= h * 0.12
		if randf() < 0.72: # right in front of my nose they stay small: I have to see who burns there
			var s: float = h * clampf((z.pos - ab.ctx.camera.global_position).length() / 6.0, 0.45, 1.0)
			vfx.bit(SpellVfx.FLAME, tone, on, Vector3(0, 0.6 + randf() * 0.6, 0), s * 0.11, s * randf_range(0.11, 0.20), randf_range(0.24, 0.40), 1.2, 0.6, 1.6, Color.WHITE, 0.45)
		elif randf() < 0.6:
			vfx.bit(SpellVfx.SPARK, tone, on, Vector3(randf_range(-0.7, 0.7), randf_range(1.5, 3.0), randf_range(-0.7, 0.7)), 0.03, 0.012, randf_range(0.5, 1.0), 0.0, 0.7, 2.6, Color.WHITE, 0.3)
		else:
			vfx.bit(SpellVfx.SMOKE, 0, z.pos + Vector3(0, h, 0), Vector3(0, 1.1, 0), h * 0.10, h * 0.32, randf_range(0.8, 1.4), 0.3, 0.7, 1.0, Color(0.06, 0.045, 0.055, 0.30), 1.0)
	if (bits & (CHILLED | FROZEN | ICED) or z.cold > 0.0) and randf() < 0.45:
		if randf() < 0.4:
			vfx.bit(SpellVfx.FLAKE, 1, on, Vector3(randf_range(-0.3, 0.3), 0.1, randf_range(-0.3, 0.3)), 0.03, 0.04, randf_range(0.7, 1.2), -0.7, 0.8, 1.0, Color(0.85, 0.97, 1.1), 1.0)
		else: # cold air runs down off it
			vfx.bit(SpellVfx.SMOKE, 0, z.pos + Vector3(cos(a) * r, h * 0.4 * up, sin(a) * r), Vector3(cos(a) * 0.5, -0.5, sin(a) * 0.5), h * 0.08, h * 0.24, randf_range(0.8, 1.3), 0.0, 1.2, 1.0, Color(0.50, 0.72, 0.86, 0.26), 1.0)
	if bits & SHOCKED and randf() < 0.6:
		var b: Vector3 = z.pos + Vector3(-cos(a) * r, h * randf_range(0.2, 1.0), sin(a) * r)
		ab.looks.bolt(on, b, SpellVfx.TONES[3], 0.05, 0.14)
		vfx.bit(SpellVfx.SPARK, 3, b, SpellVfx._ball() * 2.5, 0.035, 0.012, 0.35, -6.0, 1.0, 2.8, Color.WHITE, 0.3)
	if bits & DANCING and randf() < 0.3:
		vfx.bit(SpellVfx.STAR, 4, z.pos + Vector3(cos(a) * r, h * 1.05, sin(a) * r), Vector3(cos(a) * 0.8, 1.2, sin(a) * 0.8), 0.05, 0.10, 0.8, -1.0, 1.0, 1.0, Color.WHITE, 1.0)
	if bits & STUNNED: # stars that go round its head
		var turn: float = ab.clock * 5.0 + (_turn % 3) * TAU / 3.0
		var side := Vector3(cos(turn), 0.0, sin(turn))
		vfx.bit(SpellVfx.STAR, 2, z.pos + side * (r * 0.7 + 0.1) + Vector3.UP * (h * 1.06), Vector3(-side.z, 0.0, side.x) * 0.9, 0.07, 0.09, 0.32, 0.0, 0.2, 1.0, Color.WHITE, 1.0)
	if bits & PULLED and randf() < 0.5:
		vfx.bit(SpellVfx.WISP, 5, z.pos + Vector3(0, h * up, 0), Vector3(0, 0.3, 0), 0.10, 0.28, 0.5, 0.0, 1.0, 1.5, Color.WHITE, 0.4)

## One crust per frozen zombie, the nearest ones.
func _crusts() -> void:
	var n: int = 0
	var seen: Dictionary = {}
	for z: ZView in _hurt:
		var solid: bool = z.status & (FROZEN | ICED) != 0
		if (not solid and z.cold <= 0.0) or n >= CRUSTS:
			continue
		seen[z.id] = _iced.get(z.id, ab.clock)
		var h: float = z.height * z.scale
		_crust.set_instance_transform(n, Transform3D(Basis(Vector3.UP, float(z.seed)).scaled(Vector3(maxf(h * 0.9, z.radius * 2.6), h, maxf(h * 0.9, z.radius * 2.6))), z.pos))
		# Negative w asks the ice shader for partial coverage from the feet up.
		_crust.set_instance_custom_data(n, Color(seen[z.id], 0.0, float(z.seed % 17) / 17.0, -z.cold if z.cold > 0.0 else 1.0))
		n += 1
	_iced = seen
	_crust.visible_instance_count = n

func reset() -> void:
	_hurt.clear()
	_iced.clear()
	_crust.visible_instance_count = 0
