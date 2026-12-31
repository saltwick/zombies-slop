class_name Controls
extends Node
## Every input action of the game with its default keys, plus rebinding. Installed once by App before anything reads input.
## Ask with Controls.down("jump") or event.is_action_pressed("jump"). Bindings are strings: "key:W", "mouse:1".
## Settings keeps keyboard and controller overrides separately in keybinds and padbinds.

const GROUPS := {
	"move": ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump", "slide"],
	"fight": ["fire", "ads", "reload", "melee", "grenade", "slot1", "slot2", "slot3", "slot4", "next_weapon", "prev_weapon", "inspect"],
	"magic": ["blip", "cast", "cast2", "cast3", "wheel"],
	"social": ["interact", "honk", "dance", "help", "score", "chat", "menu"],
	"look": ["look_left", "look_right", "look_up", "look_down"],
	"cards": ["card1", "card2", "card3", "cards"], # only read while the glow-up picker is open, so they may share keys with the slots
	"dev": ["dev_panel"],
}
const DEFAULTS := {
	"move_forward": ["key:W"], "move_back": ["key:S"], "move_left": ["key:A"], "move_right": ["key:D"],
	"sprint": ["key:Shift"], "jump": ["key:Space"], "slide": ["key:C"],
	"fire": ["mouse:1"], "ads": ["mouse:2"], "reload": ["key:R"], "melee": ["key:V"], "grenade": ["key:G"],
	"slot1": ["key:1"], "slot2": ["key:2"], "slot3": ["key:3"], "slot4": ["key:4"],
	"next_weapon": ["mouse:5"], "prev_weapon": ["mouse:4"], "inspect": ["key:T"],
	"blip": ["key:Q"], "cast": ["key:E"], "cast2": ["key:Z", "mouse:8"], "cast3": ["key:5"], "wheel": ["key:X", "mouse:3"],
	"interact": ["key:F"], "honk": ["key:H"], "dance": ["key:B"], "help": ["key:Y"],
	"score": ["key:Tab"], "chat": ["key:Enter"], "menu": ["key:Escape"],
	"look_left": ["key:Left"], "look_right": ["key:Right"], "look_up": ["key:Up"], "look_down": ["key:Down"],
	"card1": ["key:1"], "card2": ["key:2"], "card3": ["key:3"], "cards": ["key:N"],
	"dev_panel": ["key:F2"],
}
const MOUSE_NAMES := {1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel up", 5: "Wheel down", 8: "Mouse 4", 9: "Mouse 5"}

# Stable physical names. A pair uses the player's current magic button.
const PAD := {
	"sprint":["ls"], "jump":["a"], "slide":["b"],
	"fire":["rt"], "ads":["lt"], "reload":["x"], "melee":["rs"], "grenade":["rb"],
	"slot1":["m+left"], "slot2":["m+up"], "slot3":["m+right"], "slot4":["m+down"],
	"next_weapon":["y"], "prev_weapon":["m+y"], "inspect":["m+b"],
	"magic":["lb"], "blip":["m+rs"], "cast":["m+rt"], "cast2":["m+rb"], "cast3":["m+ls"], "wheel":["left"],
	"interact":["x"], "honk":["right"], "dance":["m+a"], "help":["up"],
	"score":["view"], "chat":["m+view"], "menu":["menu"],
	"card1":["left"], "card2":["up"], "card3":["right"], "cards":["down"],
}
const BUTTONS := ["a","b","x","y","view","home","menu","ls","rs","lb","rb","up","down","left","right","misc","r4","l4","r5","l5","touch"]
const SYMBOLS := {
	"xbox":{"view":"View","menu":"Menu","ls":"LS","rs":"RS"},
	"playstation":{"a":"×","b":"○","x":"□","y":"△","view":"Share","menu":"Options","lb":"L1","rb":"R1","lt":"L2","rt":"R2"},
	"nintendo":{"a":"B","b":"A","x":"Y","y":"X","view":"−","menu":"+","lb":"L","rb":"R","lt":"ZL","rt":"ZR"},
	"deck":{"view":"View","menu":"Menu","lb":"L1","rb":"R1","lt":"L2","rt":"R2"},
}
const NAMES := {"left":"←","right":"→","up":"↑","down":"↓","ls":"L3","rs":"R3"}
const HOLD := 0.22
static var using_pad := false
static var device := -1
static var _model := "xbox"
static var _held := {}
static var _sticks := [Vector2.ZERO, Vector2.ZERO]
static var capture: Callable
static var muted := true
static var _last_buzz := 0

static func install() -> void:
	# Godot's built-in pad bindings would also operate the focused control behind a dialog.
	for a: StringName in InputMap.get_actions():
		if a.begins_with("ui_"):
			for e: InputEvent in InputMap.action_get_events(a):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					InputMap.action_erase_event(a, e)
	for action: String in DEFAULTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		_apply(action)

static func bindings(action: String, pad: bool = false) -> Array:
	var own: Variant = Settings.value("padbinds" if pad else "keybinds")
	if own is Dictionary and (own as Dictionary).get(action) is Array and not own[action].is_empty():
		return own[action]
	return defaults(action, pad)

static func defaults(action: String, pad: bool) -> Array:
	if not pad:
		return DEFAULTS.get(action, [])
	if action == "magic" or not PAD.has(action):
		return PAD.get(action, [])
	var b: String = PAD[action][0]
	return [_swap_button(b, bindings("magic", true)[0], "lb")]

static func _swap_button(bind: String, old: String, new: String) -> String:
	var key := bind.trim_prefix("m+")
	return ("m+" if key != bind else "") + (new if key == old else (old if key == new else key))

## Replaces the keys of one action and saves it. Returns the actions that now share a key with it (the settings screen warns about them).
static func rebind(action: String, binds: Array, pad: bool = false) -> Array[String]:
	var own: Dictionary = _own(pad)
	if pad and action == "magic":
		# Exchange the button it takes with the one it frees, including in pairs.
		for a: String in own:
			if a != "magic":
				for i: int in own[a].size():
					own[a][i] = _swap_button(own[a][i], bindings("magic", true)[0], binds[0])
	own[action] = binds
	Settings.put("padbinds" if pad else "keybinds", own)
	if not pad:
		_apply(action)
	return conflicts(action, binds, pad)

static func conflicts(action: String, binds: Array, pad: bool) -> Array[String]:
	var clash: Array[String] = []
	for other: String in (PAD if pad else DEFAULTS):
		if pad and action in ["interact", "reload"] and other in ["interact", "reload"]:
			continue # shared button has a tap and a hold
		if other != action and other != "dev_panel" and other.begins_with("card") == action.begins_with("card"):
			for b: Variant in binds:
				if bindings(other, pad).has(b) and not clash.has(other):
					clash.append(other)
	return clash

static func reset(action: String = "", pad: bool = false) -> void:
	var own: Dictionary = _own(pad)
	if pad and action == "magic":
		rebind(action, PAD.magic, true)
		return
	if action == "":
		own.clear()
	else:
		own.erase(action)
	Settings.put("padbinds" if pad else "keybinds", own)
	if not pad:
		install()

## "key:W" for a pressed key or button, "" for anything that cannot be bound. For the rebind screen.
static func binding_of(event: InputEvent) -> String:
	if event is InputEventKey and event.pressed:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		return "key:" + OS.get_keycode_string(code)
	if event is InputEventMouseButton and event.pressed:
		return "mouse:%d" % event.button_index
	return ""

## Short name for prompts: "F", "RMB".
static func label(action: String) -> String:
	var binds: Array = bindings(action, using_pad and PAD.has(action))
	if binds.is_empty():
		return "?"
	var b: String = binds[0]
	if using_pad and PAD.has(action):
		return pad_name(b)
	if b.begins_with("mouse:"):
		return MOUSE_NAMES.get(int(b.substr(6)), b)
	return b.substr(4)

static func _own(pad: bool) -> Dictionary:
	var own: Variant = Settings.value("padbinds" if pad else "keybinds")
	return (own as Dictionary).duplicate(true) if own is Dictionary else {}

static func _apply(action: String) -> void:
	InputMap.action_erase_events(action)
	for b: Variant in bindings(action):
		var e: InputEvent = _event(str(b))
		if e:
			InputMap.action_add_event(action, e)
	if action == "menu" and not bindings(action).has("key:Escape"): # Esc always opens the pause menu, whatever else does
		InputMap.action_add_event(action, _event("key:Escape"))

static func _event(b: String) -> InputEvent:
	if b.begins_with("mouse:"):
		var m := InputEventMouseButton.new()
		m.button_index = int(b.substr(6)) as MouseButton
		return m
	if b.begins_with("key:"):
		var k := InputEventKey.new()
		k.physical_keycode = OS.find_keycode_from_string(b.substr(4)) # physical: WASD stays WASD on other layouts
		return k if k.physical_keycode != KEY_NONE else null
	return null

static func model(reported: String) -> String:
	var s := reported.to_lower()
	for word: String in ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5", "sony"]:
		if word in s:
			return "playstation"
	for word: String in ["nintendo", "switch", "joy-con"]:
		if word in s:
			return "nintendo"
	return "deck" if "steam" in s else "xbox"

static func pad_name(b: String) -> String:
	if b.begins_with("m+"):
		return pad_name(bindings("magic", true)[0]) + "+" + pad_name(b.substr(2))
	var style: String = Settings.value("pad_style")
	return SYMBOLS[_model if style == "auto" else style].get(b, NAMES.get(b, b.to_upper()))

static func shared() -> bool:
	return bindings("reload", true).has(bindings("interact", true)[0])

static func down(action: String) -> bool:
	return _held.has(action) or Input.is_action_pressed(action)

static func radial(v: Vector2, dead: float, curve: float = 1.0) -> Vector2:
	var r := v.length()
	if r <= dead:
		return Vector2.ZERO
	return v / r * pow((minf(1.0, r) - dead) / (1.0 - dead), curve)

static func stick(look: bool) -> Vector2:
	var right: bool = look != Settings.value("pad_swap")
	return radial(_sticks[int(right)], Settings.value("pad_right" if right else "pad_left"), Settings.value("pad_curve") if look else 1.0)

static func walk() -> Vector2:
	return (Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back")) + stick(false)).clamp(-Vector2.ONE, Vector2.ONE)

static func turn(aim: bool, slow: bool) -> Vector2:
	var v := stick(true)
	var speed := Vector2(Settings.value("pad_x"), Settings.value("pad_y"))
	if Settings.value("pad_invert"):
		speed.y *= -1
	if aim:
		speed *= float(Settings.value("pad_aim"))
	if slow and using_pad and Settings.value("pad_help"):
		speed *= 0.78
	return v * speed * (PI / 180.0)

static func buzz(power: float, seconds: float) -> void:
	var now := Time.get_ticks_msec()
	var strength := power * float(Settings.value("pad_rumble"))
	if muted or not using_pad or device < 0 or strength <= 0 or now - _last_buzz < 85:
		return
	_last_buzz = now
	Input.start_joy_vibration(device, strength, strength * 0.7, seconds)

# One instance under UiRoot. Resolve at press time, remember which release belongs to it.
var ui: UiRoot
var _buttons := {}
var _actions := {}
var _pending := {}
var _repeat := ""
var _delay := 0.0
var _axis := ""
var _focus := true
var _mouse := Vector2.ZERO
var _mouse_at := 0

func _ready() -> void:
	Input.joy_connection_changed.connect(_connection)

func _connection(id: int, connected: bool) -> void:
	if connected or id != device:
		return
	_clear()
	device = -1
	_device(false)
	ui.lost_pad()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus = false
		muted = true
		_clear()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus = true

func _device(pad: bool) -> void:
	if using_pad == pad:
		return
	using_pad = pad
	_mouse = Vector2.ZERO
	if not pad:
		_repeat = ""
		_axis = ""
		_sticks.fill(Vector2.ZERO)
		for a: String in ["sprint", "slide", "ads"]:
			if _held.has(a) and Settings.value("pad_" + a):
				_send(a, false)
	Settings.prompts_changed.emit()

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and using_pad:
		var now := Time.get_ticks_msec()
		if now - _mouse_at > 120:
			_mouse = Vector2.ZERO
		_mouse_at = now
		_mouse += e.screen_relative
		if _mouse.length() > 12.0 and e.screen_relative.length() < 900.0:
			_device(false)
	elif (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed():
		_device(false)
	elif e is InputEventJoypadMotion or e is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if not _focus or (device >= 0 and device != e.device):
			return
		if e is InputEventJoypadButton:
			_button(e.device, BUTTONS[e.button_index] if e.button_index < BUTTONS.size() else "p%d" % e.button_index, e.pressed)
		elif e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			var key := "lt" if e.axis == JOY_AXIS_TRIGGER_LEFT else "rt"
			_button(e.device, key, e.axis_value > (0.18 if _buttons.has(key) else 0.35))
		elif e.axis >= 0 and e.axis < 4:
			_motion(e.device, e.axis, e.axis_value)

func _claim(id: int) -> void:
	if device < 0:
		device = id
		_model = model(Input.get_joy_name(id))
	_device(true)

func _motion(id: int, axis: int, value: float) -> void:
	var i := axis / 2
	var v: Vector2 = _sticks[i]
	v[axis % 2] = value
	var dead: float = Settings.value("pad_left" if i == 0 else "pad_right")
	if v.length() > maxf(dead, 0.23):
		_claim(id)
	if device != id or not using_pad:
		return
	_sticks[i] = v
	if i != 0 or not ui.nav.active() or capture.is_valid():
		return
	var key := ""
	if v.length() > (0.42 if _axis != "" else 0.6):
		key = ("right" if v.x > 0 else "left") if absf(v.x) > absf(v.y) else ("down" if v.y > 0 else "up")
	if key != _axis:
		if _repeat == _axis:
			_repeat = ""
		_axis = key
		if key != "":
			_menu(key)

func _button(id: int, key: String, on: bool) -> void:
	if _buttons.has(key) == on:
		return
	if not on:
		_buttons.erase(key)
		if key == _repeat:
			_repeat = ""
		if _pending.erase(key) and not ui.nav.active():
			_send("reload", true)
			_send("reload", false)
		var released: Array = _actions.get(key, [])
		_actions.erase(key)
		for a: String in released:
			if not _actions.values().any(func(list: Array) -> bool: return list.has(a)):
				_send(a, false)
		return
	_claim(id)
	_buttons[key] = true
	var mod: String = bindings("magic", true)[0]
	var pair := key != mod and _buttons.has(mod)
	var bind := "m+" + key if pair else key
	if capture.is_valid():
		capture.call(bind)
		return
	if ui.nav.active():
		if (pair or key not in ["a","b","menu","left","right","up","down","lt","rt"]) and bindings("chat", true).has(bind) and ui.nav.can_chat():
			ui.nav.chat()
		else:
			_menu(key)
		return
	if key == mod:
		return
	var matches: Array[String] = []
	for a: String in PAD:
		if bindings(a, true).has(bind):
			matches.append(a)
	# An unassigned pair (notably LT to turn an ice wall) keeps its usual action.
	if pair and matches.is_empty():
		for a: String in PAD:
			if bindings(a, true).has(key):
				matches.append(a)
	var glow: GlowPicker = ui.ctx.hud.glow if ui.ctx and ui.ctx.hud is Hud else null
	for a: String in matches:
		if a.begins_with("card") and glow and glow.visible and (a == "cards" or glow.open):
			_press(key, a)
			return
	if matches.has("reload") and matches.has("interact"):
		_pending[key] = 0.0
		return
	for a: String in matches:
		if not a.begins_with("card"):
			_press(key, a)

func _menu(key: String) -> void:
	if key in ["left", "right", "up", "down", "lt", "rt"]:
		_repeat = key
		_delay = 0.36
	ui.nav.press(key)

func _toggle(a: String) -> bool:
	if a not in ["sprint", "slide", "ads"] or not Settings.value("pad_" + a):
		return false
	# The same button guards, turns a wall, throws a punch and steps through spectators.
	if a == "ads" and ui.ctx and ui.ctx.weapons is Weapons:
		var w: Weapons = ui.ctx.weapons
		return w.enabled() and not w.knife_out and not w.hands_full() and w.kind() != null and w.kind().uses_ads()
	return true

func _press(key: String, a: String) -> void:
	if _toggle(a):
		_send(a, not _held.has(a))
		return
	if not _actions.has(key):
		_actions[key] = []
	_actions[key].append(a)
	if not _held.has(a) or a == "ads":
		_send(a, true)

func _send(a: String, on: bool) -> void:
	if on:
		_held[a] = true
	else:
		_held.erase(a)
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	get_viewport().push_input(e, true)

func _clear() -> void:
	_buttons.clear()
	_sticks.fill(Vector2.ZERO)
	_axis = ""
	cancel()

func cancel() -> void:
	_pending.clear()
	_actions.clear()
	_repeat = ""
	muted = true
	if device >= 0:
		Input.stop_joy_vibration(device)
	for a: String in _held.keys():
		_send(a, false)

func _process(dt: float) -> void:
	var menu := ui.nav.active()
	muted = not _focus or menu or App.paused
	if menu:
		if not _held.is_empty() or not _pending.is_empty():
			cancel()
		if _repeat != "" and not capture.is_valid():
			_delay -= dt
			if _delay <= 0.0:
				_delay = 0.095
				ui.nav.press(_repeat)
	else:
		_repeat = ""
		for key: String in _pending.keys():
			_pending[key] += dt
			if _pending[key] >= HOLD:
				_pending.erase(key)
				_press(key, "interact")
