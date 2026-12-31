class_name GlowPicker
extends Control
## Three glow-up cards. Walking goes on underneath: keys 1 2 3 or the mouse. Hold the aim button to look around.
## One button under the cards hides them and stays where it is, with the seconds left: press it again and they are back.
## Server: event glow {offer: [ids], rarity, secs, rerolls?}, answers {t: glow, i} and {t: reroll}. Picks of the others are read from their rows.

const SHOUT := 0.9
const GONE := 0.75            # seconds from the pick until everything is off the screen
var hud: Hud
var offer: Array = []
var rarity: String = "mild"
var open: bool = false        # cards on screen, false: only the reminder
var _ability: bool = false
var _until: float = 0.0
var _secs: float = 25.0
var _rerolls: int = 0
var _cards: Array[Card] = []
var _row: HBoxContainer
var _head: GlowHead
var _reroll: StickerButton
var _later: StickerButton
var _others: HBoxContainer
var _foot: HBoxContainer
var _turn: PanelContainer
var _turn_text: Label
var _had: Dictionary = {}
var _done: float = -1.0
var _shout: float = 0.0
var _wait: float = 0.0        # until every card lies there face up: no click and no key counts before that

func start(h: Hud) -> void:
	hud = h
	Ui.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_head = GlowHead.new()
	_head.custom_minimum_size = Vector2(900, 128)
	_row = Ui.row([], 34, BoxContainer.ALIGNMENT_CENTER)
	_row.custom_minimum_size.y = 420
	_reroll = StickerButton.make("", _do_reroll, "Teal", "reroll", -1.0)
	_reroll.focus_mode = Control.FOCUS_NONE
	_later = StickerButton.make("", put_away, "Night", "glow", 0.0)
	_later.focus_mode = Control.FOCUS_NONE
	_later.custom_minimum_size.x = 380
	_turn_text = Ui.label("", "", 18)
	_turn = Ui.panel("SlipPanel", _turn_text)
	_turn.mouse_filter = MOUSE_FILTER_IGNORE
	var left := Ui.row([_reroll], 0, BoxContainer.ALIGNMENT_END) # as wide as the right side: the button that stays is in the middle
	var right := Ui.row([_turn], 0, BoxContainer.ALIGNMENT_BEGIN)
	left.custom_minimum_size.x = 360
	right.custom_minimum_size.x = 360
	_foot = Ui.row([left, _later, right], 20, BoxContainer.ALIGNMENT_CENTER)
	_others = Ui.row([], 14, BoxContainer.ALIGNMENT_CENTER)
	_others.custom_minimum_size.y = 40
	var col := Ui.column([_head, _row, Ui.gap(0, 18), _others, _foot], 10, BoxContainer.ALIGNMENT_CENTER)
	Ui.full(col)
	col.offset_bottom = -176
	add_child(col)
	hud.ctx.on("glow", _on_offer)

func _on_offer(e: Dictionary) -> void:
	if e.get("pid") != null and int(e["pid"]) != hud.ctx.my_id:
		return
	var list: Array = e.get("offer", [])
	if list.is_empty():
		return
	offer = list.duplicate()
	_ability = e.get("ability", false)
	_foot.visible = true
	rarity = str(e.get("rarity", "mild")).to_lower()
	_secs = float(e.get("secs", 25.0))
	_until = hud.ctx.time + _secs
	_rerolls = int(e.get("rerolls", 1 if (hud.ctx.me.get("perks", []) as Array).has("luck") else 0))
	_done = -1.0
	_shout = SHOUT if not _ability and Ui.motion() and not e.get("again", false) else 0.0
	open = e.get("between", Rules.quiet(hud.ctx.G) or float(hud.ctx.G.get("inter", 0.0)) > 0.0) # joined in the middle of a round: only the reminder
	for p: Dictionary in hud.ctx.G.get("players", []):
		_had[int(p.get("id", -1))] = 0 if _ability else (p.get("glow", []) as Array).size()
	Ui.clear(_others)
	_others.remove_meta("picks")
	_head.put("ability" if _ability else rarity, _shout)
	_others.add_child(Ui.panel("SlipPanel", Ui.row([UiIcon.make("speaker", 28), Ui.label(Data.text("ability_free" if _ability else "announcer_offer_" + rarity), "", 18)], 8)))
	_deal()
	visible = true

