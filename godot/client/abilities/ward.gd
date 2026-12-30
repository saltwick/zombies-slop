class_name WardView
extends Node3D
## Ward on this machine: the wall that somebody holds, who leans on it, the ring that tells me how much it is, feet that slide, and its three ends:
## let go, burst, thrown. The sim says how much weight there is ten times a second; where they press is seen here.

const SHIELD := SpellVfx.Pal8.SHIELD
const MANY := 4

class Wall:
	var id: int
	var pid: int
	var node := MeshInstance3D.new()
	var mat: ShaderMaterial
	var spikes := MeshInstance3D.new()
	var spiked: float = 0.0       # the width its spikes were made for
	var width: float
	var height: float
	var front: float
	var yaw: float
	var want: float               # yaw as the sim says it
	var k: float = 0.0
	var to_k: float = 0.0
	var t: float = 0.0
	var blow := Vector4(0, 1, 9, 0)
	var press: Dictionary = {}    # zombie id -> [x, y, how hard]
	var out: float = -1.0         # seconds since its end
	var how: String = ""
	var throw_k: float = 0.0
	var loop: int = 0
	var strain: int = 0
	var step: float = 0.0
	var last := Vector3.INF
	var slid: float = 0.0
	var used: bool = false

var ab: SpellCasting
var ctx
var walls: Array[Wall] = []
var _ring := MeshInstance3D.new()
var _ring_mat: ShaderMaterial
var _ring_on: float = 0.0
var _shake_t: float = 0.0
var _over: Array[int] = []       # the last wards that ended

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "Ward"
	var sheet: ArrayMesh = _sheet()
	var spike_mat: ShaderMaterial = ab.vfx.material("spike", 2)
	for i: int in MANY:
		var w := Wall.new()
		w.mat = ab.vfx.material("ward", 3)
		w.node.mesh = sheet
		w.node.material_override = w.mat
		w.spikes.material_override = spike_mat
		for n: MeshInstance3D in [w.node, w.spikes]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.extra_cull_margin = 8.0
			n.visible = false
			add_child(n)
		walls.append(w)
	_ring.mesh = QuadMesh.new()
	_ring_mat = ab.vfx.material("load_ring", 20)
	_ring.material_override = _ring_mat
	_ring.extra_cull_margin = 9999.0
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	ctx.on("ward", _on_ward)

static func _sheet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: int in 18:
		for x: int in 40:
			for q: Vector2 in [Vector2(x, y), Vector2(x + 1, y + 1), Vector2(x + 1, y), Vector2(x, y), Vector2(x, y + 1), Vector2(x + 1, y + 1)]:
				st.add_vertex(Vector3(q.x / 20.0 - 1.0, q.y / 18.0, 0.0))
	return st.commit()

func _spikes(w: Wall) -> void:
	if w.spiked == w.width:
		return
	w.spiked = w.width
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend: float = _bend()
	var n: int = roundi(w.width * 5.0)
	for i: int in n:
		var u: float = (i + 0.5) / n * 2.0 - 1.0
		var y: float = [0.45, 1.25, 0.85, 1.65, 1.05][i % 5] + 0.12 * sin(i * 2.7)
		var foot := Vector3(u * w.width * 0.5, y, -(w.front - bend * u * u))
		SpellShapes.shard(st, foot, Vector3(u * 0.45, 0.10 * sin(i * 1.9), -1.0).normalized(), 0.42 + 0.12 * sin(i * 4.1), 0.060, fposmod(i * 0.618, 1.0))
	st.generate_normals()
	w.spikes.mesh = st.commit()

static func _bend() -> float:
	return float(Data.row("abilities", "ward").get("bend", 0.5))

func of(id: int) -> Wall:
	for w: Wall in walls:
		if w.used and w.id == id and w.out < 0.0:
			return w
	return null

