extends TourBase
## The dev panel with a real mouse: opening it, every page, every cheat, the buttons on the pages, saving a
## difficulty curve, and that nothing of it exists without --dev.
## tools/run.sh --dev --scenario=tour_dev [--part=open|pages|give|powers|zombies|rounds|you|world|actions|save]
## Without --dev: --part=nodev. Over the network: --part=host (no --dev) and --part=guest --to=localhost:PORT (--dev).
## --part=save writes data/difficulty.json: run it in a copy of the project.

const Host := preload("res://ui/dev/dev_host.gd")

var host: CanvasLayer
var part: String = ""

## The scenario runner hosts in dev mode: the parts about being without it must not.
func options() -> Dictionary:
	var out: Dictionary = super()
	if Args.text("part", "open") in ["nodev", "host"]:
		out["dev"] = false
	return out

func needs_game() -> bool:
	return Args.text("part", "open") != "guest"

func run(_c: Ctx) -> void:
	area = "dev"
	part = Args.text("part", "open")
	if part == "guest":
		await _guest()
		finish_tour()
		return
	if part in ["nodev", "host"]:
		ctx.dev = false
	await begin()
	host = get_tree().root.get_node_or_null("DevHost") as CanvasLayer
	if part == "nodev":
		await _nodev()
	elif part == "host":
		await _host()
	else:
		if host == null:
			report(part, "WRONG", "no dev panel although started with --dev")
		else:
			await call("_" + part)
	finish_tour()

# ---- the mouse ----
## Left click at a spot inside a control, given in its own coordinates.
func click_at(c: Control, local: Vector2) -> void:
	await mouse_to(c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * local))
	await press_left()

var _mouse := Vector2.ZERO   # where the pointer is, in window coordinates

func mouse_to(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = at - _mouse # a drop down ignores a pointer that "did not move"
	m.screen_relative = m.relative
	_mouse = at
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	await frames(2)

func press_left() -> void:
	var at: Vector2 = _mouse
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if on else 0 as MouseButtonMask
		e.pressed = on
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await wait(0.06)

func click(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return false
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c) # a person turns the wheel
			await frames(2)
		p = p.get_parent()
	await click_at(c, c.size * 0.5)
	await frames(2)
	return true

## The n-th visible button (or check box) with this text under root.
func button(text: String, root: Node = null, nth: int = 0) -> Button:
	var n: int = 0
	for b: Node in (root if root else host.window).find_children("*", "Button", true, false):
		if not b is OptionButton and (b as Button).text == text and (b as Button).is_visible_in_tree():
			if n == nth:
				return b
			n += 1
	return null

func press_text(text: String, root: Node = null, nth: int = 0, settle: float = 0.45) -> bool:
	var ok: bool = await click(button(text, root, nth))
	if not ok:
		print("[tour] no button '", text, "'")
	await wait(settle)
	return ok

## The option list that offers this entry.
func option_with(entry: String, root: Node = null) -> OptionButton:
	for o: Node in (root if root else host.window).find_children("*", "OptionButton", true, false):
		var ob := o as OptionButton
		if ob.is_visible_in_tree():
			for i: int in ob.item_count:
				if ob.get_item_text(i) == entry:
					return ob
	return null

## Opens a drop down with a click and clicks the entry in it.
func choose(o: OptionButton, entry: String) -> bool:
	if o == null:
		print("[tour] no option list with '", entry, "'")
		return false
	var want: int = -1
	for i: int in o.item_count:
		if o.get_item_text(i) == entry:
			want = i
	await click(o)
	await wait(0.2)
	var pop: PopupMenu = o.get_popup()
	if not pop.visible or want < 0:
		print("[tour] list did not open for '", entry, "'")
		return false
	for i: int in o.item_count + 2: # the arrow keys and Enter, as in any list
		if pop.get_focused_item() == want:
			await key(KEY_ENTER)
			await wait(0.2)
			return true
		var f: int = pop.get_focused_item()
		await key(KEY_UP if f > want else KEY_DOWN)
	print("[tour] could not get to '", entry, "', at ", pop.get_focused_item())
	pop.hide()
	return false

## Clicks on a slider where that value is.
func slide(s: Slider, value: float) -> void:
	if s == null:
		return
	var grab: float = s.get_theme_icon("grabber").get_width()
	var share: float = (value - s.min_value) / (s.max_value - s.min_value)
	var p: Node = s.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(s)
			await frames(2)
		p = p.get_parent()
	await click_at(s, Vector2(grab * 0.5 + share * (s.size.x - grab), s.size.y * 0.5))
	await wait(0.15)

## The slider in the same row as this label.
func slider_of(label: String, root: Node = null) -> Slider:
	for l: Node in (root if root else host.window).find_children("*", "Label", true, false):
		if (l as Label).text == label and (l as Label).is_visible_in_tree():
			for s: Node in l.get_parent().get_children():
				if s is Slider:
					return s
	return null

## Clicks the row with this id in the list in the middle.
func row(item: String) -> bool:
	var table: Tree = host.window.get("_table")
	if table == null:
		return false
	var it: TreeItem = table.get_root().get_first_child()
	while it != null and str(it.get_metadata(0)) != item:
		it = it.get_next()
	if it == null:
		return false
	table.scroll_to_item(it)
	await frames(3)
	var r: Rect2 = table.get_item_area_rect(it, 0)
	await click_at(table, Vector2(r.position.x + minf(60.0, r.size.x * 0.5), r.position.y + r.size.y * 0.5 - table.get_scroll().y))
	await wait(0.25)
	return str(host.window.page().selected) == item

func open_panel() -> void:
	if not host.is_open:
		await key(KEY_F2)

func key(code: Key, ctrl: bool = false) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.ctrl_pressed = ctrl
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.06)
	await wait(0.2)

## Clicks the page button on the left.
func page(title: String) -> bool:
	await open_panel()
	var ok: bool = await press_text(title, host.window.get("_nav"), 0, 0.5)
	return ok and host.window.page().title() == title

func words(root: Node = null) -> String:
	var out: PackedStringArray = []
	for l: Node in (root if root else host.window).find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append((l as Label).text)
	return "\n".join(out)

func me(field: String, fallback: Variant = null) -> Variant:
	return ctx.me.get(field, fallback)

func held() -> Dictionary:
	var list: Array = ctx.me.get("weapons", [])
	var at: int = int(ctx.me.get("cur", 0))
	return list[at] if at < list.size() else {}

func arrived(fn: Callable, most: float = 3.0) -> bool:
	return await until(fn, most)

