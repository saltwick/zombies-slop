extends Control
## Keep a draft until Done. Never submit a server address just by opening the field.
var field: Control
var text: LineEdit
var letters: GridContainer
var upper := false

func start(target: Control) -> void:
	field = target
	add_to_group("online_private")
	theme = UiTheme.get_theme()
	Ui.full(self)
	var shade := ColorRect.new()
	shade.color = Color(Pal.NIGHT_DEEP, 0.8)
	add_child(Ui.full(shade))
	var center := CenterContainer.new()
	add_child(Ui.full(center))
	var p := SketchPanel.make("", {"tape":Pal.TEAL,"seed":53,"gap":16})
	center.add_child(p)
	text = LineEdit.new()
	text.focus_mode = FOCUS_NONE
	text.editable = false
	text.text = field.text
	text.max_length = field.max_length if field is LineEdit else 800
	text.secret = field is LineEdit and field.secret
	text.placeholder_text = field.placeholder_text
	text.caret_column = text.text.length()
	p.body.add_child(text)
	letters = Ui.grid(10, 9)
	for ch: String in "1234567890qwertyuiopasdfghjkl-zxcvbnm.:/":
		var b := StickerButton.make(ch, Callable(), "Choice")
		b.custom_minimum_size = Vector2(72, 56)
		b.pressed.connect(func() -> void: _add(b.text))
		letters.add_child(b)
	p.body.add_child(letters)
	var row := Ui.row([], 10)
	for pair: Array in [["Aa",_case],["Space",_add.bind(" ")],["Erase",_erase],["Clear",text.clear],["Paste",_paste],["Done",close.bind(true)]]:
		row.add_child(Ui.wide(StickerButton.make(pair[0], pair[1], "Go" if pair[0] == "Done" else "")))
	p.body.add_child(row)
	p.body.add_child(Ui.label("%s   Erase      %s   Space      %s   Done      %s   Back" % [Controls.pad_name("x"), Controls.pad_name("y"), Controls.pad_name("menu"), Controls.pad_name("b")], "Strong", 19))
	(letters.get_child(0) as Control).grab_focus()

func shortcut(key: String) -> bool:
	match key:
		"x": _erase()
		"y": _add(" ")
		"menu": close(true)
		"lb", "rb": _case()
		_: return false
	return true

func _case() -> void:
	upper = not upper
	for b: Button in letters.get_children():
		b.text = b.text.to_upper() if upper else b.text.to_lower()

func _paste() -> void:
	_add(DisplayServer.clipboard_get().strip_edges())

func _erase() -> void:
	text.text = text.text.left(-1)
	text.caret_column = text.text.length()

func _add(ch: String) -> void:
	text.text += ch
	text.caret_column = text.text.length()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close(false)

func _process(_dt: float) -> void:
	if not is_instance_valid(field) or not field.is_visible_in_tree():
		queue_free()

func close(save: bool) -> void:
	queue_free()
	if not is_instance_valid(field):
		return
	field.grab_focus()
	if save:
		field.text = text.text
		if field is LineEdit:
			field.caret_column = field.text.length()
			field.text_changed.emit(field.text)
			if field.get_parent() is ChatBox or field.get_parent().get_parent() is NameTag:
				field.text_submitted.emit(field.text)
	if not save and field.get_parent() is ChatBox:
		field.get_parent().open(false)
