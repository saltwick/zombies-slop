class_name WaveMesh
extends MeshInstance3D
## The rolling wall of water of a surge with shape "wave", as wide as the room. All movement is in assets/shaders/surge.gdshader, this only tells it how far it has come,
## and throws spray off the crest.

const ACROSS := 26
const SPRAY := 0.05

var zone: SurgeZone
var ctx: Ctx
var _m: ShaderMaterial
var _spray: float = 0.0

static func of(c: Ctx, z: SurgeZone) -> WaveMesh:
	var w := WaveMesh.new()
	w.ctx = c
	w.zone = z
	w._build()
	return w

func _build() -> void:
	var r: Dictionary = zone.row
	var speed: float = r["speed"]
	var rise: float = float(r["rise"]) * speed
	var fall: float = float(r["fall"]) * speed
	var rows: Array[Vector2] = [Vector2(0, 0), Vector2(0, 1)]      # (metres behind the front, foot or surface)
	for i: int in range(1, 6):
		rows.append(Vector2(rise * i / 5.0, 1))
	for i: int in range(1, 7):
		rows.append(Vector2(rise + fall * i / 6.0, 1))
	for i: int in range(1, 17):
		rows.append(Vector2(rise + fall + float(r["drain"]) * speed * i / 16.0, 1))
	var v: PackedVector3Array = []
	var ix: PackedInt32Array = []
	for y: int in rows.size():
		for x: int in ACROSS + 1:
			v.append(Vector3(float(x) / ACROSS, rows[y].y, rows[y].x))
			if y > 0 and x > 0:
				var k: int = v.size() - 1
				ix.append_array([k, k - 1, k - ACROSS - 1, k - 1, k - ACROSS - 2, k - ACROSS - 1])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = m
	_m = ctx.world.mats.make("surge")
	var from: Vector3 = zone.point(0.0, 0.0)
	_m.set_shader_parameter("origin", from)
	_m.set_shader_parameter("run", Vector3(zone.dir.x, 0, zone.dir.y))
	_m.set_shader_parameter("across", zone.point(0.0, 1.0) - from)
	_m.set_shader_parameter("span", zone.long)
	for k: String in ["speed", "rise", "fall", "drain", "crest", "flood"]:
		_m.set_shader_parameter(k, float(r[k]))
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(zone.rect.position.x, zone.y - 4.0, zone.rect.position.y), Vector3(zone.rect.size.x, 9.0, zone.rect.size.y))
	visible = false

## t: seconds since it started.
func roll(t: float, dt: float) -> void:
	visible = t >= 0.0 and t < zone.total()
	if not visible:
		return
	var front: float = t * float(zone.row["speed"])
	_m.set_shader_parameter("front", front)
	_spray -= dt
	if _spray > 0.0 or ctx.fx == null or front > zone.long + 3.0:
		return
	_spray = SPRAY
	var hit: bool = front > zone.long - 1.0                        # it breaks against the far wall
	for i: int in 2:
		var at: Vector3 = zone.point(minf(front + 0.6, zone.long - 0.3), randf())
		at.y += float(zone.row["crest"]) * (1.0 if not hit else randf_range(0.7, 1.4))
		ctx.fx.burst(at, Color("#e6fcfd"), 9 if hit else 6, 5.5, 0.09)
		if hit or i == 0:
			ctx.fx.smoke(at, Color("#eefdff"), 1, 0.7, 0.7)
