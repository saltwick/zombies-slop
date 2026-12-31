class_name BenchPage
extends VBoxContainer
## Tinker Bench for the gun in my hands: what one more tier does, its mod slots, and the mods lying on the table. My other guns stand on the left, a click takes one in hand.
## The server says what is on the table (event `bench`, see sim/bench.gd). Prices: core/progress.gd, the same sums as there.

const W := 660.0
var shop: ShopMenu
var first: Control
var table: Array = []         # mod ids on offer for the held gun
var table_gun: String = ""    # the gun they are meant for
var _asked: String = ""
var _goes: int = 0            # full gun: the mod that makes room

func _init() -> void:
	add_theme_constant_override("separation", 0)
	mouse_filter = MOUSE_FILTER_IGNORE

func put_table(gun: String, mods: Array) -> void:
	table = mods
	table_gun = gun
	refresh()

func _me() -> Dictionary:
	return shop.hud.ctx.me

func _gun() -> Dictionary:
	var list: Array = _me().get("weapons", [])
	var cur: int = int(_me().get("cur", 0))
	return list[cur] if cur >= 0 and cur < list.size() else {}

func refresh() -> void:
	Ui.clear(self)
	first = null
	var list: Array = _me().get("weapons", [])
	var p: SketchPanel = SketchPanel.make(Data.text("bench_title"), {"tape": Pal.CYAN, "color": Pal.ORANGE, "seed": 31, "pad": Vector2(30, 26), "gap": 12})
	add_child(p)
	var w: Dictionary = _gun()
	if w.is_empty():
		p.body.add_child(Ui.label(Data.text("bench_empty")))
	else:
		if table_gun != str(w["id"]) and _asked != str(w["id"]): # another gun in hand: the table holds other things
			_asked = str(w["id"])
			table = []
			shop.send({"t": "bench", "what": "look"})
		var guns := Ui.column([], 12)
		guns.custom_minimum_size.x = 310
		for i: int in list.size():
			guns.add_child(_gun_tab(i, list[i]))
		_ammo(guns, w)
		if list.size() > 1:
			guns.add_child(Ui.para(Data.text("bench_hold"), 300, "Note", 16))
		p.body.add_child(Ui.row([guns, _detail(w)], 26))
	p.body.add_child(Ui.label(Data.text("pad_close", {"key": Controls.pad_name("b")}) if Controls.using_pad else Data.text("shop_close", {"key": KeyCap.label_for("interact")}), "Note", 17))

func _ammo(out: VBoxContainer, w: Dictionary) -> void:
	var cost: int = Progress.ammo_cost(w, shop.hud.ctx.G, _me())
	var full: bool = _is_full(str(w["id"]))
	if cost <= 0 or full:
		out.add_child(Ui.para(Data.text("bench_ammo_full" if cost > 0 else "bench_ammo_never"), 300, "Note", 16))
		return
	var b: StickerButton = price_button("ammo", Data.text("bench_ammo"), cost, shop.money() >= cost, func() -> void: shop.send({"t": "bench", "what": "ammo"}))
	b.custom_minimum_size.x = 310
	out.add_child(b)

## Only this machine knows how many bullets I have.
func _is_full(id: String) -> bool:
	var guns: Node = shop.hud.ctx.weapons
	if guns == null or not "slots" in guns:
		return false
	for s: WeaponSlot in guns.slots.list:
		if s.id == id:
			return s.full() and s.reserve >= s.reserve_max
	return false

func _gun_tab(i: int, w: Dictionary) -> Control:
	var held: bool = i == int(_me().get("cur", 0))
	var b: StickerButton = StickerButton.make("", _take.bind(i), "Choice")
	b.name = "gun%d" % i
	b.toggle_mode = true
	b.button_pressed = held
	b.custom_minimum_size = Vector2(310, 100)
	var name_l: Label = Ui.label(UiData.gun_name(w), "Display", 25)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size.x = 192
	var row := Ui.row([UiIcon.make(UiData.icon_of("weapon", str(w["id"])), 76), Ui.column([name_l, TierBadge.make(UiData.tier_of(w), 27)], 4, BoxContainer.ALIGNMENT_CENTER)], 12)
	b.add_child(Ui.full(Ui.pad(row, 12, 8)))
	if first == null and held:
		first = b
	return b

