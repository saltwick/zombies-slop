class_name Sketch
extends RefCounted
## Shapes that look cut out with scissors: slightly crooked outlines, a hard shadow, a paper edge and an ink line.
## Static. Works on a canvas item RID so both StyleBoxes and _draw() use it. The same seed always gives the same shape, at any size.

const PAPER_TEX: Texture2D = preload("res://ui/kit/paper.png")
const TEX_SIZE := 380.0

static func _n(seed: int, i: int) -> float: # -1..1, steady
	var h: int = (seed * 73856093) ^ (i * 19349663 + 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xffff) / 32767.5 - 1.0

## A rectangle cut by hand. corner = how much is snipped off, wobble = how crooked, in pixels.
static func rect(r: Rect2, seed: int = 1, corner: float = 10.0, wobble: float = 2.5) -> PackedVector2Array:
	var small: float = minf(r.size.x, r.size.y)
	var c: float = minf(corner, small * 0.35)
	var w: float = minf(wobble, small * 0.09)
	var out := PackedVector2Array()
	var p: Vector2 = r.position
	var e: Vector2 = r.end
	var corners: Array[Vector2] = [p, Vector2(e.x, p.y), e, Vector2(p.x, e.y)]
	var k: int = 0
	for i: int in 4:
		var at: Vector2 = corners[i]
		var before: Vector2 = (corners[(i + 3) % 4] - at).normalized()
		var after: Vector2 = (corners[(i + 1) % 4] - at).normalized()
		var ca: float = c * (1.0 + _n(seed, k) * 0.35)
		var cb: float = c * (1.0 + _n(seed, k + 1) * 0.35)
		var a: Vector2 = at + before * ca
		var b: Vector2 = at + after * cb
		var mid: Vector2 = at + (before + after) * c * 0.27
		out.append(a + after * _n(seed, k + 2) * w * 0.5)
		if c > 3.0:
			out.append(mid)
		out.append(b + before * _n(seed, k + 3) * w * 0.5)
		var next: Vector2 = corners[(i + 1) % 4]
		var length: float = at.distance_to(next)
		var steps: int = clampi(int(length / 170.0), 1, 5)
		for s: int in steps:
			var t: float = (s + 1.0) / (steps + 1.0)
			out.append(at.lerp(next, t) + after.orthogonal() * _n(seed, k + 5 + s) * w)
		k += 13
	return out

static func circle(c: Vector2, r: float, seed: int = 1, wobble: float = 0.05, points: int = 22) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points:
		out.append(c + Vector2.from_angle(TAU * i / points) * r * (1.0 + _n(seed, i) * wobble))
	return out

static func star(c: Vector2, outer: float, inner: float, points: int, seed: int = 1, turn: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points * 2:
		var r: float = (outer if i % 2 == 0 else inner) * (1.0 + _n(seed, i) * 0.07)
		out.append(c + Vector2.from_angle(turn - PI / 2 + PI * i / points) * r)
	return out

## Like rect, the bottom edge is torn off.
static func torn(r: Rect2, seed: int = 1, depth: float = 7.0) -> PackedVector2Array:
	var out := PackedVector2Array([r.position + Vector2(2, _n(seed, 1) * 2), Vector2(r.end.x - 2, r.position.y + _n(seed, 2) * 2), Vector2(r.end.x, r.end.y - depth)])
	var n: int = maxi(3, int(r.size.x / 15.0))
	for i: int in range(1, n):
		out.append(Vector2(r.end.x - r.size.x * i / n, r.end.y - depth * (0.5 + 0.5 * _n(seed, i + 7)) * (1.0 if i % 2 == 0 else 0.35)))
	out.append(Vector2(r.position.x, r.end.y - depth * 0.6))
	return out

## A strip with a notched end, for labels and ribbons.
static func ribbon(r: Rect2, seed: int = 1, notch: float = 12.0) -> PackedVector2Array:
	var m: float = r.get_center().y
	return PackedVector2Array([r.position + Vector2(_n(seed, 1) * 2, 0), Vector2(r.end.x, r.position.y + _n(seed, 2) * 2), Vector2(r.end.x - notch, m), Vector2(r.end.x + _n(seed, 3) * 2, r.end.y), Vector2(r.position.x, r.end.y + _n(seed, 4) * 2), Vector2(r.position.x + notch, m)])

static func turned(pts: PackedVector2Array, angle: float, around: Vector2) -> PackedVector2Array:
	return (Transform2D(angle, around) * Transform2D(0, -around)) * pts

static func moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0, by) * pts

