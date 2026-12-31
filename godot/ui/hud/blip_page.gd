class_name BlipPage
extends VBoxContainer
## Everything the tutor teaches: Blip's upgrades in the order they are sold (data/tracks.json), the next one marked. The star on one puts it first.
## With `plan` nothing is for sale and a click marks it instead: that is the planner's half (ui/hud/planner.gd).

const COLUMNS := 3

var shop: ShopMenu
var first: Control
var plan: bool = false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func refresh() -> void:
	Ui.clear(self)
	first = null
	var me: Dictionary = shop.hud.ctx.me
	var have: Dictionary = (me.get("schools", {}) as Dictionary).get("blip", {})
	var wish: Array = me.get("plan", [])
	var p: SketchPanel = SketchPanel.make(UiData.name_of("blip", "base"), {"tape": Pal.GOLD, "color": Pal.SCHOOL.get("blip", Pal.TEAL), "seed": 41, "pad": Vector2(28, 24), "gap": 12})
	p.custom_minimum_size.x = 1180
	add_child(p)
	var line := Ui.row([], 16)
	for i: int in COLUMNS:
		var c := Ui.column([], 10)
		c.custom_minimum_size.x = 364
		line.add_child(c)
	var track: Dictionary = Spots.tracks("blip")[0]
	var next: String = Spots.next_on("blip", track, have, wish)
	var ups: Array = track["ups"]
	for n: int in ups.size():
		line.get_child(n * COLUMNS / ups.size()).add_child(_up(str(ups[n]), have, str(ups[n]) == next, wish.has(ups[n])))
	p.body.add_child(line)
	p.body.add_child(Ui.para(Data.text("plan_how"), 1100, "", 17))
	p.body.add_child(Ui.label(Data.text("pad_close", {"key": Controls.pad_name("b")}) if Controls.using_pad else Data.text("shop_close", {"key": KeyCap.label_for("interact")}), "Note", 17))

func _up(id: String, have: Dictionary, next: bool, wished: bool) -> Control:
	var u: Dictionary = AbilityRules.tree("blip")[id]
	var has: bool = (have.get("ups", []) as Array).has(id)
	var says: String = UiData.fill(u)
	if says.trim_suffix(".") == UiData.fill(u, "short"):
		says = ""
	var b := PageTile.make("up_" + id, str(u.get("icon", "blip")), UiData.fill(u, "short"), says, 48, Color("#d9efc4") if has else (Color("#fff0b8") if next else Pal.PAPER_LIGHT))
	var body: Node = b.find_child("text", true, false)
	if has:
		body.add_child(_note("check", Data.text("shop_owned"), Color("#2f6b2a")))
		b.disabled = true
		return b
	if next or wished:
		body.add_child(_note("arrow" if next else "clock", Data.text("plan_next" if next else "plan_wish"), Pal.RED_DARK))
	if plan:
		b.pressed.connect(_wish.bind(id, not wished))
		return b
	var star: StickerButton = StickerButton.make("", _wish.bind(id, not wished), "Choice", "star" if UiIcon.has("star") else "arrow")
	star.name = "wish_" + id
	star.tooltip_text = Data.text("plan_first")
	star.toggle_mode = true
	star.size_flags_vertical = SIZE_SHRINK_CENTER
	star.custom_minimum_size = Vector2(46, 46)
	star.button_pressed = wished
	b.find_child("row", true, false).add_child(star)
	_price(b, body, id, u, AbilityRules.missing("blip", id, have))
	return b

func _price(b: StickerButton, body: Node, id: String, u: Dictionary, gap: Dictionary) -> void:
	if not gap.is_empty(): # the host has the same rule
		body.add_child(_note("lock", Data.text("need_up", {"name": UiData.fill(AbilityRules.tree("blip").get(gap.get("up", ""), {}), "short")}), Pal.MUTED))
		b.disabled = true
		b.self_modulate = Color(0.82, 0.8, 0.92)
		return
	var cost: int = 0 if int(shop.hud.ctx.me.get("free_ups", 0)) > 0 else shop.price(float(u.get("cost", 0)))
	var can: bool = shop.money() >= cost
	body.add_child(Ui.row([UiIcon.make("points", 30), Ui.label(Ui.num(cost), "Display", 27, Pal.INK if can else Pal.RED_DARK),
		Ui.label("" if can else Data.text("shop_poor", {"n": Ui.num(cost - shop.money())}), "Note", 16, Pal.RED_DARK)], 6))
	b.disabled = not can
	if can:
		b.pressed.connect(func() -> void:
			Ui.sound("buy")
			shop.send({"t": "learn", "up": id}))
		if first == null:
			first = b

static func _note(icon: String, text: String, tone: Color) -> Control:
	var l: Label = Ui.para(text, 0, "Strong", 16) # wraps: a long one would push the star off the tile
	l.add_theme_color_override("font_color", tone)
	return Ui.row([UiIcon.make(icon, 24), Ui.wide(l)], 6)

func _wish(id: String, on: bool) -> void:
	Ui.sound("ui_click")
	shop.send({"t": "plan", "up": id, "on": on})