func raise(s: SpellShow) -> Wall:
	var w: Wall = null
	for q: Wall in walls:
		if not q.used or (w == null and q.out >= 0.0):
			w = q
			if not q.used:
				break
	if w == null:
		return null
	_free(w)
	w.used = true
	w.id = s.id
	w.pid = s.pid
	w.width = s.n("width", 5.0)
	w.height = s.n("height", 3.0)
	w.front = s.n("front", 1.5)
	w.yaw = ab.yaw_of(s.pid)
	w.want = w.yaw
	w.k = 0.0
	w.to_k = 0.0
	w.t = 0.0
	w.out = -1.0
	w.how = ""
	w.last = Vector3.INF
	w.slid = 0.0
	w.blow = Vector4(0, 1, 9, 0)
	w.press.clear()
	w.node.visible = true
	w.spikes.visible = s.row.has("spike_k") or s.row.get("spikes", false)
	if w.spikes.visible:
		_spikes(w)
	w.mat.set_shader_parameter("form", Vector4(w.width, w.height, w.front, _bend()))
	w.mat.set_shader_parameter("push", 0.0)
	w.mat.set_shader_parameter("gone", 0.0)
	w.loop = ab.loop("ward_loop", Vector3.INF if s.mine else ab.feet(s.pid), 0.8)
	w.strain = ab.loop("ward_strain", Vector3.INF if s.mine else ab.feet(s.pid), 0.0)
	var f: Vector3 = AbilityRules.look(w.yaw, 0.0)
	ab.vfx.whose(s.mine)
	ab.vfx.dust(ab.feet(s.pid) + f * w.front + Vector3.UP * 0.05, 1.2, Color("c9d8cc"), 7.0)
	return w

func _on_ward(e: Dictionary) -> void:
	var w: Wall = of(int(e.get("id", 0)))
	if w == null:
		var pid: int = int(e.get("pid", 0))
		for q: Wall in walls: # mine began before the sim gave it a number
			if q.used and q.pid == pid and q.out < 0.0:
				w = q
				break
		if w == null: # I joined while it stood. Not mine, and not one that is over: a last word about those may come after the end
			if pid == ctx.my_id or int(e.get("id", 0)) in _over:
				return
			var s := SpellShow.new()
			s.id = int(e.get("id", 0))
			s.pid = pid
			s.mine = pid == ctx.my_id
			s.row = Data.row("spells", "ward").duplicate()
			w = raise(s)
			if w == null:
				return
		w.id = int(e.get("id", 0))
	w.want = float(e.get("yaw", w.want))
	w.to_k = clampf(float(e.get("share", 0.0)), 0.0, 1.0)

## Stopped a blow or a gob of spit.
func block(w: Wall, from: Vector3) -> void:
	if w == null or not from.is_finite():
		return
	var feet: Vector3 = ab.feet(w.pid)
	var q: Vector3 = Basis(Vector3.UP, w.yaw).inverse() * (from - feet)
	var x: float = clampf(q.x, -w.width * 0.48, w.width * 0.48)
	w.blow = Vector4(x, clampf(q.y if q.y > 0.3 else 1.2, 0.4, w.height - 0.3), 0.0, 0.0)
	var at: Vector3 = _on(w, x, w.blow.y)
	ab.vfx.whose(w.pid == ctx.my_id)
	ab.vfx.sparks(at, 0.5, SHIELD, 8.0, Basis(Vector3.UP, w.yaw) * Vector3(0, 0, -1), 0.03)
	ab.vfx.glow(at, 0.7, SHIELD, 0.16, 0.4)
	ab.sound("ward_block", at, 0.8, randf_range(0.92, 1.1))
	if w.pid == ctx.my_id:
		ctx.player.shake(0.10)

func _on(w: Wall, x: float, y: float) -> Vector3:
	var u: float = x / (w.width * 0.5)
	return ab.feet(w.pid) + Basis(Vector3.UP, w.yaw) * Vector3(x, y, -(w.front - _bend() * u * u))

