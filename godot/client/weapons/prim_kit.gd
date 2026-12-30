class_name PrimKit
extends RefCounted
## Bakes simple coloured shapes into one mesh. For things that have no model yet: projectiles, shells, a gun of last resort.

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func add(mesh: PrimitiveMesh, c: Color, at: Transform3D) -> PrimKit:
	var a: Array = mesh.get_mesh_arrays()
	var base: int = _v.size()
	var nb: Basis = at.basis.inverse().transposed()
	var c_lin: Color = c.srgb_to_linear()
	for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
		_v.append(at * p)
		_c.append(c_lin)
	for p: Vector3 in a[Mesh.ARRAY_NORMAL]:
		_n.append((nb * p).normalized())
	for k: int in a[Mesh.ARRAY_INDEX]:
		_i.append(base + k)
	return self

static func _at(x: float, y: float, z: float, rot: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled_local(size), Vector3(x, y, z))

func box(c: Color, x: float, y: float, z: float, w: float, h: float, l: float, rot: Vector3 = Vector3.ZERO) -> PrimKit:
	var m := BoxMesh.new()
	m.size = Vector3(w, h, l)
	return add(m, c, _at(x, y, z, rot))

## Cylinder along z.
func tube(c: Color, x: float, y: float, z: float, r: float, l: float, r2: float = -1.0, sides: int = 12) -> PrimKit:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if r2 < 0.0 else r2
	m.height = l
	m.radial_segments = sides
	m.rings = 0
	return add(m, c, _at(x, y, z, Vector3(-PI / 2.0, 0.0, 0.0)))

func ball(c: Color, x: float, y: float, z: float, w: float, h: float = -1.0, l: float = -1.0) -> PrimKit:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 12
	m.rings = 6
	return add(m, c, _at(x, y, z, Vector3.ZERO, Vector3(w, w if h < 0.0 else h, w if l < 0.0 else l)))

## Ring around the z axis.
func ring(c: Color, x: float, y: float, z: float, r: float, thick: float) -> PrimKit:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 18
	m.ring_segments = 6
	return add(m, c, _at(x, y, z, Vector3(PI / 2.0, 0.0, 0.0)))

func mesh(material: Material) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, material)
	return out

func node(material: Material, name: String = "part") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(material)
	m.name = name
	return m

static func paint(unlit: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	m.metallic = 0.1
	if unlit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
