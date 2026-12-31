class_name MapPicture
extends Control
## The postcard of a map. A real picture wins: assets/icons/maps/<id>.png. Otherwise a small paper scene.

var map_id: String = ""
var _tex: Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _ready() -> void:
	add_to_group(WorldLook.GROUP)
	look_changed()

func look_changed() -> void:
	material = WorldLook.paper()

func put(id: String) -> void:
	map_id = id
	var path: String = "res://assets/icons/maps/%s.png" % id
	_tex = load(path) if ResourceLoader.exists(path) else null
	queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	if _tex:
		var k: float = maxf(size.x / _tex.get_width(), size.y / _tex.get_height())
		var s: Vector2 = _tex.get_size() * k
		draw_texture_rect(_tex, Rect2((size - s) * 0.5, s), false)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(560, 240))
		_scene(ci)
		draw_set_transform(Vector2.ZERO)
	Sketch.line(ci, PackedVector2Array([Vector2(1, 1), Vector2(size.x - 1, 1), size - Vector2(1, 1), Vector2(1, size.y - 1)]), Pal.INK, 6.0)

func _hills(ci: RID, c: Color, y: float, amp: float, s: int) -> void:
	var pts := PackedVector2Array()
	for k: int in 15:
		pts.append(Vector2(-10 + k * 42, y - absf(sin(k * 0.8 + s)) * amp))
	pts.append(Vector2(580, 260))
	pts.append(Vector2(-10, 260))
	Sketch.shape(ci, pts, c, 3.0, Vector2(0, -3))

func _scene(ci: RID) -> void:
	draw_rect(Rect2(0, 0, 560, 240), {"classic": Color("#33406f"), "big": Color("#4a2d63")}.get(map_id, Color("#2f2766")))
	Sketch.shape(ci, Sketch.circle(Vector2(452, 58), 34, 4, 0.02, 30), Color("#ffe9b0"), 3.0, Vector2(3, 4))
	for i: int in 9:
		Sketch.fill(ci, Sketch.star(Vector2(30 + i * 62, 22 + absf(Sketch._n(5, i)) * 60), 6, 2, 4, i), Color("#fff3d2"))
	match map_id:
		"classic": # crooked town, gallows, lamps
			_hills(ci, Color("#26305c"), 150, 40, 1)
			for i: int in 6:
				var h: float = 80 + absf(Sketch._n(3, i)) * 60
				var r := Rect2(6 + i * 96, 205 - h, 76, h + 20)
				Sketch.shape(ci, Sketch.rect(r, i, 2, 4), Color("#5a6a9a") if i % 2 == 0 else Color("#6c5a92"), 3.0, Vector2(4, 4))
				Sketch.shape(ci, PackedVector2Array([Vector2(r.position.x - 8, r.position.y + 4), Vector2(r.get_center().x + 6, r.position.y - 34), Vector2(r.end.x + 8, r.position.y + 2)]), Color("#b8322a") if i % 2 == 0 else Color("#8a4a34"), 3.0, Vector2(3, 3))
				for q: int in 2:
					Sketch.shape(ci, Sketch.rect(Rect2(r.position + Vector2(14 + q * 30, 24), Vector2(17, 24)), q, 2, 1), Pal.GOLD if (i + q) % 3 != 0 else Color("#2a2154"), 2.6, Vector2.ZERO)
			for p: Array in [[Vector2(250, 214), Vector2(250, 92)], [Vector2(244, 96), Vector2(336, 96)], [Vector2(252, 128), Vector2(284, 98)]]:
				draw_line(p[0], p[1], Pal.INK, 15)
				draw_line(p[0], p[1], Color("#b0713f"), 9)
			draw_line(Vector2(322, 98), Vector2(322, 138), Pal.INK, 5)
			draw_texture_rect(UiIcon.tex("zombie_llama"), Rect2(294, 130, 56, 56), false) # the pinata, before it got down
		"big": # pier with a wheel
			var hub := Vector2(196, 122)
			for i: int in 5:
				var d: Vector2 = Vector2.from_angle(PI * i / 5.0) * 88
				draw_line(hub - d, hub + d, Pal.INK, 8)
				draw_line(hub - d, hub + d, Pal.PAPER_DARK, 4)
			Sketch.line(ci, Sketch.circle(hub, 88, 4, 0.01, 36), Pal.INK, 12)
			Sketch.line(ci, Sketch.circle(hub, 88, 4, 0.01, 36), Pal.PINK, 6)
			for i: int in 10:
				var c: Vector2 = hub + Vector2.from_angle(TAU * i / 10.0) * 88
				Sketch.shape(ci, Sketch.rect(Rect2(c - Vector2(12, 4), Vector2(24, 20)), i, 4, 1), [Pal.RED, Pal.GOLD, Pal.TEAL][i % 3], 3.0, Vector2(2, 2))
			for s: int in [-1, 1]:
				draw_line(hub, Vector2(hub.x + s * 58, 224), Pal.INK, 12)
				draw_line(hub, Vector2(hub.x + s * 58, 224), Color("#c4935a"), 6)
			for i: int in 7: # striped tent
				Sketch.shape(ci, PackedVector2Array([Vector2(420, 96), Vector2(340 + i * 24, 158), Vector2(364 + i * 24, 158)]), Pal.RED if i % 2 == 0 else Pal.PAPER_LIGHT, 2.6, Vector2.ZERO)
			Sketch.shape(ci, Sketch.rect(Rect2(350, 156, 150, 60), 3, 2, 2), Color("#e2c999"), 3.0, Vector2(4, 4))
			Sketch.shape(ci, Sketch.rect(Rect2(406, 172, 40, 46), 3, 2, 2), Pal.INK, 3.0, Vector2.ZERO)
		_: # the resort
			_hills(ci, Color("#251c50"), 160, 40, 2)
			Sketch.shape(ci, Sketch.rect(Rect2(70, 92, 170, 130), 3, 2, 3), Color("#6b52a8"), 3.0, Vector2(4, 4))
			Sketch.shape(ci, Sketch.rect(Rect2(196, 48, 110, 170), 5, 2, 3), Color("#7b5fbb"), 3.0, Vector2(4, 4))
			for i: int in 9:
				Sketch.shape(ci, Sketch.rect(Rect2(86 + (i % 3) * 34 + (110 if i > 5 else 0), 108 + (i / 3 % 2) * 42, 20, 26), i, 2, 1), Pal.GOLD if i % 3 != 1 else Color("#2a2154"), 2.6, Vector2.ZERO)
			var p := PackedVector2Array()
			for k: int in 26:
				p.append(Vector2(420 - k * 4.6 + sin(k * 0.42) * 42, 64 + k * 6.0))
			for w: Array in [[32.0, Pal.INK], [25.0, Pal.TEAL], [10.0, Color("#7be8d8")]]:
				RenderingServer.canvas_item_add_polyline(ci, p, PackedColorArray([w[1]]), w[0], true)
	var water := PackedVector2Array()
	for k: int in 24:
		water.append(Vector2(-10 + k * 26, 212 + sin(k * 1.4) * 4))
	water.append(Vector2(590, 260))
	water.append(Vector2(-10, 260))
	Sketch.shape(ci, water, {"classic": Color("#4b4468")}.get(map_id, Color("#2f9aa0")), 3.0, Vector2(0, -3))
