class_name ChatBox
extends Control
## Chat lines plus the entry field. In the lobby always open, in the game lines fade and the field appears on demand.

signal sent(text: String)
signal closed
const KEEP := 9
var live: bool = false        # in the game: no paper, lines fade
var edit: LineEdit
var typing: bool = false
var _lines: Array[Dictionary] = []
var _t: float = 0.0

static func make(in_game: bool) -> ChatBox:
	var c := ChatBox.new()
	c.live = in_game
	c.custom_minimum_size = Vector2(260, 120)
	c.edit = LineEdit.new()
	c.edit.placeholder_text = Data.text("chat_hint_short")
	c.edit.max_length = 120
	c.edit.visible = not in_game
	c.edit.add_theme_font_size_override("font_size", 15)
	c.edit.text_changed.connect(func(s: String) -> void: c.edit.add_theme_font_size_override("font_size", 15 if s == "" else 19))
	c.edit.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	c.edit.offset_top = -44
	c.edit.offset_bottom = -4 if in_game else -10
	c.edit.offset_left = 0 if in_game else 12
	c.edit.offset_right = 0 if in_game else -12
	c.edit.text_submitted.connect(c._submit)
	c.add_child(c.edit)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _ready() -> void:
	add_to_group("chat_boxes")
	Settings.prompts_changed.connect(_prompt)
	_prompt()

func _prompt() -> void:
	edit.placeholder_text = Data.text("pad_chat" if Controls.using_pad else "chat_hint_short")
	queue_redraw()

func has_chat() -> bool:
	return is_visible_in_tree() and (edit.visible or (not _lines.is_empty() and _t - _lines[-1]["t"] < 9.0))

## The focused Play Again or Start button would otherwise take Enter before unhandled input.
func _input(event: InputEvent) -> void:
	if edit == null or not is_visible_in_tree() or event.is_echo():
		return
	if edit.has_focus() and (event.is_action_pressed("ui_cancel") or event is InputEventKey and event.pressed and event.keycode == KEY_TAB):
		get_viewport().set_input_as_handled()
		open(false)
	elif not live and event is InputEventKey and event.is_action_pressed("chat"):
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit or (focus and focus.get_canvas_layer_node() != get_canvas_layer_node()):
			return
		get_viewport().set_input_as_handled()
		open(true)

func open(on: bool) -> void:
	typing = on
	if live:
		edit.visible = on
	if on:
		edit.grab_focus()
		edit.edit()
	else:
		edit.text = ""
		edit.add_theme_font_size_override("font_size", 15)
		edit.release_focus()
		closed.emit()
	queue_redraw()

func line(who: String, color: Color, text: String) -> void:
	_lines.append({"who": who, "c": color, "s": text, "t": _t})
	if _lines.size() > KEEP:
		_lines.pop_front()
	queue_redraw()

func _submit(t: String) -> void:
	t = t.strip_edges()
	open(false)
	var command := t.get_slice(" ", 0).to_lower()
	if command in ["/feedback", "/f"]:
		var words := t.substr(command.length()).strip_edges()
		if words == "":
			get_tree().call_group("dev_panel", "take_feedback")
		else:
			get_tree().call_group("dev_panel", "chat_feedback", words)
	elif t != "":
		sent.emit(t)

func _process(dt: float) -> void:
	_t += dt
	if live and not _lines.is_empty() and not typing:
		for line: Dictionary in _lines:
			var age: float = _t - line.t
			if age >= 8.0 and age - dt < 9.0:
				queue_redraw()
				break

func _draw() -> void:
	var ci: RID = get_canvas_item()
	if not live:
		Sketch.shape(ci, Sketch.rect(Rect2(Vector2.ZERO, size), 77, 8, 3), Pal.PAPER, 3.0, Vector2(4, 5))
	var y: float = size.y - (56.0 if edit.visible else 12.0)
	var room: float = size.x - 28.0
	for i: int in range(_lines.size() - 1, -1, -1):
		var l: Dictionary = _lines[i]
		var a: float = 1.0 if not live or typing else clampf(9.0 - (_t - float(l["t"])), 0.0, 1.0)
		if a <= 0.0 or y < 20.0:
			break
		var w: float = Sketch.width(UiTheme.bold, l["who"], 19) + (8.0 if l["who"] != "" else 0.0)
		var para := TextParagraph.new()
		para.add_string(l["s"], UiTheme.body, 19)
		para.width = room - w
		var h: float = para.get_size().y
		y -= h
		var at := Vector2(14, y)
		if live:
			para.draw_outline(ci, at + Vector2(w, 0), 7, Color(Pal.INK, a))
		para.draw(ci, at + Vector2(w, 0), Color(Pal.PAPER_LIGHT if live else Pal.INK, a))
		if l["who"] != "":
			var c: Color = l["c"]
			Sketch.text(ci, UiTheme.bold, at + Vector2(0, 19), l["who"], 19, Color(c if live else c.lerp(Pal.INK, 0.5), a), 7 if live else 0)
		y -= 3.0
	if _lines.is_empty() and not live:
		Sketch.text(ci, UiTheme.body, Vector2(16, 30), Data.text("chat_empty", {"key": KeyCap.label_for("chat")}), 18, Pal.MUTED)
