class_name GroundView
extends Node3D
## Pictures of everything that lies on the ground: ice, water, live water, fire, holy ground, holes, steam, gas. Fed by the sim's `surf` events,
## the same ones client/ground.gd uses for walking. All patches are one draw call that paints on whatever floor is there (shaders/patch.gdshader):
## a patch costs work when it comes, changes or goes, nothing in between. Domes stand in client/abilities/domes.gd.

const SLOTS := 128               # the sim keeps at most 110
const ROWS := 7
const NEAR := 8                  # neighbours a patch can melt into
const KINDS: Array[String] = ["ice", "water", "live_water", "fire", "holy", "holy_fire", "hole", "steam", "gas", "bubble", "tesla_dome", "flame_dome"]
const NONE := Vector3(0.0, -500.0, 0.0)

class Patch:
	var id: int
	var slot: int
	var kind: int
	var pos: Vector3
	var r: float
	var half: Vector3            # from the middle to one end of a line
	var born: float
	var end: float               # -1 = for ever
	var was: int = 0
	var turned: float = 0.0      # when it became something else
	var owner: int = -1
	var pool: bool = false
	var strip: bool = false      # part of a long strip of frost
	var clip := Rect2()
	var slope := Vector3.ZERO    # x and z: metres up per metre, y: how much the floor differs from that
	var near: PackedInt32Array = []   # slots
	var exit: Vector3 = Vector3.INF
	var dying: bool = false

## One kind of small thing standing on patches, so many per patch, moved by its shader.
class Decor:
	var many: int
	var mesh: MultiMesh
	var mat: ShaderMaterial
	var kinds: Array[int]

var ab: SpellCasting
var ctx
var domes := SpellDomes.new()
var patches: Dictionary[int, Patch] = {}
var _by_slot: Array[Patch] = []
var _img := Image.create_empty(SLOTS, ROWS, false, Image.FORMAT_RGBAF)
var _tex: ImageTexture
var _dirty: bool = false
var _floor: MultiMesh
var _pools: MultiMesh
var _mats: Array[ShaderMaterial] = []
var _decor: Array[Decor] = []
var _top: int = 0                # slots in use, counted from the front

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "GroundView"
	_by_slot.resize(SLOTS)
	_img.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	_floor = _boxes(0.0, -1)
	_pools = _boxes(1.0, 2)
	_add_decor("patch_crystal", _crystal_mesh(), 18, [0])
	_add_decor("patch_bit", QuadMesh.new(), 8, [2, 4, 5])
	_add_decor("patch_puff", _ball(), 8, [7, 8])
	add_child(domes)
	domes.setup(ab)
	ctx.on("surf", _on_surf)

func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://client/abilities/shaders/%s.gdshader" % shader)
	m.set_shader_parameter("rows", _tex)
	m.set_shader_parameter("noise_tex", ab.vfx._noise)
	if ctx.world and ctx.world.has_method("bind_light"):
		ctx.world.bind_light(m)
	_mats.append(m)
	return m