func _take(i: int) -> void:
	if i == int(_me().get("cur", 0)): # already in my hands: a toggle would only lose its colour
		refresh()
		return
	var guns: Node = shop.hud.ctx.weapons
	if guns and guns.has_method("select"):
		guns.call("select", i, true)
	else:
		shop.hud.ctx.send({"t": "cur", "i": i})

func _detail(w: Dictionary) -> Control:
	var out := Ui.column([_tier(w)], 11)
	out.custom_minimum_size.x = W
	var mods: Array = w.get("mods", [])
	var slots: int = Guns.slots_of(w, shop.hud.ctx.stats)
	out.add_child(Ui.label(Data.text("bench_mods", {"n": mods.size(), "max": slots}), "Heading", 26))
	var grid: GridContainer = Ui.grid(2, 12)
	for i: int in slots:
		grid.add_child(_slot(str(mods[i]) if i < mods.size() else "") if mods.size() < slots or i >= mods.size() else _old(i, str(mods[i])))
	out.add_child(grid)
	_table(out, w, mods.size() >= slots)
	if w.get("sig", false):
		var sig: String = str(w["id"])
		out.add_child(Ui.row([UiIcon.make("machine", 36), Ui.para("%s: %s" % [UiData.name_of("sig", sig), UiData.desc_of("sig", sig)], 0, "", 17)], 10))
	return out

func _tier(w: Dictionary) -> Control:
	var up := Ui.panel("SunkPanel")
	var id: String = UiData.tier_of(w)
	var step: Dictionary = Progress.next_tier(w, shop.hud.ctx.G, _me())
	if step.is_empty():
		up.add_child(Ui.row([TierBadge.make(id, 44), Ui.para(Data.text("bench_top"), 380)], 20))
		return up
	var next: String = E.TIERS[int(step["to"])]
	var gain: float = float(Data.row("tiers", next).get("damage", 1.0)) / maxf(float(Data.row("tiers", id).get("damage", 1.0)), 0.01) - 1.0
	var bananas: int = int(step["bananas"])
	var have: int = int(_me().get("bananas", 0))
	var lines := Ui.column([Ui.row([TierBadge.make(id, 34), UiIcon.make("play", 28), TierBadge.make(next, 34)], 12),
		Ui.label(Data.text("bench_tier_text", {"n": roundi(gain * 100.0)}), "Strong", 20)], 8)
	if bananas > 0:
		lines.add_child(Ui.row([UiIcon.make("banana", 32), Ui.label(Data.text("bench_banana", {"have": have, "n": bananas}), "Strong", 19, Pal.RED_DARK if have < bananas else Pal.INK)], 8))
	var cost: int = int(step["cost"])
	up.add_child(Ui.row([lines, Ui.spring(), price_button("tier", Data.text("bench_tier"), cost, have >= bananas and shop.money() >= cost, func() -> void: shop.send({"t": "bench", "what": "tier"}))], 14))
	return up

func _slot(id: String) -> Control:
	var p: PanelContainer = Ui.panel("SlipPanel" if id != "" else "SunkPanel")
	p.custom_minimum_size = Vector2((W - 12) * 0.5, 74 if id != "" else 46)
	if id == "":
		p.modulate.a = 0.75
		p.add_child(Ui.row([UiIcon.make("hammer", 24), Ui.label(Data.text("bench_slot_free"), "Note")], 10, BoxContainer.ALIGNMENT_CENTER))
	else:
		p.add_child(Ui.row([UiIcon.make(UiData.icon_of("mod", id), 46), Ui.column([Ui.label(UiData.name_of("mod", id), "Display", 22), Ui.para(UiData.desc_of("mod", id), 226, "", 15)], 0)], 10))
	return p

