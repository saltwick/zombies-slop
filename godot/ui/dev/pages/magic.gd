extends "res://ui/dev/dev_page.gd"
## Schools, their spells (the old ones too), what glow-ups make of them, and the upgrade tree of Blip.

func title() -> String:
	return "Magic"

func list_width() -> float:
	return 480.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "type", "title": "type", "width": 60}, {"key": "school", "title": "school", "width": 70},
		{"key": "cost", "title": "cost", "width": 56, "align": HORIZONTAL_ALIGNMENT_RIGHT}]

func rows() -> Array:
	var out: Array = []
	for s: String in Data.t("schools"):
		var r: Dictionary = Data.row("schools", s)
		out.append(_row("school:" + s, r, "school", s, 0.0))
		for sp: String in Data.t("spells"):
			var d: Dictionary = Data.row("spells", sp)
			if str(d.get("school", "")) == s:
				out.append(_row("spell:" + sp, d, "old" if d.get("off", false) else "spell", s, float(d.get("cost", 0))))
	var blip: Dictionary = Data.t("blip")
	if blip.has("base"):
		out.append(_row("blip:", blip["base"], "blip", "blip", 0.0))
		for u: String in blip.get("tree", {}):
			out.append(_row("up:blip." + u, blip["tree"][u], "upgrade", "blip", float(blip["tree"][u].get("cost", 0))))
	return out

func _row(id: String, r: Dictionary, type: String, school: String, cost: float) -> Dictionary:
	return {"id": id, "icon": UiIcon.tex(str(r.get("icon", school))), "color": Pal.SCHOOL.get(school, Pal.GREY), "color_column": 2,
		"cells": {"name": str(r.get("name", id)), "type": type, "school": school, "cost": cost}}

func detail(key: String) -> Control:
	var type: String = key.get_slice(":", 0)
	var id: String = key.get_slice(":", 1)
	match type:
		"school":
			return _school(id)
		"spell":
			return _spell(id)
		"blip":
			return _blip()
		"up":
			return _upgrade(id.get_slice(".", 0), id.get_slice(".", 1))
	return null

func _school(id: String) -> Control:
	var r: Dictionary = Data.row("schools", id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id)), [UiD.chip(str(r.get("element", "?")), Pal.SCHOOL.get(id, Pal.GREY))])], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	var rows_: Array = []
	for sp: String in r.get("spells", []):
		var s: Dictionary = Data.row("spells", sp)
		rows_.append([str(s.get("name", sp)), float(s.get("cost", 0)), float(s.get("mana", 0)), float(s.get("cd", 0)), str(s.get("target", "")), UiData.fill(s)])
	box.add_child(UiD.label("Spells", "Big"))
	box.add_child(UiD.table(["spell", "cost", "mana", "cd s", "aim", "what it does"], rows_, ["", "points", Glossary.tip("mana"), Glossary.tip("cd")]))
	if in_game():
		box.add_child(UiD.row([UiD.button("Take both", func() -> void: dev("learn", {"school": id}))]))
	return box

## Columns by how many upgrades must come first; capstones last. Arrows are written out, not drawn.
func _tree(ups: Dictionary, school: String) -> Control:
	var depth: Dictionary = {}
	var columns_: Array = []
	for u: String in ups:
		var k: int = _depth(ups, u, depth, 0)
		if ups[u].get("capstone", false):
			k = 99
		while columns_.size() <= mini(k, 3):
			columns_.append([])
		columns_[mini(k, 3)].append(u)
	var row: HBoxContainer = UiD.row([], 8)
	var names: Array = ["Start", "After one", "After two", "Capstone"]
	for i: int in columns_.size():
		var col: VBoxContainer = UiD.col([UiD.label(names[i], "Note")], 5)
		col.custom_minimum_size.x = 215
		for u: String in columns_[i]:
			var r: Dictionary = ups[u]
			var card: VBoxContainer = UiD.col([UiD.row([UiD.icon(str(r.get("icon", school)), 20), UiD.label(str(r.get("name", u)), "Strong", 14)]), UiD.label("%d points%s" % [int(r.get("cost", 0)), _needs(ups, r)], "Note"), UiD.note(UiData.fill(r), 200)], 2)
			if in_game():
				card.add_child(UiD.row([UiD.button("learn", func() -> void: dev("learn", {"school": school, "up": u}))]))
			col.add_child(UiD.card(card))
		row.add_child(col)
	return row

