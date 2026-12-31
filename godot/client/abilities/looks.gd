class_name SpellLooks
extends Node3D
## Shared effects of all schools, in fixed pools: lightning, columns, bursting balls, ice that shoots out of the floor, boiling balls, streams.
## Everything moves on the graphics card; the script sets an age per frame for the few that are alive.

const DIR := "res://client/abilities/shaders/"
const BOLTS := 96

class Thing:
	var node: Node3D
	var t: float = 9.0
	var life: float = 0.0

var ab: SpellCasting
var ctx
var _bolts: MultiMesh
var _bolt_next: int = 0
var _bolt_end: float = 0.0
var _pools: Dictionary[String, Array] = {"column": [], "burst": [], "spikes": [], "swirl": [], "fan": []}
var _orbs: Array[MeshInstance3D] = []
var _jets: Array[MeshInstance3D] = []
var _clocked: Array[ShaderMaterial] = []

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "Looks"
	_bolts = bolt_pool(BOLTS)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 14
	tube.rings = 0
	_fill("column", _raised(tube), ab.vfx.material("pillar", 1), 14)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	var bm: ShaderMaterial = _mat("burst")
	_fill("burst", ball, bm, 10)
	var im := ShaderMaterial.new()
	im.shader = load("res://client/toys/shaders/ice_burst.gdshader")
	_fill("spikes", _spike_mesh(), im, 8)
	_fill("swirl", BoxMesh.new(), ab.vfx.material("swirl", 0), 3)
	_fill("fan", _fan_mesh(), ab.vfx.material("thunder", 1), 4)
	for t: Thing in _pools["fan"]:
		(t.node as MeshInstance3D).custom_aabb = AABB(Vector3.ONE * -24, Vector3.ONE * 48)
	var card := QuadMesh.new()
	var om: ShaderMaterial = ab.vfx.material("orb", 2)
	for i: int in 14:
		_orbs.append(_one(card, om))
		_orbs[-1].custom_aabb = AABB(Vector3.ONE * -3, Vector3.ONE * 6)
	var stream: ArrayMesh = _stream_mesh()
	var jm: ShaderMaterial = ab.vfx.material("fire_jet", 1)
	for i: int in 4:
		var j: MeshInstance3D = _one(stream, jm)
		j.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
		_jets.append(j)

func _mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	_clocked.append(m)
	return m

