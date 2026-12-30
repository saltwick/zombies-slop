class_name BossShapes
extends RefCounted
## Meshes made in code: the wave that runs over the floor, a sweet, a star, a tube of water. Built once.

static var _kept: Dictionary = {}

static func _once(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		_kept[key] = make.call()
	return _kept[key]

## A ring of radius 1 with a crest, unit height. The shader pushes it outwards. UV.x round the ring, UV.y 0 outside foot, .5 crest, 1 inside foot.
static func wave() -> Mesh:
	return _once("wave", func() -> Mesh:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 96
		var rows: Array = [[0.0, 0.0], [0.38, 0.75], [0.5, 1.0], [0.62, 0.8], [1.0, 0.0]]
		for i: int in n:
			for j: int in rows.size() - 1:
				var quad: Array = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				for c: Array in quad:
					var a: float = float(c[0]) / n * TAU
					t.set_uv(Vector2(float(c[0]) / n, rows[c[1]][0]))
					t.set_normal(Vector3(sin(a), 0.4, cos(a)))
					t.add_vertex(Vector3(sin(a), rows[c[1]][1], cos(a)))
		return t.commit())

## A tube along +Z from 0 to 1, radius 1.
static func tube() -> Mesh:
	return _once("tube", func() -> Mesh:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 10
		var rings: int = 12
		for i: int in n:
			for j: int in rings:
				for c: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]:
					var a: float = float(c[0]) / n * TAU
					t.set_uv(Vector2(float(c[0]) / n, float(c[1]) / rings))
					t.set_normal(Vector3(cos(a), sin(a), 0))
					t.add_vertex(Vector3(cos(a), sin(a), float(c[1]) / rings))
		return t.commit())

static func star() -> Mesh:
	return _once("star", func() -> Mesh:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [1.0, -1.0]:
			for i: int in 10:
				var a: float = i * PI / 5.0
				var b: float = (i + 1) * PI / 5.0
				var p := Vector3(sin(a), cos(a), 0.0) * (1.0 if i % 2 == 0 else 0.45)
				var q := Vector3(sin(b), cos(b), 0.0) * (0.45 if i % 2 == 0 else 1.0)
				var mid := Vector3(0, 0, 0.3 * side)
				var tri: Array = [mid, p, q] if side < 0.0 else [mid, q, p]
				var nrm: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				for v: Vector3 in tri:
					t.set_normal(nrm)
					t.add_vertex(v)
		return t.commit())

static func toon(c: Color, glow: float = 0.0, stripes: Color = Color(0, 0, 0, 0)) -> ShaderMaterial:
	var key: String = "m%s%s%s" % [c.to_html(), glow, stripes.to_html()]
	if not _kept.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://client/boss/toon.gdshader")
		m.set_shader_parameter("paint", c)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("stripe", stripes)
		_kept[key] = m
	return _kept[key]
