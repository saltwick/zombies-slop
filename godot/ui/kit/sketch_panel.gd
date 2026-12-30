class_name SketchPanel
extends PanelContainer
## A sheet of paper: tape or a pin on top, a crooked title label that sticks out. `body` is where content goes.

var body: VBoxContainer
var title_label: Label
var _tape: Color = Color.TRANSPARENT
var _pin: bool = false
var _title: String = ""
var _title_color: Color = Pal.RED

static func make(title: String = "", opts: Dictionary = {}) -> SketchPanel:
	var p := SketchPanel.new()
	p._title = title
	p._tape = opts.get("tape", Color.TRANSPARENT)
	p._pin = opts.get("pin", false)
	p._title_color = opts.get("color", Pal.RED)
	var box: SketchBox = UiTheme.get_theme().get_stylebox("panel", "PanelContainer").duplicate()
	box.fill = opts.get("fill", Pal.PAPER)
	box.seed = opts.get("seed", hash(title) % 1000 + 3)
	box.tilt = opts.get("tilt", 0.0)
	var pad: Vector2 = opts.get("pad", Vector2(26, 22))
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y + (16.0 if title != "" else 0.0)
	box.content_margin_bottom = pad.y
	p.add_theme_stylebox_override("panel", box)
	p.body = Ui.column([], opts.get("gap", 12))
	p.add_child(p.body)
	return p

func set_title(t: String) -> void:
	_title = t
	queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	if _title != "":
		var f: Font = UiTheme.display
		var w: float = Sketch.width(f, _title, 30) + 44.0
		var r := Rect2(16, -18, w, 42)
		Sketch.shape(ci, Sketch.turned(Sketch.rect(r, hash(_title) % 97, 6.0, 2.5), -0.022, r.get_center()), _title_color, 3.0, Vector2(2, 4))
		draw_set_transform(r.get_center(), -0.022)
		Sketch.text(ci, f, Vector2(0, 11), _title, 30, Pal.on(_title_color), 0, 1)
		draw_set_transform(Vector2.ZERO)
	if _tape.a > 0.0:
		for s: int in ([1] if _title != "" else [0, 1]):
			var c := Vector2(size.x * (0.0 if s == 0 else 1.0) + (18 if s == 0 else -18), 6)
			var t: PackedVector2Array = Sketch.turned(Sketch.rect(Rect2(c - Vector2(42, 13), Vector2(84, 26)), 5 + s, 2.0, 2.0), -0.7 if s == 0 else 0.7, c)
			Sketch.shape(ci, t, Color(_tape, 0.86), 1.6, Vector2(1, 2), 0.0, Color(Pal.INK, 0.5))
	if _pin:
		var c2 := Vector2(size.x * 0.5, 4)
		Sketch.shape(ci, Sketch.circle(c2, 11, 3), Pal.RED, 3.0, Vector2(3, 5))
		draw_circle(c2 + Vector2(-3, -3), 3, Color(1, 1, 1, 0.8))
