class_name HudPages
extends RefCounted
## Gallery pages of the in-game interface: the real Hud over a picture of the game, with an invented Ctx.

const PICS := "res://docs/baseline/"

static func all() -> Dictionary:
	return {
		"hud": _page.bind("05-court", func(_h: Hud) -> void: pass),
		"hud_fight": _page.bind("14-fight", _fight),
		"hud_boss1": _page.bind("20-boss", _boss.bind(1)),
		"hud_boss3": _page.bind("20-boss-3", _boss.bind(3)),
		"hud_down": _page.bind("06-court2", func(h: Hud) -> void: h.ctx.me.merge({"down": true, "bleed": 21.0, "hp": 0, "rev": 0.45}, true)),
		"hud_dead": _page.bind("09-works", func(h: Hud) -> void: h.ctx.me.merge({"dead": true, "hp": 0}, true)),
		"wheel": _page.bind("08-balcony", func(h: Hud) -> void:
			var w: HudWheel = h.part("HudWheel")
			w.show_wheel()
			w._v = Vector2(80, -30)
			w._aim()),
		"ticket": _page.bind("10-asylum", func(h: Hud) -> void:
			for i: Dictionary in Data.map("classic").get("items", []):
				if str(i.get("kind", "")) == "perk" and not (h.ctx.me["perks"] as Array).has(str(i.get("perk", ""))):
					h.set_prompt({"key": "prompt_perk", "vars": {"name": UiData.name_of("perk", str(i["perk"])), "desc": "x"}, "cost": 2500, "ok": true, "id": str(i["id"]), "type": "item"})
			h.toast("A toast that comes at the same time", Pal.CYAN)),
		"ticket_wash": _page.bind("10-asylum", func(h: Hud) -> void:
			for i: Dictionary in Data.map("classic").get("items", []):
				if str(i.get("kind", "")) in ["machine", "pap"]:
					h.ctx.me["cur"] = 0
					h.set_prompt({"key": "prompt_machine", "vars": {"name": "Tetanus"}, "cost": 5000, "ok": true, "id": str(i["id"]), "type": "item"})),
		"tab": _page.bind("05-court", func(h: Hud) -> void: h.tab.show_tab(true)),
		"tab_full": _page.bind("05-court", _tab_full),
		"glow": _page.bind("07-library", _glow.bind("spicy")),
		"glow_unhinged": _page.bind("07-library", _glow.bind("unhinged")),
		"glow_later": _page.bind("07-library", func(h: Hud) -> void:
			_glow(h, "mild")
			h.glow.open = false),
		"bench": _page.bind("09-works", _bench.bind(2, 2)),
		"bench_luck": _page.bind("09-works", _bench.bind(0, 4)),
		"tutor": _page.bind("12-crypt", func(h: Hud) -> void: h.open_shop("tutor", {"id": "t1"})),
		"planner": _page.bind("12-crypt", func(h: Hud) -> void: h.open_shop("plan")),
		"reel": _page.bind("10-asylum", _reel.bind(1.6, ["gun", "famas", 3])),
		"reel_boss": _page.bind("20-boss-3", func(h: Hud) -> void:
			_boss(h, 3)
			_reel(h, 1.6, ["gun", "famas", 3])),
		"reel_gun": _page.bind("10-asylum", _reel.bind(6.4, ["gun", "famas", 3])),
		"reel_knife": _page.bind("10-asylum", _reel.bind(6.4, ["knife", "falchion", 0])),
		"reel_gloves": _page.bind("10-asylum", _reel.bind(6.4, ["gloves", "bloodhound", 0])),
	}

static func _page(root: Control, pic: String, fn: Callable) -> float:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(PICS + pic + ".png"))
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if img: # the middle of an old screenshot: no old HUD in the corners
		var s: Vector2i = img.get_size()
		var cut := Rect2i(Vector2i(int(s.x * 0.1), int(s.y * 0.26)), Vector2i(Vector2(s) * 0.52))
		r.texture = ImageTexture.create_from_image(img.get_region(cut))
	Ui.full(r)
	root.add_child(r)
	var ctx: Ctx = MockCtx.make(root)
	var h := Hud.new()
	root.add_child(h)
	h.setup(ctx)
	ctx.emit("g", ctx.G)
	h.chat.line("Plank Enjoyer", Pal.player(1), "who bought the goose")
	h.chat.line("Granny Two-Guns", Pal.player(4), "the goose bought ME")
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	fn.call(h)
	return 1.0

