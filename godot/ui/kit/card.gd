class_name Card
extends StickerButton
## A playing card you can press: coloured top with a big picture, name, text, key cap at the bottom. deal() flips it in.
## Used for glow-ups, bench mods and house rules.

const DEAL := 0.8             # seconds until a dealt card lies face up

var face_up: bool = true
var info: Dictionary = {}
var _body: VBoxContainer
var _turn: float = 1.0      # -1 back .. 1 front
var _picked: bool = false

## info: {icon, title, text, color, tag, tag_icon, key (action), foot, back (colour)}
static func card(d: Dictionary, sz := Vector2(290, 400), action: Callable = Callable()) -> Card:
	var c := Card.new()
	c.info = d
	c.custom_minimum_size = sz
	for k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		c.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	c.focus_mode = Control.FOCUS_ALL
	if action.is_valid():
		c.pressed.connect(action)
	c._fill_in(sz)
	return c

func _fill_in(sz: Vector2) -> void:
	var tone: Color = info.get("color", Pal.TEAL)
	_body = Ui.column([], 6)
	var title: Label = Ui.para(str(info.get("title", "")), sz.x - 44, "Display", 33)
	title.add_theme_constant_override("line_spacing", -6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var text: Label = Ui.para(str(info.get("text", "")), sz.x - 44, "", 19)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(Ui.gap(0, sz.y * 0.36 + 6))
	_body.add_child(title)
	_body.add_child(text)
	if str(info.get("flavor", "")) != "":
		var fl: Label = Ui.para(str(info["flavor"]), sz.x - 52, "", 15, Pal.MUTED)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.set_meta("joke", true)
		_body.add_child(fl)
	if str(info.get("foot", "")) != "":
		var foot: Label = Ui.para(str(info["foot"]), sz.x - 44, "Strong", 17, Pal.shade(tone, 0.62))
		foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(foot)
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.offset_left = 22
	_body.offset_right = -22
	_body.offset_top = 12
	_body.offset_bottom = -44
	add_child(_body)
	text.name = "text"

## Long texts: first smaller letters, then without the joke. Only in the tree do the labels know their real fonts.
func _ready() -> void:
	super()
	var room: float = custom_minimum_size.y * 0.64 - 62.0
	for px: int in [19, 18, 17, 16]:
		(_body.get_node("text") as Label).add_theme_font_size_override("font_size", px)
		if _tall() <= room:
			return
	for l: Node in _body.get_children():
		if l.has_meta("joke"):
			(l as Label).visible = false

## Height of the texts under the picture, measured from the fonts: the labels themselves only know after the first layout.
func _tall() -> float:
	var h: float = 0.0
	for l: Node in _body.get_children():
		if l is Label:
			h += (l as Label).get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, custom_minimum_size.x - 44, (l as Label).get_theme_font_size("font_size")).y + (l as Label).get_theme_constant("line_spacing") + 6.0
	return h

