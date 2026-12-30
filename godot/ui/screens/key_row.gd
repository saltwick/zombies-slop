class_name KeyRow
extends PanelContainer
## One action with its two keys. Press a key slot, then the new key; Esc leaves it as it was, Backspace empties it. Shared keys are said in words.

signal looked(key: String)
signal changed

var action: String
var _slots: Array[StickerButton] = []
var _note: Label
var _reset: StickerButton
var _wait: int = -1
static var busy: bool = false          # somebody is waiting for a key: Esc is not "back"

static func make(a: String) -> KeyRow:
	var r := KeyRow.new()
	r.action = a
	r._build()
	return r

static func title(a: String) -> String:
	return Ui.tr_or("key_" + a, a.capitalize())

func _build() -> void:
	add_theme_stylebox_override("panel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": hash(action) % 70, "corner": 6.0, "ink": 2.0, "shadow": Vector2.ZERO, "pad": Vector2(16, 4)}))
	custom_minimum_size.y = 52
	_note = Ui.label("", "Strong", 17, Pal.RED_DARK)
	_reset = StickerButton.make("", func() -> void:
		Controls.reset(action)
		changed.emit(), "Choice", "reroll")
	_reset.tooltip_text = Data.text("keys_reset_one")
	var row := Ui.row([Ui.wide(Ui.label(title(action), "Display", 23)), _note], 10)
	for i: int in 2:
		var b: StickerButton = StickerButton.make("", _listen.bind(i), "Choice")
		b.custom_minimum_size = Vector2(142, 42)
		b.focus_entered.connect(func() -> void: looked.emit("keys"))
		_slots.append(b)
		row.add_child(b)
	row.add_child(_reset)
	add_child(row)
	refresh()

static func say(bind: String) -> String:
	var v: String = bind.get_slice(":", 1)
	return str(Controls.MOUSE_NAMES.get(int(v), "Mouse " + v)) if bind.begins_with("mouse") else v

func refresh() -> void:
	var b: Array = Controls.bindings(action)
	for i: int in 2:
		_slots[i].text = Data.text("keys_press") if _wait == i else (say(str(b[i])) if i < b.size() else "·")
		_slots[i].theme_type_variation = "GoButton" if _wait == i else "ChoiceButton"
		_slots[i].add_theme_font_size_override("font_size", 21)
	_reset.modulate.a = 0.0 if b == Controls.DEFAULTS.get(action, []) else 1.0
	_reset.disabled = _reset.modulate.a == 0.0
	var same: PackedStringArray = []
	for other: String in Controls.DEFAULTS:
		if other != action and other != "dev_panel" and not other.begins_with("card") and not action.begins_with("card"):
			for k: Variant in b:
				if Controls.bindings(other).has(k):
					same.append(title(other))
	_note.text = Data.text("keys_clash", {"list": ", ".join(same)}) if not same.is_empty() else ""

func _listen(i: int) -> void:
	_wait = i
	busy = true
	refresh()

func _input(event: InputEvent) -> void:
	if _wait < 0 or not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var b: Array = Controls.bindings(action).duplicate()
	var got: String = Controls.binding_of(event)
	if event.is_action_pressed("ui_cancel"):
		got = ""
	elif event is InputEventKey and (event as InputEventKey).keycode == KEY_BACKSPACE:
		if _wait < b.size() and b.size() > 1: # an action always keeps one key
			b.remove_at(_wait)
			Controls.rebind(action, b)
		got = ""
	if got != "":
		b.erase(got)
		if _wait < b.size():
			b[_wait] = got
		else:
			b.append(got)
		Controls.rebind(action, b)
		Ui.sound("ui_ready")
	_wait = -1
	refresh()
	changed.emit()
	await get_tree().process_frame
	busy = false
