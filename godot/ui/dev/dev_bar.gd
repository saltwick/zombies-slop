extends HBoxContainer
## Switches follow the server's last state. Editing the number never jumps until Go.
const UiD := preload("res://ui/dev/dev_ui.gd")
const Actions := preload("res://ui/dev/dev_actions.gd")
const SWITCHES := {"god": "God", "unlimited": "Unlimited ammo", "calm": "No spawns", "freeze": "Freeze zombies"}

var win: Control
var _field: LineEdit
var _switches: Dictionary[String, Button] = {}
var _round: int = -1
var _map: String = "classic"
var running: bool = false

func build(play: bool) -> void:
	running = play
	Ui.clear(self)
	_switches.clear()
	_round = -1
	add_child(UiD.label("TEST", "Strong", 16))
	if not play:
		var ids: Array = MapLoader.ids()
		add_child(UiD.pick(ids, ids.map(func(id: String) -> String: return str(Data.map(id).get("name", id))), _map, func(id: String) -> void: _map = id))
	add_child(UiD.label("Round", "Strong"))
	add_child(UiD.button("-", _step.bind(-1)))
	_field = LineEdit.new()
	_field.custom_minimum_size.x = 64
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.text = "1"
	_field.max_length = 3
	_field.select_all_on_focus = true
	_field.text_submitted.connect(func(_s: String) -> void: _go())
	add_child(_field)
	add_child(UiD.button("+", _step.bind(1)))
	add_child(UiD.button("Go" if play else "Start a test game", _go))
	if not play:
		add_child(UiD.label("Solo with God, power and all doors open", "Note"))
		return
	for id: String in SWITCHES:
		var b: Button = UiD.button(SWITCHES[id], _toggle.bind(id))
		b.toggle_mode = true
		_switches[id] = b
		add_child(b)
	for pair: Array in [["Kill all", "killall"], ["Open all doors", "doors"], ["Power on", "power"], ["+50,000 points", "points"], ["Full health / revive me", "heal"]]:
		add_child(UiD.button(pair[0], win.send.bind(Actions.action("", pair[1]).message)))
	sync()

func sync() -> void:
	if not running:
		return
	var c: Ctx = win.host.ctx
	var n: int = maxi(1, int(c.G.round))
	if n != _round:
		_round = n
		_field.text = str(n)
	for id: String in _switches:
		var on: bool = c.me.get(id, false) if id in ["god", "unlimited"] else c.G.get("dev", {}).get(id, false)
		_switches[id].set_pressed_no_signal(on)
		_switches[id].text = SWITCHES[id] + (" ✓" if on else "")

func _toggle(id: String) -> void:
	win.send(Actions.action("", id, {"on": _switches[id].button_pressed}).message)
	sync()

func number() -> int:
	return clampi(_field.text.to_int(), 1, 200)

func _step(n: int) -> void:
	_field.text = str(clampi(number() + n, 1, 200))

func _go() -> void:
	_field.text = str(number())
	if running:
		win.send(Actions.action("", "round", {"n": number()}).message)
	else:
		win.start_test(_map, number())
