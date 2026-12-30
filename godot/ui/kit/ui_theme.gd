class_name UiTheme
extends RefCounted
## The one Theme of the game, built once in code so colours and sizes have a single source. Use UiTheme.get_theme() on the root of any screen.
## Type variations: Display Title Heading Note (labels), Go Plain Quiet Danger Tab (buttons), Paper Night Card Sunk (panels).

const DISPLAY_FONT: FontFile = preload("res://assets/fonts/LondrinaSolid-Black.ttf")
const TEXT_FONT: FontFile = preload("res://assets/fonts/AtkinsonHyperlegibleNext.ttf")

static var _theme: Theme
static var display: FontVariation
static var body: FontVariation
static var bold: FontVariation

static func _fonts() -> void:
	if display:
		return
	body = _weight(560)
	bold = _weight(780)
	display = FontVariation.new()
	display.base_font = DISPLAY_FONT
	display.fallbacks = [bold]
	display.spacing_glyph = 1

static func _weight(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = TEXT_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f

static func get_theme() -> Theme:
	if _theme:
		return _theme
	_fonts()
	var t := Theme.new()
	_theme = t
	t.default_font = body
	t.default_font_size = 20
	_labels(t)
	_buttons(t)
	_fields(t)
	_panels(t)
	return t

static func _vary(t: Theme, name: String, base: String) -> void:
	t.set_type_variation(name, base)

static func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", Pal.INK)
	t.set_constant("line_spacing", "Label", 1)
	for v: Array in [["Display", 44, Pal.INK], ["Title", 64, Pal.PAPER], ["Heading", 30, Pal.INK], ["Big", 26, Pal.INK]]:
		_vary(t, v[0], "Label")
		t.set_font("font", v[0], display)
		t.set_font_size("font_size", v[0], v[1])
		t.set_color("font_color", v[0], v[2])
	t.set_color("font_outline_color", "Title", Pal.INK)
	t.set_constant("outline_size", "Title", 16)
	_vary(t, "Strong", "Label")
	t.set_font("font", "Strong", bold)
	_vary(t, "Note", "Label")
	t.set_font_size("font_size", "Note", 18)
	t.set_color("font_color", "Note", Pal.MUTED)
	_vary(t, "OnNight", "Label")
	t.set_color("font_color", "OnNight", Pal.PAPER)
	t.set_color("default_color", "RichTextLabel", Pal.INK)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", bold)
	for k: String in ["normal_font_size", "bold_font_size"]:
		t.set_font_size(k, "RichTextLabel", 20)

static func _buttons(t: Theme) -> void:
	_button(t, "Button", Pal.PAPER_LIGHT, 24, 0.0)
	for v: Array in [["Go", Pal.GOLD, 34], ["Big", Pal.PAPER_LIGHT, 32], ["Danger", Pal.RED, 24], ["Teal", Pal.TEAL, 24], ["Night", Pal.NIGHT_UP, 24]]:
		_vary(t, v[0] + "Button", "Button")
		_button(t, v[0] + "Button", v[1], v[2], 0.0)
	# a choice inside a row: quiet until chosen
	_vary(t, "ChoiceButton", "Button")
	_button(t, "ChoiceButton", Pal.PAPER_DARK, 22, 0.0)
	var on := SketchBox.make(Pal.GOLD, {"seed": 4, "shadow": Vector2(2, 3), "tilt": -0.8, "pad": Vector2(14, 7)})
	for k: String in ["normal", "hover", "disabled"]:
		var b: SketchBox = t.get_stylebox(k, "ChoiceButton").duplicate()
		b.shadow = Vector2.ZERO
		b.ink = 2.0
		b.content_margin_left = 14
		b.content_margin_right = 14
		b.content_margin_top = 7
		b.content_margin_bottom = 7
		t.set_stylebox(k, "ChoiceButton", b)
	t.set_stylebox("pressed", "ChoiceButton", on)
	t.set_stylebox("hover_pressed", "ChoiceButton", on)
	t.set_color("font_disabled_color", "ChoiceButton", Color(Pal.INK, 0.75))
	# toggles
	for c: String in ["CheckButton", "CheckBox"]:
		for k: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(k, c, StyleBoxEmpty.new())
		t.set_stylebox("focus", c, _focus())
		t.set_constant("icon_max_width", c, 0)
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))

