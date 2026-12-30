extends RefCounted
## The game's theme (ui/kit) made dense: small type, thin paper edges, styled Tree and scroll bars.

static var _theme: Theme

static func flat(fill: Color, ink: float = 2.0, pad: Vector2 = Vector2(8, 4), corner: float = 6.0) -> SketchBox:
	return SketchBox.make(fill, {"ink": ink, "shadow": Vector2.ZERO, "corner": corner, "wobble": 1.0, "pad": pad, "seed": 3})

static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t: Theme = UiTheme.get_theme().duplicate()
	_theme = t
	t.default_font = UiTheme.body
	t.default_font_size = 15
	for v: Array in [["Heading", 24], ["Big", 20], ["Display", 30], ["Strong", 15], ["Note", 13], ["OnNight", 15]]:
		t.set_font_size("font_size", v[0], v[1])
	for type: String in ["Button", "ChoiceButton", "OptionButton"]:
		t.set_stylebox("normal", type, flat(Pal.PAPER_LIGHT if type != "ChoiceButton" else Pal.PAPER_DARK, 2.0, Vector2(9, 3)))
		t.set_stylebox("hover", type, flat(Color("#ffe7a6"), 2.0, Vector2(9, 3)))
		t.set_stylebox("pressed", type, flat(Pal.GOLD, 2.0, Vector2(9, 3)))
		t.set_stylebox("hover_pressed", type, flat(Pal.GOLD, 2.0, Vector2(9, 3)))
		t.set_stylebox("disabled", type, flat(Pal.PAPER_DARK.darkened(0.08), 1.0, Vector2(9, 3)))
		t.set_stylebox("focus", type, flat(Color.TRANSPARENT, 3.0, Vector2(9, 3)))
		t.set_font("font", type, UiTheme.bold)
		t.set_font_size("font_size", type, 14)
		t.set_constant("icon_max_width", type, 18)
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(k, type, Pal.INK)
		t.set_color("font_disabled_color", type, Color(Pal.INK, 0.5))
	t.set_stylebox("normal", "LineEdit", flat(Pal.PAPER_LIGHT, 2.0, Vector2(10, 5)))
	t.set_font_size("font_size", "LineEdit", 16)
	for c: String in ["CheckBox", "CheckButton"]:
		t.set_font_size("font_size", c, 14)
		t.set_font("font", c, UiTheme.body)
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(k, c, Pal.INK)
		t.set_constant("h_separation", c, 5)
		t.set_constant("icon_max_width", c, 16)
	t.set_icon("checked", "CheckBox", _box(true))
	t.set_icon("unchecked", "CheckBox", _box(false))
	t.set_stylebox("panel", "PanelContainer", flat(Pal.PAPER, 2.5, Vector2(10, 8), 10.0))
	t.set_stylebox("panel", "SunkPanel", flat(Pal.PAPER_DARK, 1.5, Vector2(9, 6)))
	t.set_stylebox("panel", "SlipPanel", flat(Pal.PAPER_LIGHT, 1.5, Vector2(9, 6)))
	t.set_stylebox("panel", "NightPanel", flat(Pal.NIGHT, 3.0, Vector2(12, 8), 12.0))
	t.set_stylebox("panel", "TooltipPanel", flat(Pal.PAPER_LIGHT, 2.0, Vector2(9, 6)))
	t.set_font_size("font_size", "TooltipLabel", 14)
	t.set_stylebox("panel", "PopupMenu", flat(Pal.PAPER_LIGHT, 2.0, Vector2(8, 6)))
	t.set_color("font_color", "PopupMenu", Pal.INK)
	t.set_color("font_hover_color", "PopupMenu", Pal.INK)
	t.set_stylebox("hover", "PopupMenu", flat(Pal.GOLD, 0.0))
	t.set_font_size("font_size", "PopupMenu", 14)
	_tree(t)
	for bar: String in ["VScrollBar", "HScrollBar"]:
		for k: Array in [["scroll", Color(Pal.INK, 0.14), 0.0], ["grabber", Pal.CARDBOARD, 1.5], ["grabber_highlight", Pal.GOLD, 1.5], ["grabber_pressed", Pal.GOLD, 1.5]]:
			t.set_stylebox(k[0], bar, flat(k[1], k[2], Vector2(5, 5), 4.0))
	for c: String in ["BoxContainer", "HBoxContainer", "VBoxContainer", "GridContainer", "HFlowContainer", "FlowContainer"]:
		for k: String in ["separation", "h_separation", "v_separation"]:
			t.set_constant(k, c, 6)
	return t

static func _tree(t: Theme) -> void:
	t.set_stylebox("panel", "Tree", flat(Pal.PAPER_LIGHT, 2.0, Vector2(4, 4)))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	var sel := StyleBoxFlat.new()
	sel.bg_color = Pal.GOLD
	for k: String in ["selected", "selected_focus"]:
		t.set_stylebox(k, "Tree", sel)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#ffe7a6")
	t.set_stylebox("hovered", "Tree", hover)
	t.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())
	for k: String in ["title_button_normal", "title_button_hover", "title_button_pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Pal.PAPER_DARK if k == "title_button_normal" else Pal.GOLD
		b.border_width_bottom = 2
		b.border_color = Pal.INK
		b.set_content_margin_all(3)
		t.set_stylebox(k, "Tree", b)
	t.set_font("title_button_font", "Tree", UiTheme.bold)
	t.set_font_size("title_button_font_size", "Tree", 13)
	t.set_color("title_button_color", "Tree", Pal.INK)
	t.set_font("font", "Tree", UiTheme.body)
	t.set_font_size("font_size", "Tree", 14)
	for k: String in ["font_color", "font_selected_color", "font_hovered_color", "font_hovered_dimmed_color", "font_hovered_selected_color"]:
		t.set_color(k, "Tree", Pal.INK)
	t.set_color("guide_color", "Tree", Color(Pal.INK, 0.08))
	t.set_constant("v_separation", "Tree", 2)
	t.set_constant("h_separation", "Tree", 5)
	t.set_constant("draw_guides", "Tree", 1)
	t.set_constant("draw_relationship_lines", "Tree", 0)
	t.set_constant("icon_max_width", "Tree", 20)

static func _box(on: bool) -> Texture2D:
	var img := Image.new()
	var tick: String = '<path d="M4 9L8 13L15 4" fill="none" stroke="#1b1430" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>' if on else ""
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18"><rect x="1.5" y="1.5" width="15" height="15" rx="3" fill="#%s" stroke="#1b1430" stroke-width="2"/>%s</svg>' % ["ffc63f" if on else "fff8e6", tick], 2.0)
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(Vector2i(18, 18))
	return tex
