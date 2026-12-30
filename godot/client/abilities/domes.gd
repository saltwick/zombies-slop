class_name SpellDomes
extends Node3D
## Bubbles: the dome that stands, the electric and the burning one, and the hamster ball that rolls round somebody.

const SHIELD := SpellVfx.Pal8.SHIELD
const MANY := 10

class Dome:
	var node := MeshInstance3D.new()
	var thorns := MeshInstance3D.new()
	var spiky: bool = false
	var id: int = 0
	var pos: Vector3
	var r: float = 3.0
	var follow: int = 0
	var t: float = 0.0
	var end: float = 0.0          # clock
	var most: float = 1.0
	var hits: float = 1.0
	var hit := Vector4(0, 1, 0, 9)
	var roll := Basis.IDENTITY
	var last := Vector3.INF
	var charge: float = 0.0
	var dying: float = -1.0

var ab: SpellCasting
var ctx
var _mat: ShaderMaterial
var _d: Array[Dome] = []

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "Domes"
	_mat = ab.vfx.material("dome", 3)
	var thorn_mat: ShaderMaterial = ab.vfx.material("spike", 2)
	var thorns: ArrayMesh = _thorns()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	for i: int in MANY:
		var d := Dome.new()
		d.node.mesh = ball
		d.node.material_override = _mat
		d.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.node.visible = false
		add_child(d.node)
		d.thorns.mesh = thorns
		d.thorns.material_override = thorn_mat
		d.thorns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.thorns.visible = false
		add_child(d.thorns)
		_d.append(d)
	ctx.on("dome", _on_blow)

## Spikes all over a dome of radius 1, evenly spread.
static func _thorns() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 58:
		var y: float = 0.06 + 0.92 * (i + 0.5) / 58.0
		var a: float = i * 2.39996
		var f: float = sqrt(1.0 - y * y)
		var d := Vector3(cos(a) * f, y, sin(a) * f)
		SpellShapes.shard(st, d * 0.985, d, 0.13 + 0.05 * sin(i * 3.3), 0.022, fposmod(i * 0.618, 1.0))
	st.generate_normals()
	return st.commit()

func find(id: int) -> Dome:
	for d: Dome in _d:
		if d.id == id and id != 0:
			return d
	return null

## The ball somebody drives, null = none.
func ball_of(pid: int) -> Dome:
	for d: Dome in _d:
		if d.id != 0 and d.follow == pid and d.dying < 0.0:
			return d
	return null

func put(e: Dictionary, kind: String) -> void:
	var d: Dome = find(int(e.get("id", 0)))
	if d == null:
		for q: Dome in _d:
			if q.id == 0:
				d = q
				break
		if d == null:
			return
		d.id = int(e.get("id", 0))
		d.t = 0.0
		d.hit = Vector4(0, 1, 0, 9)
		d.roll = Basis.IDENTITY
		d.last = Vector3.INF
		d.dying = -1.0
		d.most = maxf(1.0, float(e.get("full", e.get("hits", 16))))
		d.spiky = e.get("spikes", false)
		if ab.vfx.near(e["pos"]):
			ab.vfx.whose(int(e.get("by", 0)) == ctx.my_id)
			ab.vfx.mark(SpellVfx.Mark.FRONT, SHIELD, e["pos"], float(e.get("r", 3.0)) * 1.25, 0.4)
			for i: int in ab.vfx.count(10.0): # small ones that did not make it
				var b: Vector3 = SpellVfx._ball()
				ab.vfx.bit(SpellVfx.BUBBLE, SHIELD, (e["pos"] as Vector3) + Vector3(b.x, absf(b.y) + 0.2, b.z) * float(e.get("r", 3.0)) * 0.9, Vector3(b.x, 0.8, b.z), 0.05, randf_range(0.10, 0.24), randf_range(0.9, 1.7), 0.5, 0.8)
	d.pos = e["pos"]
	d.r = float(e.get("r", 3.0))
	d.follow = int(e.get("follow", 0))
	d.hits = float(e.get("hits", d.most))
	d.end = ab.clock + (float(e["ttl"]) if float(e.get("ttl", -1.0)) >= 0.0 else 9999.0)
	_charge(d, kind)
	d.node.visible = true

func _charge(d: Dome, kind: String) -> void:
	d.charge = {"tesla_dome": 1.0, "flame_dome": 2.0}.get(kind, 0.0)

func change(id: int, kind: String) -> void:
	var d: Dome = find(id)
	if d:
		_charge(d, kind)
		d.hit = Vector4(0, 1, 0, 0)

