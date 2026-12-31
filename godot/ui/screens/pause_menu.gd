class_name PauseMenu
extends UiScreen
## Esc in a game. Alone the time stands still. With others the game runs on, so it covers only the left third and says so.

var _says: Label

func build() -> void:
	dim(0.5)
	var lob: Dictionary = lobby()
	var alone: bool = app.has_method("can_pause") and app.call("can_pause")
	var p: SketchPanel = SketchPanel.make("", {"tape": Pal.GOLD, "seed": 81, "tilt": -0.4, "pad": Vector2(34, 28), "gap": 14})
	p.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_left = 96
	p.custom_minimum_size.x = 420
	add_child(p)
	p.body.add_child(Ui.label(Data.text("pause_title"), "Display", 54))
	var says: Label = Ui.para(Data.text("pause_text_solo" if alone else "pause_text"), 340, "", 19, Pal.MUTED)
	p.body.add_child(says)
	if app.has_signal("pause_changed"):
		_says = says
		app.connect("pause_changed", _on_pause) # a friend can come in while I am here
	first = StickerButton.make(Data.text("pause_resume"), back.emit, "Go", "play", -1.0)
	p.body.add_child(first)
	for v: Array in [["pause_settings", "gear", "settings", 0.6], ["menu_how", "tutor", "how", -0.5]]:
		p.body.add_child(StickerButton.make(Data.text(v[0]), _push.bind(v[2]), "", v[1], v[3]))
	p.body.add_child(feedback_button())
	var hint := Ui.para("", 340, "", 18, Pal.MUTED)
	p.body.add_child(hint)
	Settings.prompts_changed.connect(_hint.bind(hint))
	_hint(hint)
	if Args.panel():
		p.body.add_child(dev_button())
	p.body.add_child(StickerButton.make(Data.text("pause_leave"), _ask.bind("pause_leave_sure", app_call.bind("leave")), "Danger", "quit", -0.8))
	var right := Ui.column([], 26)
	right.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	right.grow_vertical = Control.GROW_DIRECTION_BOTH
	right.offset_left = 600
	right.custom_minimum_size.x = 400
	add_child(right)
	var words: String = str(lob.get("invite", "")) if str(lob.get("invite", "")) != "" else str(lob.get("address", ""))
	if words != "":
		var slip: SketchPanel = SketchPanel.make("", {"pin": true, "seed": 83, "fill": Pal.PAPER_LIGHT, "tilt": 1.4, "pad": Vector2(24, 24), "gap": 8})
		slip.body.add_child(Ui.label(Data.text("pause_invite"), "Strong", 19))
		slip.body.add_child(Ui.label(words, "Heading", 30, Pal.RED_DARK))
		slip.body.add_child(StickerButton.make(Data.text("lobby_copy"), func() -> void:
			DisplayServer.clipboard_set(words)
			Ui.sound("ui_ready"), "Teal", "copy"))
		right.add_child(slip)
	var ctx: Ctx = app.get("ctx") as Ctx
	if SpellSwap.useful(ctx):
		var keys: SketchPanel = SketchPanel.make(Data.text("swap_title"), {"tape": Pal.CYAN, "seed": 85, "tilt": -0.6, "pad": Vector2(24, 20), "gap": 8})
		keys.name = "spell_keys"
		keys.body.add_child(SpellSwap.make(ctx))
		right.add_child(keys)

func _hint(hint: Label) -> void:
	hint.text = Data.text("pad_hint") if Controls.using_pad else Data.text("chat_hint")

func _on_pause(on: bool) -> void:
	_says.text = Data.text("pause_text_solo" if on else "pause_text")

func _push(page: String) -> void:
	if ui and ui.has_method("push"):
		ui.call("push", page)

func _ask(key: String, then: Callable) -> void:
	var a := AskBox.make(Data.text(key), then)
	add_child(a)
	a.closed.connect(func() -> void: Ui.focus(first))
