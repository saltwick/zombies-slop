class_name LobbyScreen
extends UiScreen
## Who is in, what we play, how friends get in. Shows App.lobby and changes it only through the App API.

const OnlineDialog := preload("res://ui/screens/online_address_dialog.gd")
const SEATS := 8
const COUNTDOWN := 3.0
var _slots: Array[PlayerSlot] = []
var _me: NameTag
var _count_label: Label
var _map_pic: MapPicture
var _map_name: Label
var _map_desc: Label
var _map_nav: Array[Button] = []
var _seed: Label
var _seed_btn: StickerButton
var _rules: HFlowContainer
var _diff: Dictionary[String, StickerButton] = {}
var _diff_desc: Label
var _code: Label
var _code_note: Label
var _invite: StickerButton
var _lan: StickerButton
var _lock: StickerButton
var _copy_btn: StickerButton
var _go: StickerButton
var _wait: Label
var _idle: String = Data.text("lobby_wait")
var _idle_t: float = 0.0
var _chat: ChatBox
var _big: Label
var _t: float = -1.0
var _shown_rules: String = "?"
var _rolled: bool = false

func build() -> void:
	can_close = false
	var back_drop := PaperBackdrop.new()
	back_drop.modulate = Color(0.62, 0.58, 0.8)
	add_child(back_drop)
	var page := Ui.pad(Ui.row([_left(), _right()], 34), 48, 34, 48, 26)
	add_child(Ui.full(page))
	_big = Ui.label("", "Title", 260)
	_big.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_big.grow_vertical = Control.GROW_DIRECTION_BOTH
	_big.visible = false
	add_child(_big)
	for s: String in ["lobby_changed", "state_changed"]:
		if app and app.has_signal(s):
			app.connect(s, refresh.unbind(1) if s == "state_changed" else refresh)
	first = _go
	refresh()

func _left() -> Control:
	_count_label = Ui.label("", "Title", 46)
	var leave: StickerButton = StickerButton.make(Data.text("lobby_leave"), func() -> void: app_call("leave"), "", "back", -1.2)
	var head := Ui.row([leave, Ui.gap(8), _count_label], 14)
	var seats: GridContainer = Ui.grid(4, 14)
	for i: int in SEATS:
		var s: PlayerSlot = PlayerSlot.make(i)
		s.kick.connect(func(id: int) -> void: app_call("kick", [id]))
		s.crown.connect(func(id: int) -> void: app_call("make_host", [id]))
		_slots.append(s)
		seats.add_child(s)
	_me = NameTag.make()
	_me.changed.connect(func(who: String, c: int) -> void: app_call("set_me", [who, c]))
	_me.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	Ui.tilt(_me, -1.0)
	_chat = ChatBox.make(false)
	_chat.sent.connect(func(t: String) -> void: app_call("send", [{"t": "chat", "m": t}]))
	talk = _chat
	if app and app.has_signal("lobby_event"):
		app.connect("lobby_event", hear.bind(_chat))
	var low := Ui.row([_me, Ui.tall(Ui.wide(_chat))], 18)
	low.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return Ui.column([head, seats, low], 14)

