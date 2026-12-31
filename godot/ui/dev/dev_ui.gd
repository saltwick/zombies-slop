extends RefCounted
## Small builders for dense pages. Labels with a tip are hoverable.

const Glossary := preload("res://ui/dev/dev_glossary.gd")

static func col(kids: Array = [], gap: int = 6) -> VBoxContainer:
	return Ui.column(kids, gap)

static func row(kids: Array = [], gap: int = 6) -> HBoxContainer:
	return Ui.row(kids, gap)

static func flow(kids: Array = [], gap: int = 6) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", gap)
	f.add_theme_constant_override("v_separation", gap)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: Variant in kids:
		if k is Control:
			f.add_child(k)
	return f

static func label(text: String, kind: String = "", size: int = 0, color: Color = Color.TRANSPARENT, tip: String = "") -> Label:
	var l: Label = Ui.label(text, kind, size, color)
	if tip != "":
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l

static func heading(text: String) -> Label:
	return label(text, "Heading", 21)

static func note(text: String, width: float = 0.0, tip: String = "") -> Label:
	var l: Label = Ui.para(text, width, "Note")
	if tip != "":
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l

static func para(text: String, width: float = 0.0) -> Label:
	return Ui.para(text, width)

static func button(text: String, fn: Callable, tip: String = "", disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 35
	b.tooltip_text = tip
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	if fn.is_valid():
		b.pressed.connect(fn)
	return b

static func toggle(text: String, on: bool, fn: Callable, tip: String = "") -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.tooltip_text = tip
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(fn)
	return c

## Choice chips: exactly one is down.
static func choice(options: Array, selected: Variant, fn: Callable, labels: Array = []) -> HFlowContainer:
	var group := ButtonGroup.new()
	var kids: Array = []
	for i: int in options.size():
		var b := Button.new()
		b.theme_type_variation = "ChoiceButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.text = str(labels[i] if i < labels.size() else options[i])
		b.button_pressed = str(options[i]) == str(selected)
		b.pressed.connect(fn.bind(options[i]))
		kids.append(b)
	return flow(kids, 4)

static func pick(ids: Array, names: Array, selected: Variant, fn: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.fit_to_longest_item = false
	o.custom_minimum_size.x = 190
	for i: int in ids.size():
		o.add_item(str(names[i]), i)
		if str(ids[i]) == str(selected):
			o.select(i)
	o.get_popup().max_size = Vector2i(500, 600)
	o.item_selected.connect(func(i: int) -> void: fn.call(ids[i]))
	return o

## "Round [slider] 12". fn(float) runs while dragging.
static func slider(text: String, lo: float, hi: float, step: float, value: float, fn: Callable, width: float = 180.0, tip: String = "", on_release: bool = false) -> HBoxContainer:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size.x = width
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	var v: Label = label(Glossary.num(value), "Strong")
	v.custom_minimum_size.x = 46
	# on_release: for sliders whose change rebuilds themselves, which would drop the mouse in the middle of a drag
	var held: Array[bool] = [false]
	s.drag_started.connect(func() -> void: held[0] = on_release)
	s.drag_ended.connect(func(_changed: bool) -> void:
		if held[0]:
			held[0] = false
			fn.call(s.value))
	s.value_changed.connect(func(x: float) -> void:
		v.text = Glossary.num(x)
		if not held[0]:
			fn.call(x))
	var head: Label = label(text, "", 0, Color.TRANSPARENT, tip)
	return row([head, s, v], 8)

## rows: [label, value, tip]. `pairs` columns of them side by side.
static func kv(rows: Array, pairs: int = 1, width: float = 0.0) -> GridContainer:
	var g: GridContainer = Ui.grid(pairs * 2, 4)
	g.add_theme_constant_override("h_separation", 12)
	for r: Array in rows:
		var tip: String = str(r[2]) if r.size() > 2 else Glossary.tip(str(r[0]))
		g.add_child(label(str(r[0]), "Note", 14, Color.TRANSPARENT, tip))
		var text: String = Glossary.num(r[1]) if r[1] is float else str(r[1])
		var v: Label = label(text, "Strong", 0, Color.TRANSPARENT, tip)
		if width > 0.0 or text.length() > 60:
			v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.custom_minimum_size.x = width if width > 0.0 else 320.0
		g.add_child(v)
	return g

## A simple static table: header names (with tips), rows of cells.
static func table(head: Array, rows: Array, tips: Array = [], gap: int = 14) -> GridContainer:
	var g: GridContainer = Ui.grid(head.size(), 3)
	g.add_theme_constant_override("h_separation", gap)
	for i: int in head.size():
		g.add_child(label(str(head[i]), "Note", 13, Color.TRANSPARENT, str(tips[i]) if i < tips.size() else ""))
	for r: Array in rows:
		for c: Variant in r:
			if c is Control:
				g.add_child(c)
			else:
				var text: String = Glossary.num(c) if c is float else str(c)
				var l: Label = label(text, "", 14)
				if text.length() > 48:
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					l.custom_minimum_size.x = 300
				g.add_child(l)
	return g

static func card(child: Control, kind: String = "SlipPanel") -> PanelContainer:
	return Ui.panel(kind, child)

## Coloured tag with ink text: never colour alone.
static func chip(text: String, color: Color) -> PanelContainer:
	var p: PanelContainer = Ui.panel("", label(text, "Strong", 13, Pal.on(color)))
	p.add_theme_stylebox_override("panel", SketchBox.make(color, {"ink": 2.0, "shadow": Vector2.ZERO, "corner": 5.0, "wobble": 1.0, "pad": Vector2(7, 1)}))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

static func icon(id: String, px: float = 28.0) -> Control:
	return UiIcon.make(id, px)

## Head of a detail view: icon, name, id, chips.
static func title(name: String, id: String, icon_id: String = "", chips: Array = []) -> VBoxContainer:
	var top: Array = []
	if icon_id != "":
		top.append(icon(icon_id, 34))
	top.append(label(name, "Heading", 26))
	top.append(label(id, "Note"))
	var out: VBoxContainer = col([row(top, 8)], 4)
	if not chips.is_empty():
		out.add_child(flow(chips, 4))
	return out

## Every field of a data row that nothing else shows.
static func raw(row_: Dictionary, skip: Array = []) -> GridContainer:
	var rows: Array = []
	for k: String in row_:
		if k not in skip:
			var v: Variant = row_[k]
			rows.append([k, Glossary.num(v) if v is float else (v if v is String else JSON.stringify(v))])
	return kv(rows, 1)

static func effects(list: Array) -> VBoxContainer:
	var out: VBoxContainer = col([], 2)
	for e: Dictionary in list:
		var l: Label = note(Glossary.effect_text(e), 0.0, Glossary.effect_tip(e))
		l.add_theme_color_override("font_color", Pal.INK)
		out.add_child(l)
	if list.is_empty():
		out.add_child(note("no effects"))
	return out