# ---- opening it ----
func _open() -> void:
	await key(KEY_F2)
	var opened: bool = host.is_open
	await shot("open")
	await key(KEY_F2)
	verdict("open.f2", opened and not host.is_open, "F2 opened it %s and closed it %s" % [opened, not host.is_open])
	await key(KEY_QUOTELEFT)
	opened = host.is_open
	await key(KEY_ESCAPE)
	verdict("open.backquote", opened and not host.is_open, "the key left of 1 opened it %s, Escape closed it %s" % [opened, not host.is_open])
	await open_panel()
	await press_text("Close (F2)")
	verdict("open.close_button", not host.is_open, "closed by its button: %s" % not host.is_open)
	await wait(0.3)
	# while it is open the keys are mine: nothing shoots, nothing moves
	await open_panel()
	var at: Vector3 = ctx.player.pos
	var mag: int = slot().mag
	keys.put("move_forward", true)
	keys.put("fire", true)
	await wait(0.5)
	keys.let_go()
	var still: bool = ctx.player.pos.distance_to(at) < 0.2 and slot().mag == mag
	verdict("open.holds_input", still, "walking and shooting under the panel moved %.2f m and used %d rounds" % [ctx.player.pos.distance_to(at), mag - slot().mag])
	await key(KEY_F2)
	keys.put("move_forward", true)
	await wait(0.4)
	keys.put("move_forward", false)
	verdict("open.gives_back", ctx.player.pos.distance_to(at) > 0.6, "after closing I walk again (%.1f m)" % ctx.player.pos.distance_to(at))
	mag = slot().mag
	await shoot(0.1)
	await wait(0.5)
	verdict("open.gives_back_trigger", slot().mag < mag, "and the first click after closing fires: %s (mouse mode %d, rounds used %d)" % [slot().mag < mag, Input.mouse_mode, mag - slot().mag])
	await home_again()
	await put(5.0, 0.0, "walker")
	face(fwd(5.0) + Vector3.UP * 0.9)
	await wait(0.2)
	await key(KEY_F4)
	var saw_it: bool = await arrived(func() -> bool: return host.is_open and host.window.page().title() == "Inspect" and not (host.window.page().copy as Dictionary).is_empty())
	await wait(0.4)
	await shot("f4")
	verdict("open.f4", saw_it, "F4 opened Inspect on what I look at: %s (%s)" % [saw_it, host.window.page().copy.get("kind", "") if host.is_open else ""])
	await key(KEY_F, true)
	var focus: Control = get_viewport().gui_get_focus_owner()
	for c: String in "fire":
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string(c.to_upper())
		e.unicode = c.unicode_at(0)
		e.pressed = true
		Input.parse_input_event(e)
		await frames(3)
	await wait(0.4)
	await shot("search")
	var query: String = host.window.query
	verdict("open.search", focus is LineEdit and query == "fire" and words().contains("matches"), "Ctrl+F then typing: field has '%s', results shown %s" % [query, words().contains("matches")])
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE) # the pause menu
	var pause: Node = ctx.hud.get("pause_menu") if ctx.hud.get("pause_menu") != null else get_tree().root
	var b: Button = null
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		if (n as Button).is_visible_in_tree() and (n as Button).text.to_lower().contains("dev"):
			b = n
	await shot("pause_menu")
	if b:
		var label: String = b.text
		await click(b)
		await wait(0.4)
		verdict("open.pause_button", host.is_open, "pause menu button '%s' opened it: %s" % [label, host.is_open])
	else:
		report("open.pause_button", "WRONG", "no dev button in the pause menu")
	await key(KEY_ESCAPE)
	App.leave()
	await wait(1.5)
	b = null
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		if (n as Button).is_visible_in_tree() and (n as Button).text.to_lower().contains("dev"):
			b = n
	await shot("main_menu")
	if b:
		var label: String = b.text
		await click(b)
		await wait(0.6)
		await shot("main_menu_panel")
		verdict("open.menu_button", host.is_open, "main menu button '%s' opened it: %s" % [label, host.is_open])
		await press_text("Cheats", host.window.get("_nav"))
		verdict("open.menu_cheats", words().contains("Cheats need a running game"), "Cheats page outside a game says it needs one")
		await key(KEY_F2)
	else:
		report("open.menu_button", "WRONG", "no dev button in the main menu")

# ---- every page ----
func _pages() -> void:
	await open_panel()
	for title: String in ["Weapons", "Gear", "Perks", "Glow-ups", "Magic", "Statuses", "Mods", "Zombies", "Loot", "Maps", "Difficulty", "Cheats", "Inspect", "Sounds", "Models", "Text", "Data health"]:
		var id_: String = "page." + title.to_lower().replace(" ", "_")
		if not await page(title):
			report(id_, "WRONG", "its button does not show it")
			continue
		var table: Tree = host.window.get("_table")
		var note: String = ""
		var ok: bool = true
		if table != null and table.get_root() != null and table.get_root().get_child_count() > 0:
			var rows: int = table.get_root().get_child_count()
			var second: TreeItem = table.get_root().get_child(mini(1, rows - 1))
			var want: String = str(second.get_metadata(0))
			var before: String = words(host.window.get("_detail"))
			ok = await row(want)
			await wait(0.4)
			var after: String = words(host.window.get("_detail"))
			ok = ok and after != "" and (rows < 2 or after != before)
			note = "%d rows, a click on '%s' shows its details" % [rows, want]
		else:
			var labels: int = words(host.window.get("_full")).split("\n").size()
			ok = labels > 2 or "all clean" in words(host.window) # a clean table has no rows, the toolbar says so
			note = "full page with %d texts" % labels
		await shot("page_" + title.to_lower().replace(" ", "_"))
		verdict(id_, ok, note)
	var sizes: Vector2 = host.window.size
	print("[tour] panel size ", sizes, " window ", get_window().size)

# ---- cheats ----
func _cheats_page() -> void:
	await page("Cheats")