func _one(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 2.0
	m.visible = false
	add_child(m)
	return m

func _fill(id: String, mesh: Mesh, mat: Material, n: int) -> void:
	for i: int in n:
		var t := Thing.new()
		t.node = _one(mesh, mat)
		_pools[id].append(t)

# ---- meshes ----
## The bolt itself in 48 pieces and five arms in 12. UV2.x = which arm.
static func _bolt_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for arm: int in 6:
		var n: int = 48 if arm == 0 else 12
		for i: int in n:
			for q: Vector2 in [Vector2(0, i), Vector2(1, i), Vector2(1, i + 1), Vector2(0, i), Vector2(1, i + 1), Vector2(0, i + 1)]:
				st.set_uv(Vector2(q.x, q.y / n))
				st.set_uv2(Vector2(arm, 0))
				st.add_vertex(Vector3(q.x - 0.5, 0.0, q.y / n))
	return st.commit()

## The same tube standing on the floor.
static func _raised(m: PrimitiveMesh) -> ArrayMesh:
	var a: Array = m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i: int in v.size():
		v[i].y += 0.5
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

## Two bands on top of each other, the wide one first.
static func _stream_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer: int in 2:
		for i: int in 20:
			for q: Vector2 in [Vector2(0, i), Vector2(1, i), Vector2(1, i + 1), Vector2(0, i), Vector2(1, i + 1), Vector2(0, i + 1)]:
				st.set_uv(Vector2(q.x, q.y / 20.0))
				st.set_uv2(Vector2(layer, 0))
				st.add_vertex(Vector3(q.x, 0, q.y))
	return st.commit()

## Three walls, one behind the other; the shader bends them. UV2.x = which one.
static func _fan_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wall: int in [2, 1, 0]:
		for i: int in 56:
			for j: int in 5:
				for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					st.set_uv(Vector2(q.x / 56.0, q.y / 5.0))
					st.set_uv2(Vector2(wall, 0))
					st.add_vertex(Vector3(q.x / 56.0 - 0.5, q.y / 5.0, 0.0))
	return st.commit()

static func _spike_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 26:
		var k: float = sqrt((i + 0.5) / 26.0)
		var a: float = i * 2.4
		var foot := Vector3(cos(a), 0.0, sin(a)) * k
		var h: float = lerpf(0.75, 0.32, k) * rng.randf_range(0.6, 1.25)
		var w: float = 0.07 + h * 0.09
		var tip: Vector3 = foot * (1.0 + 0.28 * h) + Vector3(0.0, h, 0.0)
		st.set_custom(0, Color(k, rng.randf(), 0, 0))
		for s: int in 5:
			var p: Vector3 = foot + Vector3(cos(TAU * s / 5.0), -0.05, sin(TAU * s / 5.0)) * w
			var q: Vector3 = foot + Vector3(cos(TAU * (s + 1) / 5.0), -0.05, sin(TAU * (s + 1) / 5.0)) * w
			st.set_smooth_group(-1)
			for v: Vector3 in [p, tip, q]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# ---- showing things ----
func bolt_pool(count: int) -> MultiMesh:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_custom_data = true
	pool.use_colors = true
	pool.mesh = _bolts.mesh if _bolts else _bolt_mesh()
	pool.instance_count = count
	pool.visible_instance_count = 0
	pool.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var bn := MultiMeshInstance3D.new()
	bn.multimesh = pool
	bn.material_override = ab.vfx.material("bolt", 4)
	bn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bn)
	return pool

## arms: 0..1 how much it branches.
func bolt(a: Vector3, b: Vector3, c: Color = Color("ffd22e"), width: float = 0.075, life: float = 0.26, arms: float = 0.0) -> void:
	var way: Vector3 = b - a
	if way.length_squared() < 0.01:
		return
	# The shader reads the spare x axis as gain. Only an arc near the eye
	# can occupy a large part of the screen, especially on the first hop.
	var gain := ab.vfx.exposure(ctx.camera != null and width >= 0.06 and a.distance_squared_to(ctx.camera.global_position) < 4.0)
	_bolts.set_instance_transform(_bolt_next, Transform3D(Basis(Vector3.RIGHT * gain, Vector3.UP, way), a))
	_bolts.set_instance_custom_data(_bolt_next, Color(ab.clock, randf(), width, life))
	c = c.srgb_to_linear()
	c.a = arms
	_bolts.set_instance_color(_bolt_next, c)
	_bolt_next = (_bolt_next + 1) % BOLTS
	_bolts.visible_instance_count = maxi(_bolts.visible_instance_count, _bolt_next if _bolt_next > 0 else BOLTS)
	_bolt_end = maxf(_bolt_end, ab.clock + life)

func _start(id: String, life: float) -> Thing:
	var best: Thing = _pools[id][0]
	for t: Thing in _pools[id]:
		if t.t >= t.life:
			best = t
			break
		if t.t / t.life > best.t / best.life:
			best = t
	best.t = 0.0
	best.life = life
	best.node.visible = true
	(best.node as GeometryInstance3D).set_instance_shader_parameter("age", 0.0)
	return best

## Something in a round pillar of air (pillar.gdshader): 0 light from above, 1 fire upwards, 2 low curtain of light, 3 whirl, 4 rays that gather.
func column(at: Vector3, high: float, r: float, kind: int, life: float, tone: int = SpellVfx.Pal8.HOLY, power: float = 1.0) -> Thing:
	var gain := ab.vfx.exposure(kind == 0 or kind == 1)
	life *= lerpf(1.2, 1.0, gain) if kind == 0 else 1.0
	power *= gain
	var t: Thing = _start("column", life)
	var n: GeometryInstance3D = t.node
	n.transform = Transform3D(Basis.from_scale(Vector3(r, high, r)), at)
	n.set_instance_shader_parameter("life", life)
	n.set_instance_shader_parameter("kind", float(kind))
	n.set_instance_shader_parameter("tone_", float(tone))
	n.set_instance_shader_parameter("power_", power)
	return t