func end(id: int) -> void:
	var d: Dome = find(id)
	if d and d.dying < 0.0:
		d.dying = 0.16
		if ctx.fx:
			var mid: Vector3 = d.node.position + Vector3.UP
			var v: SpellVfx = ab.vfx
			v.whose(d.follow == ctx.my_id or d.follow == 0)
			v.mark(SpellVfx.Mark.FRONT, SHIELD, d.node.position, d.r * 1.3, 0.35)
			v.glow(mid, d.r * 1.2, SHIELD, 0.16, 0.35)
			for i: int in v.count(26.0): # drops of soap all the way round
				var b: Vector3 = SpellVfx._ball()
				b.y = absf(b.y)
				v.bit(SpellVfx.SPARK, SHIELD, d.node.position + b * d.r, b * randf_range(1.0, 3.5) + Vector3.UP, 0.05, 0.02, randf_range(0.4, 0.8), -6.0, 1.0, 2.6, Color.WHITE, 0.4)
				if i % 3 == 0:
					v.bit(SpellVfx.BUBBLE, SHIELD, d.node.position + b * d.r * 0.9, b * 0.8 + Vector3.UP * 0.5, 0.06, randf_range(0.1, 0.22), randf_range(0.7, 1.4), 0.4, 0.8)
		ab.words.say(d.node.position + Vector3.UP * 2.2, Data.text("spells.bubble_pop"), Color("dcfff1"), 0.9, 0.5)

func _on_blow(e: Dictionary) -> void:
	var d: Dome = find(int(e.get("id", 0)))
	if d == null:
		return
	d.hits = float(e.get("hits", d.hits))
	var dir: Vector3 = (e.get("pos", d.pos) as Vector3) - d.node.position
	d.hit = Vector4(dir.x / d.r, dir.y / 3.0, dir.z / d.r, 0.0)
	ab.sound("bubble_impact", e.get("pos", d.pos), 0.6, 0.9 + 0.3 * d.hits / d.most)
	var at: Vector3 = d.node.position + Vector3(dir.x, clampf(dir.y, 0.6, 2.2), dir.z)
	if ab.vfx.near(at, 30.0):
		ab.vfx.whose(d.follow == ctx.my_id)
		ab.vfx.sparks(at, 0.35, SHIELD, 5.0, Vector3(dir.x, 0, dir.z).normalized(), 0.028)

func tick(dt: float) -> void:
	for d: Dome in _d:
		if d.id == 0:
			continue
		d.t += dt
		d.hit.w += dt
		var n: MeshInstance3D = d.node
		var high: float = float(Data.row("abilities", "dome").get("height", 3.0))
		var size := Vector3(d.r, high, d.r)
		var at: Vector3 = d.pos
		if d.follow != 0:
			at = ab.feet(d.follow)
			if not at.is_finite():
				at = d.pos
			var way: Vector3 = at - d.last if d.last.is_finite() else Vector3.ZERO
			d.last = at
			var flat := Vector3(way.x, 0.0, way.z)
			var l: float = flat.length()
			size = Vector3.ONE * minf(d.r, 1.75) # a ball that rolls has to fit through the doors
			if l > 0.0005 and l < 3.0:
				d.roll = Basis(flat.cross(Vector3.DOWN).normalized(), l / size.x) * d.roll
			at.y += size.y * 0.98 - 0.12
		var k: float = SpellSchool.pop(d.t / 0.28)
		if d.dying >= 0.0:
			d.dying -= dt
			k = 1.0 + (0.16 - d.dying) * 1.6
			if d.dying <= 0.0:
				d.id = 0
				n.visible = false
				d.thorns.visible = false
				continue
		n.transform = Transform3D((d.roll.orthonormalized() if d.follow != 0 else Basis.IDENTITY).scaled(size * maxf(0.01, k)), at)
		d.thorns.visible = d.spiky and d.dying < 0.0
		if d.thorns.visible:
			d.thorns.transform = n.transform
			d.thorns.set_instance_shader_parameter("grow_", SpellSchool.smooth((d.t - 0.12) / 0.25))
			d.thorns.set_instance_shader_parameter("kick_", exp(-d.hit.w * 5.0))
		n.set_instance_shader_parameter("age", d.t)
		n.set_instance_shader_parameter("left", 0.0 if d.dying >= 0.0 else d.end - ab.clock)
		n.set_instance_shader_parameter("charge", d.charge)
		n.set_instance_shader_parameter("worn", clampf(1.0 - d.hits / d.most, 0.0, 1.0))
		n.set_instance_shader_parameter("hit", d.hit)
		n.set_instance_shader_parameter("ball", 1.0 if d.follow != 0 else 0.0)

func reset() -> void:
	for d: Dome in _d:
		d.id = 0
		d.node.visible = false
		d.thorns.visible = false
