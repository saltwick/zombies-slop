class_name PaperBackdrop
extends Control
## The painted night behind the menus: a condemned pool resort made of cut paper, in layers that shift a little with the pointer.
## Used until App gives the menu a live 3D view, and when the 3D view is off.

var _layers: Array[Control] = []
var _shift := Vector2.ZERO
var _t: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	Ui.full(self)
	for f: Callable in [_sky, _far, _resort, _slide, _pool, _front]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void: f.call(c, c.get_canvas_item()))
		_layers.append(c)
		add_child(c)
		Ui.full(c) # a layer without a size counts as off screen as soon as it moves left or up, and is not drawn

func _ready() -> void:
	add_to_group(WorldLook.GROUP)
	look_changed()

func look_changed() -> void:
	var mat := WorldLook.paper()
	for c: Control in _layers:
		c.material = mat

func _process(dt: float) -> void:
	_t += dt
	if not Ui.motion():
		return
	var v: Vector2 = get_viewport_rect().size
	var m: Vector2 = ((get_viewport().get_mouse_position() / v) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_shift = _shift.lerp(m, minf(1.0, dt * 3.0))
	for i: int in _layers.size():
		_layers[i].position = -_shift * (4.0 + i * 9.0)
	for i: int in [4, 5]: # only the water and the crowd move by themselves
		_layers[i].queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		for l: Control in _layers:
			l.queue_redraw()

func _w() -> float:
	return size.x

func _h() -> float:
	return size.y

func _sky(c: Control, ci: RID) -> void:
	c.draw_rect(Rect2(-60, -60, _w() + 120, _h() + 120), Color("#221a48"))
	for i: int in 4: # torn bands, lighter towards the horizon
		var y: float = _h() * (0.16 + i * 0.15)
		var pts := PackedVector2Array()
		for k: int in 19:
			pts.append(Vector2(-60 + (_w() + 120) * k / 18.0, y + Sketch._n(30 + i, k) * 16.0 + sin(k * 0.7 + i) * 14.0))
		pts.append(Vector2(_w() + 60, _h() + 60))
		pts.append(Vector2(-60, _h() + 60))
		Sketch.shape(ci, pts, Color("#2a2056").lerp(Color("#5a4298"), i / 3.0), 0.0, Vector2(0, -4))
	var m := Vector2(_w() * 0.79, _h() * 0.25)
	Sketch.fill(ci, Sketch.circle(m, 176, 5, 0.012, 48), Color(1, 0.9, 0.6, 0.08))
	Sketch.shape(ci, Sketch.circle(m, 128, 5, 0.012, 40), Color("#ffe9b0"), 4.0, Vector2(8, 10))
	for k: Array in [[-46, -30, 25], [42, 34, 31], [-28, 62, 15], [54, -46, 12]]:
		Sketch.shape(ci, Sketch.circle(m + Vector2(k[0], k[1]), k[2], int(k[2]), 0.08), Color("#ecca7c"), 0.0, Vector2(-2, -3))
	for i: int in 26:
		var p := Vector2(absf(Sketch._n(71, i)) * _w(), absf(Sketch._n(72, i)) * _h() * 0.46)
		if p.distance_to(m) > 190.0:
			Sketch.shape(ci, Sketch.star(p, 5.0 + absf(Sketch._n(73, i)) * 7.0, 2.6, 4, i), Color("#fff3d2"), 0.0, Vector2(2, 3), 0.0, Pal.INK, false)

func _far(_c: Control, ci: RID) -> void:
	for i: int in 2:
		var pts := PackedVector2Array()
		for k: int in 23:
			pts.append(Vector2(-60 + (_w() + 120) * k / 22.0, _h() * (0.60 + i * 0.05) - absf(sin(k * 0.61 + i * 1.7)) * 70.0 - absf(Sketch._n(12 + i, k)) * 24.0))
		pts.append(Vector2(_w() + 60, _h() + 60))
		pts.append(Vector2(-60, _h() + 60))
		Sketch.shape(ci, pts, Color("#36296b") if i == 0 else Color("#2b2059"), 3.0, Vector2(0, -5))

func _resort(c: Control, ci: RID) -> void:
	var x: float = _w() * 0.47
	var base: float = _h() * 0.80
	var wall := Color("#6b52a8")
	for b: Array in [[0, 250, 300, 0.0], [282, 372, 210, 0.0], [470, 206, 250, 0.0]]: # x, height, width
		var r := Rect2(x + b[0], base - b[1], b[2], b[1] + 40)
		Sketch.shape(ci, Sketch.rect(r, int(b[0]) + 3, 4.0, 5.0), wall if b[0] != 282 else Color("#7b5fbb"), 4.0, Vector2(9, 9))
		Sketch.shape(ci, Sketch.rect(Rect2(r.position + Vector2(-12, -16), Vector2(r.size.x + 24, 24)), int(b[0]) + 5, 4.0, 3.0), Color("#ff9cbc"), 4.0, Vector2(4, 6))
		var cols: int = int(b[2] / 68.0)
		for iy: int in int((b[1] - 40) / 82.0):
			for ix: int in cols:
				var n: int = ix * 7 + iy * 13 + int(b[0])
				var lit: bool = n % 3 != 1
				var win := Rect2(r.position + Vector2(24 + ix * (r.size.x - 40) / cols, 34 + iy * 82), Vector2(38, 48))
				Sketch.shape(ci, Sketch.rect(win, n, 3.0, 2.0), Pal.GOLD if lit else Color("#33275f"), 3.5, Vector2(-2, -3))
				if lit and n % 5 == 0: # somebody is home
					Sketch.fill(ci, PackedVector2Array([win.position + Vector2(8, 46), win.position + Vector2(10, 26), win.position + Vector2(18, 16), win.position + Vector2(27, 26), win.position + Vector2(30, 46)]), Color("#33275f"))
				if lit:
					c.draw_line(win.position + Vector2(19, 2), win.position + Vector2(19, 46), Pal.INK, 2.5)
				if n % 7 == 3: # boarded up
					for q: int in 2:
						Sketch.shape(ci, Sketch.turned(Sketch.rect(Rect2(win.position + Vector2(-8, 8 + q * 20), Vector2(54, 11)), n + q, 1.0, 2.0), 0.18 - q * 0.33, win.get_center()), Pal.CARDBOARD, 3.0, Vector2(2, 3))
	var s := Rect2(x + 300, base - 446, 176, 62) # the hotel sign, half of it works
	c.draw_line(s.position + Vector2(30, 60), s.position + Vector2(30, 90), Pal.INK, 7)
	c.draw_line(s.position + Vector2(146, 60), s.position + Vector2(146, 90), Pal.INK, 7)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(s, 44, 8.0, 3.0), -0.05, s.get_center()), Color("#2a2154"), 4.0, Vector2(6, 8), 3.0)
	c.draw_set_transform(s.get_center(), -0.05)
	var word: String = Data.text("menu_sign")
	var tw: float = Sketch.width(UiTheme.display, word, 42)
	var at: float = -tw * 0.5
	for i: int in word.length():
		var dead: bool = i == 1 or i == 4
		Sketch.text(ci, UiTheme.display, Vector2(at, 15 + (7 if dead else 0)), word[i], 42, Color("#5a4a86") if dead else Color("#ff8fc0"), 0)
		at += Sketch.width(UiTheme.display, word[i], 42)
	c.draw_set_transform(Vector2.ZERO)

