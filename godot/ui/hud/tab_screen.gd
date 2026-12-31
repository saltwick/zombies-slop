class_name TabScreen
extends Control
## Hold Tab: who does what, what this run looks like, and everything that is on me. Rebuilt only when something changed while it is open.
## In the quiet F goes on to the planner (ui/hud/planner.gd).

var hud: Hud
var _page: Control
var _sig: Array = []
var _t: float = 0.0

func start(h: Hud) -> void:
	hud = h
	Ui.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	var veil := ColorRect.new()
	veil.color = Color(Pal.NIGHT_DEEP, 0.78)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(Ui.full(veil))

func show_tab(on: bool) -> void:
	if on == visible:
		return
	visible = on
	_sig = []
	_t = 0.0
	if on:
		_refresh()

func tick(dt: float) -> void:
	if not visible:
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		_refresh()

func _refresh() -> void:
	var g: Dictionary = hud.ctx.G
	var me := hud.ctx.me
	var sig: Array = [g.get("quest"), g.get("round"), g.get("rules"), size, Rules.quiet(g), me.get("quests"), me.get("glow"), me.get("perks"), me.get("weapons"), me.get("knife"), me.get("gloves"), me.get("spells"), me.get("schools"), _drinks(me)]
	for row: Dictionary in g.get("players", []):
		sig.append([row.get("id"), row.get("name"), row.get("color"), row.get("dead"), row.get("down"), row.get("bot"), row.get("points"), row.get("heads"), row.get("kills"), row.get("downs"), row.get("revives"), row.get("ping")])
	if sig == _sig:
		return
	_sig = sig
	var old: Control = _page
	var left := Ui.column([_scores(g), _run(g)], 34)
	if Rules.quiet(g):
		var plan := Ui.row([], 10)
		if Controls.using_pad and Controls.shared():
			plan.add_child(Ui.label(Data.text("pad_hold"), "Display", 24, Pal.PAPER_LIGHT))
		plan.add_child(KeyCap.make("interact", 40))
		plan.add_child(Ui.label(Data.text("tab_plan"), "Display", 24, Pal.PAPER_LIGHT))
		left.add_child(plan)
	left.custom_minimum_size.x = 640
	left.size_flags_stretch_ratio = 0.72
	var row := Ui.row([left, Ui.wide(_mine(hud.ctx.me))], 30)
	_page = Ui.full(Ui.pad(row, 36, 42, 36, 28))
	_page.modulate.a = 0.0
	add_child(_page)
	_fit(_page, old)

# ---- everybody ----
func _scores(g: Dictionary) -> Control:
	var p: SketchPanel = SketchPanel.make(Data.text("tab_title", {"n": int(g.get("round", 0))}), {"tape": Pal.CYAN, "seed": 51, "pad": Vector2(22, 18), "gap": 6})
	var head := Ui.row([Ui.wide(Ui.label("", "Note", 16))], 4)
	for k: String in ["points", "headshot", "skull", "floor", "revive", "ping"]:
		var ic: UiIcon = UiIcon.make(k, 30)
		ic.custom_minimum_size.x = 92 if k == "points" else 47
		head.add_child(ic)
	p.body.add_child(head)
	var list: Array = (g.get("players", []) as Array).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("points", 0)) > int(b.get("points", 0)))
	for r: Dictionary in list:
		p.body.add_child(_score_row(r, list.size() > 5))
	return p