func _give() -> void:
	dev("forget")
	await _cheats_page()
	var fails_before: int = 0
	await choose(option_with("Crossbow"), "Crossbow") if option_with("Crossbow") else await choose(option_with(str(Guns.def("crossbow")["name"])), str(Guns.def("crossbow")["name"]))
	await wait(0.3)
	await press_text("epic")
	await press_text("packed")
	var mod_names: Array = []
	for m: String in Data.t("mods"):
		if (Data.row("mods", m).get("kinds", []) as Array).has(str(Guns.def("crossbow")["kind"])):
			mod_names.append([m, str(Data.row("mods", m)["name"])])
	await press_text(mod_names[0][1])
	await shot("cheats")
	await press_text("Give it")
	var got: bool = await arrived(func() -> bool: return held().get("id") == "crossbow")
	var w: Dictionary = held()
	verdict("give.weapon", got and int(w.get("tier", -1)) == E.TIERS.find("epic") and bool(w.get("pap")) and (w.get("mods", []) as Array).has(mod_names[0][0]),
		"picked gun, tier, packed and a mod, pressed Give it: %s tier %s packed %s mods %s" % [w.get("id"), w.get("tier"), w.get("pap"), w.get("mods")])
	var tier: int = int(w.get("tier", 0))
	await press_text("Tier up")
	await arrived(func() -> bool: return int(held().get("tier", 0)) > tier)
	verdict("give.tier_up", int(held().get("tier", 0)) == tier + 1, "held gun tier %d -> %s" % [tier, held().get("tier")])
	var mods: int = (held().get("mods", []) as Array).size()
	await press_text("Random mod")
	await arrived(func() -> bool: return (held().get("mods", []) as Array).size() > mods)
	verdict("give.random_mod", (held().get("mods", []) as Array).size() == mods + 1, "mods on the held gun %d -> %s" % [mods, held().get("mods")])
	var bananas: int = int(me("bananas", 0))
	await press_text("+1 golden banana")
	await arrived(func() -> bool: return int(me("bananas", 0)) > bananas)
	verdict("give.banana", int(me("bananas", 0)) == bananas + 1, "golden bananas %d -> %s" % [bananas, me("bananas")])
	dev("give", {"w": "smg"})
	await wait(0.5)
	await press_text("Gun Wash")
	var washed: bool = await arrived(func() -> bool: return bool(held().get("pap", false)))
	verdict("give.gun_wash", washed, "the held %s is washed: %s" % [held().get("id"), held().get("pap")])
	# offer: hands full
	for g: String in ["shotgun", "rifle", "awp", "crossbow"]:
		dev("give", {"w": g})
		await wait(0.15)
	await wait(0.4)
	var free: int = int(me("slots", 2)) - (me("weapons", []) as Array).size()
	await choose(option_with(str(Guns.def("minigun")["name"])), str(Guns.def("minigun")["name"]))
	await wait(0.3)
	await press_text("Offer it (full hands)")
	var offered: bool = await arrived(func() -> bool: return (ctx.G["drops"] as Array).any(func(d: Dictionary) -> bool: return d["kind"] == "gun" and d["w"] == "minigun"))
	await key(KEY_F2)
	await wait(0.5)
	await shot("offer")
	verdict("give.offer", offered, "hands full (%d free): the minigun lies next to me %s" % [free, offered])
	await open_panel()
	await press_text("Next box result")
	await key(KEY_F2)
	dev("forget")
	dev("give", {"w": "pistol"})
	dev("points", {"n": 50000})
	await wait(0.6)
	var box := func() -> Dictionary: return ctx.G["box"] if ctx.G.get("box") is Dictionary else {}
	var shown: String = ""
	for item: Dictionary in ctx.grid.items_of("box"):
		if str(item["id"]) == str(box.call().get("at", "")):
			mark()
			await use_item(item, false)
			await arrived(func() -> bool: return str(box.call().get("state", "")) not in ["", "idle", "roll"], 9.0)
			shown = str(box.call().get("weapon", ""))
			print("[tour] box ", box.call())
			await shot("box")
	verdict("give.next_box", shown == "minigun", "asked the box for the minigun, it shows '%s'" % shown)

func _powers() -> void:
	dev("forget")
	await _cheats_page()
	var ward: String = str(Data.row("spells", "ward")["name"])
	await choose(option_with(ward), ward)
	await wait(0.3)
	await press_text("On key 2")
	await arrived(func() -> bool: return (me("spells", []) as Array).has("ward"))
	verdict("powers.spell", me("spells") == ["", "ward"], "chose '%s', pressed On key 2: %s" % [ward, me("spells")])
	await shot("cheats_blip")
	var blip_up: String = (Data.row("blip", "tree") as Dictionary).keys()[0]
	await press_text("Learn upgrade")
	await arrived(func() -> bool: return (me("fx", []) as Array).has("up:blip." + blip_up))
	verdict("powers.learn_blip", (me("fx", []) as Array).has("up:blip." + blip_up), "Blip's upgrade arrived")
	var glow_id: String = "heavy_handed"
	var glow_name: String = str(Data.row("glowups", glow_id)["name"])
	await choose(option_with(glow_name), glow_name)
	await press_text("Give glow-up")
	var has_glow := func() -> bool: return (me("glow", []) as Array).has(glow_id)
	await arrived(has_glow)
	verdict("powers.glow", has_glow.call(), "chose '%s', pressed Give glow-up: %s" % [glow_name, me("glow")])
	var perk_name: String = str(Data.row("perks", "dtap")["name"]) if Data.t("perks").has("dtap") else str(Data.row("perks", (Data.t("perks").keys()[1]))["name"])
	await choose(option_with(perk_name), perk_name)
	await press_text("Give perk")
	await arrived(func() -> bool: return not (me("perks", []) as Array).is_empty())
	var one: int = (me("perks", []) as Array).size()
	verdict("powers.perk", one == 1, "chose '%s', pressed Give perk: %s" % [perk_name, me("perks")])
	await press_text("All perks")
	await arrived(func() -> bool: return (me("perks", []) as Array).size() > one)
	verdict("powers.all_perks", (me("perks", []) as Array).size() >= 5, "after All perks: %d (%s)" % [(me("perks", []) as Array).size(), me("perks")])
	await press_text("Forget glow-ups, perks and spells")
	await arrived(func() -> bool: return (me("perks", []) as Array).is_empty())
	verdict("powers.forget", (me("perks", []) as Array).is_empty() and (me("glow", []) as Array).is_empty() and me("spells") == ["", ""], "left: perks %s glow %s spells %s" % [me("perks"), me("glow"), me("spells")])
	for rarity: String in ["mild", "spicy", "unhinged"]:
		await _cheats_page()
		await press_text(rarity)
		await wait(1.6)
		var cards: GlowPicker = ctx.hud.glow
		var up: bool = not host.is_open and cards.visible and cards.rarity == rarity
		await shot("glow_offer_" + rarity)
		verdict("powers.offer_" + rarity, up, "pressed %s: panel closed %s, three cards up %s (%s)" % [rarity, not host.is_open, cards.visible, cards.rarity])
		var had: int = (me("glow", []) as Array).size()
		await until(func() -> bool: return cards.dealt(), 4.0)
		await keys.tap("card1") # answered, so the next offer is not queued behind it
		await arrived(func() -> bool: return (me("glow", []) as Array).size() > had)
		await wait(2.0)