## Arms of dust that wind into a hole, r = how far away they begin.
func swirl(at: Vector3, r: float, life: float, tone: int) -> Thing:
	var t: Thing = _start("swirl", life)
	var n: GeometryInstance3D = t.node
	n.transform = Transform3D(Basis.from_scale(Vector3(r * 2.0, 1.8, r * 2.0)), at)
	n.set_instance_shader_parameter("life", life)
	n.set_instance_shader_parameter("tone_", float(tone))
	return t

## Pressed air that races away over the floor in a fan. wide = degrees, 360 = a ring.
func fan(at: Vector3, yaw: float, wide: float, r: float, life: float = 0.6) -> void:
	var t: Thing = _start("fan", life)
	var n: GeometryInstance3D = t.node
	n.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	n.set_instance_shader_parameter("life", life)
	n.set_instance_shader_parameter("reach", r)
	n.set_instance_shader_parameter("wide_", deg_to_rad(wide))
	n.set_instance_shader_parameter("gain", ab.vfx.exposure(true))

## kind 0 fire, 1 snow, 2 pushed air
func burst(at: Vector3, r: float, kind: int, life: float = 0.45) -> void:
	var t: Thing = _start("burst", life)
	(t.node as GeometryInstance3D).set_instance_shader_parameter("flashes", ab.vfx.exposure(true))
	t.node.transform = Transform3D(Basis.from_scale(Vector3.ONE * r), at)
	(t.node as GeometryInstance3D).set_instance_shader_parameter("life", life)
	(t.node as GeometryInstance3D).set_instance_shader_parameter("kind", float(kind))

func spikes(at: Vector3, r: float, stay: float = 0.9) -> void:
	var t: Thing = _start("spikes", stay + 0.4)
	t.node.transform = Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(r * 0.75, clampf(r * 0.5, 0.6, 1.3), r * 0.75)), at)
	(t.node as GeometryInstance3D).set_instance_shader_parameter("stay", stay)

## A boiling ball of an element; the scale of the node is its radius.
func orb(tone: int, arcs: bool = false) -> MeshInstance3D:
	if _orbs.is_empty():
		return null
	var m: MeshInstance3D = _orbs.pop_back()
	m.visible = true
	m.set_instance_shader_parameter("tone_", float(tone))
	m.set_instance_shader_parameter("seed_", randf())
	m.set_instance_shader_parameter("arcs_", 1.0 if arcs else 0.0)
	return m

func orb_back(m: MeshInstance3D) -> void:
	if m:
		m.visible = false
		_orbs.append(m)

func jet() -> MeshInstance3D:
	return _jets.pop_back() if not _jets.is_empty() else null

func jet_back(h: MeshInstance3D) -> void:
	if h:
		h.visible = false
		_jets.append(h)

func tick(dt: float) -> void:
	for m: ShaderMaterial in _clocked:
		m.set_shader_parameter("clock", ab.clock)
	if _bolts.visible_instance_count > 0 and ab.clock > _bolt_end:
		_bolts.visible_instance_count = 0
		_bolt_next = 0
	for id: String in _pools:
		for t: Thing in _pools[id]:
			if t.t >= t.life:
				continue
			t.t += dt
			(t.node as GeometryInstance3D).set_instance_shader_parameter("age", t.t)
			if t.t >= t.life:
				t.node.visible = false

func reset() -> void:
	_bolts.visible_instance_count = 0
	for id: String in _pools:
		for t: Thing in _pools[id]:
			t.t = 9.0
			t.life = 0.0
			t.node.visible = false
