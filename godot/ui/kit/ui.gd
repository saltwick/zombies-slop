class_name Ui
extends RefCounted
## Small builders so screens read like a list of what is on them.

static func label(text: String, kind: String = "", size: int = 0, color: Color = Color.TRANSPARENT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = kind
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Text that may break into lines, at least this wide.
static func para(text: String, width: float = 0.0, kind: String = "", size: int = 0, color: Color = Color.TRANSPARENT) -> Label:
	var l: Label = label(text, kind, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	if width <= 0.0:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func row(kids: Array = [], gap: int = 10, align: int = BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var b := HBoxContainer.new()
	return _fill(b, kids, gap, align) as HBoxContainer

static func column(kids: Array = [], gap: int = 10, align: int = BoxContainer.ALIGNMENT_BEGIN) -> VBoxContainer:
	var b := VBoxContainer.new()
	return _fill(b, kids, gap, align) as VBoxContainer

static func _fill(b: BoxContainer, kids: Array, gap: int, align: int) -> BoxContainer:
	b.add_theme_constant_override("separation", gap)
	b.alignment = align
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k: Variant in kids:
		if k is Control:
			b.add_child(k)
	return b

static func grid(columns: int, gap: int = 10) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	return g

static func pad(child: Control, l: int, t: int = -1, r: int = -1, b: int = -1) -> MarginContainer:
	var m := MarginContainer.new()
	t = l if t < 0 else t
	r = l if r < 0 else r
	b = t if b < 0 else b
	for v: Array in [["margin_left", l], ["margin_top", t], ["margin_right", r], ["margin_bottom", b]]:
		m.add_theme_constant_override(v[0], v[1])
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(child)
	return m

static func gap(w: float = 0.0, h: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func spring() -> Control:
	var c: Control = gap()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func wide(c: Control, ratio: float = 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c

static func tall(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func panel(kind: String, child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = kind
	if child:
		p.add_child(child)
	return p

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

## Turn something a little, also inside containers, without moving what is around it.
static func tilt(c: Control, degrees: float) -> Control:
	c.offset_transform_enabled = true
	c.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	c.offset_transform_rotation = deg_to_rad(degrees)
	return c

static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

static func clear(c: Node) -> void:
	for k: Node in c.get_children():
		c.remove_child(k)
		k.queue_free()

## 12345 -> "12,345"
static func num(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out

static func mmss(seconds: float) -> String:
	var n: int = maxi(0, int(seconds))
	return "%d:%02d" % [n / 60, n % 60]

static func tr_or(key: String, fallback: String, vars: Dictionary = {}) -> String:
	return Data.text(key, vars) if Data.strings.has(key) else fallback

## Sounds of the interface. Quiet when the sound module is not there.
static func sound(name: String) -> void:
	if sound_hook.is_valid():
		sound_hook.call(CUES.get(name, name))
## What the interface calls it -> cue in data/sounds.json.
const CUES := {"card_deal": "cardDraw", "card_pick": "ui_ready", "card_shuffle": "cardShuffle", "rarity_mild": "glow_mild", "rarity_spicy": "glow_spicy", "rarity_unhinged": "glow_unhinged",
	"reel_tick": "crateTick", "ui_tick": "ui_hover", "ui_open": "ui_click"}
static var sound_hook: Callable = Callable()

## Focus once the layout has settled; the control may be gone by then.
static func focus(c: Control) -> void:
	await c.get_tree().process_frame
	if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()

## Asks before animating: people can turn interface motion off.
static func motion() -> bool:
	var v: Variant = Settings.value("ui_motion")
	return v == null or bool(v)