func _zombies() -> void:
	dev("forget")
	dev("killall")
	await _cheats_page()
	await slide(slider_of("n"), 12.0)
	var n: int = int(slider_of("n").value)
	await press_text("Spawn")
	await arrived(func() -> bool: return ctx.zombies.size() >= n, 6.0)
	verdict("zombies.spawn", ctx.zombies.size() == n, "slider at %d, pressed Spawn: %d zombies" % [n, ctx.zombies.size()])
	await press_text("freeze the AI (nobody moves or bites)", null, 0, 1.5)
	var frozen: bool = bool((ctx.G.get("dev", {}) as Dictionary).get("freeze", false))
	var at: Dictionary = {}
	for z: ZView in ctx.zombies.values():
		at[z.id] = z.pos
	await wait(1.2)
	var moved: float = 0.0
	for z: ZView in ctx.zombies.values():
		if at.has(z.id):
			moved += z.pos.distance_to(at[z.id])
	verdict("zombies.freeze", frozen and moved < 0.3, "freeze ticked: sim says %s, all of them moved %.2f m in 1.2 s" % [frozen, moved])
	await press_text("freeze the AI (nobody moves or bites)", null, 0, 0.5)
	verdict("zombies.unfreeze", not bool((ctx.G.get("dev", {}) as Dictionary).get("freeze", false)), "unticked: frozen %s" % (ctx.G.get("dev", {}) as Dictionary).get("freeze", false))
	await press_text("Kill all")
	await arrived(func() -> bool: return ctx.zombies.is_empty(), 6.0)
	verdict("zombies.kill_all", ctx.zombies.is_empty(), "%d left" % ctx.zombies.size())
	await press_text("Dummy", null, 0, 1.2)
	var kinds: Array = ctx.zombies.values().map(func(z: ZView) -> String: return z.type)
	verdict("zombies.dummy", kinds.has("dummy"), "after Dummy the zombies are %s" % [kinds])
	dev("killall")
	await wait(0.6)
	await press_text("Pinata", null, 0, 1.5)
	kinds = ctx.zombies.values().map(func(z: ZView) -> String: return z.type)
	verdict("zombies.pinata", kinds.has("llama"), "after Pinata the zombies are %s" % [kinds])
	dev("killall")
	await wait(0.6)
	# the boss
	await press_text("start", null, 0, 2.5)
	var boss := func() -> Dictionary: return ctx.G["boss"] if ctx.G.get("boss") is Dictionary else {}
	await arrived(func() -> bool: return not boss.call().is_empty(), 8.0)
	verdict("boss.start", not boss.call().is_empty(), "boss state %s" % boss.call())
	await key(KEY_F2)
	await wait(3.0)
	await shot("boss_start")
	for s: int in [1, 2, 3]:
		await _cheats_page()
		await press_text("stage %d" % s, null, 0, 1.5)
		verdict("boss.stage%d" % s, int(boss.call().get("stage", 0)) == s, "boss stage now %s" % boss.call().get("stage"))
	for attack: String in ["wave", "sweep", "charge"]:
		await _cheats_page()
		mark()
		await press_text(attack, null, 0, 0.3)
		await key(KEY_F2)
		var seen: bool = await arrived(func() -> bool: return heard.any(func(e: Dictionary) -> bool: return str(e.get("k", "")).begins_with("boss") and str(e).contains(attack)), 9.0)
		var about: Array = heard.filter(func(e: Dictionary) -> bool: return str(e.get("k", "")).begins_with("boss")).map(func(e: Dictionary) -> String: return "%s:%s" % [e.get("k"), e.get("a", e.get("w", ""))])
		await shot("boss_" + attack)
		verdict("boss." + attack, seen, "boss events after pressing: %s" % [about.slice(0, 8)])
		await wait(2.5)
	# his hearts only come out when the bar is shot down far enough: shoot it down
	await _cheats_page()
	await press_text("stage 1", null, 0, 1.0)
	await key(KEY_F2)
	await gun("minigun", E.TIERS.size() - 1, true)
	var shooting := func() -> bool:
		slot().mag = slot().capacity
		for z: ZView in ctx.zombies.values():
			if z.type == "boss":
				face(z.pos + Vector3.UP * z.height * 0.6)
		return int(boss.call().get("hearts", 0)) > 0
	keys.put("fire", true)
	await until(shooting, 30.0)
	keys.put("fire", false)
	var hearts: int = int(boss.call().get("hearts", 0))
	await shot("boss_hearts")
	if hearts == 0:
		report("boss.break_hearts", "could not trigger", "could not shoot him down to where the hearts come out: %s" % boss.call())
	else:
		await _cheats_page()
		await press_text("break hearts", null, 0, 1.0)
		verdict("boss.break_hearts", int(boss.call().get("hearts", 0)) == 0, "hearts %d -> %s" % [hearts, boss.call().get("hearts")])
	await _cheats_page()
	var was: String = str(boss.call())
	await press_text("armour break", null, 0, 1.0)
	verdict("boss.armour_break", str(boss.call()) != was, "boss state changed: %s -> %s" % [was.left(140), str(boss.call()).left(140)])
	await press_text("kill boss", null, 0, 3.0)
	await arrived(func() -> bool: return boss.call().is_empty() or int(boss.call().get("hp", 1)) <= 0, 12.0)
	verdict("boss.kill", boss.call().is_empty() or int(boss.call().get("hp", 1)) <= 0, "boss after: %s, quest step %s" % [boss.call(), ctx.G.get("quest", {}).get("step")])
	await key(KEY_F2)
	await wait(1.0)
	await shot("boss_dead")