## how: let_go, burst, down, throw
func finish(w: Wall, how: String, k: float = 0.0) -> void:
	if w == null or w.out >= 0.0:
		return
	w.out = 0.0
	w.how = how
	_over.append(w.id)
	if _over.size() > 16:
		_over.pop_front()
	w.throw_k = k
	ab.loop_end(w.loop)
	ab.loop_end(w.strain)
	w.loop = 0
	w.strain = 0
	w.spikes.visible = false
	var v: SpellVfx = ab.vfx
	var mine: bool = w.pid == ctx.my_id
	v.whose(mine)
	if not ab.feet(w.pid).is_finite():
		_free(w)
		return
	var mid: Vector3 = _on(w, 0.0, 1.3)
	var f: Vector3 = AbilityRules.look(w.yaw, 0.0)
	match how:
		"burst": # it goes like a window
			for i: int in v.count(46.0):
				var at: Vector3 = _on(w, randf_range(-0.48, 0.48) * w.width, randf_range(0.2, 0.95) * w.height)
				v.chip(at, -f * randf_range(0.5, 3.5) + SpellVfx._ball() * 2.2 + Vector3.UP * 1.5, randf_range(0.06, 0.17), Color("8df5c8").lerp(Color("fff0c0"), randf()), randf_range(0.9, 1.7), ab.feet(w.pid).y, 1.8, 0.75)
			v.glow(mid, 2.8, SHIELD, 0.2, 0.5)
			v.sparks(mid, 1.6, SHIELD, 16.0)
			v.lamp(mid, SHIELD, 3.0, 8.0, 0.3, 2.0)
			ab.sound("ward_burst", mid)
			ab.shake(mid, 0.55, 12.0)
		"throw":
			v.mark(SpellVfx.Mark.FRONT, SHIELD, ab.feet(w.pid) + f * (w.front + 1.0), 3.0 + 2.5 * k, 0.45)
			v.dust(ab.feet(w.pid) + f * w.front + Vector3.UP * 0.1, 1.6 + 1.6 * k, Color("d9cbb4"), 14.0)
			v.stars(mid + f, 1.2 + k, SHIELD, 8.0 + 8.0 * k, 0.14)
			v.lamp(mid, SHIELD, 3.5, 9.0, 0.3, 2.0)
			ab.words.say(mid + f * 1.6 + Vector3.UP * 0.9, Data.text("spells.no_you"), Color("dcfff1"), 1.0 + 0.5 * k, 0.8, "", Color("62f0b4"))
			ab.sound("ward_throw", mid)
			ab.shake(mid, 0.3 + 0.5 * k, 14.0)
		_:
			ab.sound("ward_end", Vector3.INF if mine else mid, 0.8)

func _free(w: Wall) -> void:
	w.used = false
	w.node.visible = false
	w.spikes.visible = false
	w.loop = ab.loop_end(w.loop)
	w.strain = ab.loop_end(w.strain)

## Who leans on it, and where.
func _lean(w: Wall, feet: Vector3, dt: float) -> void:
	var back: Basis = Basis(Vector3.UP, w.yaw).inverse()
	var bend: float = _bend()
	for id: int in w.press:
		w.press[id][3] = 0.0
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		if absf(z.pos.y - feet.y) > 2.0 or z.pos.distance_squared_to(feet) > 40.0:
			continue
		var q: Vector3 = back * (z.pos - feet)
		if absf(q.x) > w.width * 0.5 + 0.2 or q.z > 0.2:
			continue
		var u: float = q.x / (w.width * 0.5)
		var gap: float = -q.z - (w.front - bend * u * u) - minf(z.radius, 1.2) * 0.8
		if gap > 0.75:
			continue
		if not w.press.has(id):
			w.press[id] = [q.x, 1.0, 0.0, 0.0]
		var p: Array = w.press[id]
		p[0] = lerpf(p[0], q.x, minf(1.0, dt * 12.0))
		p[1] = z.height * z.scale * (0.62 + 0.06 * sin(ab.clock * 7.0 + id))
		p[3] = clampf(1.0 - gap / 0.75, 0.0, 1.0) * clampf(0.6 + z.radius * 0.6, 0.7, 1.5)
	var all: Array = []
	for id: int in w.press.keys():
		var p: Array = w.press[id]
		p[2] = lerpf(p[2], p[3], minf(1.0, dt * 9.0))
		if p[2] < 0.02 and p[3] <= 0.0:
			w.press.erase(id)
		else:
			all.append(Vector4(p[0], p[1], p[2], fposmod(id * 0.618, 1.0)))
	all.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z > b.z)
	all.resize(8)
	for i: int in 8:
		if all[i] == null:
			all[i] = Vector4.ZERO
	w.mat.set_shader_parameter("press", all)

