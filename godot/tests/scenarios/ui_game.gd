extends Scenario
## The HUD and its panels in a real game: Tab, bench, tutor, cards, pause.

func options() -> Dictionary:
	return {"map": "classic", "seed": 11}

func run(c: Ctx) -> void:
	var h: Hud = c.hud as Hud
	check(h != null, "the HUD is installed")
	if h == null:
		return
	var root := App.ui as UiRoot
	check(root != null, "the UI root is running")
	if root == null:
		return
	await wait(1.0)
	await shot("ui_hud")
	await _signs(c, h)
	await hold("score", true)
	await wait(0.4)
	check(h.tab.visible, "Tab opens")
	await shot("ui_tab")
	await hold("score", false)
	await wait(0.2)
	check(not h.tab.visible, "Tab closes on release")
	dev("points", {"n": 30000})
	dev("power")
	await wait(0.4)
	for kind: String in ["bench", "tutor", "altar", "perk", "machine"]:
		var at: Dictionary = {}
		for id: String in c.grid.items:
			if str(c.grid.items[id].get("kind", "")) == kind:
				at = c.grid.items[id]
				break
		if at.is_empty():
			check(false, "no %s on this map" % kind)
			continue
		var p: Vector3 = at["pos"]
		await tp(at["stand"] if at.has("stand") and at["stand"] is Vector3 else p)
		look_at(p + Vector3.UP * 1.2)
		await wait(0.5)
		await shot("ui_prompt_" + kind)
		if ShopMenu.has_page(kind):
			dev("break", {"n": 60})
			await until(func() -> bool: return Rules.quiet(c.G), 2.0)
			await press("interact", 0.5)
			await wait(0.5)
			check(h.shop.visible, kind + " menu opens in the quiet")
			check(h.is_menu_open(), kind + " menu holds the mouse")
			await shot("ui_shop_" + kind)
			if kind == "bench":
				await _bench(c, h)
			else:
				await _tutor(c, h)
			await press("move_forward", 0.1)
			await wait(0.2)
			check(not h.shop.visible, "walking closes the %s menu" % kind)
	dev("glow", {"id": "thick_skin"})
	await until(func() -> bool: return (c.me.get("glow", []) as Array).has("thick_skin"), 3.0)
	c.emit("glow", {"offer": ["thick_skin", "double_jump", "light_feet"], "rarity": "mild", "secs": 20.0})
	await wait(0.5)
	await press("card1")
	h.glow._cards[0].pressed.emit()
	await wait(0.2)
	check(h.glow._done < 0.0, "a click or key before the cards are all down does not count")
	await wait(1.7)
	check(h.glow.visible and h.glow.open, "cards are dealt")
	check(h.glow._cards[0].info["title"] == "Thick Skin II" and h.glow._cards[1].info["title"] == Data.row("glowups", "double_jump").name, "a glow-up I have already is dealt as II")
	check(not h.is_menu_open(), "cards do not stop walking")
	await shot("ui_cards")
	var spot: Vector2 = h.glow._later.global_position
	await press("cards")
	await wait(0.3)
	check(not h.glow.open and h.glow._row.modulate.a == 0.0 and h.glow._later.is_visible_in_tree(), "the button hides the cards and stays")
	check(h.glow._later.global_position.distance_to(spot) < 2.0, "in its place")
	check(not h.wants_cursor(), "hidden cards give me the mouse back")
	await shot("ui_cards_hidden")
	await press("cards")
	await wait(0.3)
	check(h.glow.open and h.wants_cursor(), "and brings them back")
	Input.action_press("ads")
	await wait(0.1)
	check(h.glow.turning(), "holding the aim button turns me")
	Input.action_release("ads")
	var cur: int = int(c.me.get("cur", 0))
	await press("card1")
	await wait(0.1)
	await shot("ui_card_goes")
	await wait(0.15)
	await shot("ui_card_middle")
	await wait(0.2)
	await shot("ui_card_leaves")
	check(h.glow._done >= 0.0, "key 1 picks a card")
	check(int(c.me.get("cur", 0)) == cur, "and does not switch guns")
	await wait(1.6)
	await press("menu")
	await wait(0.4)
	check(root.stack.size() == 1 and h.is_menu_open(), "Esc opens the pause menu")
	await shot("ui_pause")
	root.push("settings")
	await wait(0.4)
	await shot("ui_pause_settings")
	root.pop()
	await wait(0.2)
	root.pop()
	await wait(0.2)
	check(root.stack.is_empty() and not h.is_menu_open(), "and back into the game")

## Buys a tier and a mod with the keyboard and the button, and looks at the gun afterwards.
func _bench(c: Ctx, h: Hud) -> void:
	var page := h.shop.page as BenchPage
	check(page.table.size() >= 2, "mods lie on the table")
	var tier: int = int(c.me["weapons"][0].get("tier", 0))
	var b: Node = page.find_child("tier", true, false)
	(b as Button).pressed.emit()
	await wait(0.4)
	check(int(c.me["weapons"][0].get("tier", 0)) == tier + 1, "Raise raises the gun")
	var want: String = str(page.table[0]) if not page.table.is_empty() else "?"
	await press("card1")
	await wait(0.5)
	check((c.me["weapons"][0].get("mods", []) as Array).has(want), "key 1 screws the first mod on")
	await shot("ui_shop_bench_after")

## Painted names in the world: no two that are shown may overlap.
func _signs(c: Ctx, h: Hud) -> void:
	await wait(1.0)
	var part := h.part("HudLabels") as HudLabels
	check(part._signs.size() > 5, "%d signs found in the world" % part._signs.size())
	var worst: int = 0
	for turn: int in 8:
		c.player.yaw = turn * PI / 4.0
		await wait(0.4)
		var n: int = 0
		for i: int in part._kept.size():
			for k: int in i:
				n += int(part._kept[i].rect.intersects(part._kept[k].rect))
		worst = maxi(worst, n)
		if turn % 2 == 0:
			await shot("ui_signs_%d" % turn)
	check(worst == 0, "no two shown signs overlap")

func _tutor(c: Ctx, h: Hud) -> void:
	var b: Node = h.shop.page.find_child("up_quick", true, false)
	check(b is Button, "everything for Blip is on it")
	if b is Button:
		(b as Button).pressed.emit()
	await wait(0.6)
	check((c.me["schools"].get("blip", {}).get("ups", []) as Array).has("quick"), "and can be bought")
	await shot("ui_shop_tutor_after")
