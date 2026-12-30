class_name HudBanner
extends HudPart
## Big news, one at a time, slapped onto the screen like a sticker. Comic captions for kill streaks burst beside the fight.

var _queue: Array[Dictionary] = []
var _now: Dictionary = {}
var _t: float = 0.0
var _comic: Dictionary = {}

func push(big: String, small: String, color: Color, secs: float) -> void:
	for i: int in range(_queue.size() - 1, -1, -1): # newer news about the same thing
		if _queue[i]["big"] == big:
			_queue.remove_at(i)
	if _now.get("big") == big:
		_t = float(_now["d"])
	if _queue.size() > 3:
		_queue.pop_front()
	_queue.append({"big": big, "small": _wrap(small), "c": color, "d": secs})

## The tannoy talks a lot: two lines at most look like a slip, one long line looks like a mistake.
func _wrap(s: String) -> PackedStringArray:
	if s == "":
		return []
	if s.length() < 52:
		return [s]
	var at: int = s.rfind(" ", int(s.length() * 0.54))
	return [s.left(at), s.substr(at + 1)]

func comic(text: String, color: Color) -> void:
	_comic = {"s": text, "c": color, "t": 0.0, "r": randf_range(-0.16, 0.16), "side": -1.0 if randf() < 0.5 else 1.0}

func clear() -> void:
	_queue.clear()
	_now = {}
	queue_redraw()

func tick(dt: float) -> void:
	visible = not hud.wants_cursor() # the glow-up cards need the space
	if not _comic.is_empty():
		_comic["t"] += dt
		if _comic["t"] > 1.1:
			_comic = {}
		queue_redraw()
	if _now.is_empty():
		if _queue.is_empty():
			return
		_now = _queue.pop_front()
		_t = 0.0
	var last := _t
	_t += dt
	if _t > float(_now["d"]) * (0.7 if not _queue.is_empty() else 1.0):
		_now = {}
	if _now.is_empty() or last <= 0.18 or _t >= float(_now["d"]) - 0.2:
		queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	if not _now.is_empty():
		var out: float = clampf((float(_now["d"]) - _t) * 5.0, 0.0, 1.0)
		var k: float = clampf(_t / 0.18, 0.0, 1.0)
		var s: float = (1.55 - 0.55 * k if Ui.motion() else 1.0) * (0.9 + 0.1 * out)
		var a: float = minf(k * 1.5, out)
		var c := Vector2(size.x * 0.5, size.y * 0.235)
		draw_set_transform(c, -0.022, Vector2(s, s))
		var big: String = _now["big"]
		var fs: int = 74 if big.length() < 18 else 54
		var tone: Color = _now["c"]
		var bw: float = Sketch.width(UiTheme.display, big, fs)
		var r := Rect2(-bw * 0.5 - 38, -52, bw + 76, 84)
		Sketch.shape(ci, Sketch.rect(r, big.length() + 3, 12, 5), Color(tone, a), 4.0, Vector2(6, 9), 4.0)
		Sketch.text(ci, UiTheme.display, Vector2(0, fs * 0.34 - 10), big, fs, Color(Pal.on(tone), a), 0, 1)
		var small: PackedStringArray = _now["small"]
		if not small.is_empty():
			var sw: float = 0.0
			for l: String in small:
				sw = maxf(sw, Sketch.width(UiTheme.bold, l, 23))
			var r2 := Rect2(-sw * 0.5 - 26, 40, sw + 52, 14 + 28 * small.size())
			Sketch.shape(ci, Sketch.turned(Sketch.rect(r2, 9, 7, 3), 0.03, r2.get_center()), Color(Pal.PAPER_LIGHT, a), 3.2, Vector2(4, 6))
			draw_set_transform(c + r2.get_center().rotated(-0.022) * s, 0.008, Vector2(s, s))
			for i: int in small.size():
				Sketch.text(ci, UiTheme.bold, Vector2(0, 8 + (i - (small.size() - 1) * 0.5) * 28), small[i], 23, Color(Pal.INK, a), 0, 1)
		draw_set_transform(Vector2.ZERO)
	if not _comic.is_empty():
		var t: float = _comic["t"]
		var pop: float = 1.0 if not Ui.motion() else (0.5 + 0.6 * minf(1.0, t / 0.1) - 0.1 * clampf((t - 0.1) / 0.08, 0.0, 1.0))
		var al: float = clampf((1.1 - t) * 4.0, 0.0, 1.0)
		var at := Vector2(size.x * (0.5 + _comic["side"] * 0.27), size.y * 0.36) # beside the fight, not on top of it
		var word: String = _comic["s"]
		var w: float = Sketch.width(UiTheme.display, word, 46)
		draw_set_transform(at, _comic["r"], Vector2(pop, pop) * 0.75)
		var burst := PackedVector2Array()
		for i: int in 26:
			var rr: float = 1.0 if i % 2 == 0 else 0.76
			burst.append(Vector2.from_angle(TAU * i / 26.0) * Vector2(w * 0.5 + 62, 66) * rr * (1.0 + Sketch._n(3, i) * 0.08))
		Sketch.shape(ci, burst, Color(_comic["c"], al), 4.0, Vector2(5, 7), 3.0)
		Sketch.text(ci, UiTheme.display, Vector2(0, 16), word, 46, Color(Pal.on(_comic["c"]), al), 0, 1)
		draw_set_transform(Vector2.ZERO)