func _rounds() -> void:
	dev("forget")
	await _cheats_page()
	await slide(slider_of("round"), 17.0)
	var n: int = int(slider_of("round").value)
	dev("calm", {"on": false})
	await wait(0.2)
	await press_text("Jump", null, 0, 1.5)
	verdict("rounds.jump", int(ctx.G.get("round", 0)) == n, "slider at %d, pressed Jump: round %s" % [n, ctx.G.get("round")])
	dev("calm", {"on": true})
	dev("killall")
	for step: int in [1, 2, 3, 4]:
		await press_text(str(step), null, 0, 0.6)
		verdict("rounds.quest%d" % step, int((ctx.G.get("quest", {}) as Dictionary).get("step", -1)) == step, "quest step %s" % (ctx.G.get("quest", {}) as Dictionary).get("step"))
	# a glow-up with a quest, then finish it
	dev("glow", {"id": "double_jump"})
	await wait(0.4)
	var before: String = JSON.stringify([me("quests"), me("glow")])
	mark()
	await press_text("Finish my glow-up quests", null, 0, 1.0)
	var after: String = JSON.stringify([me("quests"), me("glow")])
	verdict("rounds.finish_quests", before != after or not events("quest").is_empty(), "my quests %s -> %s" % [before.left(90), after.left(90)])
	var drop: String = "insta" if Data.t("powerups").has("insta") else str(Data.t("powerups").keys()[1])
	var drop_name: String = str(Data.row("powerups", drop).get("name", drop))
	await choose(option_with(drop_name), drop_name)
	mark()
	await press_text("Drop", null, 0, 0.5)
	var lies: bool = (ctx.G.get("drops", []) as Array).any(func(d: Dictionary) -> bool: return str(d.get("kind", "")) == drop) or heard.any(func(e: Dictionary) -> bool: return str(e).contains(drop))
	verdict("rounds.drop", lies, "asked for %s, it dropped %s" % [drop, lies])
	await press_text("Gum", null, 0, 0.8)
	verdict("rounds.gum", float(me("gum", 0.0)) > 0.0, "gum seconds %s" % me("gum"))
	var players: int = (ctx.G.get("players", []) as Array).size()
	await press_text("Add a bot", null, 0, 1.0)
	verdict("rounds.bot", (ctx.G.get("players", []) as Array).size() == players + 1, "players %d -> %d" % [players, (ctx.G.get("players", []) as Array).size()])
	await press_text(Data.text("toys.gary_test"), null, 0, 0.5)
	await key(KEY_F2)
	dev("gum", {"n": 0}) # the Elastic Pickle from the button before has my arms
	await gun("cards")
	await wait(0.6)
	for i: int in 2:
		await shoot(0.15)
		await wait(0.9)
	mark()
	await shoot(0.25)
	await wait(1.0)
	var gary: bool = heard.any(func(e: Dictionary) -> bool: return str(e).contains("gary"))
	await shot("gary")
	verdict("rounds.stack_gary", gary, "the next card drawn is Gary: %s" % gary)

func _you() -> void:
	dev("forget")
	await _cheats_page()
	var points: int = int(me("points", 0))
	await press_text("+50,000 points")
	verdict("you.points", int(me("points", 0)) == points + 50000, "points %d -> %s" % [points, me("points")])
	await press_text("Kill me not (god)") # the tour had god on: this turns it off
	await key(KEY_F2)
	var hp: float = float(me("hp", 100))
	await put(1.0, 0.0, "walker")
	var hurt: bool = await arrived(func() -> bool: return float(me("hp", 100)) < hp, 6.0)
	await _cheats_page()
	var label: String = "god is ON" if button("god is ON") else "Kill me not (god)"
	await press_text(label)
	await key(KEY_F2)
	await wait(0.3)
	var now: float = float(me("hp", 100))
	var safe: bool = not await arrived(func() -> bool: return float(me("hp", 100)) < now - 0.5, 3.0)
	verdict("you.god", hurt and safe, "off: a walker hurt me %s. On again: untouched %s" % [hurt, safe])
	dev("killall")
	await home_again()
	await _cheats_page()
	await press_text("free camera (close with F2, fly with WASD, space, C)", null, 0, 0.6)
	var closed: bool = not host.is_open
	var from: Vector3 = ctx.camera.global_position
	var body: Vector3 = ctx.player.pos
	keys.put("jump", true)
	await wait(0.6)
	keys.put("jump", false)
	keys.put("move_forward", true)
	await wait(0.5)
	keys.put("move_forward", false)
	await wait(0.2)
	await shot("free_camera")
	var flew: float = ctx.camera.global_position.distance_to(from)
	verdict("you.free_camera", closed and flew > 4.0 and ctx.player.pos.distance_to(body) < 0.3, "panel closed %s, camera flew %.1f m, my body stayed (%.2f m)" % [closed, flew, ctx.player.pos.distance_to(body)])
	await _cheats_page()
	await press_text("free camera (close with F2, fly with WASD, space, C)", null, 0, 0.6)
	await key(KEY_F2)
	await wait(0.3)
	verdict("you.free_camera_off", ctx.camera.global_position.distance_to(ctx.player.eye_pos()) < 0.6, "camera back in my head: %.2f m off" % ctx.camera.global_position.distance_to(ctx.player.eye_pos()))
	await _cheats_page()
	await press_text("1/4", null, 0, 0.8)
	var slow: float = float((ctx.G.get("dev", {}) as Dictionary).get("slow", 1.0))
	var here: float = Engine.time_scale
	await press_text("normal", null, 0, 0.8)
	verdict("you.slow_motion", is_equal_approx(slow, 0.25) and is_equal_approx(here, 0.25) and is_equal_approx(Engine.time_scale, 1.0), "1/4: sim %s, screen %s; normal again %s" % [slow, here, Engine.time_scale])
	var overlay: CanvasLayer = host.window.page().perf_overlay()
	var on: bool = overlay != null and overlay.visible
	await press_text("performance overlay (F3)")
	var flipped: bool = overlay != null and overlay.visible != on
	await press_text("performance overlay (F3)")
	verdict("you.overlay", flipped and overlay.visible == on, "tick box flips the overlay %s and back %s" % [flipped, overlay != null and overlay.visible == on])
	await key(KEY_F2)
	await key(KEY_F3)
	var by_key: bool = overlay != null and overlay.visible != on
	await key(KEY_F3)
	verdict("you.f3", by_key, "F3 flips it too: %s" % by_key)

func _world() -> void:
	dev("forget")
	await _cheats_page()
	await press_text("Power on")
	verdict("world.power", bool(ctx.G.get("power", false)), "power %s" % ctx.G.get("power"))
	await press_text("Open all doors", null, 0, 1.0)
	var open: int = (ctx.G.get("doors", {}) as Dictionary).values().count(true)
	verdict("world.doors", open == ctx.grid.doors.size() and open > 0, "%d of %d doors open" % [open, ctx.grid.doors.size()])
	var knife: String = "banana" if Data.t("knives").has("banana") else str(Data.t("knives").keys()[2])
	var knife_name: String = str(Data.row("knives", knife).get("name", knife))
	await choose(option_with(knife_name), knife_name)
	await press_text("Knife", null, 0, 0.8)
	verdict("world.knife", str(me("knife", "")) == knife, "asked for %s, I carry %s" % [knife, me("knife")])
	var diff: Difficulty = Difficulty.make(str(ctx.G.get("difficulty", "normal")))
	var knob: Dictionary = {}
	for k: Dictionary in diff.describe():
		if k["path"] == "toughness":
			knob = k
	if knob.is_empty():
		report("world.knob", "could not trigger", "no knob 'toughness'")
	else:
		await new_round(10)
		var plain: float = await _zombie_hp()
		await _cheats_page()
		await choose(option_with(str(knob["label"])), str(knob["label"]))
		await wait(0.4)
		await slide(slider_of("value"), float(knob["value"]) * 2.0)
		var value: float = slider_of("value").value
		await press_text("Set", null, 0, 0.8)
		await key(KEY_F2)
		var tough: float = await _zombie_hp()
		verdict("world.knob", plain > 0 and absf(tough / plain - value) < 0.1 * value, "toughness %.2f: a walker's health %d -> %d" % [value, plain, tough])
	var groups: Array = Data.map(str(ctx.G.get("map", ""))).get("variants", [])
	if groups.is_empty() or ctx.layout == null:
		report("world.layout", "could not trigger", "this map has no variants")
		return
	var group: Dictionary = groups[0]
	var was: String = str(ctx.layout.picks.get(group["id"], ""))
	var other: Dictionary = {}
	for o: Dictionary in group["options"]:
		if str(o["id"]) != was and other.is_empty():
			other = o
	await _cheats_page()
	await choose(option_with(str(group.get("name", group["id"]))), str(group.get("name", group["id"])))
	await wait(0.4)
	await press_text(str(other.get("name", other["id"])), null, 0, 3.0)
	var is_now := func() -> String: return str(ctx.layout.picks.get(group["id"], "")) if ctx.layout != null else ""
	await arrived(func() -> bool: return is_now.call() == str(other["id"]), 10.0)
	await wait(1.5)
	if host.is_open:
		await key(KEY_F2)
	await wait(1.0)
	await shot("layout")
	verdict("world.layout", is_now.call() == str(other["id"]) and ctx.playing(), "%s: %s -> %s, the run is going again %s" % [group["id"], was, is_now.call(), ctx.playing()])

