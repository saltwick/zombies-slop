class_name HowScreen
extends UiScreen
## The eight pages of the text table how_to_play on one board. Keys shown are the ones bound right now.

const LOOK := { # id in the text table how_to_play -> icon, colour, keys
	"move": ["boots", Color("#6fdcf2"), ["sprint", "jump", "slide"]], "shoot": ["target", Color("#f2553d"), ["fire", "ads", "reload", "melee"]],
	"points_and_boards": ["board", Color("#ffc63f"), ["interact"]], "doors_and_power": ["door", Color("#35c2b0"), ["interact"]],
	"blip_and_schools": ["blip", Color("#d765e0"), ["blip", "cast", "wheel"]], "bench_and_wash": ["bench", Color("#ff9a3c"), ["interact"]],
	"glow_ups": ["glow", Color("#74c95a"), ["card1", "card2", "card3", "score"]], "helping_friends": ["revive", Color("#ff9cbc"), ["interact", "help"]],
}

var _labels: Array[Label] = []

func build() -> void:
	dim(0.7)
	var head: Label = Ui.label(Data.text("how_title"), "Title", 60)
	head.position = Vector2(64, 28)
	add_child(head)
	var grid: GridContainer = Ui.grid(4, 16)
	var pages: Variant = Data.strings.get("how_to_play", [])
	for n: Dictionary in pages:
		grid.add_child(_note(n))
	Settings.prompts_changed.connect(_refresh)
	_refresh()
	var c := CenterContainer.new()
	c.add_child(grid)
	Ui.full(c)
	c.offset_top = 104
	c.offset_bottom = -10
	add_child(c)
	first = StickerButton.make(Data.text("back"), back.emit, "Go", "back", -1.0)
	first.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	first.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	first.offset_right = -64
	first.offset_top = 30
	add_child(first)

func _note(n: Dictionary) -> Control:
	var look: Array = LOOK.get(str(n.get("id", "")), ["info", Pal.TEAL, []])
	var i: int = LOOK.keys().find(str(n.get("id", "")))
	var p: SketchPanel = SketchPanel.make("", {"pin": true, "seed": 20 + i, "fill": Pal.PAPER_LIGHT, "pad": Vector2(18, 18), "gap": 6})
	p.custom_minimum_size = Vector2(362, 336)
	var title: Label = Ui.para(str(n.get("title", "")), 0, "Display", 27, Pal.on(look[1]))
	title.add_theme_constant_override("line_spacing", -6)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", SketchBox.make(look[1], {"seed": i + 4, "ink": 2.5, "shadow": Vector2.ZERO, "pad": Vector2(10, 5)}))
	top.add_child(Ui.row([UiIcon.make(look[0], 58), title], 10))
	p.body.add_child(top)
	var words := Ui.para("", 322, "", 16)
	p.body.add_child(words)
	_labels.append(words)
	p.body.add_child(Ui.spring())
	var keys := Ui.row([], 6)
	for k: String in look[2]:
		keys.add_child(KeyCap.make(k, 32))
	p.body.add_child(keys)
	return Ui.tilt(p, [-0.9, 0.6, -0.5, 0.8, 0.7, -0.6, 0.9, -0.7][maxi(i, 0)])

func _refresh() -> void:
	var labels := {}
	for a: String in Controls.PAD:
		labels[a] = Controls.label(a)
	for i: int in _labels.size():
		var n: Dictionary = Data.strings.how_to_play[i]
		var key := "pad_how_" + str(n.id)
		_labels[i].text = Data.text(key, labels) if Controls.using_pad and Data.strings.has(key) else str(n.get("body", ""))