func _deal() -> void:
	Ui.clear(_row)
	_cards.clear()
	for i: int in offer.size():
		var c: Card = _spell(offer[i], choose.bind(i)) if _ability else card_of(str(offer[i]), Pal.RARITY.get(rarity, Pal.TEAL), choose.bind(i), Progress.times_taken(str(offer[i]), hud.ctx.me.get("glow", [])))
		c.info["key"] = "card%d" % (i + 1)
		c.focus_mode = Control.FOCUS_NONE
		c.rest_tilt = [-2.0, 0.6, 2.2][i % 3]
		_row.add_child(c)
		_cards.append(c)
		c.deal(_shout + i * 0.12)
	_wait = _shout + (offer.size() - 1) * 0.12 + Card.DEAL + 0.1 if Ui.motion() else 0.5
	_reroll.visible = _rerolls > 0
	_name_keys()

func dealt() -> bool:
	return visible and _wait <= 0.0

## The buttons name the keys as they are bound now.
func _name_keys() -> void:
	_reroll.text = Data.text("glow_reroll", {"n": _rerolls, "key": KeyCap.label_for("reload")})
	_turn_text.text = Data.text("glow_turn", {"key": Controls.label("ads")})
	var key: String = KeyCap.label_for("cards")
	_later.text = Data.text("glow_later", {"key": key}) if open else Data.text("ability_reminder" if _ability else "glow_reminder", {"key": key, "n": ceili(maxf(0.0, _until - hud.ctx.time))})

func _spell(id: String, action: Callable) -> Card:
	var r: Dictionary = AbilityRules.numbers(hud.ctx.stats, id)
	var tone := Color(Data.row("schools", r.school).color)
	var cd: String = String.num(r.cd, 1).trim_suffix(".0")
	if r.has("cd_early"):
		cd = String.num(AbilityRules.cooldown(hud.ctx.stats, id, "cd_early"), 1).trim_suffix(".0") + "–" + cd
	elif r.has("cd_empty"):
		cd += "–" + String.num(AbilityRules.cooldown(hud.ctx.stats, id, "cd_empty"), 1).trim_suffix(".0")
	var mana: String = str(ceili(r.mana)) + ("+" if r.has("mana_s") or r.has("mana_per_m") else "")
	return Card.card({"icon": r.icon, "title": r.name, "text": r.short, "color": tone,
		"foot": Data.text("ability_cost", {"mana": mana, "cd": cd}),
		"tag": Data.text("ability_" + str(r.job)), "tag_icon": "glow_ability"}, Vector2(300, 430), action)

## had = how many of it I have already.
static func card_of(id: String, tone: Color, action: Callable = Callable(), had: int = 0) -> Card:
	var r: Dictionary = UiData.row("glow", id)
	var kind: String = str(r.get("kind", "stat"))
	var foot: String = ""
	var stack: int = int(r.get("stack", 1))
	if stack > 1:
		foot = Data.text("glow_stack_had" if had > 0 else "glow_stack", {"n": stack, "had": had})
	return Card.card({"icon": UiData.icon_of("glow", id), "title": UiData.glow_name(id, had + 1), "text": UiData.fill(r), "flavor": r.get("flavor", ""), "color": tone, "foot": foot,
		"tag": Ui.tr_or("glow_kind_" + kind, kind.capitalize()), "tag_icon": {"quest": "glow_quest", "weapon": "glow_weapon", "ability": "glow_ability"}.get(kind, "glow_stat")}, Vector2(300, 430), action)