func _feet(w: Wall, feet: Vector3, dt: float) -> void:
	var f: Vector3 = AbilityRules.look(w.yaw, 0.0)
	var back: float = 0.0
	if w.last.is_finite():
		back = -(feet - w.last).dot(f) / maxf(dt, 0.001)
	w.last = feet
	if w.k < 0.12:
		return
	ab.vfx.whose(w.pid == ctx.my_id)
	w.step -= dt
	if w.step <= 0.0: # heels in the ground
		w.step = lerpf(0.22, 0.07, w.k)
		var side := Vector3(-f.z, 0.0, f.x) * (0.17 if randf() < 0.5 else -0.17)
		var y: float = ctx.grid.floor_at(feet + Vector3.UP * 0.3)
		var at := Vector3(feet.x, y + 0.05, feet.z) + side - f * 0.2
		ab.vfx.bit(SpellVfx.SMOKE, 0, at, -f * (0.8 + 1.6 * w.k) + Vector3.UP * 0.35, 0.10, 0.34 + 0.3 * w.k, 0.7, 0.3, 2.0, 1.0, Color(0.46, 0.40, 0.33, 0.5), 1.0)
		if w.k > 0.35:
			ab.vfx.chip(at, -f * randf_range(1.0, 2.6) + Vector3.UP * randf_range(1.0, 2.2), 0.045, Color("6b5344"), 0.7, y)
	if back > 0.25:
		w.slid += back * dt
		if w.slid > 0.4:
			w.slid = 0.0
			for s: float in [-0.17, 0.17]:
				ab.vfx.mark(SpellVfx.Mark.CRACK, SHIELD, Vector3(feet.x, feet.y, feet.z) + Vector3(-f.z, 0.0, f.x) * s, 0.34, 4.0, Vector3.UP, Color(0, 0, 0))

func tick(dt: float) -> void:
	var mine: Wall = null
	for w: Wall in walls:
		if not w.used:
			continue
		w.t += dt
		w.blow.z += dt
		var feet: Vector3 = ab.feet(w.pid)
		if not feet.is_finite() or w.t > 120.0:
			_free(w)
			continue
		if w.out >= 0.0:
			w.out += dt
			var secs: float = {"burst": 0.12, "throw": 0.34}.get(w.how, 0.22)
			var e: float = w.out / secs
			if e >= 1.0:
				_free(w)
				continue
			w.mat.set_shader_parameter("gone", e if w.how != "throw" else e * e)
			w.mat.set_shader_parameter("push", (1.0 - pow(1.0 - e, 2.0)) * (2.2 + 2.5 * w.throw_k) if w.how == "throw" else 0.0)
			w.mat.set_shader_parameter("grow", 1.0 if w.how in ["burst", "throw"] else 1.0 - 0.5 * e)
			continue
		var own: bool = w.pid == ctx.my_id
		w.yaw = lerp_angle(w.yaw, w.want, SpellSchool.damp(16.0, dt))
		w.k = lerpf(w.k, w.to_k, SpellSchool.damp(9.0, dt))
		w.node.transform = Transform3D(Basis(Vector3.UP, w.yaw), feet)
		w.mat.set_shader_parameter("grow", SpellSchool.pop(w.t / 0.24))
		w.mat.set_shader_parameter("load", w.k)
		w.mat.set_shader_parameter("blow", w.blow)
		w.mat.set_shader_parameter("own", 1.0 if own and not ctx.player.free_cam else 0.0)
		if w.spikes.visible:
			w.spikes.transform = w.node.transform
			w.spikes.set_instance_shader_parameter("grow_", SpellSchool.smooth((w.t - 0.1) / 0.2))
			w.spikes.set_instance_shader_parameter("kick_", w.k)
		_lean(w, feet, dt)
		_feet(w, feet, dt)
		if ctx.audio:
			ctx.audio.level(w.loop, 0.75, 1.0 + 0.10 * w.k)
			ctx.audio.level(w.strain, clampf((w.k - 0.10) * 1.5, 0.0, 1.0), 0.85 + 0.45 * w.k)
			if not own:
				ab.loop_at(w.loop, feet)
				ab.loop_at(w.strain, feet)
		if own:
			mine = w
	_ring_on = move_toward(_ring_on, 1.0 if mine and not ctx.player.free_cam else 0.0, dt * 7.0)
	_ring.visible = _ring_on > 0.0
	if _ring.visible:
		_ring.global_position = ctx.camera.global_transform * Vector3(0, 0, -1)
		_ring_mat.set_shader_parameter("show_", _ring_on)
		if mine:
			_ring_mat.set_shader_parameter("k", mine.k)
	if mine and mine.k > 0.25:
		_shake_t -= dt
		if _shake_t <= 0.0:
			_shake_t = 0.09
			ctx.player.shake(0.02 + 0.06 * mine.k * mine.k)

func reset() -> void:
	for w: Wall in walls:
		_free(w)
	_over.clear()
	_ring_on = 0.0
	_ring.visible = false