## Full health of a freshly spawned walker, asked from the sim.
func _zombie_hp() -> float:
	var got: Array = [0.0]
	var hear := func(e: Dictionary) -> void:
		var f: Dictionary = e.get("fields", {})
		got[0] = float(f.get("max_hp", f.get("hp", 0.0)))
	ctx.on("devinfo", hear)
	var z: int = await put(5.0, 0.0, "walker")
	dev("inspect", {"kind": "zombie", "id": z})
	await arrived(func() -> bool: return got[0] > 0.0)
	dev("killall")
	await wait(0.4)
	return got[0]

# ---- the buttons on the pages ----
func _actions() -> void:
	dev("forget")
	await home_again()
	if await page("Glow-ups"):
		await row("heavy_handed")
		await press_text("Give it to me")
		verdict("page.glowups.give", (me("glow", []) as Array).has("heavy_handed"), "glow %s" % [me("glow")])
	if await page("Perks"):
		var perk: String = str(host.window.page().selected)
		await press_text("Give it to me", null, 0, 0.8)
		var has: bool = (me("perks", []) as Array).has(perk)
		await press_text("Take it away", null, 0, 0.8)
		verdict("page.perks.give_take", has and not (me("perks", []) as Array).has(perk), "%s given %s, taken away %s" % [perk, has, not (me("perks", []) as Array).has(perk)])
	if await page("Magic"):
		await row("school:fire")
		await press_text("Take both", null, 0, 1.0)
		verdict("page.magic.learn", me("spells") == Data.row("schools", "fire")["spells"], "Take both on fire: %s" % [me("spells")])
		await shot("page_magic_school")
	if await page("Statuses"):
		var surfaces: Array = Data.t("surfaces").keys().filter(func(k: String) -> bool: return Data.t("surfaces")[k] is Dictionary)
		await row("surface:ice")
		mark()
		await press_text("Put one in front of me", null, 0, 0.8)
		var put_it: bool = events("surf").any(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == "ice")
		verdict("page.statuses.surface", put_it, "ice patch laid: %s (of %d surfaces)" % [put_it, surfaces.size()])
		dev("killall")
		var z: int = await put(5.0, 0.0, "brute")
		await page("Statuses")
		await row("status:frozen")
		await press_text("Put it on every zombie", null, 0, 0.8)
		verdict("page.statuses.status", has_status(z, "frozen"), "the zombie is frozen: %s" % has_status(z, "frozen"))
		dev("killall")
		await wait(0.5)
	if await page("Zombies"):
		await row("boss")
		await wait(0.6)
		await shot("page_zombies_boss")
		verdict("page.zombies.boss_model", not words(host.window.get("_detail")).contains("No model yet"), "the boss page shows its model")
		await row("runner")
		await press_text("Spawn 1", null, 0, 1.2)
		var one: int = ctx.zombies.size()
		dev("killall")
		await wait(0.6)
		await press_text("Spawn 20", null, 0, 2.5)
		verdict("page.zombies.spawn", one == 1 and ctx.zombies.size() == 20, "Spawn 1 gave %d, Spawn 20 gave %d" % [one, ctx.zombies.size()])
		var hp: String = words(host.window.get("_detail"))
		await slide(slider_of("round", host.window), 30.0)
		await wait(0.5)
		verdict("page.zombies.round", words(host.window.get("_detail")) != hp, "the round slider changes the numbers: %s" % (words(host.window.get("_detail")) != hp))
		dev("killall")
		await wait(0.5)
	if await page("Loot"):
		await row("power:" + str(Data.t("powerups").keys()[0]))
		mark()
		await press_text("Drop one at my feet", null, 0, 0.8)
		var lies: bool = not (ctx.G.get("drops", []) as Array).is_empty() or heard.any(func(e: Dictionary) -> bool: return str(e.get("k", "")) in ["drop", "powerup", "pickup"])
		verdict("page.loot.drop", lies, "dropped or picked up: %s" % lies)
		await row("card:gary")
		verdict("page.loot.card", button("Stack 5 of these next") != null, "card page has its button: %s" % (button("Stack 5 of these next") != null))
		await press_text("Stack 5 of these next", null, 0, 0.4)
		await row("box:")
		var odds: String = words(host.window.get("_detail"))
		await slide(slider_of("luck", host.window.get("_detail")), 3.0)
		await wait(0.4)
		verdict("page.loot.box_odds", words(host.window.get("_detail")) != odds, "luck changes the box odds: %s" % (words(host.window.get("_detail")) != odds))
	if await page("Weapons"):
		await row("raygun") if Data.t("weapons").has("raygun") else false
		var numbers: String = words(host.window.get("_detail"))
		await press_text("packed", host.window.get("_detail"), 0, 0.6)
		var washed: String = words(host.window.get("_detail"))
		await shot("page_weapons_packed")
		verdict("page.weapons.packed", washed != numbers and washed.contains("Signature"), "ticking packed changes the numbers %s and shows the signature %s" % [washed != numbers, washed.contains("Signature")])
		var b: Button = button(str(Data.row("perks", "dtap").get("name", "")) if Data.t("perks").has("dtap") else str(Data.row("perks", Data.t("perks").keys()[1])["name"]), host.window.get("_detail"))
		await click(b)
		await wait(0.4)
		verdict("page.weapons.perk", words(host.window.get("_detail")) != washed, "ticking a perk changes the numbers: %s" % (words(host.window.get("_detail")) != washed))
	if await page("Sounds"):
		var id_: String = str(host.window.page().selected)
		var ok: bool = await press_text("Play (random file, random pitch)", null, 0, 0.3)
		var player: AudioStreamPlayer = host.window.page().get("_player")
		var played: bool = player != null and player.stream != null
		await press_text("Stop", null, 0, 0.2)
		verdict("page.sounds.play", ok and played and not player.playing, "'%s' played %s and stopped %s" % [id_, played, player != null and not player.playing])
	if await page("Text"):
		var table: Tree = host.window.get("_table")
		var all: int = table.get_root().get_child_count()
		await press_text("only missing", null, 0, 0.6)
		table = host.window.get("_table")
		var missing: int = table.get_root().get_child_count()
		await shot("page_text_missing")
		verdict("page.text.missing", missing < all, "%d rows, %d with 'only missing' ticked" % [all, missing])
		await press_text("only missing", null, 0, 0.4)
	if await page("Data health"):
		await press_text("Run again", null, 0, 1.5)
		var table: Tree = host.window.get("_table")
		var found: int = table.get_root().get_child_count() if table and table.get_root() else 0
		for r: Dictionary in host.window.page().results():
			print("[tour] health ", r["severity"], " ", r["check"], " ", r["where"], ": ", r["what"])
		verdict("page.health.run", words().contains("warnings") or words().contains("all clean"), "ran again: %d findings" % found)
	if await page("Maps"):
		var picture: String = words(host.window.get("_detail"))
		await press_text("Roll another", null, 0, 1.0)
		var seed_: int = host.window.page().seed
		verdict("page.maps.roll", seed_ != 1, "Roll another: seed now %d" % seed_)
		await press_text("Check the layouts", null, 0, 1.0)
		await arrived(func() -> bool: return not host.window.page().validating(), 90.0)
		await wait(1.0)
		await shot("page_maps_checked")
		var report_: bool = words(host.window.get("_detail")).contains("errors")
		verdict("page.maps.validate", report_, "validator report on screen: %s" % report_)
		await press_text("show", host.window.get("_detail"), 0, 1.0)
		verdict("page.maps.items", words(host.window.get("_detail")).contains("x, y, z"), "item list shown: %s" % words(host.window.get("_detail")).contains("x, y, z"))
	if await page("Models"):
		await shot("page_models")
	if await page("Inspect"):
		var z: int = -1
		await key(KEY_F2)
		z = await put(5.0, 0.0, "walker")
		await page("Inspect")
		await press_text("Zombie or player", null, 0, 0.5)
		var pick: Button = null
		for b: Node in host.window.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("%d  walker" % z) and (b as Button).is_visible_in_tree():
				pick = b
		await click(pick)
		await wait(1.0)
		await shot("page_inspect_zombie")
		verdict("page.inspect.zombie", not (host.window.page().copy as Dictionary).is_empty() and words().contains("frozen copy"), "picked it from the list: fields on screen %s" % words().contains("frozen copy"))
		await press_text("My effects and stats", null, 0, 0.6)
		await shot("page_inspect_effects")
		verdict("page.inspect.effects", words().contains("Sources on me"), "effects view")
		await press_text("Messages", null, 0, 1.5)
		await shot("page_inspect_messages")
		verdict("page.inspect.messages", words().contains("ping"), "message log")
		await press_text("Pause", null, 0, 0.4)
		verdict("page.inspect.pause", button("Resume") != null, "Pause turns into Resume: %s" % (button("Resume") != null))
		dev("killall")
	if await page("Difficulty"):
		await shot("page_difficulty")
		await press_text("zombie_hp" if button("zombie_hp") else str(host.window.page()._label("zombie_hp")), null, 0, 0.8)
		await shot("page_difficulty_curve")
		var s: Slider = slider_of("toughness") if slider_of("toughness") else null
		for l: Node in host.window.find_children("*", "Label", true, false):
			if s == null and (l as Label).text.to_lower().begins_with("toughness") and (l as Label).is_visible_in_tree():
				for c: Node in l.get_parent().get_children():
					if c is Slider:
						s = c
		if s == null:
			report("page.difficulty.apply", "WRONG", "no toughness slider")
		else:
			await key(KEY_F2)
			await new_round(10)
			var plain: float = await _zombie_hp()
			await page("Difficulty")
			s = null
			for l: Node in host.window.find_children("*", "Label", true, false):
				if (l as Label).text.to_lower().begins_with("toughness") and (l as Label).is_visible_in_tree():
					for c: Node in l.get_parent().get_children():
						if c is Slider:
							s = c
			await slide(s, s.value * 2.0)
			var v: float = s.value
			await press_text("Apply to running game", null, 0, 0.8)
			await key(KEY_F2)
			var tough: float = await _zombie_hp()
			verdict("page.difficulty.apply", plain > 0 and absf(tough / plain - v) < 0.1 * v, "toughness %.2f applied: walker health %d -> %d" % [v, plain, tough])
			await page("Difficulty")
			await press_text("Reset", null, 0, 0.6)
			verdict("page.difficulty.reset", words().contains("0 unsaved changes"), "after Reset: %s" % words().contains("0 unsaved changes"))

