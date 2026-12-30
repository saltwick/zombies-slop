class_name ToyCrowd
extends MultiMeshInstance3D
## Many copies of one small toy in one draw call. begin(), put() for each, done().

var n: int = 0
var most: int = 0

static func make(mesh: Mesh, count: int) -> ToyCrowd:
	var c := ToyCrowd.new()
	c.most = count
	c.multimesh = MultiMesh.new()
	c.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	c.multimesh.mesh = mesh
	c.multimesh.instance_count = count
	c.multimesh.visible_instance_count = 0
	c.multimesh.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000)) # they are all over the map
	c.visible = false
	return c

func begin() -> void:
	n = 0

func put(x: Transform3D) -> void:
	if n < most:
		multimesh.set_instance_transform(n, x)
		n += 1

func done() -> void:
	if multimesh.visible_instance_count != n:
		multimesh.visible_instance_count = n
	visible = n > 0
