class_name GunMotion
extends RefCounted
## Key frame maths shared by knives, reloads and inspections. A track is an Array of PackedFloat32Array [time 0..1, value, value, ...].
## Monotone cubic: keeps speed through a sweep, brakes at a reversal, never overshoots a key.

static func ease3(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func gate(k: float, a: float, b: float) -> float:
	return ease3((k - a) / (b - a))

## 0 before a, 1 between, 0 after b, with soft edges.
static func windowed(k: float, a: float, b: float, fade: float) -> float:
	return gate(k, a, a + fade) - gate(k, b - fade, b)

## Kick: fast out, slow back. 1 at the start, 0 when done.
static func snap(t: float) -> float:
	return 0.0 if t >= 1.0 or t < 0.0 else (t / 0.18 if t < 0.18 else 1.0 - (t - 0.18) / 0.82)

static func _slope(a: PackedFloat32Array, b: PackedFloat32Array, c: PackedFloat32Array, j: int) -> float:
	var l: float = (b[j] - a[j]) / (b[0] - a[0])
	var r: float = (c[j] - b[j]) / (c[0] - b[0])
	return 2.0 * l * r / (l + r) if l * r > 0.0 else 0.0

static func sample(keys: Array[PackedFloat32Array], t: float, out: PackedFloat32Array) -> PackedFloat32Array:
	var n: int = keys.size()
	if n == 0:
		return out
	if n == 1:
		for j: int in range(1, keys[0].size()):
			out[j] = keys[0][j]
		return out
	var i: int = 0
	while i < n - 2 and t > keys[i + 1][0]:
		i += 1
	var a: PackedFloat32Array = keys[i]
	var b: PackedFloat32Array = keys[i + 1]
	var dt: float = b[0] - a[0]
	var u: float = clampf((t - a[0]) / dt, 0.0, 1.0)
	var f: float = u * u * (3.0 - 2.0 * u)
	for j: int in range(1, a.size()):
		var v: float = _slope(keys[i - 1], a, b, j) if i > 0 else 0.0
		var w: float = _slope(a, b, keys[i + 2], j) if i + 2 < n else 0.0
		out[j] = lerpf(a[j], b[j], f) + dt * u * (1.0 - u) * ((1.0 - u) * v - u * w)
	return out

static func compile(rows: Array) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for r: Array in rows:
		out.append(PackedFloat32Array(r))
	return out
