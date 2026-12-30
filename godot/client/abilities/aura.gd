class_name SpellAura
extends Node3D
## The magic round my casting hand: what a spell looks like before it leaves. Forms are mixed per spell in data/spell_feel.json "auras"; `strength` 0..1
## is how much there is, so a charge or an upgrade is the same picture with more of it.

enum { TONGUE, ORB, ARC, RAY, GLINT, MIST, HALO }
const FORMS := {"tongue": TONGUE, "orb": ORB, "arc": ARC, "ray": RAY, "glint": GLINT, "mist": MIST, "halo": HALO}

var want: float = 0.0
var now: float = 0.0
var size: float = 1.0
var _id: String = ""
var _mesh := MultiMesh.new()
var _mat: ShaderMaterial

func setup(vfx: SpellVfx) -> void:
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_custom_data = true
	_mesh.mesh = QuadMesh.new()
	_mesh.instance_count = 40
	_mesh.visible_instance_count = 0
	_mat = vfx.material("hand_magic", 5)
	_mesh.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mesh
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	top_level = true # its transforms are data, they must not turn with the camera
	visible = false

## id = a row of "auras": {"tone": 0, "tongue": [how many, size], "orb": [1, 0.1], ...}
func wear(id: String) -> void:
	if id == _id:
		return
	_id = id
	now = 0.0
	var row: Dictionary = Data.row("spell_feel", "auras").get(id, {})
	var at: Array = row.get("at", [0.0, 0.05, -0.10])
	var mid := Vector3(at[0], at[1], at[2])
	var i: int = 0
	for form: String in ["halo", "ray", "tongue", "mist", "orb", "arc", "glint"]:
		if not row.has(form):
			continue
		var n: int = int(row[form][0])
		var s: float = float(row[form][1])
		for k: int in n:
			if i >= _mesh.instance_count:
				break
			var u: float = fposmod(k * 0.618 + 0.13, 1.0)
			var a: float = TAU * (k + 0.5) / n
			var p: Vector3 = mid
			var wide: float = s
			var high: float = s
			var tilt: float = 0.0
			match FORMS[form]:
				TONGUE, MIST: # all round the hand, leaning outwards, the tallest above
					p += Vector3(cos(a) * 0.062, sin(a) * 0.05 - 0.03, 0.02 * sin(a * 2.0))
					tilt = -cos(a) * 0.55
					high = s * (0.75 + 0.4 * u + 0.25 * maxf(0.0, sin(a)))
					wide = s * 0.62
				ARC:
					p += Vector3(cos(a), sin(a), 0.0) * 0.02
					tilt = a
					wide = s * 0.45
			_mesh.set_instance_transform(i, Transform3D(Basis(Vector3(wide, high, tilt), Vector3.UP, Vector3.BACK), p))
			_mesh.set_instance_custom_data(i, Color(FORMS[form], u, 0.0 if form in ["halo", "orb"] else u, 0))
			i += 1
	_mesh.visible_instance_count = i
	_mat.set_shader_parameter("tone", float(row.get("tone", 0)))

## palm = where the hand is, as the lens sees it.
func tick(dt: float, fov: float, palm: Vector3) -> void:
	now = lerpf(now, want, 1.0 - exp(-dt * (16.0 if want > now else 9.0)))
	visible = now > 0.02 and _mesh.visible_instance_count > 0
	if visible:
		_mat.set_shader_parameter("strength", now)
		_mat.set_shader_parameter("size", size)
		_mat.set_shader_parameter("view_fov", fov)
		_mat.set_shader_parameter("palm", palm)

func reset() -> void:
	want = 0.0
	now = 0.0
	visible = false