func _many(mesh: Mesh, mat: ShaderMaterial, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm

func _boxes(level: float, order: int) -> MultiMesh:
	var m: ShaderMaterial = _material("patch")
	m.set_shader_parameter("water_level", level)
	m.set_shader_parameter("owners", PackedColorArray(E.COLORS))
	m.render_priority = order
	return _many(BoxMesh.new(), m, SLOTS)

func _add_decor(shader: String, mesh: Mesh, many: int, kinds: Array[int]) -> void:
	var d := Decor.new()
	d.many = many
	d.mat = _material(shader)
	d.kinds = kinds
	d.mesh = _many(mesh, d.mat, SLOTS * many)
	_decor.append(d)

static func _ball() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 12
	m.rings = 6
	return m

## Two splinters that grow out of one foot, 1 m high.
static func _crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	SpellShapes.shard(st, Vector3(0, -0.1, 0), Vector3(0.08, 1, 0).normalized(), 1.1, 0.30, 0.2)
	SpellShapes.shard(st, Vector3(0.2, -0.1, 0.1), Vector3(0.45, 1, 0.2).normalized(), 0.62, 0.20, 0.7)
	st.generate_normals()
	return st.commit()

# ---- the sim ----
func _on_surf(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"add": _add(e)
		"morph": _morph(e)
		"end":
			for id: Variant in e.get("ids", []):
				_end(int(id), str(e.get("how", "end")))
		"list":
			for p: Patch in patches.values():
				_free(p)
			domes.reset()
			ab.fires.reset()
			for row: Dictionary in e.get("list", []):
				_add(row)

func _add(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	var kind: int = KINDS.find(str(e.get("kind", "")))
	if kind < 0 or not e.get("pos") is Vector3:
		return
	if kind == 3 or kind == 5:
		ab.fires.put(e, kind == 5)
	if e.has("n"): # on a wall: nobody stands on it
		return
	if kind >= 9:
		domes.put(e, KINDS[kind])
		if e.has("follow"):
			return
	var p: Patch = patches.get(id)
	var fresh: bool = p == null
	if fresh:
		p = Patch.new()
		p.id = id
		p.slot = _by_slot.find(null)
		if p.slot < 0:
			return
		p.born = ab.clock
		_by_slot[p.slot] = p
		patches[id] = p
		_top = maxi(_top, p.slot + 1)
	p.kind = kind
	p.pos = e["pos"]
	p.r = float(e.get("r", 1.0))
	var yaw: float = float(e.get("yaw", 0.0))
	p.half = Vector3(-sin(yaw), 0.0, -cos(yaw)) * float(e.get("len", 0.0)) * 0.5
	var ttl: float = float(e.get("ttl", -1.0))
	p.end = -1.0 if ttl < 0.0 else ab.clock + ttl
	p.owner = clampi(int(ctx.row(int(e["by"])).get("color", 0)), 0, 7) if int(e.get("by", 0)) != 0 else -1
	p.pool = e.has("pool")
	p.strip = e.has("strip")
	if fresh and p.strip: # it runs outwards from the feet
		p.born = ab.clock + float(e["strip"].get("i", 0)) * 0.42 / maxf(1.0, float(e["strip"].get("n", 1)))
	p.clip = e.get("clip", Rect2())
	p.exit = e.get("exit", Vector3.INF)
	_lie(p)
	_place(p)
	_meet(p)
	if fresh and p.pos.distance_to(ctx.camera.global_position) < 60.0:
		_arrive(p)

func _arrive(p: Patch) -> void:
	if ctx.fx == null:
		return
	match KINDS[p.kind]:
		"water": ctx.fx.burst(p.pos + Vector3.UP * 0.1, Color("8fd0ee"), 8, 2.4, 0.07)
		"hole": ctx.fx.ring(p.pos, p.r * 1.25, Color("ff8be0"), 0.4)

func _morph(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	var p: Patch = patches.get(id)
	var name_: String = str(e.get("kind", ""))
	var kind: int = KINDS.find(name_)
	if kind >= 9:
		domes.change(id, name_)
	if e.has("pos"):
		if kind == 3 or kind == 5:
			ab.fires.put(e, kind == 5)
		else:
			ab.fires.end(id)
	if p == null or kind < 0:
		return
	p.was = p.kind
	p.kind = kind
	p.turned = ab.clock
	for key: String in ["pos", "r"]:
		if e.has(key):
			p.set(key, e[key])
	if e.has("ttl"):
		var ttl: float = float(e["ttl"])
		p.end = -1.0 if ttl < 0.0 else ab.clock + ttl
	if e.has("by") and int(e["by"]) != 0:
		p.owner = clampi(int(ctx.row(int(e["by"])).get("color", 0)), 0, 7)
	_lie(p)
	_place(p)
	_meet(p)

func _end(id: int, _how: String) -> void:
	domes.end(id)
	ab.fires.end(id)
	var p: Patch = patches.get(id)
	if p == null:
		return
	patches.erase(id)
	p.dying = true
	if p.end < 0.0 or p.end > ab.clock + 0.28: # taken away early: it still gets its last moment
		p.end = ab.clock + 0.28
	_write(p)

func _free(p: Patch) -> void:
	patches.erase(p.id)
	_by_slot[p.slot] = null
	for y: int in ROWS:
		_img.set_pixel(p.slot, y, Color(0, 0, 0, 0))
	_dirty = true
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), NONE)
	_floor.set_instance_transform(p.slot, hidden)
	_pools.set_instance_transform(p.slot, hidden)
	for n: int in p.near:
		var q: Patch = _by_slot[n]
		if q:
			var at: int = q.near.find(p.slot)
			if at >= 0:
				q.near.remove_at(at)
				_write(q)

# ---- where it lies ----
## Measures the floor below: how it slopes and how far steps stray from that.
func _lie(p: Patch) -> void:
	p.slope = Vector3(0.0, 0.10, 0.0)
	if p.pool:
		return
	var reach: float = p.r * 0.9
	var hx: Array[float] = []
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var far: Vector3 = d * (reach + absf(p.half.dot(d)))
		hx.append(_height(p.pos + far, p.pos.y) - p.pos.y)
	var wide: float = reach + absf(p.half.x)
	var deep: float = reach + absf(p.half.z)
	var sx: float = (hx[0] - hx[1]) / (2.0 * wide)
	var sz: float = (hx[2] - hx[3]) / (2.0 * deep)
	if absf(sx) < 0.02 and absf(sz) < 0.02 and absf(hx[0]) < 0.03 and absf(hx[2]) < 0.03:
		return
	var off: float = maxf(maxf(absf(hx[0] - sx * wide), absf(hx[1] + sx * wide)), maxf(absf(hx[2] - sz * deep), absf(hx[3] + sz * deep)))
	p.slope = Vector3(sx, clampf(off + 0.28, 0.2, 0.7), sz)

## The floor at a point of a patch; where the floor falls away or a wall stands: the patch's own height.
func _height(at: Vector3, y: float) -> float:
	if ctx.grid.node_at(at + Vector3.UP * 0.5) < 0:
		return y
	var g: float = ctx.grid.floor_at(at + Vector3.UP * 0.5, 0.3)
	return g if absf(g - y) < 1.0 else y

func _write(p: Patch) -> void:
	var s: int = p.slot
	_img.set_pixel(s, 0, Color(p.pos.x, p.pos.y, p.pos.z, p.r))
	_img.set_pixel(s, 1, Color(p.half.x, p.half.z, p.kind, p.born))
	_img.set_pixel(s, 2, Color(p.end, p.slope.x, p.slope.z, p.slope.y))
	_img.set_pixel(s, 3, Color(p.was, p.turned, p.owner, 1.0 if p.strip else 0.0))
	_img.set_pixel(s, 4, Color(p.clip.position.x, p.clip.position.y, p.clip.end.x, p.clip.end.y))
	for row: int in 2:
		var c := Color(-1, -1, -1, -1)
		for i: int in 4:
			if row * 4 + i < p.near.size():
				c[i] = p.near[row * 4 + i]
		_img.set_pixel(s, 5 + row, c)
	_dirty = true

func _place(p: Patch) -> void:
	var size := Vector3((absf(p.half.x) + p.r + 0.35) * 2.0, 0.6, (absf(p.half.z) + p.r + 0.35) * 2.0)
	size.y += 2.0 * (absf(p.slope.x) * size.x + absf(p.slope.z) * size.z) * 0.5 + p.slope.y
	var box := Transform3D(Basis.from_scale(size), p.pos)
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), NONE)
	var id := Color(p.slot, 0, 0, 0)
	_floor.set_instance_transform(p.slot, hidden if p.pool else box)
	_pools.set_instance_transform(p.slot, box if p.pool else hidden)
	_floor.set_instance_custom_data(p.slot, id)
	_pools.set_instance_custom_data(p.slot, id)
	_floor.visible_instance_count = _top
	_pools.visible_instance_count = _top
	for d: Decor in _decor:
		if d.kinds.has(p.kind):
			_strew(p, d)
		elif p.turned > 0.0 and d.kinds.has(p.was):
			for i: int in d.many:
				d.mesh.set_instance_transform(p.slot * d.many + i, hidden)
		d.mesh.visible_instance_count = _top * d.many

