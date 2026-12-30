class_name PuffMesh
extends RefCounted
## One mesh full of soft lumps that the graphics card blows along a path: flames, water, fart gas. The script sets a handful of numbers per
## stream and frame, however many lumps fly. See shaders/puff.gdshader for what the instance uniforms mean.

const SHADER := preload("res://client/toys/shaders/puff.gdshader")

static func build(n: int, stream: bool = false, soft: bool = false) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 7
	ball.rings = 4
	var a: Array = ball.get_mesh_arrays()
	if soft:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(2, 2)
		a = sheet.get_mesh_arrays()
	var v := PackedVector3Array()
	var c := PackedFloat32Array()
	var ix := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	if stream:
		# One skin under the spray. A negative seed identifies its fixed stations.
		Trail.mark("building curved jet")
		const SIDES := 12
		const STEPS := 36
		for i: int in STEPS + 1:
			for j: int in SIDES:
				var a0: float = j * TAU / SIDES
				var p0: int = i * SIDES + j
				var p1: int = i * SIDES + (j + 1) % SIDES
				v.append(Vector3(cos(a0), sin(a0), 0))
				c.append_array([float(i) / STEPS, -1.0, a0, 0.0])
				if i < STEPS:
					ix.append_array([p0, p1, p0 + SIDES, p1, p1 + SIDES, p0 + SIDES])
	for i: int in n:
		var base: int = v.size()
		var r := [float(i) / n, rng.randf(), rng.randf(), rng.randf()]
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			v.append(p)
			c.append_array(r)
		for k: int in a[Mesh.ARRAY_INDEX]:
			ix.append(base + k)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = v
	out[Mesh.ARRAY_CUSTOM0] = c
	out[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

static func material(low: Color, high: Color, alpha: float, smoky: Color = Color(0, 0, 0, 0)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("high", high)
	m.set_shader_parameter("strength", alpha)
	m.set_shader_parameter("smoky", smoky)
	return m