func _slide(c: Control, ci: RID) -> void:
	var x: float = _w() * 0.875
	var y: float = _h() * 0.82
	for k: int in 2: # the tower
		c.draw_line(Vector2(x + 20 + k * 86, y), Vector2(x + 30 + k * 66, y - 372), Pal.INK, 17)
		c.draw_line(Vector2(x + 20 + k * 86, y), Vector2(x + 30 + k * 66, y - 372), Color("#e2c999"), 9)
	for k: int in 5:
		c.draw_line(Vector2(x + 23, y - 40 - k * 68), Vector2(x + 103, y - 70 - k * 68), Pal.INK, 11)
		c.draw_line(Vector2(x + 23, y - 40 - k * 68), Vector2(x + 103, y - 70 - k * 68), Color("#c4935a"), 5)
	Sketch.shape(ci, PackedVector2Array([Vector2(x - 18, y - 440), Vector2(x + 62, y - 520), Vector2(x + 148, y - 440)]), Pal.ORANGE, 4.0, Vector2(5, 7))
	Sketch.shape(ci, Sketch.rect(Rect2(x, y - 392, 130, 26), 4, 3, 2), Pal.PAPER_DARK, 4.0, Vector2(3, 5))
	for k: int in 3:
		c.draw_line(Vector2(x + 8 + k * 56, y - 440), Vector2(x + 8 + k * 56, y - 390), Pal.INK, 7)
	var p := PackedVector2Array() # the tube
	for k: int in 40:
		var t: float = k / 39.0
		p.append(Vector2(x + 8 - t * 210.0 + sin(t * TAU * 1.5) * 86.0, y - 376 + t * 366.0))
	for w: Array in [[58.0, Pal.INK], [49.0, Color("#35c2b0")], [22.0, Color("#6fe0cf")]]:
		RenderingServer.canvas_item_add_polyline(ci, p, PackedColorArray([w[1]]), w[0], true)
	for k: int in range(3, 38, 4):
		var d: Vector2 = (p[k + 1] - p[k]).normalized().orthogonal() * 24.0
		c.draw_line(p[k] - d, p[k] + d, Color(Pal.INK, 0.5), 3.0)