static func _button(t: Theme, type: String, c: Color, size: int, tilt: float) -> void:
	var on: Color = Pal.on(c)
	var pad := Vector2(20, 9) if size < 30 else Vector2(26, 11)
	t.set_stylebox("normal", type, SketchBox.make(c, {"seed": 2, "tilt": tilt, "pad": pad}))
	t.set_stylebox("hover", type, SketchBox.make(Pal.shade(c, -0.25) if c != Pal.PAPER_LIGHT else Color("#ffe7a6"), {"seed": 3, "tilt": tilt, "pad": pad, "shadow": Vector2(5, 7)}))
	t.set_stylebox("pressed", type, SketchBox.make(Pal.shade(c, 0.12), {"seed": 3, "tilt": tilt, "pad": pad, "shadow": Vector2(1, 1)}))
	t.set_stylebox("disabled", type, SketchBox.make(Pal.PAPER_DARK.lerp(Pal.NIGHT_UP, 0.45), {"seed": 2, "tilt": tilt, "pad": pad, "shadow": Vector2.ZERO, "ink": 2.0}))
	t.set_stylebox("focus", type, _focus())
	t.set_font("font", type, display)
	t.set_font_size("font_size", type, size)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, type, on)
	t.set_color("font_disabled_color", type, Color(Pal.PAPER, 0.7))
	t.set_constant("h_separation", type, 10)
	t.set_constant("icon_max_width", type, int(size * 1.35))

static func _focus() -> SketchBox:
	return SketchBox.make(Color.TRANSPARENT, {"ink": 4.0, "ink_color": Pal.CYAN, "shadow": Vector2.ZERO, "grow": 6.0, "corner": 13.0, "seed": 5, "pad": Vector2.ZERO})

static func _fields(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", SketchBox.make(Pal.PAPER_LIGHT, {"seed": 7, "shadow": Vector2.ZERO, "ink": 2.5, "corner": 5.0, "underline": Pal.PAPER_DARK, "pad": Vector2(14, 9)}))
	t.set_stylebox("focus", "LineEdit", _focus())
	t.set_stylebox("read_only", "LineEdit", SketchBox.make(Pal.PAPER_DARK, {"seed": 7, "shadow": Vector2.ZERO, "ink": 2.0, "corner": 5.0, "pad": Vector2(14, 9)}))
	t.set_font("font", "LineEdit", bold)
	t.set_font_size("font_size", "LineEdit", 22)
	t.set_color("font_color", "LineEdit", Pal.INK)
	t.set_color("font_uneditable_color", "LineEdit", Pal.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(Pal.INK, 0.45))
	t.set_color("caret_color", "LineEdit", Pal.RED)
	t.set_color("selection_color", "LineEdit", Color(Pal.GOLD, 0.7))
	t.set_constant("caret_width", "LineEdit", 3)
	# slider: a pencil line with a coin on it
	t.set_stylebox("slider", "HSlider", SketchBox.make(Pal.PAPER_DARK, {"seed": 8, "shadow": Vector2.ZERO, "ink": 2.5, "corner": 5.0, "pad": Vector2(4, 6)}))
	t.set_stylebox("grabber_area", "HSlider", SketchBox.make(Pal.TEAL, {"seed": 8, "shadow": Vector2.ZERO, "ink": 2.5, "corner": 5.0, "pad": Vector2(4, 6)}))
	t.set_stylebox("grabber_area_highlight", "HSlider", SketchBox.make(Pal.shade(Pal.TEAL, -0.3), {"seed": 8, "shadow": Vector2.ZERO, "ink": 2.5, "corner": 5.0, "pad": Vector2(4, 6)}))
	t.set_stylebox("focus", "HSlider", _focus())
	t.set_icon("grabber", "HSlider", _knob(Pal.GOLD))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color("#ffe7a6")))
	t.set_icon("grabber_disabled", "HSlider", _knob(Pal.GREY))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, SketchBox.make(Color(Pal.INK, 0.18), {"ink": 0.0, "shadow": Vector2.ZERO, "corner": 5.0, "pad": Vector2(6, 6)}))
		t.set_stylebox("grabber", bar, SketchBox.make(Pal.CARDBOARD, {"ink": 2.5, "shadow": Vector2.ZERO, "corner": 5.0, "pad": Vector2(6, 6)}))
		t.set_stylebox("grabber_highlight", bar, SketchBox.make(Pal.GOLD, {"ink": 2.5, "shadow": Vector2.ZERO, "corner": 5.0, "pad": Vector2(6, 6)}))
		t.set_stylebox("grabber_pressed", bar, SketchBox.make(Pal.GOLD, {"ink": 2.5, "shadow": Vector2.ZERO, "corner": 5.0, "pad": Vector2(6, 6)}))
	t.set_constant("separation", "HSeparator", 14)
	t.set_stylebox("separator", "HSeparator", SketchBox.make(Color(Pal.INK, 0.25), {"ink": 0.0, "shadow": Vector2.ZERO, "corner": 1.0, "pad": Vector2(0, 1)}))

