class_name FunBlocks
extends RefCounted
## Small things made of boxes and pipes, with the light and the shader of the models. For what is the length of something on the map and so cannot be a model.

var _st := SurfaceTool.new()

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

## `cuts`: slices along x, for boxes a shader bends.
func box(size: Vector3, at: Vector3, color: Color, turn: Basis = Basis.IDENTITY, cuts: int = 1) -> void:
	var c: Color = color.srgb_to_linear()
	var h: Vector3 = size * 0.5
	for i: int in cuts:
		var a: float = lerpf(-h.x, h.x, float(i) / cuts)
		var b: float = lerpf(-h.x, h.x, float(i + 1) / cuts)
		_face([Vector3(a, h.y, h.z), Vector3(b, h.y, h.z), Vector3(b, h.y, -h.z), Vector3(a, h.y, -h.z)], Vector3.UP, c, at, turn)
		_face([Vector3(a, -h.y, -h.z), Vector3(b, -h.y, -h.z), Vector3(b, -h.y, h.z), Vector3(a, -h.y, h.z)], Vector3.DOWN, c, at, turn)
		_face([Vector3(a, -h.y, h.z), Vector3(b, -h.y, h.z), Vector3(b, h.y, h.z), Vector3(a, h.y, h.z)], Vector3.BACK, c, at, turn)
		_face([Vector3(b, -h.y, -h.z), Vector3(a, -h.y, -h.z), Vector3(a, h.y, -h.z), Vector3(b, h.y, -h.z)], Vector3.FORWARD, c, at, turn)
	_face([Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)], Vector3.RIGHT, c, at, turn)
	_face([Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)], Vector3.LEFT, c, at, turn)

func pipe(a: Vector3, b: Vector3, r: float, color: Color, sides: int = 8) -> void:
	var c: Color = color.srgb_to_linear()
	var d: Vector3 = (b - a).normalized()
	var u: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = d.cross(u)
	for i: int in sides:
		var n0: Vector3 = u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var n1: Vector3 = u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		_face([a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r], (n0 + n1).normalized(), c, Vector3.ZERO, Basis.IDENTITY)

func _face(p: Array[Vector3], n: Vector3, c: Color, at: Vector3, turn: Basis) -> void:
	_st.set_normal(turn * n)
	_st.set_color(c)
	var turned: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0 # Godot's front side runs clockwise
	for i: int in ([0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]):
		_st.add_vertex(at + turn * p[i])

## `shader` other than prop: something that moves.
func commit(mats: WorldMats, shader: String = "prop") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	var m: ShaderMaterial = mats.make(shader)
	m.set_shader_parameter("use_vertex_color", 1.0)
	mi.material_override = m
	mi.visibility_range_end = 60.0
	return mi
