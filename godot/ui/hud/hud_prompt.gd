class_name HudPrompt
extends HudPart
## What F does right now, what it costs and why not. Under it short messages (toasts).

var _p: Dictionary = {}
var _look: Dictionary = {} # _p as it is drawn
var _text: String = ""
var _shake: float = 0.0
var _in: float = 0.0
var _toasts: Array[Dictionary] = []
var _ticket: HudTicket
var _hidden: bool = false

func put(p: Dictionary) -> void:
	if p == _p:
		return
	if _p.is_empty() or str(p.get("id", "")) != str(_p.get("id", "")):
		_in = 1.0
	_p = p
	_ticket = null if p.is_empty() else HudTicket.about(ctx, p)
	if _ticket and p.has("vars"): # the slip says it better than one long line
		p = p.duplicate(true)
		p["vars"]["desc"] = ""
	_look = p
	_text = "" if p.is_empty() else (str(p["text"]) if p.has("text") else Data.text(str(p.get("key", "")), p.get("vars", {}))).trim_suffix(": ")
	queue_redraw()

func deny() -> void:
	_shake = 1.0

func toast(s: String, c: Color) -> void:
	if s == "":
		return
	for t: Dictionary in _toasts:
		if t["s"] == s:
			t["t"] = 0.3
			return
	_toasts.append({"s": s, "c": c, "t": 0.0})
	if _toasts.size() > 3:
		_toasts.pop_front()
	queue_redraw()

func tick(dt: float) -> void:
	var hide_: bool = hud.shop.visible or hud.glow.on_top()
	if hide_ != _hidden:
		_hidden = hide_
		queue_redraw()
	if _shake > 0.0 or _in > 0.0:
		_shake = maxf(0.0, _shake - dt * 3.2)
		_in = maxf(0.0, _in - dt * 8.0)
		queue_redraw()
	if not _toasts.is_empty():
		for i in range(_toasts.size() - 1, -1, -1):
			var t: Dictionary = _toasts[i]
			if t.t < 0.125 or t.t + dt > 4.0 - 1.0 / 3.0:
				queue_redraw()
			t.t += dt
			if t.t >= 4.0:
				_toasts.remove_at(i)

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var mid := Vector2(size.x * 0.5, size.y * (0.585 if _ticket else 0.64))
	var ticket_h: float = 0.0
	if _text != "" and not _hidden:
		var ok: bool = bool(_look.get("ok", true))
		var cost: int = int(_look.get("cost", 0))
		var fs: int = 24
		var key: String = KeyCap.label_for("interact")
		if Controls.using_pad and Controls.shared():
			key = Data.text("pad_hold") + " " + key
		var lines: PackedStringArray = _wrap(_text, fs)
		var tw: float = 0.0
		for l: String in lines:
			tw = maxf(tw, Sketch.width(UiTheme.bold, l, fs))
		var price: String = Ui.num(cost)
		var pw: float = Sketch.width(UiTheme.display, price, 30) + 58 if cost > 0 else 0.0
		var kw: float = maxf(42, Sketch.width(UiTheme.display, key, 28) + 20)
		var h: float = 34.0 + lines.size() * 28.0
		var w: float = tw + 48 + kw * 0.5 + (pw + 10 if cost > 0 else 0.0)
		var off := Vector2(sin(_shake * 30.0) * 12.0 * _shake, _in * _in * 14.0)
		var r := Rect2(mid + off - Vector2(w * 0.5 - 14, h * 0.5), Vector2(w, h))
		Sketch.shape(ci, Sketch.rect(r, 23, 9, 3), Pal.PAPER_LIGHT if ok else Color("#cbbfae"), 3.2, Vector2(4, 6))
		for i: int in lines.size():
			Sketch.text(ci, UiTheme.bold, Vector2(r.position.x + kw * 0.5 + 18, r.position.y + 39 + i * 28), lines[i], fs, Pal.INK if ok else Color("#5a4f6e"))
		if _look.has("keys") and not _look.has("also"): # both slots are full: their keys, one line each
			icon("hammer" if _look.has("mods") else "glow_ability", Vector2(r.position.x, r.get_center().y), 46)
		elif ok or cost > 0:
			KeyCap.draw_cap(ci, Rect2(r.position.x - kw * 0.55, r.get_center().y - 23, kw, 42), key)
		else:
			icon("lock", Vector2(r.position.x, r.get_center().y), 54)
		if _look.has("small") or _look.has("keys"):
			_under(ci, Vector2(mid.x, r.end.y + 10))
		if _ticket:
			ticket_h = _ticket.height()
			_ticket.draw(self, Vector2(mid.x, r.end.y + 8))
		if cost > 0:
			var tag := Rect2(r.end.x - pw - 8, r.get_center().y - 21, pw, 42)
			Sketch.shape(ci, Sketch.turned(Sketch.rect(tag, 7, 7, 2), 0.035, tag.get_center()), Pal.GOLD if ok else Pal.RED, 3.0, Vector2(2, 3))
			icon("points" if ok else "cross", Vector2(tag.position.x + 20, tag.get_center().y), 34)
			Sketch.text(ci, UiTheme.display, Vector2(tag.position.x + 40, tag.get_center().y + 11), price, 30, Pal.INK)
	var y: float = size.y * 0.735
	if ticket_h > 0.0:
		y = mid.y + 40 + ticket_h + 8
	for t: Dictionary in _toasts:
		var a: float = clampf(minf(float(t["t"]) * 8.0, (4.0 - float(t["t"])) * 3.0), 0.0, 1.0)
		var tw2: float = Sketch.width(UiTheme.bold, t["s"], 20)
		var r2 := Rect2(size.x * 0.5 - tw2 * 0.5 - 24, y + (1.0 - a) * 10, tw2 + 48, 37)
		Sketch.shape(ci, Sketch.rect(r2, hash(t["s"]) % 50, 7, 2), Color(Pal.NIGHT, 0.94 * a), 3.0, Vector2(2, 4))
		Sketch.shape(ci, Sketch.rect(Rect2(r2.position + Vector2(5, 5), Vector2(9, 27)), 3, 3, 1), Color(t["c"], a), 0.0, Vector2.ZERO)
		Sketch.text(ci, UiTheme.bold, Vector2(r2.position.x + 27, r2.position.y + 26), t["s"], 20, Color(Pal.PAPER_LIGHT, a))
		y += 44

