class_name SteamView
extends Node3D
## A room behind glass that fills with steam: panes (map edges with look "glass"), benches along its walls, the stove in the corner, the steam itself.

const PUFFS := 30
const WOOD := Color("#b9855a")
const DARK := Color("#7a523a")
const IRON := Color("#4a4048")

var ctx: Ctx
var zone: SurgeZone
var thick: float = 0.0                 # 0..1 how full it is right now
var stove := Vector3.ZERO
var _glass: ShaderMaterial
var _cloud: MultiMeshInstance3D
var _m: ShaderMaterial
var _hiss: float = 0.0

static func of(c: Ctx, z: SurgeZone) -> SteamView:
	var v := SteamView.new()
	v.ctx = c
	v.zone = z
	v._build()
	return v

func _build() -> void:
	var bits := FunBlocks.new()
	_furnish(bits)
	_glass = panes(self, ctx.world.mats, bits, ctx.grid.map.get("edges", []), "glass", zone.rect.grow(0.2))
	add_child(bits.commit(ctx.world.mats))
	_cloud = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = PUFFS
	for i: int in PUFFS:
		mm.set_instance_custom_data(i, Color(WorldShell.hash01(i, 1), WorldShell.hash01(i, 2), WorldShell.hash01(i, 3), WorldShell.hash01(i, 4)))
	_cloud.multimesh = mm
	_m = ctx.world.mats.make("steam", false)
	_m.set_shader_parameter("low", Vector3(zone.rect.position.x, zone.y, zone.rect.position.y))
	_m.set_shader_parameter("size", Vector3(zone.rect.size.x, 3.2, zone.rect.size.y))
	_cloud.material_override = _m
	_cloud.custom_aabb = AABB(Vector3(zone.rect.position.x, zone.y, zone.rect.position.y), Vector3(zone.rect.size.x, 3.6, zone.rect.size.y))
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud.visible = false
	add_child(_cloud)

## Along every side that is rock: a bench too shallow to be in anybody's way. The first corner gets the stove.
func _furnish(b: FunBlocks) -> void:
	var y: float = zone.y
	var n := Vector2i(roundi(zone.rect.size.x * 0.5), roundi(zone.rect.size.y * 0.5))
	for x: int in n.x:
		for z: int in n.y:
			var c := Vector3(zone.rect.position.x + x * 2.0 + 1.0, y, zone.rect.position.y + z * 2.0 + 1.0)
			var shut: Array[Vector3] = []
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				if ctx.grid.node_at(c + d * 2.0) < 0 and not zone.rect.has_point(Vector2(c.x + d.x * 2.0, c.z + d.z * 2.0)):
					shut.append(d)
			if shut.size() >= 2 and stove == Vector3.ZERO:
				stove = c + (shut[0] + shut[1]) * 0.68
				_stove(b)
				continue
			for d: Vector3 in shut:
				var turn := Basis(Vector3.UP, atan2(d.x, d.z))
				for k: int in 3:
					b.box(Vector3(1.96, 0.05, 0.1), c + turn * Vector3(0, 0.46, 0.66 + k * 0.13), WOOD, turn)
				b.box(Vector3(1.9, 0.4, 0.06), c + turn * Vector3(0, 0.22, 0.72), DARK, turn)
				b.box(Vector3(1.96, 0.1, 0.05), c + turn * Vector3(0, 0.92, 0.96), WOOD, turn)

func _stove(b: FunBlocks) -> void:
	b.box(Vector3(0.6, 0.62, 0.6), stove + Vector3(0, 0.36, 0), IRON)
	b.box(Vector3(0.66, 0.06, 0.66), stove + Vector3(0, 0.66, 0), DARK)
	b.box(Vector3(0.34, 0.2, 0.62), stove + Vector3(0, 0.34, 0), Color("#ff8a3c"))
	b.box(Vector3(0.62, 0.2, 0.34), stove + Vector3(0, 0.34, 0), Color("#ff8a3c"))
	for i: int in 9:
		b.box(Vector3.ONE * (0.15 + 0.05 * (i % 3)), stove + Vector3(((i % 3) - 1) * 0.18, 0.75 + (0.09 if i == 4 else 0.0), (i / 3 - 1) * 0.18), Color("#8d8a92"), Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.3))
	b.pipe(stove + Vector3(0, 0.7, 0), stove + Vector3(0, 3.3, 0), 0.07, Color("#ff6a4a"))

## A steam room gets its own material for condensation. Static galleries share one batch.
static func panes(parent: Node3D, mats: WorldMats, b: FunBlocks, edges: Array, look: String, near := Rect2()) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any: bool = false
	for e: Dictionary in edges:
		if str(e.get("look", "")) != look:
			continue
		var l: Array = e["line"]
		var y: float = float(e["y"])
		var h: float = float(e["h"])
		var p := Vector3(float(l[0]) * 2.0, y, float(l[1]) * 2.0)
		var q := Vector3(float(l[2]) * 2.0, y, float(l[3]) * 2.0)
		if near.has_area() and (not near.has_point(Vector2(p.x, p.z)) or not near.has_point(Vector2(q.x, q.z))):
			continue
		any = true
		var d: Vector3 = (q - p).normalized()
		var long: float = p.distance_to(q)
		st.set_normal(d.cross(Vector3.UP))
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(k.x * long + p.x + p.z, k.y * h))
			st.add_vertex(p + d * k.x * long + Vector3.UP * k.y * h)
		var turn := Basis(Vector3.UP, atan2(-d.z, d.x))
		var mid: Vector3 = (p + q) * 0.5
		var divisions: int = ceili(long / 4.0)
		for i: int in divisions + 1:
			var o: Vector3 = p.lerp(q, float(i) / divisions)
			b.box(Vector3(0.12, h, 0.12), o + Vector3.UP * h * 0.5, DARK)
		b.box(Vector3(long, 0.12, 0.1), mid + Vector3.UP * 0.06, DARK, turn)
		b.box(Vector3(long, 0.12, 0.1), mid + Vector3.UP * (h - 0.06), DARK, turn)
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var glass := mats.make("steam_glass")
	mi.material_override = glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return glass

## a: what the surge does, t: seconds since then.
func steam(a: String, t: float, dt: float) -> void:
	var want: float = 0.0
	if a == "warn":
		want = 0.12
	elif a == "go":
		want = 1.0 if t < float(zone.row["secs"]) - 0.3 else 0.0
	thick = move_toward(thick, want, dt * (1.6 if want > thick else 1.0 / float(zone.row["clear"])))
	_cloud.visible = thick > 0.01
	_m.set_shader_parameter("thick", thick)
	if _glass:
		_glass.set_shader_parameter("fog", thick)
	_hiss -= dt
	if a in ["warn", "go"] and want > 0.0 and _hiss <= 0.0 and ctx.fx:
		_hiss = 0.12
		ctx.fx.smoke(stove + Vector3.UP * 0.95, Color("#fff3e2"), 2 if a == "warn" else 3, 0.25, 0.8)
