extends Control
## One place to confirm a new server before any network request. Only the game stores the chosen endpoint.
const Address := preload("res://net/online_address.gd")
var _field: LineEdit
var _hint: Label
var _done: Callable
var _url := ""

static func show_for(page: Control, accepted: Callable, candidate: String = "") -> void:
	if page.has_node("OnlineDialog"):
		return
	var panel := new()
	panel.name = "OnlineDialog"
	panel._done = accepted
	panel._url = candidate
	page.add_child(Ui.full(panel))

func _ready() -> void:
	add_to_group("online_private")
	var shade := ColorRect.new()
	shade.color = Color(Pal.NIGHT_DEEP, 0.8)
	add_child(Ui.full(shade))
	var center := CenterContainer.new()
	add_child(Ui.full(center))
	var p := SketchPanel.make(Data.text("online_address"), {"color":Pal.GOLD,"tape":Pal.TEAL})
	center.add_child(p)
	var editing := _url == ""
	_hint = Ui.para(Data.text("online_help" if editing else "online_confirm"), 550, "", 22)
	p.body.add_child(_hint)
	if editing:
		_field = LineEdit.new()
		_field.max_length = 180
		_field.placeholder_text = Data.text("online_address" if Address.endpoint() == "" else "online_saved") # never shown again
		_field.text_submitted.connect(func(_text: String) -> void: _accept())
		p.body.add_child(_field)
	p.body.add_child(Ui.para(Data.text("online_notice"), 550, "Note", 18))
	var ok := StickerButton.make(Data.text("online_save" if editing else "online_connect"), _accept, "Go")
	var row := Ui.row([StickerButton.make(Data.text("back"), queue_free), Ui.spring(), ok])
	if editing and Address.endpoint() != "":
		var forget := StickerButton.make(Data.text("online_forget"), _forget)
		row.add_child(forget)
	p.body.add_child(row)
	Ui.focus(_field if editing else ok)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func _forget() -> void:
	if Address.remember(""):
		queue_free()
	else:
		_hint.text = Data.text("online_write_error")

func _accept() -> void:
	if _field:
		_url = Address.parse(_field.text)
		if _url == "":
			_hint.text = Data.text("online_invalid")
			return
		if not Address.remember(_url):
			_hint.text = Data.text("online_write_error")
			return
	queue_free()
	if _done.is_valid():
		_done.call(_url)
