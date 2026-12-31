extends "res://ui/dev/dev_page.gd"
## Power-ups, the card deck with its odds, mystery box odds per round and the drop chances.

const Calc := preload("res://ui/dev/dev_calc.gd")

var round_: int = 10
var luck: float = 0.0
var _out: VBoxContainer

func title() -> String:
	return "Loot"

func list_width() -> float:
	return 340.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "type", "title": "type", "width": 74}]

func rows() -> Array:
	var out: Array = [{"id": "grenades:", "cells": {"name": "Grenades", "type": "ammo"}, "icon": UiIcon.tex("grenade")},
		{"id": "box:", "cells": {"name": "Mystery box odds", "type": "odds"}, "icon": UiIcon.tex("box")},
		{"id": "drops:", "cells": {"name": "Drop chances", "type": "odds"}, "icon": UiIcon.tex("crate")}]
	for id: String in Data.t("powerups"):
		var r: Dictionary = Data.row("powerups", id)
		out.append({"id": "power:" + id, "icon": UiIcon.tex(str(r.get("icon", "powerup_" + id))), "cells": {"name": str(r.get("name", id)), "type": "power-up"}})
	for id: String in Data.t("drinks"):
		out.append({"id": "drink:" + id, "cells": {"name": Data.row("drinks", id).name, "type": "drink"}})
	for id: String in Actions.PALS:
		out.append({"id": "pal:" + id, "cells": {"name": id.capitalize(), "type": "summon"}})
	for id: String in Data.t("cards"):
		var r: Dictionary = Data.row("cards", id)
		out.append({"id": "card:" + id, "icon": UiIcon.tex(str(r.get("icon", "card_" + id))), "cells": {"name": str(r.get("name", id)), "type": "card"}})
	return out

func detail(key: String) -> Control:
	var type: String = key.get_slice(":", 0)
	var id: String = key.get_slice(":", 1)
	match type:
		"grenades":
			var pouch: Dictionary = Data.row("combat", "grenade")
			var info := UiD.col([UiD.heading("Grenades"), UiD.para("%d points for %d on the wall." % [pouch.cost, pouch.max])])
			if in_game():
				info.add_child(UiD.button("Fill pouch", func() -> void: dev("grenades")))
			return info
		"drink":
			var drink: Dictionary = Data.row("drinks", id)
			return UiD.col([UiD.heading(drink.name), UiD.para(UiData.fill(drink)), UiD.effects(drink.get("effects", []))])
		"pal":
			return UiD.col([UiD.heading(id.capitalize()), UiD.para("Spawn beside you for 10 seconds.")])
		"box":
			return _box()
		"drops":
			return _drops()
		"power":
			var r: Dictionary = Data.row("powerups", id)
			var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id))), UiD.para(UiData.fill(r))], 8)
			box.add_child(UiD.raw(r, ["name", "desc", "icon", "effects"]))
			box.add_child(UiD.effects(r.get("effects", [])))
			if in_game():
				box.add_child(UiD.row([UiD.button("Drop one at my feet", func() -> void: dev("drop", {"kind": id}))]))
			return box
		"card":
			return _card(id)
	return null

func _card(id: String) -> Control:
	var r: Dictionary = Data.row("cards", id)
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", "card_" + id)), [UiD.chip(str(r.get("kind", "")), Pal.PAPER_DARK), UiD.chip(str(int(r.count)), Pal.GOLD)])], 8)
	box.add_child(UiD.para(UiData.fill(r, "joke") if r.has("joke") else UiData.fill(r)))
	var rows_: Array = []
	for c: String in Data.t("card_rules").get("order", []):
		rows_.append([("> " if c == id else "   ") + str(Data.row("cards", c).name), str(int(Data.row("cards", c).count))])
	box.add_child(UiD.raw(r, ["name", "desc", "icon"]))
	box.add_child(UiD.table([Data.text("toys.name"), Data.text("toys.count")], rows_))
	if in_game():
		box.add_child(UiD.row([UiD.button(Data.text("toys.stack"), func() -> void: dev("card", {"l": [id, id, id, id, id], "free": true}))]))
		box.add_child(UiD.row([UiD.button(Data.text("toys.test"), func() -> void: dev("card", {"fresh": true, "l": ["monitor", "bunny", id, "bunny", "monitor", "kettle", "fusion"]}))]))
		box.add_child(UiD.row([UiD.button(Data.text("toys.refill"), func() -> void:
			dev("glow", {"id": "heart_cards"})
			dev("card", {}))]))
	return box

