class_name WonderMeshes
extends RefCounted
## Meshes of the wonder guns: many small copies in one, with four random numbers per copy (CUSTOM0) for the shader to move them by.

static func merge(kits: Array, custom: PackedFloat32Array, alpha: PackedFloat32Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var q := PackedFloat32Array()
	var ix := PackedInt32Array()
	for i: int in kits.size():
		var a: Array = (kits[i] as ArrayMesh).surface_get_arrays(0)
		var base: int = v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for k: int in cols.size():
			var col: Color = cols[k]
			col.a = alpha[k] if k < alpha.size() else 1.0
			c.append(col)
			for j: int in 4:
				q.append(custom[i * 4 + j])
		for k: int in a[Mesh.ARRAY_INDEX]:
			ix.append(base + k)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_CUSTOM0] = q
	out[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

static func bees(n: int) -> ArrayMesh:
	var s: float = 1.7
	var kit := PrimKit.new()
	for w: float in [-1.0, 1.0]:
		kit.box(Color("eaf6ff"), 0.05 * s * w, 0.035 * s, 0.0, 0.1 * s, 0.004, 0.055 * s)
	var wings: int = kit.mesh(null).surface_get_array_len(0)
	kit.box(Color("ffbe21"), 0, 0, 0, 0.066 * s, 0.062 * s, 0.1 * s)
	kit.box(Color("211e37"), 0, 0, 0.018 * s, 0.07 * s, 0.066 * s, 0.022 * s).box(Color("211e37"), 0, 0, -0.026 * s, 0.07 * s, 0.066 * s, 0.022 * s)
	kit.box(Color("211e37"), 0, 0.004, 0.064 * s, 0.05 * s, 0.05 * s, 0.03 * s)
	kit.box(Color("ffffff"), 0.017 * s, 0.014, 0.08 * s, 0.018 * s, 0.02 * s, 0.004).box(Color("ffffff"), -0.017 * s, 0.014, 0.08 * s, 0.018 * s, 0.02 * s, 0.004)
	var one: ArrayMesh = kit.mesh(null)
	var alpha := PackedFloat32Array()
	alpha.resize(wings)
	alpha.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var kits: Array = []
	var custom := PackedFloat32Array()
	for i: int in n:
		kits.append(one)
		for k: int in 4:
			custom.append(rng.randf())
	return merge(kits, custom, alpha)

static func crystals() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kits: Array = []
	var custom := PackedFloat32Array()
	for i: int in 26:
		var far: float = sqrt((i + 0.5) / 26.0)
		var a: float = i * 2.4
		var h: float = lerpf(1.15, 0.45, far) * rng.randf_range(0.7, 1.25)
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = h * 0.17
		spike.height = h
		spike.radial_segments = 5
		spike.rings = 0
		var lean := Basis(Vector3(sin(a), 0.0, -cos(a)).normalized(), -0.55 * far - 0.1)
		kits.append(PrimKit.new().add(spike, Color("bff4ff"), Transform3D(lean, Vector3(cos(a) * far, h * 0.42, sin(a) * far))).mesh(null))
		custom.append_array([far, rng.randf(), 0.0, 0.0])
	return merge(kits, custom, PackedFloat32Array())