static func _rnd(id: int, i: int) -> float:
	return fposmod(sin(float(id % 4093) * 12.9898 + i * 78.233) * 43758.5453, 1.0)

## Small things on a patch. A place depends only on the patch and its number, so they stand still while a painted line grows.
func _strew(p: Patch, d: Decor) -> void:
	var len: float = p.half.length() * 2.0
	var along: Vector3 = p.half.normalized() if len > 0.0 else Vector3.RIGHT
	var side := Vector3(-along.z, 0.0, along.x)
	var a: Vector3 = p.pos + p.half   # a line grows away from this end
	var ice: bool = KINDS[p.kind] == "ice"
	for i: int in d.many:
		var u: float = _rnd(p.id, i)
		var v: float = _rnd(p.id, i + 50)
		var at: Vector3
		var out: float
		var show: bool = true
		if len > 0.0:
			var s: float = (i + u) / d.many * (len + 0.4) if ice and p.strip else (i + u) / d.many * (4.8 + 2.0 * p.r) - p.r
			show = s < len + p.r * 0.8
			out = absf(v * 2.0 - 1.0)
			var w: float = p.r * (0.9 if s > 0.0 and s < len else 0.5)
			at = a - along * s + side * (v * 2.0 - 1.0) * w * (1.0 if not ice else signf(v - 0.5) / maxf(0.2, out))
		else:
			var ang: float = TAU * (i + u * 0.8) / d.many * (1.0 if ice else 2.618)
			out = 0.93 + 0.05 * v if ice else sqrt((i + 0.5) / d.many) * 0.9
			at = p.pos + Vector3(cos(ang), 0.0, sin(ang)) * out * p.r
		if p.clip.has_area() and not p.clip.has_point(Vector2(at.x, at.z)):
			show = false
		if not p.pool:
			var g: float = _height(at, p.pos.y)
			show = show and absf(g - p.pos.y) < 0.8 + p.r * (absf(p.slope.x) + absf(p.slope.z)) and ctx.grid.node_at(at + Vector3.UP * 0.5) >= 0
			at.y = g
		var b := Basis(Vector3.UP, u * TAU)
		if ice:
			var h: float = 0.12 + 0.34 * v * v * v
			var lean: Vector3 = (at - p.pos).normalized() if len <= 0.0 else side * signf(v - 0.5)
			b = Basis(lean.cross(Vector3.UP).normalized() if lean.length_squared() > 0.1 else Vector3.RIGHT, -0.5 * u) * b * Basis.from_scale(Vector3(0.10 + 0.5 * h, h, 0.10 + 0.5 * h))
		if not show:
			b = Basis.from_scale(Vector3.ZERO)
		d.mesh.set_instance_transform(p.slot * d.many + i, Transform3D(b, at))
		d.mesh.set_instance_custom_data(p.slot * d.many + i, Color(p.slot, u, out, (0.95 - 0.45 * out) * (0.75 + 0.4 * v)))