func _score_row(r: Dictionary, small: bool) -> Control:
	var me: bool = int(r.get("id", -1)) == hud.ctx.my_id
	var c: Color = Pal.player(int(r.get("color", 0)))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", SketchBox.make(Color("#ffe7a6") if me else Pal.PAPER_LIGHT, {"seed": int(r.get("id", 1)) + 3, "ink": 3.0 if me else 2.0, "shadow": Vector2(2, 3) if me else Vector2.ZERO, "corner": 6.0, "pad": Vector2(8, 3 if small else 6)}))
	var state: String = ""
	if r.get("dead", false):
		state = "skull"
	elif r.get("down", false):
		state = "floor"
	var swatch := PlayerDoll.new()
	swatch.custom_minimum_size = Vector2(38, 38)
	swatch.put(c, int(r.get("id", 0)), state == "", state == "skull")
	var nm: Label = Ui.label(str(r.get("name", "?")), "Display", 24)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Ui.wide(nm)
	var row := Ui.row([swatch, nm], 4)
	if state != "":
		row.add_child(UiIcon.make(state, 28))
	for v: Array in [[Ui.num(int(r.get("points", 0))), 92], [str(int(r.get("heads", 0))), 47], [str(int(r.get("kills", 0))), 47], [str(int(r.get("downs", 0))), 47], [str(int(r.get("revives", 0))), 47], [str(int(r.get("ping", 0))) if not r.get("bot", false) else "bot", 47]]:
		var l: Label = Ui.label(v[0], "Display" if v[1] == 92 else "Strong", 25 if v[1] == 92 else 19)
		l.custom_minimum_size.x = v[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(l)
	box.add_child(row)
	return box

# ---- this run ----
func _run(g: Dictionary) -> Control:
	var p: SketchPanel = SketchPanel.make(Data.text("tab_run"), {"seed": 57, "color": Pal.TEAL, "pad": Vector2(22, 16), "gap": 8})
	var lay: Dictionary = g.get("layout", {})
	var diff: String = str(g.get("difficulty", "normal"))
	p.body.add_child(Ui.label("%s   ·   %s   ·   #%s" % [UiData.map_name(str(g.get("map", ""))), UiData.name_of("difficulty", diff), str(lay.get("seed", g.get("seed", "?")))], "Display", 23))
	var rules: Array = g.get("rules", [])
	if rules.is_empty() and hud.ctx.layout:
		rules = Array(hud.ctx.layout.rules)
	for id: Variant in rules:
		p.body.add_child(line(UiData.icon_of("house", str(id)), UiData.name_of("house", str(id)), UiData.desc_of("house", str(id)), 36))
	if hud.ctx.layout: # what moved tonight, rules are listed above
		var told: int = 0
		for n: Dictionary in hud.ctx.layout.notes.slice(hud.ctx.layout.rules.size()):
			if told < 3:
				told += 1
				p.body.add_child(Ui.row([UiIcon.make("map", 26), Ui.para(str(n.get("desc", n.get("name", ""))), 0, "", 17)], 8))
	var q: PackedStringArray = HudScoreboard.quest_lines(hud.ctx)
	if q[0] != "":
		p.body.add_child(line("quest", q[0], q[1], 36))
	return p

# ---- everything on me ----
func _mine(m: Dictionary) -> Control:
	var p: SketchPanel = SketchPanel.make(Data.text("tab_mine"), {"tape": Pal.PINK, "seed": 61, "color": Pal.GOLD, "pad": Vector2(24, 20), "gap": 8})
	p.size_flags_vertical = SIZE_SHRINK_BEGIN
	var a := Ui.column([], 7)
	var b := Ui.column([], 7)
	var quests: Dictionary = {}
	for q: Dictionary in m.get("quests", []):
		quests[str(q["id"])] = q
	var glows: Dictionary = {}
	for g: Variant in m.get("glow", []):
		glows[str(g)] = int(glows.get(str(g), 0)) + 1
	var perks: Array = m.get("perks", [])
	var tight: bool = perks.size() + glows.size() > 9
	# left column: hands
	_title(a, "tab_guns")
	for w: Dictionary in m.get("weapons", []):
		a.add_child(_gun(w))
	for v: Array in [["knife", str(m.get("knife", "bowie"))], ["glove", str(m.get("gloves", "plain"))]]:
		if v[1] != "":
			a.add_child(_loot(v[0], v[1]))
	_title(a, "tab_magic")
	if m.get("id") == hud.ctx.my_id and SpellSwap.useful(hud.ctx):
		a.add_child(Ui.label(Data.text("pad_swap_where", {"key": Controls.label("menu")}) if Controls.using_pad else Data.text("swap_where"), "Note", 16))
	for id: Variant in m.get("spells", []):
		a.add_child(_spell(str(id), glows, m))
	a.add_child(_blip((m.get("schools", {}) as Dictionary).get("blip", {})))
	# right column: head
	_title(b, "tab_perks", "%d/%d" % [perks.size(), int(Data.t("economy").get("perk_slots", 5))])
	if perks.is_empty():
		b.add_child(Ui.label(Data.text("tab_no_perks"), "Note"))
	for id: Variant in perks:
		b.add_child(line(UiData.icon_of("perk", str(id)), UiData.name_of("perk", str(id)), str(UiData.row("perk", str(id)).get("twist", "")) if tight else UiData.desc_of("perk", str(id)), 40))
	if not (m.get("drinks", []) as Array).is_empty():
		_title(b, "tab_drinks")
		for d: Array in _drinks(m):
			b.add_child(line(UiData.icon_of("drink", d[0]), UiData.name_of("drink", d[0]), UiData.desc_of("drink", d[0]), 40, Ui.label(Data.text("tab_drink_round") if d[1] < 0 else Data.text("tab_drink_secs", {"n": d[1]}), "Note")))
	_title(b, "tab_glow")
	if glows.is_empty():
		b.add_child(Ui.label(Data.text("tab_no_glow"), "Note"))
	var chips: HFlowContainer # a long list: the small ones shrink to picture and name
	for id2: String in glows:
		if tight and not quests.has(id2) and str(UiData.row("glow", id2).get("rarity", "mild")) == "mild":
			if not chips:
				chips = HFlowContainer.new()
			chips.add_child(_chip(Ui.row([UiIcon.make(UiData.icon_of("glow", id2), 26), Ui.label(UiData.glow_name(id2, glows[id2]), "Display", 18)], 5)))
			continue
		b.add_child(_glow(id2, int(glows[id2]), quests.get(id2, {}), tight))
	if chips: # the left column has the space
		_title(a, "tab_glow_small")
		a.add_child(chips)
	var row := Ui.row([Ui.wide(a), Ui.wide(b)], 24)
	p.body.add_child(row)
	return p

## [[id, seconds left in steps of five]]: a page built anew every second would never sit still.
func _drinks(m: Dictionary) -> Array:
	return (m.get("drinks", []) as Array).map(func(d: Array) -> Array: return [str(d[0]), -1 if float(d[1]) < 0.0 else ceili(hud.left(d[1]) / 5.0) * 5])

func _chip(inner: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", SketchBox.make(Pal.PAPER_LIGHT, {"seed": 14, "corner": 5.0, "shadow": Vector2.ZERO, "ink": 2.0, "pad": Vector2(8, 3)}))
	p.add_child(inner)
	return p

## Somebody who owns everything still gets it all on one screen: the sheets shrink until they fit.
## Wrapped texts only know their height in the second frame, so the last sheet stays up until the new one is measured.
func _fit(page: Control, old: Control) -> void:
	for i: int in 2:
		await get_tree().process_frame
	if is_instance_valid(old):
		old.queue_free()
	if not is_instance_valid(page) or page != _page:
		return
	page.modulate.a = 1.0
	var need: float = page.get_combined_minimum_size().y
	if need > size.y + 1.0:
		var k: float = maxf(0.6, size.y / need)
		page.set_anchors_preset(Control.PRESET_TOP_LEFT)
		page.scale = Vector2(k, k)
		page.size = size / k

func _title(to: VBoxContainer, key: String, extra: String = "") -> void:
	var l: Label = Ui.label(Data.text(key) + ("   " + extra if extra != "" else ""), "Display", 23, Pal.RED_DARK)
	to.add_child(l)

## Picture, name, one or two lines of what it does.
static func line(icon: String, title: String, text: String, px: float = 40, extra: Control = null) -> Control:
	var head := Ui.row([Ui.label(title, "Display", 21)], 8)
	if extra:
		head.add_child(extra)
	var col := Ui.column([head], -2)
	if text != "":
		col.add_child(Ui.para(text, 0, "", 16))
	Ui.wide(col)
	return Ui.row([UiIcon.make(icon, px), col], 8)

func _glow(id: String, n: int, quest: Dictionary, tight: bool) -> Control:
	var r: Dictionary = UiData.row("glow", id)
	var rare: String = str(r.get("rarity", "mild"))
	var tag := RarityTag.make(rare)
	if not quest.is_empty():
		var need: int = maxi(1, int(quest.get("need", 1)))
		var at: int = int(quest.get("n", 0))
		var bar: Meter = Meter.make(Pal.GREEN if at >= need else Pal.GOLD, Vector2(250, 18))
		bar.put(float(at) / need, "%d/%d" % [mini(at, need), need])
		var c: Control = line(UiData.icon_of("glow", id), UiData.glow_name(id, n), UiData.fill(r), 40, tag)
		c.get_child(1).add_child(bar)
		return c
	return line(UiData.icon_of("glow", id), UiData.glow_name(id, n), "" if tight and rare == "mild" else UiData.fill(r), 40, tag)

func _gun(w: Dictionary) -> Control:
	var mods: PackedStringArray = []
	for m: Variant in w.get("mods", []):
		mods.append(UiData.name_of("mod", str(m)))
	var free: int = Guns.slots_of(w, hud.ctx.stats) - mods.size()
	var text: String = Data.text("tab_mods", {"mods": ", ".join(mods)}) if not mods.is_empty() else ""
	if free > 0:
		text += (", " if text != "" else "") + Data.text("tab_free", {"n": free})
	if w.get("sig", false): # a washed gun below epic has an element, no trick yet
		text += "\n%s: %s" % [UiData.name_of("sig", str(w["id"])), UiData.desc_of("sig", str(w["id"]))]
	var tags := Ui.row([TierBadge.make(UiData.tier_of(w), 24)], 6)
	if str(w.get("el", "")) not in ["", "<null>"]:
		tags.add_child(UiIcon.make(str(w["el"]), 28))
	return line(UiData.icon_of("weapon", str(w["id"])), UiData.gun_name(w), text, 54, tags)

func _loot(kind: String, id: String) -> Control:
	var r: Dictionary = UiData.row(kind, id)
	return line("knife" if kind == "knife" else "gloves", UiData.name_of(kind, id), UiData.fill(r), 40, LootPips.make(str(r.get("rarity", "grey"))))

## One slot: the spell on its key and what my glow-ups made of it.
func _spell(id: String, glows: Dictionary, m: Dictionary) -> Control:
	if id == "":
		return line("glow_ability", Data.text("tab_slot_empty"), "", 46)
	var r: Dictionary = AbilityRules.numbers(hud.ctx.stats, id) if m.get("id") == hud.ctx.my_id else Data.row("spells", id)
	var got: PackedStringArray = []
	for g: String in glows:
		if str(Data.row("glowups", g).get("spell", "")) == id:
			got.append(UiData.glow_name(g, glows[g]))
	return line(str(r.get("icon", id)), UiData.name_of("spells", id), UiData.fill(r, "short") + ("\n+ " + ", ".join(got) if not got.is_empty() else ""), 46,
		KeyCap.make(SpellInput.KEYS[clampi((m.get("spells", []) as Array).find(id), 0, 2)], 28))

func _blip(have: Dictionary) -> Control:
	var ups: PackedStringArray = []
	for u: Variant in have.get("ups", []):
		ups.append(str((AbilityRules.tree("blip").get(u, {}) as Dictionary).get("name", u)))
	return line("blip", UiData.name_of("blip", "base"), "+ " + ", ".join(ups) if not ups.is_empty() else "", 46, KeyCap.make("blip", 28))
