class_name PlayerSlot
extends Control
## One seat in the lobby: a doll on a blister card, or an empty hook. Leader gets buttons on it.

signal kick(id: int)
signal crown(id: int)
var row: Dictionary = {}
var seat: int = 0
var _doll: PlayerDoll
var _tools: HBoxContainer
var _leader: bool = false
var _me: bool = false

static func make(p_seat: int) -> PlayerSlot:
	var s := PlayerSlot.new()
	s.seat = p_seat
	s.custom_minimum_size = Vector2(176, 236)
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s._doll = PlayerDoll.new()
	s._doll.position = Vector2(23, 40)
	s._doll.size = Vector2(130, 128)
	s._doll.clip_contents = false
	s.add_child(s._doll)
	s._tools = Ui.row([], 2)
	s._tools.position = Vector2(103, 200)
	s.add_child(s._tools)
	for v: Array in [["crown", "lobby_make_leader", s.crown], ["cross", "lobby_kick", s.kick]]:
		var b := Button.new()
		b.flat = true
		b.icon = UiIcon.tex(v[0])
		b.expand_icon = true
		b.custom_minimum_size = Vector2(31, 31)
		b.tooltip_text = Data.text(v[1])
		for k: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, SketchBox.make(Pal.GOLD if k == "hover" else Pal.PAPER_DARK, {"ink": 2.0 if k == "hover" else 0.0, "shadow": Vector2.ZERO, "corner": 5.0, "pad": Vector2(2, 2)}))
		b.pressed.connect(func() -> void: (v[2] as Signal).emit(int(s.row["id"])))
		s._tools.add_child(b)
	Ui.tilt(s, Sketch._n(17, p_seat) * 1.6)
	return s

func put(p: Dictionary, leader: bool, me: bool, i_lead: bool) -> void:
	var fresh: bool = row.is_empty() and not p.is_empty()
	row = p
	_leader = leader
	_me = me
	_doll.visible = not p.is_empty()
	_tools.visible = not p.is_empty() and i_lead and not me
	if not p.is_empty():
		_doll.put(Pal.player(int(p.get("color", 0))), seat, bool(p.get("ready", false)) or leader)
		tooltip_text = "%s, %d ms" % [p.get("name", ""), int(p.get("ping", 0))]
	if fresh and Ui.motion() and is_inside_tree():
		offset_transform_scale = Vector2(0.6, 0.6)
		create_tween().tween_property(self, "offset_transform_scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var r := Rect2(4, 4, size.x - 8, size.y - 8)
	if row.is_empty():
		var pts: PackedVector2Array = Sketch.rect(r.grow(-4), seat + 60, 12, 3)
		Sketch.fill(ci, pts, Color(Pal.NIGHT_DEEP, 0.55))
		for i: int in pts.size(): # dashed: cut here
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			var n: int = int(a.distance_to(b) / 9.0)
			for q: int in range(0, n, 2):
				draw_line(a.lerp(b, float(q) / n), a.lerp(b, float(q + 1) / maxf(n, 1)), Color(Pal.MUTED_ON_NIGHT, 0.75), 3.0)
		Sketch.text(ci, UiTheme.display, Vector2(size.x * 0.5, size.y * 0.5), Data.text("lobby_empty"), 26, Pal.MUTED_ON_NIGHT, 0, 1)
		Sketch.text(ci, UiTheme.body, Vector2(size.x * 0.5, size.y * 0.5 + 26), Data.text("lobby_empty_sub"), 18, Pal.MUTED_ON_NIGHT, 0, 1)
		return
	var c: Color = Pal.player(int(row.get("color", 0)))
	Sketch.shape(ci, Sketch.rect(r, seat + 60, 12, 3), Pal.PAPER_LIGHT, 3.5, Vector2(5, 7))
	var window := Rect2(16, 30, size.x - 32, 138)
	Sketch.shape(ci, Sketch.rect(window, seat + 9, 12, 2), Pal.shade(c, 0.55).lerp(Pal.NIGHT_UP, 0.35), 3.0, Vector2.ZERO)
	for i: int in 9: # rays behind the doll
		var a: float = PI + PI * i / 9.0
		var o := Vector2(size.x * 0.5, 160)
		if i % 2 == 0:
			Sketch.fill(ci, PackedVector2Array([o, o + Vector2(cos(a), sin(a) * 1.5) * 66, o + Vector2(cos(a + 0.3), sin(a + 0.3) * 1.5) * 66]), Color(1, 1, 1, 0.09))
	Sketch.shape(ci, Sketch.circle(Vector2(size.x * 0.5, 17), 6, 4), Pal.NIGHT_UP, 3.0, Vector2.ZERO) # the hook hole
	var who: String = str(row.get("name", "?"))
	var fs: int = 25
	while fs > 15 and Sketch.width(UiTheme.display, who, fs) > size.x - 26:
		fs -= 1
	Sketch.text(ci, UiTheme.display, Vector2(size.x * 0.5, 194), who, fs, Pal.INK, 0, 1)
	var ok: bool = bool(row.get("ready", false)) or _leader
	var note: String = Data.text("lobby_leader" if _leader else ("lobby_ready" if ok else "lobby_not_ready"))
	var tools: bool = _tools.visible
	Sketch.text(ci, UiTheme.bold, Vector2(14.0 if tools else size.x * 0.5, 221), note + (" " + Data.text("lobby_you") if _me else ""), 18, Color("#2f7a2c") if ok else Pal.MUTED, 0, 0 if tools else 1)
	if _leader:
		draw_set_transform(Vector2(22, 22), -0.3)
		draw_texture_rect(UiIcon.tex("crown"), Rect2(-26, -26, 52, 52), false)
		draw_set_transform(Vector2.ZERO)
	if ok:
		draw_texture_rect(UiIcon.tex("check"), Rect2(size.x - 46, 8, 42, 42), false)
