class_name PlayerDoll
extends Control
## A friend as a paper doll in their own colour. Seat number picks the hat, so people are told apart without colour too.

var color: Color = Pal.RED
var seat: int = 0
var awake: bool = true
var dead: bool = false
var _t: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func put(c: Color, p_seat: int, is_awake: bool, is_dead: bool = false) -> void:
	color = c
	seat = p_seat
	awake = is_awake
	dead = is_dead
	queue_redraw()

func _process(dt: float) -> void:
	if Ui.motion() and is_visible_in_tree():
		_t += dt
		queue_redraw()

func _draw() -> void:
	draw_doll(self, Vector2(size.x * 0.5, size.y), minf(size.x / 130.0, size.y / 170.0), color, seat, awake, dead, _t)

## at = middle of the feet edge, k = scale. Fits 130 x 170 at k = 1.
static func draw_doll(on: CanvasItem, at: Vector2, k: float, c: Color, seat: int, awake: bool, dead: bool, t: float = 0.0) -> void:
	var ci: RID = on.get_canvas_item()
	var bob: float = sin(t * (2.6 if awake else 1.3) + seat) * (2.5 if awake else 1.5)
	var tr := Transform2D(sin(t * 1.3 + seat) * 0.02, Vector2(k, k), 0.0, at + Vector2(0, bob * k * 0.4))
	var skin := Color("#f2cda4") if not dead else Color("#c9cfdd")
	var up: float = 1.0 if awake else 0.0
	for s: int in [-1, 1]:
		var hand := Vector2(s * (50 if awake else 45), lerpf(-14, -64 - bob, up if s == 1 else 0.0))
		var arm := PackedVector2Array([Vector2(s * 26, -52), Vector2(s * 44, -36 if s == -1 or not awake else -44), hand])
		for w: Array in [[23.0, Pal.INK], [16.0, Pal.shade(c, 0.12)]]:
			RenderingServer.canvas_item_add_polyline(ci, tr * arm, PackedColorArray([w[1]]), float(w[0]) * k, true)
		Sketch.shape(ci, tr * Sketch.circle(hand, 10.5, seat + s, 0.06), skin, 3.2 * k, Vector2.ZERO)
		if awake and s == 1: # thumb up
			Sketch.shape(ci, tr * Sketch.rect(Rect2(hand + Vector2(-5, -21), Vector2(9, 15)), 3, 4, 1), skin, 3.0 * k, Vector2.ZERO)
	Sketch.shape(ci, tr * Sketch.rect(Rect2(-33, -66, 66, 70), 40 + seat, 14, 3), c, 3.6 * k, Vector2(4, 5) * k)
	Sketch.fill(ci, tr * PackedVector2Array([Vector2(-31, -20), Vector2(31, -23), Vector2(31, -11), Vector2(-31, -8)]), Color(Pal.PAPER_LIGHT, 0.85))
	Sketch.shape(ci, tr * Sketch.rect(Rect2(-35, -132, 70, 72), 50 + seat, 22, 3), skin, 3.6 * k, Vector2(4, 5) * k)
	var eye: float = 9.0 + (seat % 3)
	for s: int in [-1, 1]:
		var e := Vector2(s * 14.5, -98)
		if dead:
			for q: int in [-1, 1]:
				RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([e + Vector2(-6, -6 * q), e + Vector2(6, 6 * q)]), PackedColorArray([Pal.INK]), 4.0 * k, true)
		elif awake:
			Sketch.shape(ci, tr * Sketch.circle(e, eye if s == 1 else eye - 1.5, seat, 0.03), Color.WHITE, 3.0 * k, Vector2.ZERO, 0.0, Pal.INK, false)
			Sketch.fill(ci, tr * Sketch.circle(e + Vector2(2 + sin(t * 0.7 + seat) * 2.5, 1), 4.2, 1, 0.0), Pal.INK)
		else:
			RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([e + Vector2(-8, -1), e + Vector2(0, 3), e + Vector2(8, -1)]), PackedColorArray([Pal.INK]), 3.6 * k, true)
	match (seat % 4) if awake else 9:
		0: RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(-10, -77), Vector2(0, -72), Vector2(12, -78)]), PackedColorArray([Pal.INK]), 3.8 * k, true)
		1: Sketch.shape(ci, tr * PackedVector2Array([Vector2(-13, -81), Vector2(14, -82), Vector2(8, -70), Vector2(-7, -69)]), Color("#7a2436"), 3.0 * k, Vector2.ZERO, 0.0, Pal.INK, false)
		2: Sketch.shape(ci, tr * Sketch.circle(Vector2(1, -76), 6, 3, 0.06), Color("#7a2436"), 3.0 * k, Vector2.ZERO, 0.0, Pal.INK, false)
		3:
			Sketch.shape(ci, tr * Sketch.rect(Rect2(-13, -82, 27, 11), 2, 3, 1), Color.WHITE, 3.0 * k, Vector2.ZERO, 0.0, Pal.INK, false)
			RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(1, -82), Vector2(1, -71)]), PackedColorArray([Pal.INK]), 2.4 * k, true)
		_: RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(-6, -75), Vector2(7, -75)]), PackedColorArray([Pal.INK]), 3.6 * k, true)
	_hat(ci, tr, k, seat % 8, c)

