class_name KeyRow
extends PanelContainer
## One action with its two keys. Press a key slot, then the new key; Esc leaves it as it was, Backspace empties it. Shared keys are said in words.

signal looked(key: String)
signal changed

var action: String
var pad := false
var _timeout: Timer
var _slots: Array[StickerButton] = []
var _note: Label
var _reset: StickerButton
var _wait: int = -1
static var busy: bool = false          # somebody is waiting for a key: Esc is not "back"

static func make(a: String, controller: bool = false) -> KeyRow:
	var r := KeyRow.new()
	r.action = a
	r.pad = controller
	r._build()
	return r

static func title(a: String) -> String:
	return Ui.tr_or("key_" + a, a.capitalize())

func _build() -> void:
	add_theme_stylebox_override("panel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": hash(action) % 70, "corner": 6.0, "ink": 2.0, "shadow": Vector2.ZERO, "pad": Vector2(16, 4)}))
	custom_minimum_size.y = 52
	_note = Ui.label("", "Strong", 17, Pal.RED_DARK)
	_reset = StickerButton.make("", func() -> void:
		Controls.reset(action, pad)
		changed.emit(), "Choice", "reroll")
	_reset.tooltip_text = Data.text("keys_reset_one")
	var row := Ui.row([Ui.wide(Ui.label(title(action), "Display", 23)), _note], 10)
	for i: int in 2:
		var b: StickerButton = StickerButton.make("", _listen.bind(i), "Choice")
		b.custom_minimum_size = Vector2(142, 42)
		b.focus_entered.connect(func() -> void: looked.emit("pad_keys" if pad else "keys"))
		if pad and action == "magic" and i == 1:
			b.disabled = true
			b.modulate.a = 0.0
		_slots.append(b)
		row.add_child(b)
	row.add_child(_reset)
	add_child(row)
	_timeout = Timer.new()
	_timeout.one_shot = true
	_timeout.timeout.connect(_finish.bind(""))
	add_child(_timeout)
	refresh()

static func say(bind: String) -> String:
	var v: String = bind.get_slice(":", 1)
	return str(Controls.MOUSE_NAMES.get(int(v), "Mouse " + v)) if bind.begins_with("mouse") else v

func refresh() -> void:
	var b: Array = Controls.bindings(action, pad)
	for i: int in 2:
		_slots[i].text = Data.text("pad_press" if pad else "keys_press") if _wait == i else ((Controls.pad_name(b[i]) if pad else say(str(b[i]))) if i < b.size() else "·")
		_slots[i].theme_type_variation = "GoButton" if _wait == i else "ChoiceButton"
		_slots[i].add_theme_font_size_override("font_size", 21)
	_reset.modulate.a = 0.0 if b == Controls.defaults(action, pad) else 1.0
	_reset.disabled = _reset.modulate.a == 0.0
	var same: PackedStringArray = []
	for other: String in Controls.conflicts(action, b, pad):
		same.append(title(other))
	_note.text = Data.text("keys_clash", {"list": ", ".join(same)}) if not same.is_empty() else ""
	if pad and action in ["interact", "reload"] and Controls.shared() and same.is_empty():
		_note.text = Data.text("pad_hold" if action == "interact" else "pad_tap")

func _listen(i: int) -> void:
	_wait = i
	busy = true
	Controls.capture = _pad_button
	if pad:
		_timeout.start(6.0)
	refresh()

func _pad_button(bind: String) -> void:
	if not pad:
		if bind == "b":
			_finish("")
		return
	if action == "magic":
		_finish(bind.trim_prefix("m+"))
	elif bind != Controls.bindings("magic", true)[0]:
		_finish(bind)

func _exit_tree() -> void:
	if _wait >= 0:
		Controls.capture = Callable()
		busy = false

func _input(event: InputEvent) -> void:
	if _wait < 0 or not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		_finish("")
	elif event is InputEventKey and event.keycode == KEY_BACKSPACE:
		clear_slot(_wait)
		_finish("")
	elif not pad:
		_finish(Controls.binding_of(event))

func clear_slot(i: int) -> void:
	var b := Controls.bindings(action, pad).duplicate()
	if i < b.size() and b.size() > 1:
		b.remove_at(i)
		Controls.rebind(action, b, pad)
		changed.emit()

func _finish(got: String) -> void:
	_timeout.stop()
	Controls.capture = Callable()
	var b := Controls.bindings(action, pad).duplicate()
	if got != "":
		if b.has(got) and _wait != b.find(got):
			b.erase(got)
		if _wait < b.size():
			b[_wait] = got
		else:
			b.append(got)
		Controls.rebind(action, b, pad)
		Ui.sound("ui_ready")
	_wait = -1
	refresh()
	changed.emit()
	busy = false