## A spot at an altar or bench: what it is, what it costs me besides points, and in the quiet that holding the key opens the page.
func _under(ci: RID, at: Vector2) -> void:
	for k: Array in _look.get("keys", []):
		var kw: float = maxf(34, Sketch.width(UiTheme.display, k[0], 23) + 16)
		var tw: float = Sketch.width(UiTheme.bold, k[1], 21)
		var line := Rect2(at.x - (kw + tw + 40) * 0.5, at.y, kw + tw + 40, 40)
		Sketch.shape(ci, Sketch.rect(line, 13, 7, 2), Color(Pal.PAPER_LIGHT if _look["ok"] else Color("#cbbfae"), 0.97), 2.6, Vector2(2, 4))
		KeyCap.draw_cap(ci, Rect2(line.position + Vector2(8, 4), Vector2(kw, 31)), k[0])
		Sketch.text(ci, UiTheme.bold, line.position + Vector2(kw + 22, 27), k[1], 21, Pal.INK)
		at.y += 46
	for l: Array in [[_look.get("small", ""), Pal.NIGHT, Pal.PAPER_LIGHT, 19], [_look.get("warn", ""), Pal.GOLD, Pal.INK, 19],
			[Data.text("pad_page" if Controls.using_pad and Controls.shared() else "spot_page", {"key": KeyCap.label_for("interact")}) if _look.get("page", false) else "", Pal.PAPER, Pal.INK, 17]]:
		if l[0] == "":
			continue
		var w: float = Sketch.width(UiTheme.bold, l[0], l[3])
		var r := Rect2(at.x - w * 0.5 - 16, at.y, w + 32, 33)
		Sketch.shape(ci, Sketch.rect(r, 31, 7, 2), Color(l[1], 0.94), 2.6, Vector2(2, 4))
		Sketch.text(ci, UiTheme.bold, Vector2(r.position.x + 16, r.position.y + 23), l[0], l[3], l[2])
		at.y += 39

func _wrap(s: String, fs: int) -> PackedStringArray:
	if Sketch.width(UiTheme.bold, s, fs) < 520:
		return [s]
	var out: PackedStringArray = [""]
	for word: String in s.split(" "):
		if Sketch.width(UiTheme.bold, out[-1] + " " + word, fs) > 500 and out[-1] != "":
			out.append("")
		out[-1] = word if out[-1] == "" else out[-1] + " " + word
	return out