func _pool(c: Control, ci: RID) -> void:
	for i: int in 3:
		var y: float = _h() * (0.80 + i * 0.05)
		var pts := PackedVector2Array()
		var n: int = 44
		for k: int in n + 1:
			var x: float = -60 + (_w() + 120) * k / float(n)
			pts.append(Vector2(x, y + sin(k * 1.35 + _t * (0.7 + i * 0.25) + i * 2.1) * 6.0))
		pts.append(Vector2(_w() + 60, _h() + 60))
		pts.append(Vector2(-60, _h() + 60))
		Sketch.shape(ci, pts, [Color("#1f7f8c"), Color("#279aa0"), Color("#35b3ae")][i], 3.5, Vector2(0, -5))
		if i == 0:
			_zombie(ci, Vector2(_w() * 0.505, y + 26 + sin(_t * 0.9) * 5), 1.05, 1, sin(_t * 0.8) * 0.06)
			_zombie(ci, Vector2(_w() * 0.665, y + 34 + sin(_t * 1.1 + 2) * 5), 0.92, 2, sin(_t * 0.7 + 1) * 0.07)
		if i == 1:
			_zombie(ci, Vector2(_w() * 0.585, y + 44 + sin(_t * 0.8 + 4) * 6), 1.45, 3, sin(_t * 0.6 + 3) * 0.05)

