class_name CreditsScreen
extends UiScreen
## Who and what this is made of. Lines from data/strings (credits_lines: [[what, who], ...] as "what|who").

func build() -> void:
	dim(0.7)
	var p: SketchPanel = SketchPanel.make(Data.text("credits_title"), {"tape": Pal.CYAN, "seed": 95, "tilt": -0.5, "pad": Vector2(44, 34), "gap": 14})
	var lines: Variant = Data.strings.get("credits_lines", [])
	for l: Variant in lines:
		var what: Label = Ui.label(str(l).get_slice("|", 0), "Strong", 20, Pal.RED_DARK)
		what.custom_minimum_size.x = 210
		p.body.add_child(Ui.row([what, Ui.para(str(l).get_slice("|", 1), 470, "", 20)], 16))
	first = StickerButton.make(Data.text("back"), back.emit, "Go", "back", -1.0)
	p.body.add_child(Ui.gap(0, 4))
	p.body.add_child(Ui.row([first]))
	var c := CenterContainer.new()
	add_child(Ui.full(c))
	c.add_child(p)