## Run in a copy of the project: the button writes data/difficulty.json.
func _save() -> void:
	var path: String = "res://data/difficulty.json"
	var before: String = FileAccess.get_file_as_string(path)
	await home_again()
	await new_round(10)
	var plain: float = await _zombie_hp()
	await page("Difficulty")
	await press_text(str(host.window.page()._label("zombie_hp")), null, 0, 0.8)
	var s: Slider = null
	for l: Node in host.window.find_children("*", "Label", true, false):
		if (l as Label).text.to_lower().begins_with("toughness") and (l as Label).is_visible_in_tree():
			for c: Node in l.get_parent().get_children():
				if c is Slider:
					s = c
	await slide(s, 2.0)
	var v: float = s.value
	await wait(0.3)
	await shot("save_before")
	await press_text("Save to data/difficulty.json", null, 0, 1.0)
	await shot("save_after")
	var after: String = FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(after)
	var saved: float = float((data as Dictionary).get("normal", {}).get("toughness", 0.0)) if data is Dictionary else 0.0
	verdict("save.file", after != before and is_equal_approx(saved, v), "pressed Save: file changed %s, normal.toughness %s (slider %.2f)" % [after != before, saved, v])
	var changed: int = 0
	var a: PackedStringArray = before.split("\n")
	var b: PackedStringArray = after.split("\n")
	for i: int in maxi(a.size(), b.size()):
		if i >= a.size() or i >= b.size() or a[i] != b[i]:
			changed += 1
	verdict("save.diff", changed == 1 and a.size() == b.size(), "one knob changed %d of %d lines of the file (now %d lines)" % [changed, a.size(), b.size()])
	# a new game must read it
	App.leave()
	if not await arrived(func() -> bool: return App._retired == null, 30.0):
		report("save.acts", "could not trigger", "previous build still reading data")
		return
	Data.reload()
	App.quick_play({"map": "classic", "seed": 8})
	var up: bool = await arrived(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0)
	if not up:
		report("save.acts", "could not trigger", "no new game, state %s" % App.state)
		return
	ctx = App.ctx
	await wait(1.5)
	dev("god")
	await new_round(10)
	var tough: float = await _zombie_hp()
	verdict("save.acts", plain > 0 and absf(tough / plain - v) < 0.1 * v, "a new game: walker health %d -> %d in round 10" % [plain, tough])