func _right() -> Control:
	var p: SketchPanel = SketchPanel.make("", {"tape": Pal.CYAN, "seed": 21, "pad": Vector2(24, 20), "gap": 10})
	_map_pic = MapPicture.new()
	_map_pic.custom_minimum_size = Vector2(0, 156)
	_map_name = Ui.label("", "Display", 40)
	_map_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prev: StickerButton = StickerButton.make("", _map_step.bind(-1), "Choice", "back")
	var next: StickerButton = StickerButton.make("", _map_step.bind(1), "Choice", "play")
	prev.tooltip_text = Data.text("lobby_map_prev")
	next.tooltip_text = Data.text("lobby_map_next")
	_map_nav = [prev, next]
	_map_desc = Ui.para("", 0, "", 19)
	_map_desc.custom_minimum_size.y = 50
	_map_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.body.add_child(_map_pic)
	p.body.add_child(Ui.row([prev, Ui.wide(_map_name), next]))
	p.body.add_child(_map_desc)
	# tonight
	_seed = Ui.label("", "Big", 24)
	_seed_btn = StickerButton.make("", _reroll, "Choice", "reroll")
	_seed_btn.tooltip_text = Data.text("lobby_reroll")
	_rules = HFlowContainer.new()
	_rules.add_theme_constant_override("h_separation", 8)
	_rules.add_theme_constant_override("v_separation", 6)
	_rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.body.add_child(Ui.panel("SunkPanel", Ui.row([Ui.column([Ui.label(Data.text("lobby_tonight"), "Note"), Ui.row([_seed, _seed_btn], 8)], 2), _rules], 20)))
	# difficulty
	var row := Ui.row([], 10)
	var group := ButtonGroup.new()
	for id: String in UiData.difficulties():
		var b: StickerButton = StickerButton.make(str(Data.row("difficulty", id).get("name", id)), func() -> void: app_call("set_lobby", ["difficulty", id]), "Choice")
		b.toggle_mode = true
		b.button_group = group
		_diff[id] = b
		row.add_child(Ui.wide(b))
	_diff_desc = Ui.para("", 0, "Note")
	_diff_desc.custom_minimum_size.y = 46
	p.body.add_child(row)
	p.body.add_child(_diff_desc)
	# invite and start
	_code = Ui.label("", "Display", 38)
	_code.clip_text = true
	_code.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_code_note = Ui.para("", 0, "Note", 18)
	_copy_btn = StickerButton.make(Data.text("lobby_copy"), _copy, "", "copy", 1.0)
	_invite = StickerButton.make(Data.text("invite_friends"), _invite_online, "", "join", -1.0)
	_lan = StickerButton.make(Data.text("invite_lan"), func() -> void: app_call("open_lan"), "Choice")
	_lock = StickerButton.make(Data.text("invite_lock"), func() -> void: app_call("lock_invites"), "Choice")
	_lock.toggle_mode = true
	var ticket := Ui.panel("", Ui.row([Ui.wide(Ui.column([Ui.label(Data.text("lobby_invite"), "Note"), _code, _code_note], 0)), Ui.column([_invite, _lan, _copy_btn, _lock], 8)], 14))
	ticket.add_theme_stylebox_override("panel", SketchBox.make(Color("#ffd98a"), {"seed": 17, "corner": 16.0, "ink": 3.5, "shadow": Vector2(5, 7), "pad": Vector2(22, 12)}))
	_go = StickerButton.make(Data.text("lobby_start"), _press_go, "Go", "", -1.0)
	_go.add_theme_font_size_override("font_size", 50)
	_go.custom_minimum_size = Vector2(300, 84)
	_wait = Ui.para("", 0, "OnNight", 19)
	var note := Ui.panel("NightPanel", _wait)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Ui.wide(Ui.column([p, ticket, Ui.row([_go, Ui.wide(note)], 20)], 14))

func is_leader() -> bool:
	var l: Dictionary = lobby()
	return int(l.get("host", -1)) == my_id()

func my_id() -> int:
	return int(lobby().get("me", -1))

func refresh() -> void:
	var l: Dictionary = lobby()
	var ps: Array = l.get("players", [])
	var lead: bool = is_leader()
	_count_label.text = Data.text("lobby_count", {"n": ps.size(), "max": SEATS})
	var taken: Array = []
	var waiting: int = 0
	var i_am_ready: bool = false
	for i: int in SEATS:
		var p: Dictionary = ps[i] if i < ps.size() else {}
		var mine: bool = int(p.get("id", -2)) == my_id()
		_slots[i].put(p, int(p.get("id", -2)) == int(l.get("host", -1)), mine, lead)
		if not p.is_empty() and not mine:
			taken.append(int(p.get("color", -1)))
		if mine:
			i_am_ready = bool(p.get("ready", false))
		elif not p.is_empty() and not bool(p.get("ready", false)) and int(p["id"]) != int(l.get("host", -1)):
			waiting += 1
	_me.set_taken(taken)
	var map: String = str(l.get("map", "classic"))
	if _map_pic.map_id != map:
		_map_pic.put(map)
	_map_name.text = UiData.map_name(map)
	for m: Dictionary in UiData.maps():
		if m["id"] == map:
			_map_desc.text = m["desc"]
	for b: Button in _map_nav:
		b.visible = lead
	_seed.text = "No. %s" % str(l["seed"]) if int(l.get("seed", 0)) != 0 else Data.text("lobby_seed_random")
	_seed_btn.visible = lead
	var seed_n: int = int(l.get("seed", 0))
	var last_seed: int = int(ui.get("last_seed")) if ui else 0
	if lead and not _rolled and str(l.get("phase", "lobby")) == "lobby" and (seed_n == 0 or seed_n == last_seed) and not Args.has("seed"):
		_rolled = true
		_reroll()
	_show_tonight(map, seed_n, l.get("rules", []))
	var diff: String = str(l.get("difficulty", "normal"))
	for id: String in _diff:
		_diff[id].set_pressed_no_signal(id == diff)
		_diff[id].disabled = not lead
	_diff_desc.text = str(Data.row("difficulty", diff).get("desc", ""))
	var status := str(l.get("invite_status", ""))
	var local_host := bool(l.get("local_host", false))
	var code := str(l.get("invite", ""))
	var address := str(l.get("address", ""))
	var idle := local_host and code == "" and address == "" and status != "invite_starting"
	_invite.visible = idle
	_invite.add_theme_font_size_override("font_size", 24)
	_lan.visible = idle
	_code.text = code if code != "" else address
	_copy_btn.visible = _code.text != ""
	_lock.visible = code != ""
	_lock.set_pressed_no_signal(l.get("locked", false))
	if _code.text == "":
		_code.text = Data.text("invite_starting" if status == "invite_starting" else ("lobby_closed" if local_host else "invite_joined"))
	_code_note.text = Data.text("invite_private" if local_host else "invite_guest")
	if address != "":
		_code_note.text = Data.text("invite_lan_note")
	elif status != "" and status != "invite_starting":
		_code_note.text = Data.text("invite_locked" if l.get("locked", false) else status)
	_go.text = Data.text("lobby_start" if lead else ("lobby_unready" if i_am_ready else "lobby_ready_up"))
	_wait.text = _idle + "\n" + Data.text("lobby_wait_leader" if not lead else ("lobby_all_ready" if waiting == 0 else "lobby_some_wait"), {"n": waiting, "name": _host_name(l)})