static func _fight(h: Hud) -> void:
	var c: Ctx = h.ctx
	c.me["hp"] = 58
	c.emit("revived", {"pid": 3, "by": 4})
	c.emit("buy", {"pid": 2, "what": "jug"})
	c.emit("gunbreak", {"pid": 4, "w": "smg", "shots": 412})
	c.emit("dmg", {"pid": 1, "n": 40, "from": Vector3(14, 0, 12), "x": 14.0, "z": 12.0})
	h.set_prompt({"key": "prompt_door", "text": "Open the Waiting Room", "cost": 1250, "ok": true, "id": "d1"})
	h.toast("Gary the Damp is down. Go pick them up.", Pal.RED)
	h.announce("ROUND 15", "It gets worse. That is the design.", Pal.TEAL, 6.0)
	h.caption("Unwell!", Pal.PINK)
	for i: int in 3:
		c.emit("zdie", {"by": 1, "head": true, "ty": 0})
	c.me["points"] = int(c.me["points"]) + 390

static func _boss(h: Hud, stage: int) -> void:
	h.ctx.G["round"] = 21
	h.ctx.G["quest"] = {"step": 5}
	h.ctx.G["boss"] = {"hp": 61000, "max": 90000, "name": "THE ROTFATHER", "stage": stage, "stages": 3, "inv": stage == 2, "hearts": 0, "rage": stage == 3}
	h.toast("Yellow ring: jump over it", Pal.GOLD)

static func _glow(h: Hud, rarity: String) -> void:
	var pick: Array = []
	for id: String in Data.t("glowups"):
		if not id.begins_with("_") and str(Data.row("glowups", id).get("rarity", "")) == rarity and pick.size() < 9:
			pick.append(id)
	h.ctx.emit("glow", {"offer": [pick[1], pick[4], pick[7]], "rarity": rarity, "secs": 25.0, "rerolls": 1, "again": true})
	h.ctx.G["players"][1]["glow"] = ["light_feet"]
	h.ctx.G["players"][3]["glow"] = [pick[2]]

static func _reel(h: Hud, at: float, item: Array) -> void:
	var bag: Array = [["gun", "ak", 1], ["gun", "p90", 2], ["gun", "awp", 2], ["knife", "m9", 0], ["gun", "minigun", 3], ["gun", "inlaws", 1], ["gloves", "midas", 0], ["gun", "raygun", 4]]
	var strip: Array = []
	for i: int in 48:
		strip.append(bag[(i * 5 + i / 3) % 8])
	strip[42] = item
	h.ctx.emit("case", {"pid": 1, "crate": "stash", "at": "", "strip": strip, "win": 42, "stop": 0.2, "secs": 5.4})
	if at > 5.4:
		h.ctx.emit("unbox", {"pid": 1, "crate": "stash", "item": item, "refund": 0, "how": "new", "rare": item[0] != "gun"})
	h.reel._t = at - 1.0 if at < 5.4 else at

static func _tab_full(h: Hud) -> void:
	h.ctx.me["glow"] = ["thick_skin", "thick_skin", "double_jump", "heavy_handed", "light_feet", "steady_hands", "loud_noises", "coupon_book", "bum_rush", "brain_juice"]
	h.ctx.me["quests"] = [{"id": "double_jump", "n": 3, "need": 5}, {"id": "bum_rush", "n": 10, "need": 10}]
	h.ctx.me["perks"] = ["jug", "speed", "stam", "luck", "magnet"]
	h.ctx.me["spells"] = ["fireball", "ward", "frost_shot"]
	for w: Dictionary in h.ctx.me["weapons"]:
		w["mods"] = ["ricochet", "fifth_bang"]
	for i: int in 4:
		h.ctx.G["players"].append(MockCtx.player(5 + i, ["Bozo", "Soup", "Damp Kevin", "Mild Peril"][i], [3, 5, 6, 7][i], {"points": 2000 + i * 910}))
	h.tab.show_tab(true)

static func _bench(h: Hud, gun: int, n: int) -> void:
	h.ctx.me["cur"] = gun
	h.open_shop("bench", {"id": "bench1"})
	var fits: Array = Progress.mod_pool(h.ctx.me["weapons"][gun]).keys()
	h.ctx.emit("bench", {"pid": h.ctx.my_id, "id": "bench1", "gun": h.ctx.me["weapons"][gun]["id"], "mods": fits.slice(0, n)})