static func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", SketchBox.make(Pal.PAPER, {"seed": 11, "corner": 12.0, "wobble": 4.0, "shadow": Vector2(7, 9), "ink": 3.5, "pad": Vector2(26, 20)}))
	_vary(t, "NightPanel", "PanelContainer")
	t.set_stylebox("panel", "NightPanel", SketchBox.make(Pal.NIGHT, {"seed": 12, "corner": 12.0, "wobble": 4.0, "shadow": Vector2(6, 8), "ink": 3.5, "pad": Vector2(22, 16)}))
	_vary(t, "SunkPanel", "PanelContainer")
	t.set_stylebox("panel", "SunkPanel", SketchBox.make(Pal.PAPER_DARK, {"seed": 13, "corner": 8.0, "shadow": Vector2.ZERO, "ink": 2.0, "pad": Vector2(16, 12)}))
	_vary(t, "SlipPanel", "PanelContainer")
	t.set_stylebox("panel", "SlipPanel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": 14, "corner": 6.0, "shadow": Vector2(2, 3), "ink": 2.5, "pad": Vector2(14, 8)}))
	t.set_stylebox("panel", "PopupMenu", SketchBox.make(Pal.PAPER_LIGHT, {"seed": 14, "corner": 6.0, "shadow": Vector2.ZERO, "ink": 2.5, "pad": Vector2(14, 10)}))
	t.set_stylebox("panel", "TooltipPanel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": 14, "corner": 6.0, "shadow": Vector2.ZERO, "ink": 2.5, "pad": Vector2(12, 8)}))
	t.set_color("font_color", "TooltipLabel", Pal.INK)
	t.set_font_size("font_size", "TooltipLabel", 18)
	for k: String in ["separation", "h_separation", "v_separation"]:
		for c: String in ["BoxContainer", "HBoxContainer", "VBoxContainer", "GridContainer", "HFlowContainer", "FlowContainer"]:
			t.set_constant(k, c, 10)

## Icons for stock controls are drawn as little SVGs so they match the icon set.
static func _svg(w: int, h: int, inner: String) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [w, h, w, h, inner], 3.0)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(w, h))
	return tex

static func _knob(c: Color) -> Texture2D:
	return _svg(30, 34, '<path d="M4 9L16 3L27 10L26 25L14 31L4 24Z" fill="#%s" stroke="#1b1430" stroke-width="3" stroke-linejoin="round"/><path d="M12 12L12 22M18 12L18 22" stroke="#1b1430" stroke-width="2.6" stroke-linecap="round"/>' % c.to_html(false))

static func _switch(on: bool) -> Texture2D:
	var c: String = (Pal.GREEN if on else Pal.PAPER_DARK).to_html(false)
	var x: int = 44 if on else 18
	var mark: String = '<path d="M36 18L42 25L53 11" fill="none" stroke="#1b1430" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>' if on else '<path d="M12 12L24 24M24 12L12 24" stroke="#1b1430" stroke-width="4" stroke-linecap="round"/>'
	return _svg(64, 36, '<path d="M8 5L57 3L61 17L58 32L7 33L3 18Z" fill="#%s" stroke="#1b1430" stroke-width="3" stroke-linejoin="round"/><circle cx="%d" cy="18" r="14" fill="#fff8e6" stroke="#1b1430" stroke-width="3"/>%s' % [c, x, mark])