static func _hat(ci: RID, tr: Transform2D, k: float, n: int, c: Color) -> void:
	var ink: float = 3.4 * k
	var no := Vector2.ZERO
	match n:
		0: # bucket
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-34, -118), Vector2(-26, -158), Vector2(26, -160), Vector2(36, -118)]), Pal.GREY, ink, no)
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-38, -122), Vector2(39, -124), Vector2(39, -113), Vector2(-38, -111)]), Color("#8e96b0"), ink, no)
		1: # shower cap
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-38, -112), Vector2(-40, -132), Vector2(-26, -150), Vector2(0, -157), Vector2(27, -150), Vector2(41, -131), Vector2(38, -112), Vector2(20, -118), Vector2(0, -114), Vector2(-20, -118)]), Color("#ffb7d3"), ink, no)
			for q: int in 4:
				Sketch.fill(ci, tr * Sketch.circle(Vector2(-24 + q * 16, -132 - (q % 2) * 9), 4.0, q), Pal.PAPER_LIGHT)
		2: # traffic cone
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-28, -119), Vector2(-7, -170), Vector2(8, -170), Vector2(29, -119)]), Pal.ORANGE, ink, no)
			Sketch.fill(ci, tr * PackedVector2Array([Vector2(-19, -138), Vector2(-14, -150), Vector2(15, -150), Vector2(20, -138)]), Pal.PAPER_LIGHT)
			Sketch.shape(ci, tr * Sketch.rect(Rect2(-40, -124, 80, 11), 2, 3, 1), Pal.ORANGE, ink, no)
		3: # cooking pot
			Sketch.shape(ci, tr * Sketch.rect(Rect2(-37, -150, 74, 36), 4, 8, 2), Color("#5a5480"), ink, no)
			Sketch.shape(ci, tr * Sketch.rect(Rect2(34, -140, 32, 9), 4, 3, 1), Color("#5a5480"), ink, no)
		4: # party hat
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-24, -122), Vector2(4, -172), Vector2(26, -124)]), Pal.TEAL, ink, no)
			Sketch.shape(ci, tr * Sketch.circle(Vector2(4, -172), 7, 4), Pal.GOLD, ink, no)
			RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(-14, -136), Vector2(18, -146)]), PackedColorArray([Pal.PAPER_LIGHT]), 5.0 * k, true)
		5: # snorkel and mask
			RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(38, -84), Vector2(46, -100), Vector2(45, -158)]), PackedColorArray([Pal.INK]), 14.0 * k, true)
			RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(38, -84), Vector2(46, -100), Vector2(45, -156)]), PackedColorArray([Pal.GOLD]), 8.0 * k, true)
			Sketch.line(ci, tr * Sketch.rect(Rect2(-31, -114, 62, 31), 4, 12, 1), Pal.INK, 9.0 * k)
			Sketch.line(ci, tr * Sketch.rect(Rect2(-31, -114, 62, 31), 4, 12, 1), Pal.TEAL, 4.0 * k)
		6: # paper crown
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-33, -118), Vector2(-37, -152), Vector2(-18, -136), Vector2(0, -160), Vector2(18, -137), Vector2(37, -153), Vector2(33, -118)]), Pal.GOLD, ink, no)
		_: # propeller cap
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-34, -116), Vector2(-32, -136), Vector2(-14, -148), Vector2(14, -148), Vector2(32, -136), Vector2(34, -116)]), Pal.BLUE, ink, no)
			Sketch.shape(ci, tr * PackedVector2Array([Vector2(-14, -147), Vector2(0, -150), Vector2(14, -147), Vector2(12, -117), Vector2(-12, -117)]), Pal.GOLD, ink, no)
			Sketch.shape(ci, tr * Sketch.rect(Rect2(-32, -164, 64, 9), 2, 4, 1), Pal.RED, ink, no)
