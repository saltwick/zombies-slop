class_name TitleArt
extends Control
## The game's name as cut-out letters, drawn live from the display font so the title can change in one string.
## One round letter hole gets a googly eye that follows the pointer; damp drips hang from a few letters.

var text: String = ""
var px: int = 190
var lines: PackedStringArray = []
var _t: float = 0.0
var _look := Vector2(0.4, 0.3)
const TONES: Array[Color] = [Color("#fff3d2"), Color("#ffc63f")]

static func make(size_px: int = 190) -> TitleArt:
	var a := TitleArt.new()
	a.px = size_px
	a.put(Data.text("title"))
	return a

func put(t: String) -> void:
	text = t
	lines = t.split(" ")
	custom_minimum_size = Vector2(px * 3.0, px * 0.86 * lines.size())
	queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_t += dt
	var m: Vector2 = (get_local_mouse_position() - Vector2(px, px * 0.5)) / 500.0
	_look = _look.lerp(m.limit_length(1.0), minf(1.0, dt * 6.0))
	queue_redraw()

func _draw() -> void:
	var f: Font = UiTheme.display
	var ci: RID = get_canvas_item()
	var letters: Array = [] # [char, pos, turn, line, index]
	for li: int in lines.size():
		var fs: int = int(px * (1.0 if li == 0 else 1.06))
		var x: float = 6.0 + li * px * 0.34
		for i: int in lines[li].length():
			var ch: String = lines[li][i]
			var w: float = Sketch.width(f, ch, fs)
			var bob: float = sin(_t * 1.1 + i * 0.9 + li * 2.0) * 1.2 if Ui.motion() else 0.0
			var at := Vector2(x + w * 0.5, px * 0.80 + li * px * 0.83 + Sketch._n(9 + li, i) * px * 0.035 + bob)
			letters.append([ch, at, Sketch._n(5 + li * 3, i) * 0.085, li, i, w, fs])
			x += w * 0.985 + px * 0.012
	for pass_: int in 4: # shadow, ink block, paper edge, face
		for l: Array in letters:
			var fs2: int = l[6]
			var p := Vector2(-float(l[5]) * 0.5, 0)
			draw_set_transform(l[1], l[2])
			match pass_:
				0:
					f.draw_string_outline(ci, p + Vector2(px, px) * 0.09, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, int(px * 0.16), Color(0.05, 0.03, 0.12, 0.45))
				1:
					for d: int in 5:
						f.draw_string_outline(ci, p + Vector2(d, d * 1.5) * px * 0.012, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, int(px * 0.17), Pal.INK)
				2:
					_drips(l)
				3:
					var tone: Color = TONES[mini(l[3], 1)]
					f.draw_string(ci, p + Vector2(0, px * 0.018), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Pal.shade(tone, 0.28))
					f.draw_string(ci, p, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, tone)
					if l[0] == "A":
						_eye(Vector2(px * 0.0, -px * 0.36), px * 0.115)
					elif l[0] == "I" and l[3] == 1:
						_eye(Vector2(0, -px * 0.74), px * 0.13)
	draw_set_transform(Vector2.ZERO)

func _eye(c: Vector2, r: float) -> void:
	var ci: RID = get_canvas_item()
	Sketch.shape(ci, Sketch.circle(c, r, 4, 0.03), Color.WHITE, px * 0.03, Vector2(1, 3), 0.0, Pal.INK, false)
	draw_circle(c + _look * r * 0.42 + Vector2(0, r * 0.12), r * 0.46, Pal.INK)
	draw_circle(c + _look * r * 0.42 + Vector2(-r * 0.12, -r * 0.05), r * 0.13, Color.WHITE)

func _drips(l: Array) -> void: # under some letters, in slime green
	if (int(l[4]) * 7 + int(l[3]) * 5) % 3 != 1:
		return
	var ci: RID = get_canvas_item()
	var w: float = l[5]
	for k: int in 2:
		var x: float = (-0.24 + 0.36 * k) * w
		var h: float = px * (0.13 + 0.05 * sin(_t * 0.7 + k * 2.0 + float(l[4])) + 0.05 * k)
		var pts := PackedVector2Array([Vector2(x - 6, -8), Vector2(x + 6, -8), Vector2(x + 5, h * 0.7), Vector2(x + 8, h * 0.9), Vector2(x + 5, h + 5), Vector2(x - 4, h + 5), Vector2(x - 7, h * 0.9), Vector2(x - 5, h * 0.7)])
		Sketch.shape(ci, pts, Pal.GREEN, px * 0.025, Vector2.ZERO, 0.0, Pal.INK, false)
