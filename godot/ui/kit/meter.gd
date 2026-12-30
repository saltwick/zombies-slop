class_name Meter
extends Control
## A bar cut from paper. Slanted hatching and an icon tell bars apart without colour; lost amounts stay white for a moment.

var color: Color = Pal.RED
var icon_id: String = ""
var value: float = 1.0            # 0..1
var segments: int = 0             # notches, one per real chunk
var show_text: String = ""
var hatch: bool = false
var flash: float = 0.0
var _trail: float = 1.0
var _drawn: float = -1.0

static func make(c: Color, sz: Vector2, icon_name: String = "", hatched: bool = false) -> Meter:
	var m := Meter.new()
	m.color = c
	m.icon_id = icon_name
	m.hatch = hatched
	m.custom_minimum_size = sz
	return m

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(v: float, text: String = "") -> void:
	v = clampf(v, 0.0, 1.0)
	if absf(v - value) > 0.0005 or text != show_text:
		if v < value - 0.001:
			flash = 1.0
		value = v
		show_text = text
		queue_redraw()

func paint(c: Color) -> void:
	if c != color:
		color = c
		queue_redraw()

func _process(dt: float) -> void:
	if _trail > value:
		_trail = maxf(value, _trail - dt * maxf(0.25, (_trail - value) * 2.5))
		queue_redraw()
	else:
		_trail = value
	if flash > 0.0:
		flash = maxf(0.0, flash - dt * 5.0)
		queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var r := Rect2(Vector2.ZERO, size)
	var ink: float = clampf(size.y * 0.13, 2.0, 3.5)
	Sketch.shape(ci, Sketch.rect(r, 21, size.y * 0.35, 1.5), Color("#38305f"), ink + 1.0, Vector2(2, 3), 0.0, Pal.INK, false)
	var inner: Rect2 = r.grow(-ink * 0.5 - 1.0)
	for pass_: int in 2:
		var v: float = _trail if pass_ == 0 else value
		if v <= 0.004 or (pass_ == 0 and _trail <= value):
			continue
		var f := Rect2(inner.position, Vector2(maxf(4.0, inner.size.x * v), inner.size.y))
		var c: Color = Pal.PAPER_LIGHT if pass_ == 0 else color.lerp(Color.WHITE, flash * 0.6)
		Sketch.fill(ci, Sketch.rect(f, 21, size.y * 0.28, 1.0), c, true)
		if pass_ == 1:
			if hatch:
				Sketch.hatch(ci, f.grow_individual(-3, -1, -4, -1), Color(Pal.shade(color, 0.35), 0.55), 14.0, 4.0)
			draw_rect(Rect2(f.position + Vector2(5, 3), Vector2(maxf(0.0, f.size.x - 12), maxf(1.5, size.y * 0.12))), Color(1, 1, 1, 0.45))
	for i: int in range(1, segments):
		var x: float = inner.position.x + inner.size.x * i / segments
		draw_line(Vector2(x, inner.position.y + inner.size.y * 0.35), Vector2(x, inner.end.y), Color(Pal.INK, 0.55), 2.0)
	Sketch.line(ci, Sketch.rect(r, 21, size.y * 0.35, 1.5), Pal.INK, ink)
	if show_text != "":
		var fs: int = int(size.y * 0.86)
		Sketch.text(ci, UiTheme.display, Vector2(size.x - 12, size.y * 0.5 + fs * 0.34), show_text, fs, Pal.PAPER_LIGHT, 7, 2)
	if icon_id != "":
		var d: float = size.y * 1.75
		draw_texture_rect(UiIcon.tex(icon_id), Rect2(-d * 0.52, size.y * 0.5 - d * 0.5, d, d), false)
