class_name SettingPreview
extends Control
## A small moving drawing next to the settings that shows what the chosen one changes.

var key: String = ""
var _t: float = 0.0

func _init() -> void:
	custom_minimum_size = Vector2(300, 190)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(k: String) -> void:
	key = k
	visible = k in ["fov", "sens", "shake", "flashes", "confetti", "ui_scale", "ui_motion"] or k.begins_with("vol_")
	queue_redraw()

func _process(dt: float) -> void:
	if is_visible_in_tree():
		_t += dt
		queue_redraw()

func _val(d: float = 1.0) -> float:
	var v: Variant = Settings.value(key)
	return d if v == null else float(v)

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var r := Rect2(Vector2.ZERO, size)
	Sketch.shape(ci, Sketch.rect(r, 12, 10, 3), Pal.NIGHT_UP, 3.0, Vector2.ZERO)
	var c: Vector2 = size * 0.5
	if key.begins_with("vol_"):
		var pts := PackedVector2Array()
		var amp: float = 60.0 * _val()
		for i: int in 60:
			var x: float = 30 + (size.x - 60) * i / 59.0
			pts.append(Vector2(x, c.y + sin(i * 0.55 + _t * 6.0) * amp * sin(PI * i / 59.0)))
		Sketch.line(ci, pts, Pal.GOLD, 7.0, false)
		return
	match key:
		"fov": # seen from above: how much fits between the edges
			var eye := Vector2(c.x, size.y - 24)
			var half: float = deg_to_rad(_val(90) * 0.5)
			var fan := PackedVector2Array([eye])
			for i: int in 17:
				fan.append(eye + Vector2.from_angle(-PI / 2 - half + half * 2 * i / 16.0) * 140)
			Sketch.fill(ci, fan, Color(Pal.GOLD, 0.8))
			for i: int in 5:
				var a: float = deg_to_rad(-60 + i * 30)
				var p: Vector2 = eye + Vector2.from_angle(-PI / 2 + a) * 104
				draw_texture_rect(UiIcon.tex("zombie"), Rect2(p - Vector2(22, 22), Vector2(44, 44)), false, Color.WHITE if absf(a) < half else Color(0.45, 0.42, 0.6))
			draw_texture_rect(UiIcon.tex("person"), Rect2(eye - Vector2(24, 26), Vector2(48, 48)), false)
		"sens":
			var x2: float = sin(_t * 1.6) * 60.0 * minf(_val(), 2.0)
			draw_texture_rect(UiIcon.tex("target"), Rect2(c + Vector2(x2 - 34, -34), Vector2(68, 68)), false)
		"shake":
			var k: float = _val() * exp(-fmod(_t, 1.4) * 3.4) * 16.0
			var off := Vector2(sin(_t * 61.0), cos(_t * 47.0)) * k
			draw_texture_rect(UiIcon.tex("bomb"), Rect2(c + off - Vector2(56, 56), Vector2(112, 112)), false)
		"flashes":
			var f: float = exp(-fmod(_t, 1.6) * 4.0) * _val()
			draw_texture_rect(UiIcon.tex("lightning"), Rect2(c - Vector2(52, 52), Vector2(104, 104)), false)
			Sketch.fill(ci, Sketch.rect(r.grow(-4), 12, 10, 3), Color(1, 1, 0.9, f * 0.85))
		"confetti":
			var on: bool = bool(Settings.value("confetti"))
			var u: float = fmod(_t, 1.3)
			draw_texture_rect(UiIcon.tex("zombie"), Rect2(c - Vector2(38, 38), Vector2(76, 76)), false)
			for i: int in 22:
				var d := Vector2.from_angle(i * 2.4) * (60 + 40 * Sketch._n(3, i)) * minf(1.0, u * 2.2) + Vector2(0, u * u * 60)
				var col: Color = [Pal.GOLD, Pal.PINK, Pal.TEAL, Pal.CYAN][i % 4] if on else Color("#8fd04a")
				if on:
					Sketch.fill(ci, Sketch.turned(Sketch.rect(Rect2(c + d, Vector2(13, 8)), i, 2, 1), _t * 4 + i, c + d), Color(col, 1.3 - u))
				else:
					Sketch.fill(ci, Sketch.circle(c + d, 6 + 3 * Sketch._n(5, i), i), Color(col, 1.3 - u))
		"ui_scale":
			var s: float = _val()
			Sketch.shape(ci, Sketch.rect(Rect2(c - Vector2(86, 28) * s, Vector2(172, 56) * s), 4, 10, 3), Pal.RED, 3.0, Vector2(3, 5))
			Sketch.shape(ci, Sketch.rect(Rect2(c - Vector2(76, 20) * s, Vector2(128, 40) * s), 5, 6, 2), Pal.PAPER_LIGHT, 2.5, Vector2.ZERO)
			Sketch.text(ci, UiTheme.display, c + Vector2(-10, 13) * s, "12,840", int(36 * s), Pal.INK, 0, 1)
		"ui_motion":
			var a2: float = sin(_t * 5.0) * 0.2 if Ui.motion() else 0.0
			var rr := Rect2(c - Vector2(48, 60), Vector2(96, 120))
			Sketch.shape(ci, Sketch.turned(Sketch.rect(rr, 5, 10, 3), a2, c), Pal.PAPER_LIGHT, 3.5, Vector2(4, 6))
			Sketch.shape(ci, Sketch.turned(Sketch.star(c, 34, 16, 5), a2, c), Pal.GOLD, 3.0, Vector2.ZERO)