# ---- without --dev ----
func _nodev() -> void:
	verdict("nodev.started", not Args.dev(), "started without --dev: %s" % (not Args.dev()))
	verdict("nodev.no_panel", host == null, "no dev panel node: %s" % (host == null))
	var menus := func() -> Array:
		return get_tree().root.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return (n as Button).is_visible_in_tree() and (n as Button).text.to_lower().contains("dev"))
	for code: Key in [KEY_F2, KEY_QUOTELEFT, KEY_F4]:
		await key(code)
	var panel: Node = get_tree().root.get_node_or_null("DevHost")
	verdict("nodev.keys", panel == null, "F2, the key left of 1 and F4 opened nothing: %s" % (panel == null))
	await key(KEY_ESCAPE)
	await wait(0.4)
	await shot("nodev_pause")
	verdict("nodev.pause_menu", menus.call().is_empty(), "no dev button in the pause menu (%d)" % menus.call().size())
	await key(KEY_ESCAPE)
	await arrived(func() -> bool: return int(ctx.G.get("round", 0)) >= 1, 40.0) # without dev the first round just starts
	await wait(1.0)
	var before: String = JSON.stringify([ctx.me.get("points"), ctx.me.get("weapons"), ctx.G.get("round"), ctx.G.get("power")])
	ctx.send({"t": "dev", "cmd": "points", "n": 90000})
	ctx.send({"t": "dev", "cmd": "give", "w": "awp", "tier": 4})
	ctx.send({"t": "dev", "cmd": "power"})
	ctx.send({"t": "dev", "cmd": "round", "n": 30})
	await wait(1.0)
	var after: String = JSON.stringify([ctx.me.get("points"), ctx.me.get("weapons"), ctx.G.get("round"), ctx.G.get("power")])
	print("[tour] nodev before ", before)
	print("[tour] nodev after  ", after)
	verdict("nodev.messages", before == after, "dev messages sent by hand changed nothing: %s" % (before == after))
	App.leave()
	await wait(1.5)
	verdict("nodev.main_menu", menus.call().is_empty() and get_tree().root.get_node_or_null("DevHost") == null, "no dev button in the main menu (%d)" % menus.call().size())
	await shot("nodev_menu")

# ---- over the network ----
## Started without --dev, so no god mode either: the guest tries everything, I write down what changed.
func _host() -> void:
	var things := func() -> String:
		return JSON.stringify([ctx.G.get("round"), ctx.G.get("power"), (ctx.G.get("doors", {}) as Dictionary).values().count(true),
			(ctx.G.get("players", []) as Array).map(func(p: Dictionary) -> Array: return [(p.get("weapons", []) as Array).map(func(w: Dictionary) -> String: return str(w.get("id"))), p.get("perks"), p.get("glow"), p.get("bananas"), p.get("knife")])])
	if not await arrived(func() -> bool: return ctx.players.size() >= 1, 60.0):
		report("net.host", "could not trigger", "no guest came")
		return
	await arrived(func() -> bool: return int(ctx.G.get("round", 0)) >= 1, 30.0) # it starts by itself
	await wait(0.5)
	var before: String = things.call()
	var last: Array = [before]
	await arrived(func() -> bool:
		if (ctx.G.get("players", []) as Array).size() == 2: # while the guest is still in the list
			last[0] = things.call()
		return ctx.players.is_empty(), 45.0)
	print("[tour] host before ", before)
	print("[tour] host last with the guest ", last[0])
	verdict("net.host_unchanged", before == last[0], "what I see of round, power, doors and everybody's things did not change while the guest tried: %s" % (before == last[0]))

func _guest() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	if not await arrived(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 45.0):
		report("net.guest", "could not trigger", "could not join, state %s" % App.state)
		return
	ctx = App.ctx
	add_child(keys)
	await wait(2.0)
	host = get_tree().root.get_node_or_null("DevHost") as CanvasLayer
	if host == null:
		report("net.guest", "could not trigger", "the guest runs with --dev and should have a panel")
		return
	var mine := func() -> String:
		return JSON.stringify([ctx.me.get("points"), ctx.me.get("weapons"), ctx.me.get("perks"), ctx.me.get("glow"), ctx.me.get("bananas"), ctx.me.get("knife"), ctx.G.get("round"), ctx.G.get("power"), (ctx.G.get("doors", {}) as Dictionary).values().count(true)])
	var before: String = mine.call()
	await page("Cheats")
	await shot("guest_cheats")
	for label: String in ["+50,000 points", "Power on", "Open all doors", "All perks", "Give it", "+1 golden banana", "Spawn", "Jump", "Add a bot"]:
		await press_text(label, null, 0, 0.35)
	for m: Dictionary in [{"cmd": "god"}, {"cmd": "give", "w": "awp", "tier": 4}, {"cmd": "glow", "id": "heavy_handed"}, {"cmd": "learn", "school": "fire"}, {"cmd": "killall"}, {"cmd": "quest", "n": 4}]:
		ctx.send(m.merged({"t": "dev"}))
	for t: Dictionary in [{"t": "bot", "on": true}, {"t": "set", "map": "ferry"}, {"t": "restart"}, {"t": "kick", "id": 1}]:
		ctx.send(t)
	await wait(2.0)
	var after: String = mine.call()
	var playing: bool = str(ctx.G.get("phase", "")) == "play" # outside a round dev messages are dropped anyway: that would prove nothing
	print("[tour] guest phase ", ctx.G.get("phase"), " panel pressed, host's players ", (ctx.G.get("players", []) as Array).map(func(p: Dictionary) -> String: return "%s down=%s" % [p.get("name"), p.get("down")]))
	print("[tour] guest before ", before)
	print("[tour] guest after  ", after)
	verdict("net.guest_refused", playing and before == after and (ctx.G.get("players", []) as Array).size() == 2, "a guest with --dev on a host without it: panel buttons and hand-made messages changed nothing %s, still 2 players %s" % [before == after, (ctx.G.get("players", []) as Array).size() == 2])
	await shot("guest_after")
	App.leave()
	await wait(0.5)
