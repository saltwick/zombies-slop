class_name NameTag
extends PanelContainer
## "Hello, my name is": who you are, on the menu and in the lobby. Saves to Settings, `changed` when it did.

signal changed(who: String, color: int)
var edit: LineEdit
var _dots: Array[Button] = []
var taken: Array = []          # colours of others, cannot be chosen
var _wait: Timer

static func make() -> NameTag:
	var n := NameTag.new()
	n._build()
	return n

static func current_name() -> String:
	var s: String = str(Settings.value("name")).strip_edges()
	return s if s != "" else ""

func _build() -> void:
	add_theme_stylebox_override("panel", SketchBox.make(Pal.RED, {"seed": 31, "corner": 14.0, "edge": 4.0, "ink": 3.0, "shadow": Vector2(5, 7), "pad": Vector2(14, 10)}))
	var head := Ui.row([Ui.label(Data.text("me_hello"), "Heading", 30, Pal.PAPER_LIGHT), Ui.spring(), Ui.label(Data.text("me_name"), "Strong", 19, Pal.PAPER_LIGHT)], 14)
	edit = LineEdit.new()
	edit.max_length = 16
	edit.placeholder_text = Data.text("me_placeholder")
	edit.text = current_name()
	edit.add_theme_font_override("font", UiTheme.display)
	edit.add_theme_font_size_override("font_size", 36)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size = Vector2(340, 58)
	edit.text_changed.connect(func(_t: String) -> void: _wait.start())
	edit.text_submitted.connect(func(_t: String) -> void: _commit(); edit.release_focus())
	edit.focus_exited.connect(_commit)
	_wait = Timer.new()
	_wait.one_shot = true
	_wait.wait_time = 0.6
	_wait.timeout.connect(_commit)
	add_child(_wait)
	var dots := Ui.row([], 7, BoxContainer.ALIGNMENT_CENTER)
	for i: int in E.COLORS.size():
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(37, 37)
		b.tooltip_text = Data.text("color_%d" % i)
		for k: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void: _pick(i))
		b.draw.connect(func() -> void: _dot(b, i))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		_dots.append(b)
		dots.add_child(b)
	add_child(Ui.column([head, edit, dots], 7))

func _dot(b: Button, i: int) -> void:
	var ci: RID = b.get_canvas_item()
	var on: bool = int(Settings.value("color")) == i
	var c: Vector2 = b.size * 0.5
	var r: float = 16.0 if on or b.is_hovered() else 13.0
	var col: Color = Pal.player(i)
	Sketch.shape(ci, Sketch.circle(c, r, i + 3, 0.06), col if not taken.has(i) else Color(col, 0.35), 3.0, Vector2(2, 3), 2.0 if on else 0.0)
	if on:
		Sketch.line(ci, PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), Pal.INK, 4.0, false)
	elif taken.has(i):
		Sketch.line(ci, PackedVector2Array([c + Vector2(-6, -6), c + Vector2(6, 6)]), Pal.INK, 4.0, false)

func set_taken(list: Array) -> void:
	if list != taken:
		taken = list
		for i: int in _dots.size():
			_dots[i].disabled = taken.has(i)
			_dots[i].queue_redraw()

func _pick(i: int) -> void:
	Ui.sound("ui_click")
	Settings.put("color", i)
	for d: Button in _dots:
		d.queue_redraw()
	changed.emit(current_name(), i)

func _commit() -> void:
	_wait.stop()
	var s: String = edit.text.strip_edges().left(16)
	if s != current_name():
		Settings.put("name", s)
		changed.emit(s, int(Settings.value("color")))