## A bather who has been dead for a while. at = water line.
func _zombie(ci: RID, at: Vector2, k: float, kind: int, lean: float) -> void:
	var tr := Transform2D(lean, Vector2(k, k), 0.0, at)
	var skin: Color = [Color("#a9c77a"), Color("#8fbf8a"), Color("#b7c98a"), Color("#9cc0a0")][kind % 4]
	var arm: float = sin(_t * 1.6 + kind) * 8.0
	for s: int in [-1, 1]:
		var a: PackedVector2Array = [Vector2(s * 26, -26), Vector2(s * 50, -66 + arm * s), Vector2(s * 44, -112 + arm * s)]
		for w: Array in [[19.0, Pal.INK], [12.0, skin]]:
			RenderingServer.canvas_item_add_polyline(ci, tr * a, PackedColorArray([w[1]]), float(w[0]) * k, true)
		for q: int in 3:
			var tip: Vector2 = a[2] + Vector2((q - 1) * 9, -14 - (4 if q == 1 else 0))
			for w2: Array in [[11.0, Pal.INK], [5.5, skin]]:
				RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([a[2], tip]), PackedColorArray([w2[1]]), float(w2[0]) * k, true)
	Sketch.shape(ci, tr * Sketch.rect(Rect2(-30, -46, 60, 60), kind, 12, 3), [Color("#e8506a"), Color("#4a8bf0"), Color("#ffb52e"), Color("#a45cff")][kind % 4], 4.0, Vector2(4, 5))
	Sketch.shape(ci, tr * Sketch.rect(Rect2(-36, -120, 72, 78), kind + 5, 20, 4), skin, 4.0, Vector2(4, 5))
	for s: int in [-1, 1]:
		Sketch.shape(ci, tr * Sketch.circle(Vector2(s * 15, -84), 11.0 - (s + 1) * 1.5, kind, 0.05), Color("#ffe58a"), 3.0, Vector2.ZERO, 0.0, Pal.INK, false)
		Sketch.fill(ci, tr * Sketch.circle(Vector2(s * 15 - 2, -82), 3.6, 1, 0.0), Pal.INK)
		RenderingServer.canvas_item_add_polyline(ci, tr * PackedVector2Array([Vector2(s * 28, -101), Vector2(s * 5, -92)]), PackedColorArray([Pal.INK]), 7.0 * k, true)
	Sketch.shape(ci, tr * PackedVector2Array([Vector2(-16, -62), Vector2(16, -64), Vector2(13, -51), Vector2(-12, -50)]), Color("#3a1f3a"), 3.0, Vector2.ZERO, 0.0, Pal.INK, false)
	Sketch.fill(ci, tr * PackedVector2Array([Vector2(-8, -62), Vector2(0, -62), Vector2(-2, -55), Vector2(-7, -55)]), Color.WHITE)
	if kind % 2 == 1: # swimming ring
		var ring := PackedVector2Array()
		for q: int in 25:
			ring.append(Vector2(cos(TAU * q / 24.0) * 52, -8 + sin(TAU * q / 24.0) * 13))
		for w: Array in [[27.0, Pal.INK], [20.0, Pal.PAPER_LIGHT]]:
			RenderingServer.canvas_item_add_polyline(ci, tr * ring, PackedColorArray([w[1]]), float(w[0]) * k, true)
		for q: int in range(0, 24, 6):
			RenderingServer.canvas_item_add_polyline(ci, tr * ring.slice(q, q + 4), PackedColorArray([Pal.RED]), 20.0 * k, true)
	else: # bathing cap
		Sketch.shape(ci, tr * PackedVector2Array([Vector2(-38, -100), Vector2(-32, -124), Vector2(-10, -134), Vector2(14, -134), Vector2(34, -122), Vector2(38, -100)]), Pal.PINK if kind == 2 else Pal.TEAL, 4.0, Vector2(3, 4))

func _front(c: Control, ci: RID) -> void:
	for i: int in 2: # palm leaves in the corner, close to the eye
		var o := Vector2(_w() + 30, _h() * (0.50 + i * 0.23))
		for k: int in 5:
			var a: float = PI + 0.55 - k * 0.32 + sin(_t * 0.5 + k) * 0.015 - i * 0.2
			var tip: Vector2 = o + Vector2.from_angle(a) * (210.0 - k * 14)
			var side: Vector2 = Vector2.from_angle(a).orthogonal() * 26.0
			Sketch.shape(ci, PackedVector2Array([o, o.lerp(tip, 0.45) + side, tip, o.lerp(tip, 0.45) - side]), Color("#1d3b3a") if (k + i) % 2 == 0 else Color("#25504a"), 4.0, Vector2(4, 6))
	for k: int in 14: # wet deck
		var w: float = (_w() + 120) / 14.0
		Sketch.shape(ci, Sketch.rect(Rect2(-60 + k * w, _h() - 44 + Sketch._n(4, k) * 4, w + 1, 80), k + 60, 2.0, 2.0), Color("#8a5a38").lerp(Color("#6f4529"), absf(Sketch._n(8, k))), 3.5, Vector2(0, -3))