## Full: a click says that this one goes.
func _old(i: int, id: String) -> Control:
	var goes: bool = i == mini(_goes, (_gun()["mods"] as Array).size() - 1)
	var b: StickerButton = PageTile.make("old%d" % i, UiData.icon_of("mod", id), UiData.name_of("mod", id), Data.text("bench_goes") if goes else UiData.desc_of("mod", id), 46, Color("#ff9d8a") if goes else Pal.PAPER_LIGHT)
	b.custom_minimum_size.x = (W - 12) * 0.5
	b.pressed.connect(func() -> void:
		_goes = i
		Ui.sound("ui_click")
		refresh.call_deferred())
	return b

func _table(out: VBoxContainer, w: Dictionary, full: bool) -> void:
	if full:
		out.add_child(Ui.para(Data.text("bench_full"), 0, "Note", 18))
	var cost: int = Progress.mod_cost(w, shop.hud.ctx.G, _me(), full)
	var can: bool = shop.money() >= cost
	out.add_child(Ui.row([Ui.label(Data.text("bench_table"), "Heading", 26), Ui.spring(), UiIcon.make("points", 34), Ui.label(Data.text("bench_each", {"cost": Ui.num(cost)}), "Display", 25, Pal.INK if can else Pal.RED_DARK),
		Ui.label("" if can else Data.text("shop_poor", {"n": Ui.num(cost - shop.money())}), "Note", 16, Pal.RED_DARK)], 6))
	if table_gun != str(w["id"]) or table.is_empty():
		out.add_child(Ui.label(Data.text("bench_wait" if table_gun != str(w["id"]) else "bench_nothing"), "Note", 18))
		return
	var grid: GridContainer = Ui.grid(2, 12)
	for i: int in table.size():
		var id: String = str(table[i])
		var b: StickerButton = PageTile.make("mod%d" % i, UiData.icon_of("mod", id), UiData.name_of("mod", id), UiData.desc_of("mod", id), 58, Color("#ffd9a8"))
		b.custom_minimum_size.x = (W - 12) * 0.5
		b.disabled = not can
		b.pressed.connect(_buy_mod.bind(i))
		if InputMap.has_action("card%d" % (i + 1)): # luck lays out a fourth, that one is for the mouse
			(b.find_child("row", true, false) as Control).add_child(KeyCap.make(Controls.pad_name("a"), 30, false) if Controls.using_pad else KeyCap.make("card%d" % (i + 1), 30))
		grid.add_child(b)
	out.add_child(grid)
	out.add_child(Ui.para(Data.text("bench_table_text"), 0, "Note", 16))

func _buy_mod(i: int) -> void:
	Ui.sound("buy")
	table_gun = "" # the answer brings new ones; until then nothing can be bought twice
	_asked = str(_gun().get("id", ""))
	shop.send({"t": "bench", "what": "mod", "i": i, "slot": clampi(_goes, 0, maxi(0, (_gun().get("mods", []) as Array).size() - 1))})
	_goes = 0
	refresh.call_deferred()

## Price tag button. Too expensive or locked: grey, and the price says so in words and red.
static func price_button(name_: String, text: String, cost: int, ok: bool, go: Callable) -> StickerButton:
	var b: StickerButton = StickerButton.make("%s  %s" % [text, Ui.num(cost)], func() -> void:
		Ui.sound("buy")
		go.call(), "Go", "points", -1.0)
	b.name = name_
	b.disabled = not ok
	b.add_theme_font_size_override("font_size", 26)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _unhandled_input(event: InputEvent) -> void:
	for i: int in table.size():
		if InputMap.has_action("card%d" % (i + 1)) and event.is_action_pressed("card%d" % (i + 1)):
			var b: Node = find_child("mod%d" % i, true, false)
			if b is Button and not (b as Button).disabled:
				_buy_mod(i)
			get_viewport().set_input_as_handled()
			return
