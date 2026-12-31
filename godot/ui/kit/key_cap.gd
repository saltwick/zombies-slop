class_name KeyCap
extends Control
## A keyboard key or mouse button. Give it an action of core/controls.gd ("interact") and it shows what that is bound to right now, or a fixed text.

var action: String = ""
var fixed: String = ""
var px: float = 34.0
var _shown: String = ""

static func make(what: String, size_px: float = 34.0, is_action: bool = true) -> KeyCap:
	var k := KeyCap.new()
	k.px = size_px
	if is_action:
		k.action = what
	else:
		k.fixed = what
	k.refresh()
	return k

static func label_for(act: String) -> String:
	var s: String = Controls.label(act)
	return {"LMB": "mouse_l", "RMB": "mouse_r", "Escape": "Esc"}.get(s, s)

func _ready() -> void:
	Settings.prompts_changed.connect(refresh)
	refresh()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func refresh() -> void:
	var s: String = fixed if action == "" else label_for(action)
	if s != _shown:
		_shown = s
		custom_minimum_size = Vector2(maxf(px, Sketch.width(UiTheme.display, _short(), int(px * 0.68)) + px * 0.5) if not s.begins_with("mouse_") else px * 0.86, px + 4)
		queue_redraw()

func _short() -> String:
	return _shown

func _draw() -> void:
	draw_cap(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(size.x, px)), _shown)

static func draw_cap(ci: RID, r: Rect2, s: String, pressed: bool = false) -> void:
	if s.begins_with("mouse_"):
		var body: PackedVector2Array = Sketch.rect(r, 3, r.size.x * 0.42, 1.0)
		Sketch.shape(ci, body, Pal.PAPER_LIGHT, 2.5, Vector2(1, 3))
		var half := Rect2(r.position + Vector2(3 if s == "mouse_l" else r.size.x * 0.5, 3), Vector2(r.size.x * 0.5 - 3, r.size.y * 0.42))
		Sketch.fill(ci, Sketch.rect(half, 3, 6, 0.0), Pal.RED)
		Sketch.line(ci, PackedVector2Array([Vector2(r.get_center().x, r.position.y + 2), Vector2(r.get_center().x, r.position.y + r.size.y * 0.46)]), Pal.INK, 2.5, false)
		Sketch.line(ci, body, Pal.INK, 2.5)
		return
	if Controls.using_pad and s in ["A","B","X","Y","×","○","□","△"]:
		_face(ci, r, s, pressed)
		return
	var d: float = 1.0 if pressed else r.size.y * 0.12
	Sketch.shape(ci, Sketch.rect(Rect2(r.position + Vector2(0, d), r.size), 9, 6.0, 1.0), Pal.PAPER_DARK.darkened(0.25), 2.5, Vector2.ZERO)
	Sketch.shape(ci, Sketch.rect(Rect2(r.position + Vector2(0, 0.0 if not pressed else d), r.size - Vector2(0, d * 0.4)), 9, 6.0, 1.0), Pal.PAPER_LIGHT, 2.5, Vector2.ZERO)
	var fs: int = int(r.size.y * 0.68)
	while Controls.using_pad and fs > 10 and Sketch.width(UiTheme.display, s, fs) > r.size.x - 4:
		fs -= 1
	Sketch.text(ci, UiTheme.display, Vector2(r.get_center().x, r.position.y + r.size.y * 0.74 + (d if pressed else 0.0)), s, fs, Pal.INK, 0, 1)

# Draw the four shapes ourselves so they also work with fonts missing those glyphs.
static func _face(ci: RID, r: Rect2, s: String, pressed: bool) -> void:
	var c := r.get_center() + Vector2(0, 2 if pressed else 0)
	var radius := minf(r.size.x, r.size.y) * 0.5
	var tone: Color = {"A":Pal.TEAL, "B":Pal.RED, "X":Pal.CYAN, "Y":Pal.GOLD}.get(s, Pal.PAPER_LIGHT)
	Sketch.shape(ci, Sketch.circle(c, radius, 12, 0.04), tone, 2.5, Vector2(1, 1 if pressed else 3))
	var d := radius * 0.44
	var a := Vector2(d, d)
	var b := Vector2(-d, d)
	match s:
		"×":
			Sketch.line(ci, [c - a, c + a], Pal.INK, 3, false)
			Sketch.line(ci, [c - b, c + b], Pal.INK, 3, false)
		"○": Sketch.line(ci, Sketch.circle(c, d * 1.2), Pal.INK, 3)
		"□": Sketch.line(ci, [c - a, c - b, c + a, c + b], Pal.INK, 3)
		"△": Sketch.line(ci, [c - Vector2(0, d * 1.25), c + a * 1.1, c + b * 1.1], Pal.INK, 3)
		_: Sketch.text(ci, UiTheme.display, c + Vector2(0, radius * 0.5), s, int(radius * 1.4), Pal.INK, 0, 1)
