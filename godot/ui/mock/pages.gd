class_name UiPages
extends RefCounted
## The list of gallery pages: name -> function(root) that fills the root. Returns seconds to wait before the picture.

static func all() -> Dictionary:
	var out: Dictionary = {
		"kit": _kit,
		"menu": func(r: Control) -> float: return _screen(r, MainMenu.new()),
		"menu_solo": func(r: Control) -> float:
			var m := MainMenu.new()
			_screen(r, m)
			m.show_solo(true)
			return 0.7,
		"menu_join": func(r: Control) -> float:
			var m := MainMenu.new()
			_screen(r, m)
			m.fail("code")
			return 0.7,
		"update_loading": _update.bind("loading"), "update_ready": _update.bind("ready"), "update_failed": _update.bind("failed"), "update_full": _update.bind("full"), "update_refused": _update.bind("refused"),
		"lobby": func(r: Control) -> float:
			var l := LobbyScreen.new()
			_screen(r, l)
			for c: Array in [["Plank Enjoyer", 1, "is this the tutorial"], ["Granny Two-Guns", 4, "I brought snacks and no plan"], ["Rat Dad", 0, "nobody touch the goose this time, I mean it"]]:
				l._chat.line(c[0], Pal.player(c[1]), c[2])
			return 0.7,
	}
	for t: String in SettingsScreen.TABS:
		out["set_" + t] = func(r: Control) -> float: return _over_menu(r, SettingsScreen.new().open_tab(t))
	out["how"] = func(r: Control) -> float: return _over_menu(r, HowScreen.new())
	out["credits"] = func(r: Control) -> float: return _over_menu(r, CreditsScreen.new())
	out["wait"] = func(r: Control) -> float: return _screen(r, WaitScreen.new())
	out["over"] = func(r: Control) -> float: return _over_menu(r, OverScreen.new().put({"round": 17, "stats": _stats(4)}, false))
	out["over_won"] = func(r: Control) -> float: return _over_menu(r, OverScreen.new().put({"round": 26, "stats": _stats(8)}, true))
	out["over_solo"] = func(r: Control) -> float: return _over_menu(r, OverScreen.new().put({"round": 3, "stats": _stats(1)}, false))
	out["pause"] = func(r: Control) -> float: return _over_menu(r, PauseMenu.new())
	out["pause_ask"] = func(r: Control) -> float:
		var p := PauseMenu.new()
		_over_menu(r, p)
		p._ask("pause_leave_sure", Callable())
		return 0.7
	out.merge(HudPages.all())
	return out

static func night(root: Control) -> void:
	var c := ColorRect.new()
	c.color = Pal.NIGHT
	Ui.full(c)
	root.add_child(c)

static func _kit(root: Control) -> float:
	night(root)
	var p: SketchPanel = SketchPanel.make("Buttons", {"tape": Pal.CYAN})
	p.position = Vector2(60, 60)
	root.add_child(p)
	var kinds := Ui.row([], 18)
	for k: String in ["", "Go", "Big", "Danger", "Teal", "Night"]:
		kinds.add_child(StickerButton.make("Play solo" if k == "Go" else (k if k != "" else "Normal"), Callable(), k, "play" if k == "Go" else "", -1.0))
	var off: StickerButton = StickerButton.make("Disabled")
	off.disabled = true
	kinds.add_child(off)
	p.body.add_child(kinds)
	var choice := Ui.row()
	for i: int in 4:
		var b: StickerButton = StickerButton.make(["Low", "Medium", "High", "Ultra"][i], Callable(), "Choice")
		b.toggle_mode = true
		b.button_pressed = i == 2
		choice.add_child(b)
	var check := CheckButton.new()
	check.button_pressed = true
	var check2 := CheckButton.new()
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(260, 34)
	slider.value = 60
	var edit := LineEdit.new()
	edit.text = "Rat Dad"
	edit.custom_minimum_size.x = 220
	p.body.add_child(Ui.row([choice, check, check2, slider, edit], 20))
	p.body.add_child(Ui.row([Ui.label("Heading", "Heading"), Ui.label("Body text that explains things in a calm voice."), Ui.label("a quiet note", "Note"), Ui.label("Strong", "Strong")], 20))
	var q: SketchPanel = SketchPanel.make("Bits", {"pin": true, "color": Pal.TEAL, "tilt": 0.4})
	q.position = Vector2(60, 380)
	root.add_child(q)
	var keys := Ui.row()
	for k: String in ["interact", "blip", "score", "chat", "jump", "fire", "ads"]:
		keys.add_child(KeyCap.make(k, 40))
	q.body.add_child(keys)
	for named: bool in [true, false]:
		var tiers := Ui.row([], 14)
		for t: String in E.TIERS:
			tiers.add_child(TierBadge.make(t, 34, named))
		q.body.add_child(tiers)
	var m: Meter = Meter.make(Pal.RED, Vector2(360, 26), "hp", true)
	m.value = 0.62
	m.show_text = "155"
	var m2: Meter = Meter.make(Pal.MAGIC, Vector2(360, 18), "mana_drop")
	m2.value = 0.8
	m2.segments = 5
	q.body.add_child(Ui.pad(Ui.column([m, m2], 16), 20, 10))
	root.add_child(_at(Ui.label("DEAD SILLY", "Title", 120), Vector2(900, 420)))
	edit.grab_focus()
	return 0.5

static func _at(c: Control, p: Vector2) -> Control:
	c.position = p
	return c

static func _stats(n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append({"id": i + 1, "name": ["Rat Dad", "Plank Enjoyer", "Gary the Damp", "Granny Two-Guns", "Bozo", "Soup", "Damp Kevin", "Mild Peril"][i], "color": i, "points": [18400, 21350, 2940, 15220, 9100, 8000, 12400, 600][i], "kills": [214, 388, 31, 190, 90, 120, 160, 4][i], "heads": [120, 88, 2, 60, 21, 30, 44, 0][i], "downs": [2, 1, 9, 0, 3, 2, 1, 0][i], "revives": [3, 1, 0, 8, 2, 1, 0, 0][i], "reactions": [1, 0, 0, 2, 12, 0, 0, 0][i]})
	return out

static func _over_menu(root: Control, s: UiScreen) -> float:
	root.add_child(PaperBackdrop.new())
	return _screen(root, s)

static func _screen(root: Control, s: UiScreen) -> float:
	var app := MockApp.new()
	root.add_child(app)
	s.open(app)
	root.add_child(s)
	return 0.7

## The menu with the note about an update in this state.
static func _update(r: Control, state: String) -> float:
	var m := MainMenu.new()
	var was: Array = [Updater.state, Updater.latest, Updater.progress, Updater.why]
	Updater.latest = {"version": "0.1.2", "base": "0.2.0"}
	Updater.progress = 0.42
	Updater.why = "broken"
	Updater.state = state
	_screen(r, m)
	if state == "loading": # the guest with the old version is told where to look
		(m.app as MockApp).last_why = "version"
		m._error_text.text = Data.text("join_fail_version_update")
		m._error.visible = true
		m.show_join(true)
	m.tree_exited.connect(func() -> void:
		Updater.state = was[0]
		Updater.latest = was[1]
		Updater.progress = was[2]
		Updater.why = was[3])
	return 0.7