func deal(delay: float) -> void:
	if not Ui.motion():
		return
	_turn = -1.0
	_body.visible = false
	modulate.a = 0.0
	offset_transform_position = Vector2(0, 220)
	var t: Tween = create_tween()
	t.tween_interval(delay)
	t.tween_callback(func() -> void: Ui.sound("card_deal"))
	t.tween_property(self, "modulate:a", 1.0, 0.06)
	t.parallel().tween_property(self, "offset_transform_position", Vector2.ZERO, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.12)
	t.tween_method(_flip, -1.0, 1.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _flip(v: float) -> void:
	_turn = v
	_body.visible = v > 0.0
	offset_transform_scale.x = maxf(0.04, absf(v))
	queue_redraw()

## The chosen one goes to the middle, shows itself and is off. The others fall away.
func finish(mine: bool) -> void:
	disabled = true
	_picked = mine
	queue_redraw()
	if not Ui.motion():
		modulate.a = 1.0 if mine else 0.0
		return
	var t: Tween = create_tween()
	if mine:
		z_index = 5
		var way := Vector2(get_viewport_rect().size.x * 0.5 - (global_position.x + size.x * 0.5 * get_global_transform().get_scale().x), 0.0) / get_global_transform().get_scale().x
		t.tween_property(self, "offset_transform_position", way, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "offset_transform_scale", Vector2(1.16, 1.16), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "offset_transform_rotation", 0.0, 0.2)
		t.tween_interval(0.2)
		t.tween_property(self, "offset_transform_position", way + Vector2(0, 340), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(self, "offset_transform_scale", Vector2(0.12, 0.12), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(self, "modulate:a", 0.0, 0.1).set_delay(0.12)
	else:
		t.set_parallel()
		t.tween_property(self, "offset_transform_position", Vector2(0, 300), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_property(self, "offset_transform_rotation", deg_to_rad(rest_tilt * 6.0), 0.22)
		t.tween_property(self, "modulate:a", 0.0, 0.2)

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var r := Rect2(Vector2.ZERO, size)
	var tone: Color = info.get("color", Pal.TEAL)
	var s: int = hash(str(info.get("title", ""))) % 90
	var hot: bool = is_hovered() or has_focus() or _picked
	if _turn <= 0.0:
		Sketch.shape(ci, Sketch.rect(r, s, 16, 4), info.get("back", tone), 4.0, Vector2(7, 10), 5.0)
		Sketch.shape(ci, Sketch.rect(r.grow(-20), s + 1, 10, 3), Pal.shade(info.get("back", tone), 0.2), 3.0, Vector2.ZERO)
		Sketch.shape(ci, Sketch.star(r.get_center(), 84, 46, 9, s), Pal.GOLD, 4.0, Vector2(4, 6))
		draw_texture_rect(UiIcon.tex("glow"), Rect2(r.get_center() - Vector2(56, 56), Vector2(112, 112)), false)
		return
	Sketch.shape(ci, Sketch.rect(r, s, 16, 4), Pal.PAPER_LIGHT if not disabled or _picked else Pal.PAPER_DARK, 4.0, Vector2(10, 14) if hot else Vector2(6, 9), 5.0 if hot else 0.0)
	var top := Rect2(12, 12, size.x - 24, size.y * 0.36 - 12)
	Sketch.shape(ci, Sketch.rect(top, s + 4, 10, 3), tone, 3.0, Vector2.ZERO)
	var c: Vector2 = top.get_center()
	Sketch.fill(ci, Sketch.star(c, top.size.y * 0.52, top.size.y * 0.37, 12, s), Pal.shade(tone, -0.45))
	var px: float = top.size.y * 0.86
	draw_texture_rect(UiIcon.tex(str(info.get("icon", "glow"))), Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px)), false)
	var tag: String = str(info.get("tag", ""))
	if tag != "":
		var w: float = Sketch.width(UiTheme.display, tag, 21) + 50
		var tr := Rect2(size.x * 0.5 - w * 0.5, top.end.y - 17, w, 32)
		Sketch.shape(ci, Sketch.turned(Sketch.rect(tr, s + 9, 7, 2), 0.02, tr.get_center()), Pal.NIGHT, 3.0, Vector2(2, 3))
		draw_texture_rect(UiIcon.tex(str(info.get("tag_icon", "glow_stat"))), Rect2(tr.position + Vector2(8, 2), Vector2(28, 28)), false)
		Sketch.text(ci, UiTheme.display, Vector2(tr.position.x + 40, tr.position.y + 24), tag, 21, Pal.PAPER_LIGHT)
	if info.has("key"):
		var k: String = KeyCap.label_for(str(info["key"]))
		var kw: float = maxf(46, Sketch.width(UiTheme.display, k, 28) + 24)
		KeyCap.draw_cap(ci, Rect2(size.x * 0.5 - kw * 0.5, size.y - 28, kw, 46), k, is_pressed())
	if _picked:
		draw_texture_rect(UiIcon.tex("check"), Rect2(size.x - 60, -26, 86, 86), false)
