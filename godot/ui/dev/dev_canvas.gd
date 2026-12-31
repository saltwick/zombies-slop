extends Control
## The picture one can draw on. Marks are kept in parts of the picture (0..1), so they fit any size.

const TOOLS: Array[String] = ["pen", "arrow", "box", "circle"]
var picture: Texture2D
var tool: String = "pen"
var color: Color = Color.RED
var marks: Array[Dictionary] = []      # {tool, color, points: PackedVector2Array}
var _live: bool = false
var _cursor := Vector2(0.5, 0.5)

func point(v: Vector2, dt: float) -> void:
	if v.is_zero_approx():
		return
	var r := area()
	_cursor = (_cursor + v * 640.0 * dt / r.size).clamp(Vector2.ZERO, Vector2.ONE)
	var motion := InputEventMouseMotion.new()
	motion.position = r.position + r.size * _cursor
	_gui_input(motion)
	queue_redraw()

func pen() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = not _live
	press.position = area().position + area().size * _cursor
	_gui_input(press)

func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	clip_contents = true

## Where the picture lies in this control.
func area() -> Rect2:
	var s: Vector2 = picture.get_size() if picture != null else Vector2(16, 9)
	var k: float = minf(size.x / s.x, size.y / s.y)
	return Rect2((size - s * k) * 0.5, s * k)

func _gui_input(e: InputEvent) -> void:
	var r: Rect2 = area()
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and r.has_point(e.position):
			var p: Vector2 = (e.position - r.position) / r.size
			marks.append({"tool": tool, "color": color, "points": PackedVector2Array([p, p])})
			_live = true
		elif not e.pressed and _live:
			_live = false
			var m: Dictionary = marks[-1]
			if m["tool"] != "pen" and ((m["points"][1] - m["points"][0]) * r.size).length() < 5.0: # a click without a drag is a dot
				m["tool"] = "pen"
		queue_redraw()
	elif e is InputEventMouseMotion and _live:
		var q: Vector2 = ((e.position - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)
		var pts: PackedVector2Array = marks[-1]["points"]
		if marks[-1]["tool"] == "pen":
			pts.append(q)
		else:
			pts[1] = q
		marks[-1]["points"] = pts
		queue_redraw()

func undo() -> void:
	if not marks.is_empty():
		marks.pop_back()
	_live = false
	queue_redraw()

func clear() -> void:
	marks.clear()
	_live = false
	queue_redraw()

## The one point a mark means: the tip of an arrow, the middle of everything else.
static func point_of(m: Dictionary) -> Vector2:
	var pts: PackedVector2Array = m["points"]
	if m["tool"] == "arrow":
		return pts[1]
	var box := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		box = box.expand(p)
	return box.get_center()

func _draw() -> void:
	var r: Rect2 = area()
	if picture != null:
		draw_texture_rect(picture, r, false)
	var w: float = maxf(3.0, r.size.y * 0.006)
	for m: Dictionary in marks:
		_mark(m, r, w * 2.0, Color(0, 0, 0, 0.55))
		_mark(m, r, w, m["color"])
	if Controls.using_pad and not get_viewport() is SubViewport:
		var at := r.position + r.size * _cursor
		draw_circle(at, 10, Pal.INK)
		draw_circle(at, 7, color if _live else Pal.PAPER_LIGHT)

func _mark(m: Dictionary, r: Rect2, w: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in m["points"]:
		pts.append(r.position + p * r.size)
	match m["tool"]:
		"box":
			draw_rect(Rect2(pts[0], pts[1] - pts[0]).abs(), c, false, w)
		"circle":
			var mid: Vector2 = (pts[0] + pts[1]) * 0.5
			var half: Vector2 = (pts[1] - pts[0]).abs() * 0.5
			var ring := PackedVector2Array()
			for i: int in 65:
				ring.append(mid + Vector2.from_angle(i * TAU / 64.0) * half)
			draw_polyline(ring, c, w, true)
		"arrow":
			var back: Vector2 = (pts[0] - pts[1]).normalized() * w * 5.0
			draw_line(pts[0], pts[1] + back * 0.5, c, w, true)
			draw_line(pts[1], pts[1] + back.rotated(0.5), c, w, true)
			draw_line(pts[1], pts[1] + back.rotated(-0.5), c, w, true)
		_:
			draw_circle(pts[0], w * 0.5, c)
			draw_circle(pts[-1], w * 0.5, c)
			draw_polyline(pts, c, w, true)

## The picture with the marks on it in full size. Null without a screen.
func render(owner: Node, s: Vector2i) -> SubViewport:
	if DisplayServer.get_name() == "headless":
		return null
	var view := SubViewport.new()
	view.size = s
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var twin: Control = (get_script() as GDScript).new()
	twin.picture = picture
	twin.marks = marks
	twin.size = s
	view.add_child(twin)
	owner.add_child(view)
	return view
