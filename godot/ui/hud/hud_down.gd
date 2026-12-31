class_name HudDown
extends HudPart
## On the floor, dead, watching: a card under the banner spot that says how long, what still works and which key helps.

var _sig: String = ""

func slow() -> void:
	var m: Dictionary = ctx.me
	var s: String = ""
	if m.get("dead", false):
		var who: int = int(ctx.player.spectating) if ctx.player else -1
		s = "dead|%s" % ctx.row(who).get("name", "")
	elif m.get("down", false):
		s = "down|%d|%.2f" % [ceili(hud.left(m.get("bleed", 0))), float(m.get("rev", 0))]
	if s != _sig:
		_sig = s
		queue_redraw()

func _draw() -> void:
	if _sig == "":
		return
	var ci: RID = get_canvas_item()
	var dead: bool = _sig.begins_with("dead")
	var c := Vector2(size.x * 0.5, size.y * (0.24 if not dead else 0.16))
	var r := Rect2(c - Vector2(350, 72), Vector2(700, 138))
	Sketch.shape(ci, Sketch.turned(Sketch.rect(r, 15, 12, 5), -0.012, c), Pal.NIGHT if dead else Pal.PAPER_LIGHT, 4.0, Vector2(6, 9), 3.0)
	var on: Color = Pal.PAPER_LIGHT if dead else Pal.INK
	var left_: Vector2 = Vector2(r.position.x + 78, c.y)
	if dead:
		icon("ghost", left_, 118)
	else: # a clock of blood
		var secs: int = int(_sig.get_slice("|", 1))
		var k: float = clampf(secs / maxf(1.0, float(Data.t("player").get("bleedout", 30))), 0.0, 1.0)
		Sketch.shape(ci, Sketch.circle(left_, 50, 3, 0.03), Color("#38305f"), 4.0, Vector2(3, 4))
		var pie := PackedVector2Array([left_])
		for i: int in 33:
			pie.append(left_ + Vector2.from_angle(-PI / 2 + TAU * k * i / 32.0) * 46)
		Sketch.fill(ci, pie, Pal.RED, true)
		ink_text(left_ + Vector2(0, 19), str(secs), 56, Pal.PAPER_LIGHT, 1)
	var x: float = r.position.x + 146
	Sketch.text(ci, UiTheme.display, Vector2(x, c.y - 18), Data.text("dead_title" if dead else "down_title"), 46, Pal.GOLD if dead else Pal.RED_DARK)
	var line: String = Data.text("dead_text" if dead else "down_text")
	var fs: int = 20
	while fs > 15 and Sketch.width(UiTheme.bold, line, fs) > r.end.x - x - 24:
		fs -= 1
	Sketch.text(ci, UiTheme.bold, Vector2(x, c.y + 12), line, fs, on)
	if dead:
		var who: String = _sig.get_slice("|", 1)
		if who != "":
			Sketch.text(ci, UiTheme.bold, Vector2(x, c.y + 43), Data.text("dead_watch", {"name": who}), 20, Pal.CYAN)
			KeyCap.draw_cap(ci, Rect2(r.end.x - 92, c.y + 20, 30, 34), KeyCap.label_for("fire"))
			KeyCap.draw_cap(ci, Rect2(r.end.x - 54, c.y + 20, 30, 34), KeyCap.label_for("ads"))
	else:
		var kx: float = x
		for v: Array in [["help", "down_help"], ["honk", "down_honk"]]:
			KeyCap.draw_cap(ci, Rect2(kx, c.y + 25, 32, 30), KeyCap.label_for(v[0]))
			kx += 42 + Sketch.text(ci, UiTheme.bold, Vector2(kx + 40, c.y + 48), Data.text(v[1]), 20, Pal.INK) + 26
