class_name MainMenu
extends UiScreen
## Title, what to do, who you are. App may hand over a live 3D view with set_live(); without one the paper night is shown.

const Relay := preload("res://net/relay_link.gd")
const OnlineDialog := preload("res://ui/screens/online_address_dialog.gd")
var _live: Control
var _join: Control
var _alone: Control
var _alone_go: StickerButton
var _map: String
var _diff: String
var _code: LineEdit
var _error: PanelContainer
var _error_text: Label
var _busy: Label
var _lan: StickerButton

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
	var go: StickerButton = StickerButton.make(Data.text("menu_solo"), _toggle_solo, "Go", "play", -1.4)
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
	var feedback := feedback_button()
	feedback.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(feedback)
	if Args.panel():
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
	_build_solo()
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
	_code.max_length = 400
	_code.add_to_group("online_private")
	_code.text_submitted.connect(func(_t: String) -> void: _go_join())
	_code.text_changed.connect(func(t: String) -> void:
		_code.secret = not _lan.button_pressed and (t.contains(".") or t.contains("/"))
		_error.visible = false)
	p.body.add_child(Ui.row([Ui.wide(_code), StickerButton.make(Data.text("join_paste"), _paste, "", "copy")]))
	_lan = StickerButton.make(Data.text("invite_lan"), _toggle_lan, "Choice")
	_lan.toggle_mode = true
	p.body.add_child(Ui.row([StickerButton.make(Data.text("join_go"), _go_join, "Go", "", -0.8), Ui.spring(), _lan]))
	_busy = Ui.label("", "Strong")
	_busy.visible = false
	p.body.add_child(_busy)
	_error_text = Ui.para("", 380, "Strong", 19, Pal.PAPER_LIGHT)
	_error = Ui.panel("", _error_text)
	_error.add_theme_stylebox_override("panel", SketchBox.make(Pal.RED_DARK, {"shadow": Vector2.ZERO, "pad": Vector2(16, 9)}))
	_error.visible = false
	p.body.add_child(_error)

func _toggle_lan() -> void:
	_code.clear()
	_code.secret = false
	_code.placeholder_text = Data.text("join_address" if _lan.button_pressed else "join_placeholder")
	_error.visible = false
	_code.grab_focus()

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
			(c as CanvasItem).visible = not on and c != _join and c != _alone

func _solo() -> void:
	Settings.put("solo_map", _map)
	Settings.put("solo_difficulty", _diff)
	app_call("quick_play", [{"map": _map, "difficulty": _diff}])

## Which map and how hard. It opens on what I played last, with START under the cursor keys.
func _build_solo() -> void:
	var p: SketchPanel = SketchPanel.make(Data.text("solo_title"), {"color": Pal.GOLD, "tape": Pal.TEAL, "tilt": -0.3})
	p.position = Vector2(606, 236)
	_alone = p
	p.visible = false
	add_child(p)
	var maps: Array[Dictionary] = UiData.maps()
	_map = Args.text("map", str(Settings.value("solo_map")))
	if not maps.any(func(m: Dictionary) -> bool: return m["id"] == _map):
		_map = "classic"
	var cards := Ui.row([], 14)
	var one := ButtonGroup.new()
	for m: Dictionary in maps:
		cards.add_child(_map_card(m, one))
	p.body.add_child(cards)
	_diff = Args.text("difficulty", str(Settings.value("solo_difficulty")))
	if not UiData.difficulties().has(_diff):
		_diff = "normal"
	var says: Label = Ui.para(str(Data.row("difficulty", _diff).get("desc", "")), 0, "Note")
	says.custom_minimum_size.y = 46
	var row := Ui.row([], 10)
	var group := ButtonGroup.new()
	for id: String in UiData.difficulties():
		var b: StickerButton = StickerButton.make(str(Data.row("difficulty", id).get("name", id)), func() -> void:
			_diff = id
			says.text = str(Data.row("difficulty", id).get("desc", "")), "Choice")
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id == _diff
		row.add_child(Ui.wide(b))
	_alone_go = StickerButton.make(Data.text("solo_start"), _solo, "Go", "play", -0.8)
	_alone_go.custom_minimum_size = Vector2(240, 72)
	p.body.add_child(Ui.row([Ui.wide(Ui.column([row, says], 6)), _alone_go], 22))

## Postcard, name and one line, all one button.
func _map_card(m: Dictionary, one: ButtonGroup) -> Button:
	var b: StickerButton = StickerButton.make("", func() -> void: _map = m["id"], "Choice")
	b.name = "map_" + str(m["id"])
	b.toggle_mode = true
	b.button_group = one
	b.button_pressed = m["id"] == _map
	b.custom_minimum_size = Vector2(282, 268)
	var pic := MapPicture.new()
	pic.custom_minimum_size = Vector2(0, 116)
	pic.put(m["id"])
	var title: Label = Ui.label(m["name"], "Display", 25)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var words: Label = Ui.para(m["desc"], 0, "", 17)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var inside: Control = Ui.full(Ui.pad(Ui.column([pic, title, words], 6), 12, 12, 12, 8))
	b.add_child(inside)
	for c: Node in inside.find_children("*", "Control", true, false) + [inside]:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _toggle_solo() -> void:
	show_solo(not _alone.visible)

func show_solo(on: bool) -> void:
	_alone.visible = on
	if on:
		_join.visible = false
		_pop(_alone)
		Ui.focus(_alone_go)

## A panel jumps out of the button that opened it.
func _pop(p: Control) -> void:
	if Ui.motion():
		p.pivot_offset = Vector2(0, 80)
		p.scale = Vector2(0.8, 0.8)
		create_tween().tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
		_alone.visible = false
		_code.grab_focus()
		_pop(_join)

func _paste() -> void:
	var text := DisplayServer.clipboard_get().strip_edges()
	if text.length() > 200:
		fail(Data.text("online_invalid"))
		return
	_code.text = text
	_code.secret = not _lan.button_pressed and (text.contains(".") or text.contains("/"))
	_code.caret_column = _code.text.length()
	_error.visible = false

func _go_join() -> void:
	var code: String = _code.text.strip_edges()
	if code == "":
		fail("empty")
		return
	if not _lan.button_pressed:
		var line := Relay.invitation(code)
		if line.is_empty():
			fail(Data.text("net_code"))
			return
		if line.url != "" and line.url != Relay.endpoint():
			OnlineDialog.show_for(self, func(url: String) -> void: _connect_game(code, false, url), line.url)
			return
	_connect_game(code, _lan.button_pressed, "")

func _connect_game(code: String, lan: bool, approved: String) -> void:
	_error.visible = false
	_busy.text = Data.text("join_busy")
	_busy.visible = true
	app_call("join", [code, {"lan":lan, "online":not lan, "approved":approved}])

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
