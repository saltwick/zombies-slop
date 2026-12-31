class_name WaitScreen
extends UiScreen
## Connecting and reconnecting: the llama rocking, how long it takes, a way out.

var again: bool = false
var _t: float = 0.0
var _picture: UiIcon
var _secs: Label
var _tip: Label
var _title: Label
var _says: Label

func build() -> void:
	can_close = false
	if again:
		dim(0.6)
	else:
		var b := PaperBackdrop.new()
		b.modulate = Color(0.5, 0.46, 0.68)
		add_child(b)
	var p: SketchPanel = SketchPanel.make("", {"tape": Pal.GOLD, "seed": 97, "tilt": -0.6, "pad": Vector2(44, 34), "gap": 14})
	_picture = UiIcon.make("zombie_llama", 120)
	_picture.offset_transform_enabled = true
	_picture.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.body.add_child(_picture)
	var waiting: bool = again and App.net != null and App.net.relay != null and App.net.relay.waiting
	var t: Label = Ui.label(Data.text("wait_host" if waiting else ("wait_again" if again else "wait_title")), "Display", 42)
	var s: Label = Ui.para(Data.text("wait_again_text" if again else "wait_text"), 420, "", 20)
	_title = t
	_says = s
	_secs = Ui.label("0 s", "Note")
	for l: Label in [t, s, _secs]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.body.add_child(l)
	_tip = Ui.para("", 520, "", 19)
	Settings.prompts_changed.connect(_next_tip)
	_next_tip()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.body.add_child(Ui.panel("SunkPanel", Ui.row([UiIcon.make("info", 40), _tip], 12)))
	first = StickerButton.make(Data.text("wait_cancel"), func() -> void: app_call("leave"), "", "cross", 1.0)
	first.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.body.add_child(first)
	var c := CenterContainer.new()
	add_child(Ui.full(c))
	c.add_child(p)

func _next_tip() -> void:
	_tip.text = Data.text("loading_tip").replace("Press Tab", "Press " + Controls.label("score"))

func _process(dt: float) -> void:
	if int(_t / 7.0) != int((_t + dt) / 7.0):
		_next_tip()
	_t += dt
	if not again and App._loading != null: # we are in, the map is being built
		_title.text = Data.text("wait_load")
		_says.text = Data.text("wait_load_text")
	_picture.offset_transform_rotation = sin(_t * 3.0) * 0.3
	_secs.text = "%d s" % int(_t)