func choose(i: int) -> void:
	if _done >= 0.0 or i >= offer.size() or not dealt():
		return
	hud.ctx.send({"t": "glow", "i": i})
	_done = 0.0
	for k: int in _cards.size():
		_cards[k].finish(k == i)
	_foot.visible = false
	Ui.sound("card_pick")

func _do_reroll() -> void:
	if _rerolls > 0 and _done < 0.0 and dealt():
		_rerolls -= 1
		hud.ctx.send({"t": "reroll"})
		Ui.sound("card_shuffle")

func put_away() -> void:
	open = not open
	_name_keys()
	Ui.sound("card_deal" if open else "ui_back")

## The aim button lends me the mouse for a look around.
func turning() -> bool:
	return wants_cursor() and Input.is_action_pressed("ads")

## Cards or the one picked are in front of everything.
func on_top() -> bool:
	return wants_cursor() or (visible and _done >= 0.0)

func wants_cursor() -> bool:
	return visible and open and _done < 0.0 and Rules.quiet(hud.ctx.G) # in a round the mouse stays mine: the keys 1 2 3 do it

func tick(dt: float) -> void:
	if not visible:
		return
	_wait -= dt
	var left: float = _until - hud.ctx.time
	if _done >= 0.0:
		_done += dt
		_head.modulate.a = maxf(0.0, 1.0 - _done / 0.15)
		_others.modulate.a = _head.modulate.a
		if _done > GONE:
			visible = false
			_foot.visible = true
		return
	if left <= 0.0: # the server picks for the undecided
		visible = false
		return
	_head.tick(dt, left, _secs)
	get_child(0).visible = not hud.pause_open and not hud.tab.visible and not hud.shop.visible
	for c: Control in [_head, _row, _reroll, _turn, _others]: # only out of sight: the button keeps its place
		c.modulate.a = 1.0 if open else 0.0
	_turn.modulate.a = 1.0 if wants_cursor() else 0.0
	for c: Control in _cards + [_reroll]:
		c.mouse_filter = MOUSE_FILTER_STOP if open else MOUSE_FILTER_IGNORE

func slow() -> void:
	if not visible:
		return
	_name_keys()
	for p: Dictionary in hud.ctx.G.get("players", []):
		var id: int = int(p.get("id", -1))
		var list: Array = p.get("glow", [])
		if _ability:
			list = [p.first_spell] if p.has("first_spell") else []
		if id != hud.ctx.my_id and list.size() > int(_had.get(id, list.size())):
			_had[id] = list.size()
			if list[-1] in ["heart_cards", "stacked_deck"]:
				continue
			if _others.get_child_count() == 1 and not _others.has_meta("picks"): # the announcer makes room
				Ui.clear(_others)
				_others.set_meta("picks", true)
			var nm: String = Data.row("spells", list[-1]).name if _ability else UiData.glow_name(str(list[-1]), Progress.times_taken(Effects.base_id(str(list[-1])), list))
			var image: String = Data.row("spells", list[-1]).icon if _ability else UiData.icon_of("glow", str(list[-1]))
			_others.add_child(Ui.panel("SlipPanel", Ui.row([UiIcon.make(image, 28), Ui.label(str(p.get("name", "")), "Strong", 18, Pal.shade(Pal.player(int(p.get("color", 0))), 0.45)), Ui.label(nm, "", 18)], 7)))

func _input(event: InputEvent) -> void:
	if not visible or _done >= 0.0 or not hud.playing() or hud.is_menu_open() or event.is_echo() or not event.is_pressed():
		return
	if event.is_action_pressed("cards") or (open and event.is_action_pressed("menu")):
		put_away()
		get_viewport().set_input_as_handled()
	elif open:
		for i: int in offer.size():
			if event.is_action_pressed("card%d" % (i + 1)):
				choose(i)
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("reload") and _rerolls > 0:
			_do_reroll()
			get_viewport().set_input_as_handled()
