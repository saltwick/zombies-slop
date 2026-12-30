class_name HudFeed
extends HudPart
## Left edge, middle: who did what. Lines are [name, colour] pairs and plain strings, fade after some seconds. Sits above the chat.

const KEEP := 6
const SECS := 7.0
const WIDE := 440.0
const INDENT := 32.0
const FS := 19
var _rows: Array[Dictionary] = []
var _tray := false

func setup() -> void:
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	offset_left = 26
	offset_right = 520
	offset_top = -10
	offset_bottom = 170

## bits: String, [String, Color] or {icon: id}. Laid out once here: long lines break before they reach the prompt in the middle.
func push(bits: Array) -> void:
	var out: Array = [] # [icon or "", text, colour, x, line]
	var x: float = 0.0
	var line: int = 0
	for b: Variant in bits:
		if b is Dictionary:
			out.append([str(b["icon"]), "", Color.WHITE, x + 14.0, line])
			x += 32.0
			continue
		var c: Color = b[1] if b is Array else Pal.PAPER_LIGHT
		var run: String = ""
		var from: float = x
		for word: String in str(b[0] if b is Array else b).split(" ", false):
			var longer: String = word if run == "" else run + " " + word
			if from + Sketch.width(UiTheme.bold, longer, FS) > WIDE and (run != "" or from > INDENT):
				if run != "":
					out.append(["", run, c, from, line])
				line += 1
				from = INDENT
				longer = word
			run = longer
		if run != "":
			out.append(["", run, c, from, line])
			x = from + Sketch.width(UiTheme.bold, run, FS) + 6.0
	_rows.append({"b": out, "t": 0.0, "lines": line + 1})
	if _rows.size() > KEEP:
		_rows.pop_front()
	queue_redraw()

func tick(dt: float) -> void:
	if _rows.is_empty():
		return
	var tray: bool = ctx.weapons is Weapons and ctx.weapons.current == "cards"
	if _tray != tray:
		_tray = tray
		queue_redraw()
	for i in range(_rows.size() - 1, -1, -1):
		var r := _rows[i]
		if r.t < 1.0 / 6.0 or r.t + dt > SECS - 0.625:
			queue_redraw()
		r.t += dt
		if r.t >= SECS:
			_rows.remove_at(i)

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var y: float = 2.0 if _tray else size.y - 14
	for i: int in range(_rows.size() - 1, -1, -1):
		var r: Dictionary = _rows[i]
		var a: float = clampf((SECS - float(r["t"])) * 1.6, 0.0, 1.0)
		var x: float = -26.0 * pow(maxf(0.0, 1.0 - float(r["t"]) * 6.0), 2)
		y -= 24.0 * (int(r["lines"]) - 1)
		for b: Array in r["b"]:
			var at := Vector2(x + float(b[3]), y + 24.0 * int(b[4]))
			if b[0] != "":
				icon(b[0], at - Vector2(0, 6), 30, Color(1, 1, 1, a))
			else:
				Sketch.text(ci, UiTheme.bold, at, b[1], FS, Color(b[2], a), 7)
		y -= 30.0
