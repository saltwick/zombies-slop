class_name AskBox
extends Control
## "Are you sure?" with two buttons. Starts on No.

signal closed
var _no: StickerButton

static func make(text: String, yes: Callable) -> AskBox:
	var a := AskBox.new()
	Ui.full(a)
	var veil := ColorRect.new()
	veil.color = Color(Pal.NIGHT_DEEP, 0.6)
	a.add_child(Ui.full(veil))
	var c := CenterContainer.new()
	a.add_child(Ui.full(c))
	var p: SketchPanel = SketchPanel.make("", {"tape": Pal.RED, "seed": 91, "tilt": 0.6, "pad": Vector2(36, 32), "gap": 22})
	var l: Label = Ui.para(text, 420, "Heading", 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.body.add_child(l)
	a._no = StickerButton.make(Data.text("ask_no"), a._close, "Big", "", -1.0)
	p.body.add_child(Ui.row([a._no, StickerButton.make(Data.text("ask_yes"), func() -> void:
		a._close()
		yes.call(), "Danger", "", 1.0)], 24, BoxContainer.ALIGNMENT_CENTER))
	c.add_child(p)
	return a

func _ready() -> void:
	Ui.focus(_no)

func _close() -> void:
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
