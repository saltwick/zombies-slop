class_name HudBoss
extends HudPart
## Top middle: a big thing's health. One bar, or three lives for the boss with stages. Says in words when it cannot be hurt.

var _b: Dictionary = {}
var _trail: Array[float] = [1.0, 1.0, 1.0]
var _t: float = 0.0

func setup() -> void:
	anchor(Control.PRESET_CENTER_TOP, Vector2(0, 14), Vector2(760, 130))

func tick(dt: float) -> void:
	if _b.is_empty():
		return
	_t += dt
	for i: int in 3:
		var v: float = _fill(i)
		if _trail[i] > v:
			_trail[i] = maxf(v, _trail[i] - dt * 0.25)
			queue_redraw()
		else:
			_trail[i] = v
	if _b.get("inv", false):
		queue_redraw()

func slow() -> void:
	var v: Variant = ctx.G.get("boss")
	var b: Dictionary = v if v is Dictionary else {}
	if b != _b:
		if _b.is_empty():
			_trail = [1.0, 1.0, 1.0]
		_b = b.duplicate()
		queue_redraw()

func _fill(i: int) -> float:
	var stage: int = int(_b.get("stage", 1))
	return 0.0 if i + 1 < stage else (1.0 if i + 1 > stage else clampf(float(_b.get("hp", 0)) / maxf(1.0, float(_b.get("max", 1))), 0.0, 1.0))

func _draw() -> void:
	if _b.is_empty():
		return
	var ci: RID = get_canvas_item()
	var stages: int = int(_b.get("stages", 3 if _b.has("stage") else 1))
	var stage: int = int(_b.get("stage", 1))
	var inv: bool = bool(_b.get("inv", false))
	var full := Rect2(20, 40, size.x - 40, 30)
	var x: float = full.position.x
	for i: int in stages: # the living stage is wide, the others wait small
		var w: float = full.size.x if stages == 1 else (full.size.x - 20) * (0.56 if i + 1 == stage else 0.22)
		var r := Rect2(x, full.position.y, w, full.size.y)
		x += w + 10
		var pts: PackedVector2Array = Sketch.rect(r, 40 + i, 9, 2)
		Sketch.shape(ci, pts, Color("#38305f"), 4.0, Vector2(3, 5), 0.0, Pal.INK, false)
		for pass_: int in 2:
			var v: float = _trail[i] if pass_ == 0 else _fill(i)
			if v > 0.005:
				var c: Color = Pal.PAPER_LIGHT if pass_ == 0 else (Pal.GREY if inv and i + 1 == stage else (Pal.RED if not _b.get("rage", false) else Pal.ORANGE))
				var f := Rect2(r.position + Vector2(4, 4), Vector2((w - 8) * v, r.size.y - 8))
				Sketch.fill(ci, Sketch.rect(f, 40 + i, 6, 1), c, true)
				if pass_ == 1 and inv and i + 1 == stage:
					Sketch.hatch(ci, f, Color(Pal.INK, 0.35), 18, 7)
		Sketch.line(ci, pts, Pal.INK, 4.0)
		if stages > 1:
			if i + 1 < stage:
				icon("cross", r.get_center(), 34)
			else:
				ink_text(Vector2(r.end.x - 12, r.end.y - 7), ["I", "II", "III"][i], 24, Pal.PAPER_LIGHT, 2)
	var nm: String = str(_b.get("name", ""))
	var nw: float = Sketch.width(UiTheme.display, nm, 32) + 44
	var tag := Rect2(size.x * 0.5 - nw * 0.5, 0, nw, 40)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(tag, 12, 7, 2), -0.014, tag.get_center()), Pal.PAPER_LIGHT, 3.5, Vector2(3, 5))
	Sketch.text(ci, UiTheme.display, Vector2(size.x * 0.5, 31), nm, 32, Pal.RED_DARK, 0, 1)
	icon("skull", Vector2(full.position.x + 2, full.get_center().y), 60)
	var note: String = ""
	if inv:
		note = Data.text("boss_hearts", {"n": int(_b.get("hearts", 0))}) if int(_b.get("hearts", 0)) > 0 else Data.text("boss_inv")
	elif _b.get("rage", false):
		note = Data.text("boss_rage")
	if note != "":
		ink_text(Vector2(size.x * 0.5, 99), note, 26, Pal.GOLD, 1)