func _depth(ups: Dictionary, u: String, memo: Dictionary, guard: int) -> int:
	if memo.has(u):
		return memo[u]
	var need: Dictionary = (ups.get(u, {}) as Dictionary).get("needs", {})
	var k: int = 0
	for other: String in need.get("ups", []):
		if guard < 8:
			k = maxi(k, _depth(ups, other, memo, guard + 1) + 1)
	if need.has("count"):
		k = maxi(k, int(need["count"]))
	memo[u] = k
	return k

func _needs(ups: Dictionary, r: Dictionary) -> String:
	var need: Dictionary = r.get("needs", {})
	var out: PackedStringArray = []
	for u: String in need.get("ups", []):
		out.append(str(ups.get(u, {}).get("name", u)))
	if need.has("spell"):
		out.append(str(Data.row("spells", str(need["spell"])).get("name", need["spell"])))
	if need.has("count"):
		out.append("any %d others" % int(need["count"]))
	return "" if out.is_empty() else ", needs " + ", ".join(out)

func _spell(id: String) -> Control:
	var r: Dictionary = Data.row("spells", id)
	if r.is_empty():
		return null
	var school: String = str(r.get("school", ""))
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id)), [UiD.chip(school, Pal.SCHOOL.get(school, Pal.GREY))])], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	box.add_child(UiD.raw(r, ["name", "desc", "icon", "flavor"]))
	var with: Dictionary = r.get("with", {})
	var cards: Array = []
	for g: String in Data.t("glowups"):
		var row: Dictionary = Data.row("glowups", g)
		if str(row.get("spell", "")) == id:
			cards.append([str(row["name"]), str(row["rarity"]), UiData.fill(row)])
	if in_game():
		box.add_child(UiD.row([UiD.button("On key 1", func() -> void: dev("spell", {"id": id, "slot": 0})), UiD.button("On key 2", func() -> void: dev("spell", {"id": id, "slot": 1}))]))
		if not with.is_empty():
			box.add_child(UiD.row([UiD.label("with", "Note")] + with.keys().map(func(t: String) -> Control: return UiD.button(t, func() -> void: dev("spell", {"id": id, "slot": 0, "with": [t]})))))
	if not cards.is_empty():
		box.add_child(UiD.label("Glow-ups of it", "Big"))
		box.add_child(UiD.table(["glow-up", "rarity", "effect"], cards))
	return box

func _blip() -> Control:
	var r: Dictionary = Data.t("blip").get("base", {})
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", "Blip")), "blip", str(r.get("icon", "blip")))], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	box.add_child(UiD.raw(r, ["name", "desc", "icon", "flavor"]))
	box.add_child(UiD.label("Upgrade tree, sold by the tutor", "Big"))
	box.add_child(_tree(Data.t("blip").get("tree", {}), "blip"))
	return box

func _upgrade(school: String, up: String) -> Control:
	var ups: Dictionary = Data.t("blip").get("tree", {})
	var r: Dictionary = ups.get(up, {})
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", up)), "up:%s.%s" % [school, up], str(r.get("icon", school)), [UiD.chip(school, Pal.SCHOOL.get(school, Pal.GREY)), UiD.chip("%d points" % int(r.get("cost", 0)), Pal.GOLD)])], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	box.add_child(UiD.label(("Capstone" if r.get("capstone", false) else "Upgrade") + _needs(ups, r), "Note"))
	box.add_child(UiD.effects(r.get("effects", [])))
	if r.has("gives"):
		box.add_child(UiD.note("Gives the spell " + str(r["gives"])))
	if in_game():
		box.add_child(UiD.row([UiD.button("Learn it", func() -> void: dev("learn", {"school": school, "up": up}))]))
	return box