func _host_name(l: Dictionary) -> String:
	for p: Dictionary in l.get("players", []):
		if int(p.get("id", -1)) == int(l.get("host", -2)):
			return str(p.get("name", "?"))
	return "?"

## House rules and what stands somewhere else tonight. The roll is the same sum the server makes at the start, so this is what you get.
func _show_tonight(map: String, seed_n: int, fixed: Array) -> void:
	var sig: String = str([map, seed_n, fixed])
	if sig == _shown_rules:
		return
	_shown_rules = sig
	Ui.clear(_rules)
	var file: Dictionary = Data.map(map)
	if seed_n == 0 or file.is_empty():
		_rules.add_child(Ui.label(Data.text("lobby_no_rules"), "Note"))
		return
	var roll: Layout = Layout.roll(file, seed_n, {} if fixed.is_empty() else {"rules": fixed})
	for id: String in roll.rules:
		_chip(UiData.icon_of("house", id), UiData.name_of("house", id), UiData.desc_of("house", id), Color("#ffe7a6"))
	for n: Dictionary in roll.notes.slice(roll.rules.size()): # the rules come first in there
		if _rules.get_child_count() < 6:
			_chip("map", str(n.get("name", "")), str(n.get("desc", "")), Pal.PAPER_LIGHT)
	if _rules.get_child_count() == 0:
		_rules.add_child(Ui.label(Data.text("lobby_no_rules"), "Note"))

func _chip(icon: String, name_: String, desc: String, tone: Color) -> void:
	var chip := Ui.panel("", Ui.row([UiIcon.make(icon, 24), Ui.label(name_, "Strong", 16)], 5))
	chip.add_theme_stylebox_override("panel", SketchBox.make(tone, {"seed": hash(name_) % 50, "ink": 2.5, "shadow": Vector2(2, 2), "corner": 6.0, "pad": Vector2(8, 2)}))
	chip.tooltip_text = desc
	_rules.add_child(chip)

func _map_step(by: int) -> void:
	var list: Array[Dictionary] = UiData.maps()
	for i: int in list.size():
		if list[i]["id"] == str(lobby().get("map", "")):
			app_call("set_lobby", ["map", list[wrapi(i + by, 0, list.size())]["id"]])
			return
	if not list.is_empty():
		app_call("set_lobby", ["map", list[0]["id"]])

static func new_seed() -> int:
	return randi() % 90000 + 10000

func _reroll() -> void:
	app_call("set_lobby", ["seed", new_seed()])

func _invite_online() -> void:
	if app == App and OnlineDialog.Address.endpoint() == "":
		OnlineDialog.show_for(self, func(_url: String) -> void: app_call("invite_friends"))
	else:
		app_call("invite_friends")

func _copy() -> void:
	var online := _lock.visible and app.has_method("invite_line")
	DisplayServer.clipboard_set(app.call("invite_line") if online else _code.text)
	_code_note.text = Data.text("lobby_copied")

func _press_go() -> void:
	if not is_leader():
		for p: Dictionary in lobby().get("players", []):
			if int(p["id"]) == my_id():
				app_call("ready", [not bool(p.get("ready", false))])
	elif _t >= 0.0:
		_t = -1.0
		_big.visible = false
		refresh()
	elif (lobby().get("players", []) as Array).size() <= 1:
		_begin()
	else:
		_t = COUNTDOWN
		_go.text = Data.text("lobby_stop")

func _begin() -> void:
	if ui:
		ui.set("last_seed", int(lobby().get("seed", 0)))
	app_call("start")

func _process(dt: float) -> void:
	_idle_t += dt
	if _idle_t > 8.0:
		_idle_t = 0.0
		_idle = Data.text("lobby_wait")
		refresh()
	var from_server: Variant = lobby().get("starts_in")
	if from_server != null and float(from_server) > 0.0:
		_tick(float(from_server))
	elif _t >= 0.0:
		_t -= dt
		if _t < 0.0:
			_big.visible = false
			_begin()
		else:
			_tick(_t)

func _tick(left: float) -> void:
	var s: String = str(ceili(left))
	_big.visible = true
	if _big.text != s:
		_big.text = s
		Ui.sound("countdown")
	_big.pivot_offset = _big.size * 0.5
	var f: float = fposmod(left, 1.0)
	_big.scale = Vector2.ONE * (1.0 + (0.35 * f * f if Ui.motion() else 0.0))
