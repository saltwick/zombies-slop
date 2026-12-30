class_name Planner
extends VBoxContainer
## What I want next and what lies on which key: opened from the Tab screen in the quiet, anywhere. Above: spell keys and gun slots, click one and then another
## and they change places. Below: Blip's upgrades, click one and the tutor sells it first (ui/hud/blip_page.gd).

var shop: ShopMenu
var first: Control
var _blip: BlipPage
var _picked: Array = []               # ["spell", id] or ["gun", slot]

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)

func refresh() -> void:
	Ui.clear(self)
	first = null
	var ctx: Ctx = shop.hud.ctx
	var p: SketchPanel = SketchPanel.make(Data.text("plan_title"), {"tape": Pal.CYAN, "color": Pal.GOLD, "seed": 47, "pad": Vector2(24, 18), "gap": 8})
	p.custom_minimum_size.x = 1180
	add_child(p)
	var spells := Ui.row([_word("plan_spells")], 8)
	for id: String in SpellKeys.known(ctx):
		spells.add_child(_chip(["spell", id], str(Data.row("spells", id).get("icon", id)), UiData.name_of("spells", id), SpellKeys.key_of(ctx, id)))
	if spells.get_child_count() == 1:
		spells.add_child(Ui.label(Data.text("plan_no_spells"), "Note", 17))
	var guns := Ui.row([_word("plan_guns")], 8)
	var list: Array = ctx.me.get("weapons", [])
	for i: int in list.size():
		guns.add_child(_chip(["gun", i], UiData.icon_of("weapon", str(list[i]["id"])), UiData.gun_name(list[i]), Controls.label("slot%d" % (i + 1))))
	p.body.add_child(spells)
	p.body.add_child(guns)
	p.body.add_child(Ui.label(Data.text("plan_swap"), "Note", 16))
	_blip = BlipPage.new()
	_blip.plan = true
	_blip.shop = shop
	add_child(_blip)
	_blip.refresh()

func _word(key: String) -> Label:
	var l: Label = Ui.label(Data.text(key), "Display", 21, Pal.RED_DARK)
	l.custom_minimum_size.x = 120
	return l

func _chip(what: Array, icon: String, title: String, key: String) -> Control:
	var b: StickerButton = StickerButton.make("%s  %s" % [key, title] if key != "" else title, _pick.bind(what), "Choice", icon)
	b.name = "%s_%s" % what
	b.toggle_mode = true
	b.button_pressed = what == _picked
	b.add_theme_font_size_override("font_size", 18)
	if first == null:
		first = b
	return b

func _pick(what: Array) -> void:
	if _picked.is_empty() or _picked[0] != what[0] or _picked == what:
		_picked = [] if _picked == what else what
	else:
		if what[0] == "gun":
			shop.hud.ctx.send({"t": "order", "a": _picked[1], "b": what[1]})
		else:
			var mine: Array = shop.hud.ctx.me.get("spells", [])
			shop.hud.ctx.send({"t": "order", "spells": true, "a": mine.find(_picked[1]), "b": mine.find(what[1])})
		_picked = []
	Ui.sound("ui_click")
	refresh.call_deferred()