static func fill(ci: RID, pts: PackedVector2Array, c: Color, paper: bool = false) -> void:
	if pts.size() < 3 or c.a <= 0.0:
		return
	var cols := PackedColorArray([c])
	if paper:
		var uv: PackedVector2Array = Transform2D(0, Vector2.ONE / TEX_SIZE, 0, Vector2.ZERO) * pts
		RenderingServer.canvas_item_add_polygon(ci, pts, cols, uv, PAPER_TEX.get_rid())
	else:
		RenderingServer.canvas_item_add_polygon(ci, pts, cols)

static func line(ci: RID, pts: PackedVector2Array, c: Color, width: float, closed: bool = true) -> void:
	if width <= 0.0 or c.a <= 0.0 or pts.size() < 2:
		return
	var p: PackedVector2Array = pts.duplicate()
	if closed: # run a little past the start so the join is clean
		p.append(pts[0])
		p.append(pts[0].lerp(pts[1], 0.5))
	RenderingServer.canvas_item_add_polyline(ci, p, PackedColorArray([c]), width, true)

## The house look: shadow, optional paper edge (sticker), ink line, fill.
static func shape(ci: RID, pts: PackedVector2Array, c: Color, ink: float = 3.0, shadow: Vector2 = Vector2(3, 4), edge: float = 0.0, ink_color: Color = Pal.INK, paper: bool = true) -> void:
	if shadow != Vector2.ZERO:
		var s: PackedVector2Array = moved(pts, shadow)
		var sc := Color(0.05, 0.03, 0.12, 0.42 * c.a)
		fill(ci, s, sc)
		if edge > 0.0:
			line(ci, s, sc, ink + edge * 2.0)
	if edge > 0.0:
		line(ci, pts, Color(ink_color, c.a), ink + edge * 2.0 + 3.0)
		line(ci, pts, Color(Pal.PAPER_LIGHT, c.a), ink + edge * 2.0)
	fill(ci, pts, c, paper)
	line(ci, pts, Color(ink_color, ink_color.a * c.a), ink)

## Slanted hatching inside a rectangle, for fills that must read without colour.
static func hatch(ci: RID, r: Rect2, c: Color, gap: float = 10.0, width: float = 3.0) -> void:
	var pts := PackedVector2Array()
	var x: float = r.position.x - r.size.y
	while x < r.end.x:
		var a := Vector2(x, r.end.y)
		var b := Vector2(x + r.size.y, r.position.y)
		if a.x < r.position.x:
			a += Vector2(1, -1) * (r.position.x - a.x)
		if b.x > r.end.x:
			b += Vector2(-1, 1) * (b.x - r.end.x)
		if b.x > a.x:
			pts.append(a)
			pts.append(b)
		x += gap
	if pts.size() > 1:
		RenderingServer.canvas_item_add_multiline(ci, pts, PackedColorArray([c]), width)

## Text with an ink edge, readable on any background. align: 0 left, 1 centre, 2 right (at is the anchor point on the baseline).
static func text(ci: RID, font: Font, at: Vector2, s: String, size: int, c: Color, edge: int = 0, align: int = 0, edge_color: Color = Pal.INK) -> float:
	var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * 0.5 * align, at.y)
	if edge > 0:
		font.draw_string_outline(ci, p + Vector2(0, edge * 0.25), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, Color(edge_color, edge_color.a * c.a))
	font.draw_string(ci, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	return w

static func width(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