func _box() -> Control:
	var cfg: Dictionary = Data.t("economy").get("box", {})
	var box: VBoxContainer = UiD.col([UiD.heading("Mystery box")], 8)
	box.add_child(UiD.kv([["cost", float(cfg.get("cost", 0)), Glossary.tip("cost")], ["fire sale cost", float(cfg.get("sale_cost", 0)), Glossary.tip("cost")],
		["safe uses", float(cfg.get("safe_uses", 0)), "Rolls before it may move"], ["move chance per use", float(cfg.get("move_step", 0)), "Added for every use past the safe ones"],
		["tier cap", str(cfg.get("tier_max", "")), "Best tier a box gives"], ["luck bonus", float(cfg.get("luck_bonus", 0)), "Each point of luck adds this share to the bonus tier chances"]], 3))
	box.add_child(UiD.row([UiD.slider("round", 1, 40, 1, round_, func(v: float) -> void:
		round_ = int(v)
		_box_table(), 260.0), UiD.slider("luck", 0, 3, 1, luck, func(v: float) -> void:
		luck = v
		_box_table(), 90.0, Glossary.tip("luck"))], 16))
	_out = UiD.col([], 8)
	box.add_child(_out)
	_box_table()
	return box

func _box_table() -> void:
	if _out == null:
		return
	Ui.clear(_out)
	var bonus: Array = Calc.box_bonus(round_, luck)
	_out.add_child(UiD.kv([["native tier", Calc.pct(bonus[0]), ""], ["+1 tier", Calc.pct(bonus[1]), ""], ["+2 tiers", Calc.pct(bonus[2]), ""], ["+3 tiers", Calc.pct(bonus[3]), ""]], 4))
	var pool: Dictionary = {}
	for id: String in Data.t("weapons"):
		if float(Guns.def(id).get("box", 0.0)) > 0.0:
			pool[id] = Guns.def(id)["box"]
	pool.erase("cards")
	var share: Dictionary = Calc.shares(pool)
	var chance: float = 1.0 / float(Data.row("card_rules", "deck").odds)
	for id: String in share:
		share[id] *= 1.0 - chance
	share["cards"] = chance
	var ids: Array = share.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return share[a] > share[b] if share[a] != share[b] else a < b)
	var rows_: Array = []
	for id: String in ids:
		var tiers: Dictionary = Calc.box_tiers(id, round_, luck)
		var r: Array = [str(Guns.def(id).get("name", id)), Calc.pct(share[id])]
		for t: String in E.TIERS.slice(0, 5):
			r.append(Calc.pct(float(tiers.get(t, 0.0)) * share[id]))
		rows_.append(r)
	_out.add_child(UiD.note("Chance per roll with empty hands; guns you already carry are left out of the draw, which raises the rest."))
	var head: Array = ["gun", "any tier"]
	head.append_array(E.TIERS.slice(0, 5))
	_out.add_child(UiD.table(head, rows_))

func _drops() -> Control:
	var d: Dictionary = Data.t("economy").get("drops", {})
	var bag: Array = Data.t("powerups").keys().filter(func(k: String) -> bool: return Data.row("powerups", k).get("in_bag", false))
	var box: VBoxContainer = UiD.col([UiD.heading("Drops")], 8)
	box.add_child(UiD.kv([["power-up per kill", Calc.pct(float(d.get("chance", 0))), "economy.drops.chance"], ["per brute kill", Calc.pct(float(d.get("chance_brute", 0))), "economy.drops.chance_brute"],
		["most per round", float(d.get("per_round", 0)), "economy.drops.per_round"], ["lies for s", float(d.get("life", 0)), "economy.drops.life"]], 2))
	box.add_child(UiD.label("The bag (%d): every one once before any repeats" % bag.size(), "Big"))
	box.add_child(UiD.table(["power-up", "seconds"], bag.map(func(k: String) -> Array: return [str(Data.row("powerups", k).get("name", k)), float(Data.row("powerups", k).get("dur", 0))])))
	return box
