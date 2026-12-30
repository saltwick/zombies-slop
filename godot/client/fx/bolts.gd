extends Node3D
## Lightning for everything that has some: cards, guns, spells, machines. One main channel with branches, a leader that feels its way, two or three strikes
## that fork anew, an after-image that crumbles. Where it goes in: light, sparks, a ring, a scar that crackles. Use it through ctx.fx.lightning(...).

const Pool := preload("res://client/fx/fx_pool.gd")
const MOST := 200
const CORNERS := 24
const LINES := 224

var pool: Pool
var lines: Pool                    # tracers, beams, trails: the same light without the zigzag
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Bolts"

func setup() -> void:
	pool = Pool.new(self, preload("res://assets/shaders/fx_bolt.gdshader"), _band(), MOST, 6)
	lines = Pool.new(self, pool.material.shader, _band(1), LINES, 5)

static func _band(corners: int = CORNERS) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i: int in corners + 1:
		for s: int in 2:
			v.append(Vector3(s, float(i) / corners, 0))
			uv.append(Vector2(s, float(i) / corners))
		if i < corners:
			ix.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Straight, for one blink.
func line(now: float, a: Vector3, b: Vector3, c: Color, width: float, life: float, wait: float = 0.0) -> void:
	var ab: Vector3 = b - a
	if ab.length_squared() > 0.0001:
		lines.emit(now, Transform3D(ab, Vector3(width, _rng.randf() * 90.0, 0.0), Vector3(0.0, 1.0, 0.0), a), c, life, Vector3.ZERO, wait)

## o: width (core, metres), life (seconds after the leader), lead (seconds the leader takes), again (strikes after the first), branches, wild (1 = normal zigzag).
func strike(now: float, a: Vector3, b: Vector3, c: Color, o: Dictionary = {}) -> void:
	var ab: Vector3 = b - a
	var l: float = ab.length()
	if l < 0.02:
		return
	var width: float = o.get("width", 0.1)
	var lead: float = o.get("lead", 0.0)
	var life: float = float(o.get("life", 0.45)) + lead
	var again: float = o.get("again", 2)
	var wild: float = o.get("wild", 1.0)
	var seed: float = _rng.randf() * 90.0
	var extra := Vector3(lead, again, 0.0)
	pool.emit(now, Transform3D(ab, Vector3(width, seed, 0.0), Vector3(0.0, l, wild), a), c, life, extra)
	var n: int = o.get("branches", 3)
	for i: int in n:
		var from: float = (i + _rng.randf_range(0.35, 0.95)) / (n + 0.6)
		pool.emit(now, Transform3D(ab, Vector3(width * 0.7, seed, i + 1.0), Vector3(from, minf(l * _rng.randf_range(0.26, 0.5), 4.0), wild), a), c, life * _rng.randf_range(0.7, 1.0), extra)
