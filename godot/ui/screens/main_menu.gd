class_name MainMenu
extends UiScreen
## Title, what to do, who you are. App may hand over a live 3D view with set_live(); without one the paper night is shown.

var _live: Control
var _join: Control
var _code: LineEdit
var _error: PanelContainer
var _error_text: Label
var _busy: Label

func build() -> void:
	can_close = false
	_live = Control.new()
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(_live))
	_live.add_child(PaperBackdrop.new())
	var title: TitleArt = TitleArt.make(196)
	title.position = Vector2(66, 6)
	add_child(title)
	var tag := Ui.panel("", Ui.label(Data.text("tagline"), "Strong", 20))
	tag.add_theme_stylebox_override("panel", SketchBox.make(Pal.PAPER_LIGHT, {"cut": SketchBox.Cut.RIBBON, "ink": 3.0, "pad": Vector2(26, 6)}))
	tag.position = Vector2(92, 362)
	add_child(Ui.tilt(tag, -1.6))
	var list := Ui.column([], 11)
	list.position = Vector2(92, 424)
	add_child(list)
	var go: StickerButton = StickerButton.make(Data.text("menu_solo"), _solo, "Go", "play", -1.4)
	go.alignment = HORIZONTAL_ALIGNMENT_LEFT
	go.custom_minimum_size = Vector2(400, 76)
	go.add_theme_font_size_override("font_size", 42)
	var host: StickerButton = StickerButton.make(Data.text("menu_host"), _host, "Big", "host", 0.8)
	var join: StickerButton = StickerButton.make(Data.text("menu_join"), _toggle_join, "Big", "join", -0.7)
	for b: StickerButton in [host, join]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(360, 62)
	for b: StickerButton in [go, host, join]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		list.add_child(b)
	var small := Ui.row([], 12)
	for v: Array in [["menu_settings", "gear", _open.bind("settings"), 1.0], ["menu_how", "tutor", _open.bind("how"), -1.2], ["menu_credits", "credits", _open.bind("credits"), 0.7], ["menu_quit", "quit", _quit, -0.8]]:
		small.add_child(StickerButton.make(Data.text(v[0]), v[2], "", v[1], v[3]))
	list.add_child(Ui.gap(0, 2))
	list.add_child(small)
	if Args.dev():
		var dev: StickerButton = dev_button()
		dev.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dev.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		dev.offset_right = -24
		dev.offset_top = 44
		add_child(dev)
	var me: NameTag = NameTag.make()
	me.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	me.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	me.grow_vertical = Control.GROW_DIRECTION_BEGIN
	me.offset_right = -56
	me.offset_bottom = -44
	add_child(Ui.tilt(me, 2.2))
	add_child(UpdateNote.make(Updater))
	_build_join()
	first = go
	if app and app.has_signal("join_failed"):
		app.connect("join_failed", fail)

func _build_join() -> void:
	var p: SketchPanel = SketchPanel.make(Data.text("join_title"), {"color": Pal.TEAL, "tape": Pal.GOLD, "tilt": 0.5})
	p.position = Vector2(620, 262)
	p.custom_minimum_size.x = 470
	_join = p
	p.visible = false
	add_child(p)
	p.body.add_child(Ui.para(Data.text("join_help"), 410, "Note"))
	_code = LineEdit.new()
	_code.placeholder_text = Data.text("join_placeholder")
	_code.custom_minimum_size.y = 54
	_code.max_length = 120
	_code.text_submitted.connect(func(_t: String) -> void: _go_join())
	_code.text_changed.connect(func(_t: String) -> void: _error.visible = false)
	p.body.add_child(Ui.row([Ui.wide(_code), StickerButton.make(Data.text("join_paste"), _paste, "", "copy")]))
	p.body.add_child(Ui.row([StickerButton.make(Data.text("join_go"), _go_join, "Go", "", -0.8), Ui.spring()]))
	_busy = Ui.label("", "Strong")
	_busy.visible = false
	p.body.add_child(_busy)
	_error_text = Ui.para("", 380, "Strong", 19, Pal.PAPER_LIGHT)
	_error = Ui.panel("", _error_text)
	_error.add_theme_stylebox_override("panel", SketchBox.make(Pal.RED_DARK, {"shadow": Vector2.ZERO, "pad": Vector2(16, 9)}))
	_error.visible = false
	p.body.add_child(_error)
	var recent: Variant = Settings.value("recent_games")
	if recent is Array and not (recent as Array).is_empty():
		p.body.add_child(Ui.label(Data.text("join_recent"), "Note"))
		var row := HFlowContainer.new()
		for r: Variant in (recent as Array).slice(0, 4):
			var code: String = str(r)
			row.add_child(StickerButton.make(code if code.length() < 22 else code.left(20) + "..", func() -> void: _code.text = code; _go_join(), "Choice"))
		p.body.add_child(row)

## A camera view from App: any Control, usually a SubViewportContainer.
func set_live(view: Control) -> void:
	Ui.clear(_live)
	_live.add_child(Ui.full(view))
	var shade := ColorRect.new() # keeps the left side calm enough for the text
	shade.color = Color(Pal.NIGHT_DEEP, 0.35)
	Ui.full(shade)
	_live.add_child(shade)

## Pages on top keep the picture and lose the buttons.
func only_picture(on: bool) -> void:
	for c: Node in get_children():
		if c != _live:
			(c as CanvasItem).visible = not on and c != _join

func _solo() -> void:
	app_call("quick_play")

func _host() -> void:
	app_call("host", [{}])

func _open(page: String) -> void:
	if ui:
		ui.call("push", page)

func _quit() -> void:
	App.request_quit()

func _toggle_join() -> void:
	show_join(not _join.visible)

func show_join(on: bool) -> void:
	_join.visible = on
	if on:
		_code.grab_focus()
		if Ui.motion():
			_join.pivot_offset = Vector2(0, 80)
			_join.scale = Vector2(0.8, 0.8)
			create_tween().tween_property(_join, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _paste() -> void:
	_code.text = DisplayServer.clipboard_get().strip_edges().left(120)
	_code.caret_column = _code.text.length()
	_error.visible = false

func _go_join() -> void:
	var code: String = _code.text.strip_edges()
	if code == "":
		fail("empty")
		return
	var recent: Array = [code]
	var old: Variant = Settings.value("recent_games")
	if old is Array:
		for r: Variant in old:
			if r != code and recent.size() < 5:
				recent.append(r)
	Settings.put("recent_games", recent)
	_error.visible = false
	_busy.text = Data.text("join_busy")
	_busy.visible = true
	app_call("join", [code])

## App sends ready text plus a code word in App.last_why; ours is used when we have one for that code.
func _why(text: String) -> String:
	var w: Variant = app.get("last_why") if app else null
	return str(w) if w != null and str(w) != "" and Data.strings.has("join_fail_" + str(w)) else text

func fail(why: String) -> void:
	_busy.visible = false
	if not _join.visible:
		show_join(true)
	var key: String = _why(why)
	var host: Variant = app.get("host_protocol") if app and key == "version" else null
	if host is int and host > 0: # say whose game is the old one, and look for the update when it is ours
		key = "version_mine" if host > Protocol.VERSION else "version_theirs"
		if key == "version_mine" and Updater.state != "off":
			key = "version_update"
			Updater.check(true)
	_error_text.text = Ui.tr_or("join_fail_" + key, why)
	_error.visible = true
	Ui.sound("deny")