## Finds the patches of the same kind it touches, and tells both.
func _meet(p: Patch) -> void:
	for n: int in p.near:
		var q: Patch = _by_slot[n]
		if q and q.near.has(p.slot):
			q.near.remove_at(q.near.find(p.slot))
			_write(q)
	p.near.clear()
	if p.kind < 6:
		for q: Patch in patches.values():
			if q == p or q.kind != p.kind or q.pool != p.pool or absf(q.pos.y - p.pos.y) > 0.9:
				continue
			var far: float = p.r + q.r + p.half.length() + q.half.length() + 0.4
			if Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length_squared() < far * far and p.near.size() < NEAR:
				p.near.append(q.slot)
				if q.near.size() < NEAR:
					q.near.append(p.slot)
					_write(q)
	_write(p)

## The hole with a way out whose edge is within reach of these feet, 0 = none.
func hole_near(feet: Vector3) -> int:
	var reach: float = float(Data.row("abilities", "hole").get("reach", 1.2))
	for p: Patch in patches.values():
		if p.kind == 6 and p.exit.is_finite() and absf(p.pos.y - feet.y) < 2.0 and Vector2(p.pos.x - feet.x, p.pos.z - feet.z).length() < p.r + reach - 0.1:
			return p.id
	return 0

func tick(dt: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("clock", ab.clock)
	for i: int in _top:
		var p: Patch = _by_slot[i]
		if p and p.dying and ab.clock > p.end + 0.05:
			_free(p)
	if _dirty:
		_dirty = false
		_tex.update(_img)
	domes.tick(dt)

func reset() -> void:
	for p: Patch in _by_slot:
		if p:
			_free(p)
	patches.clear()
	_top = 0
	domes.reset()
