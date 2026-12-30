class_name PageTile
extends RefCounted
## A big sticker with a picture, a title and a line of text, for the pages of the quiet. More can be added to its "text" column and its "row".

static func make(name_: String, icon: String, title: String, text: String, px: float, tone: Color) -> StickerButton:
	var b := StickerButton.new()
	b.name = name_
	for k: Array in [["normal", 0.0], ["hover", 4.0], ["pressed", 2.0], ["disabled", 0.0]]:
		b.add_theme_stylebox_override(k[0], SketchBox.make(tone, {"seed": hash(name_) % 80, "corner": 9.0, "shadow": Vector2(3 + k[1], 4 + k[1]), "ink": 3.0}))
	var body := Ui.column([Ui.para(title, 0, "Display", 23)] + ([Ui.para(text, 0, "", 16)] if text != "" else []), 0)
	body.name = "text"
	Ui.wide(body)
	var row := Ui.row([UiIcon.make(icon, px), body], 12)
	row.name = "row"
	var m := Ui.pad(row, 14, 10)
	Ui.full(m)
	b.add_child(m)
	m.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	b.ready.connect(func() -> void: b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	return b
