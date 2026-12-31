class_name Controls
extends RefCounted
## Every input action of the game with its default keys, plus rebinding. Installed once by App before anything reads input.
## Ask with Input.is_action_pressed("jump") or event.is_action_pressed("jump"). Bindings are strings: "key:W", "mouse:1".
## Settings["keybinds"] holds only what the player changed: {action: [binding, ...]}.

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

static func install() -> void:
	for action: String in DEFAULTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		_apply(action)

static func bindings(action: String) -> Array:
	var own: Variant = Settings.value("keybinds")
	if own is Dictionary and (own as Dictionary).get(action) is Array:
		return own[action]
	return DEFAULTS.get(action, [])

## Replaces the keys of one action and saves it. Returns the actions that now share a key with it (the settings screen warns about them).
static func rebind(action: String, binds: Array) -> Array[String]:
	var own: Dictionary = _own()
	own[action] = binds
	Settings.put("keybinds", own)
	_apply(action)
	var clash: Array[String] = []
	for other: String in DEFAULTS:
		if other != action and not other.begins_with("card") and not action.begins_with("card"):
			for b: Variant in binds:
				if bindings(other).has(b) and not clash.has(other):
					clash.append(other)
	return clash

static func reset(action: String = "") -> void:
	var own: Dictionary = _own()
	if action == "":
		own.clear()
	else:
		own.erase(action)
	Settings.put("keybinds", own)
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
	var binds: Array = bindings(action)
	if binds.is_empty():
		return "?"
	var b: String = binds[0]
	if b.begins_with("mouse:"):
		return MOUSE_NAMES.get(int(b.substr(6)), b)
	return b.substr(4)

static func _own() -> Dictionary:
	var own: Variant = Settings.value("keybinds")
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
