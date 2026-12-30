class_name OverScreen
extends UiScreen
## Game over, or won and then over: the round on the flip board, everybody's numbers and a prize each. The leader starts again from here.

var round_n: int = 0
var rows: Array = []
var won: bool = false
var _go: StickerButton
var _note: Label

func put(e: Dictionary, p_won: bool) -> OverScreen:
	round_n = int(e.get("round", 0))
	rows = (e.get("stats", []) as Array).duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("kills", 0)) > int(b.get("kills", 0)))
	won = p_won
	return self

func build() -> void:
	can_close = false
	dim(0.72)
	var title: Label = Ui.label(Data.text("over_title_won" if won else "game_over_title"), "Title", 104)
	title.add_theme_color_override("font_color", Pal.GOLD if won else Pal.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ui.tilt(title, -1.2)
	var sub: Label = Ui.label(Data.text("over_text_won" if won else "game_over_sub", {"n": round_n}), "OnNight", 23)
	title.add_theme_font_size_override("font_size", 104 if title.text.length() < 22 else 78)
	var board: Label = Ui.label(Data.text("over_round", {"n": round_n}), "Display", 34, Pal.PAPER_LIGHT)
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cards := Ui.row([], 20, BoxContainer.ALIGNMENT_CENTER)
	var small: bool = rows.size() > 5
	if small:
		cards = null
	var prizes: Dictionary = Awards.give(rows)
	var holder: Control = cards if cards else Ui.grid(4, 16)
	for i: int in rows.size():
		holder.add_child(_card(rows[i], prizes.get(int(rows[i]["id"]), ["rest", "trophy", 0]), i, small))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_go = StickerButton.make(Data.text("over_again"), _again, "Go", "reroll", -1.0)
	var lob: StickerButton = StickerButton.make(Data.text("over_lobby"), func() -> void: app_call("to_lobby"), "Big", "host", 0.8)
	var leave: StickerButton = StickerButton.make(Data.text("pause_leave"), func() -> void: app_call("leave"), "", "quit", -0.6)
	leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var host: bool = bool(lobby().get("is_host", true))
	_note = Ui.label(Data.text("over_wait"), "OnNight", 22)
	var foot := Ui.row([_go, lob, leave] if host else [_note, leave], 24, BoxContainer.ALIGNMENT_CENTER)
	first = _go if host else leave
	if not host:
		_go.free()
		lob.free()
	else:
		_note.free()
	var col := Ui.column([title, board, sub, Ui.gap(0, 14), holder, Ui.gap(0, 18), foot], 6, BoxContainer.ALIGNMENT_CENTER)
	add_child(Ui.full(col))
	var chat := ChatBox.make(false)
	chat.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat.offset_left = 26
	chat.offset_right = 406
	chat.offset_top = -124 # under the cards, also with eight of them
	chat.offset_bottom = -10
	chat.sent.connect(func(t: String) -> void: app_call("send", [{"t": "chat", "m": t}]))
	add_child(chat)
	talk = chat.edit
	if app and app.has_signal("lobby_event"):
		app.connect("lobby_event", hear.bind(chat))

func _card(r: Dictionary, prize: Array, i: int, small: bool) -> Control:
	var c: Color = Pal.player(int(r.get("color", 0)))
	var p: SketchPanel = SketchPanel.make("", {"tape": c, "seed": 100 + i, "fill": Pal.PAPER_LIGHT, "pad": Vector2(18, 16), "gap": 2})
	p.custom_minimum_size = Vector2(300 if small else 264, 0)
	var doll := PlayerDoll.new()
	doll.custom_minimum_size = Vector2(60, 64) if small else Vector2(120, 128)
	doll.put(c, int(r.get("id", 0)), true, false)
	var nm: Label = Ui.label(str(r.get("name", "?")), "Display", 27)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", SketchBox.make(Pal.GOLD if i == 0 else Color("#ffe7a6"), {"seed": i + 3, "ink": 2.5, "shadow": Vector2(2, 3), "pad": Vector2(10, 5)}))
	var a: Dictionary = Awards.row(str(prize[0]))
	var pt: Label = Ui.para(str(a.get("name", "")), 0, "Display", 19 if small else 21)
	var why: Label = Ui.para(str(a.get("desc", "")), 0, "", 15)
	ribbon.add_child(Ui.row([UiIcon.make(prize[1], 40 if small else 48), Ui.wide(Ui.column([pt, why], -3))], 8))
	var nums := Ui.row([], 8, BoxContainer.ALIGNMENT_CENTER)
	for v: Array in [["skull", "kills"], ["headshot", "heads"], ["floor", "downs"], ["revive", "revives"]]:
		var n: Label = Ui.label(str(int(r.get(v[1], 0))), "Strong", 18)
		nums.add_child(Ui.row([UiIcon.make(v[0], 24), n], 2))
	var points := Ui.row([UiIcon.make("points", 32), Ui.label(Ui.num(int(r.get("points", 0))), "Display", 30)], 6)
	if small:
		p.body.add_child(Ui.row([doll, Ui.wide(Ui.column([nm, points], -4))], 8))
	else:
		doll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		points.alignment = BoxContainer.ALIGNMENT_CENTER
		for n2: Control in [doll, nm, points]:
			p.body.add_child(n2)
	p.body.add_child(nums)
	p.body.add_child(Ui.gap(0, 4))
	p.body.add_child(ribbon)
	return Ui.tilt(p, [-1.2, 0.7, -0.5, 1.1][i % 4])

## "Again" means another evening, not the same one: through the lobby for a new number, then straight in.
func _again() -> void:
	app_call("to_lobby")
	if not Args.has("seed"):
		app_call("set_lobby", ["seed", LobbyScreen.new_seed()])
	app_call("send", [{"t": "start"}])
