class_name SettingRow
extends PanelContainer
## One line of the settings: name on the left, a stepper, slider or switch on the right. Built from the schema, writes straight into Settings.

signal looked(key: String)

var key: String
var meta: Dictionary
var _show: Label
var _slider: HSlider
var _switch: CheckButton
var _prev: StickerButton
var _next: StickerButton
var control: Control

static func make(k: String, m: Dictionary) -> SettingRow:
	var r := SettingRow.new()
	r.key = k
	r.meta = m
	r._build()
	return r

static func title(k: String) -> String:
	return Ui.tr_or("set_" + k, k.capitalize())

static func word(k: String, v: Variant) -> String:
	if k == "resolution" and str(v) == WindowFit.NATIVE:
		v = WindowFit.name_of(Settings._screen_size())
	if v is float or v is int:
		var f: float = float(v)
		if k in ["fov"]:
			return "%d°" % roundi(f)
		if k == "fps_cap":
			return Data.text("set_unlimited") if f <= 0.0 else str(roundi(f))
		if k in ["shadow_distance"]:
			return "%d m" % roundi(f)
		if k in ["shadow_lights"]:
			return str(roundi(f))
		if k in ["pad_x", "pad_y"]:
			return "%d°/s" % roundi(f)
		if k in ["sens", "pad_curve"]:
			return "%.2f" % f
		return "%d%%" % roundi(f * 100.0)
	return Ui.tr_or("opt_" + str(v), str(v).capitalize() if not str(v).contains("x") else str(v).replace("x", " x ") if str(v).length() > 4 else str(v))

func _build() -> void:
	add_theme_stylebox_override("panel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": hash(key) % 70, "corner": 6.0, "ink": 2.0, "shadow": Vector2.ZERO, "pad": Vector2(16, 6)}))
	custom_minimum_size.y = 58
	var name_l: Label = Ui.label(title(key), "Display", 24)
	Ui.wide(name_l)
	var row := Ui.row([name_l], 12)
	add_child(row)
	if meta.has("options"):
		_prev = StickerButton.make("", _step.bind(-1), "Choice", "back")
		_next = StickerButton.make("", _step.bind(1), "Choice", "play")
		_show = Ui.label("", "Strong", 21)
		_show.custom_minimum_size.x = 190
		_show.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for n: Control in [_prev, _show, _next]:
			row.add_child(n)
		control = _next
	elif meta.has("min"):
		_slider = HSlider.new()
		_slider.min_value = meta["min"]
		_slider.max_value = meta["max"]
		_slider.step = meta["step"]
		_slider.custom_minimum_size = Vector2(260, 34)
		_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_show = Ui.label("", "Strong", 21)
		_show.custom_minimum_size.x = 92
		_show.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(_slider)
		row.add_child(_show)
		control = _slider
	else:
		_switch = CheckButton.new()
		row.add_child(_switch)
		control = _switch
	visible = Settings.offers(key)
	refresh()
	if _slider:
		_slider.value_changed.connect(func(v: float) -> void: put(v))
	if _switch:
		_switch.toggled.connect(func(on: bool) -> void:
			Ui.sound("ui_click")
			put(on))
	for c: Control in [_prev, _next, _slider, _switch, self]:
		if c:
			c.mouse_entered.connect(func() -> void: looked.emit(key))
			c.focus_entered.connect(func() -> void: looked.emit(key))
	Settings.changed.connect(_on_changed)

func _ready() -> void:
	refresh() # only now it knows its window

func _on_changed(k: String) -> void:
	if k in ["window_mode", "screen"]:
		visible = Settings.offers(key)
	if k == key or k == "screen":
		refresh()

func now() -> Variant:
	var v: Variant = Settings.value(key)
	if key == "screen": # the window may have been dragged to another one
		return str(get_window().current_screen + 1) if is_inside_tree() else "1"
	return meta.get("def") if v == null else v

func refresh() -> void:
	var v: Variant = now()
	if _slider:
		_slider.set_value_no_signal(float(v))
	if _switch:
		_switch.set_pressed_no_signal(bool(v))
	if _show:
		_show.text = word(key, v)
	if _prev: # the ends of the list are visible
		var at: int = _at(v)
		var focused := Controls.using_pad and (_prev.has_focus() or _next.has_focus())
		_prev.disabled = at <= 0
		_next.disabled = at >= Settings.options_of(key).size() - 1
		if focused and _next.disabled != _prev.disabled:
			(_prev if _next.disabled else _next).grab_focus()

## Where a value stands in the list. A window size that is not in it (another screen, --res) counts as the nearest below.
func _at(v: Variant) -> int:
	var o: Array = Settings.options_of(key)
	var at: int = o.find(v)
	if at < 0 and key in ["size", "resolution"]:
		for i: int in o.size():
			var s: Vector2i = WindowFit.parse(o[i])
			if s != Vector2i.ZERO and s.x * s.y <= WindowFit.parse(str(v)).x * WindowFit.parse(str(v)).y:
				at = i
	return at

func _step(d: int) -> void:
	var o: Array = Settings.options_of(key)
	put(o[clampi(_at(now()) + d, 0, o.size() - 1)])

func put(v: Variant) -> void:
	Settings.put(key, v)
	refresh()
	looked.emit(key)
