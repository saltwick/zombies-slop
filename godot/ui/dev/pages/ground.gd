extends "res://ui/dev/dev_page.gd"
## Statuses, ground patches and reactions, with the element x surface matrix.

func title() -> String:
	return "Statuses"

func list_width() -> float:
	return 280.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "type", "title": "type", "width": 74}]

func rows() -> Array:
	var out: Array = [{"id": "matrix:", "cells": {"name": "Reaction matrix", "type": "element x surface"}, "icon": UiIcon.tex("dice")}]
	for t: Array in [["status", "statuses"], ["surface", "surfaces"], ["reaction", "reactions"]]:
		for id: String in Data.t(t[1]):
			var r: Variant = Data.t(t[1])[id]
			if r is Dictionary:
				out.append({"id": "%s:%s" % [t[0], id], "icon": UiIcon.tex(str(r.get("icon", id))), "cells": {"name": str(r.get("name", id)), "type": t[0]}})
	return out

func detail(key: String) -> Control:
	var type: String = key.get_slice(":", 0)
	var id: String = key.get_slice(":", 1)
	if type == "matrix":
		return _matrix()
	var table: String = {"status": "statuses", "surface": "surfaces", "reaction": "reactions"}[type]
	var r: Dictionary = Data.row(table, id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id)), [UiD.chip(type, Pal.PAPER_DARK)])], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	box.add_child(UiD.raw(r, ["name", "desc", "icon", "flavor"]))
	if type != "reaction":
		var hit: Array = []
		for rid: String in Data.t("reactions"):
			var x: Variant = Data.t("reactions")[rid]
			if x is Dictionary and (str(x.get("b", "")) == id or str(x.get("a", "")) == id or str(x.get("a", "")) == str(r.get("element", "-"))):
				hit.append([str(x.get("name", rid)), "%s on %s" % [x.get("a"), x.get("b")], UiData.fill(x)])
		if not hit.is_empty():
			box.add_child(UiD.label("Reactions it takes part in", "Big"))
			box.add_child(UiD.table(["reaction", "when", "what happens"], hit))
	if type == "surface" and in_game():
		box.add_child(UiD.row([UiD.button("Put one in front of me", func() -> void: dev("surf", {"kind": id, "r": 2.5}))]))
	if type == "status" and in_game():
		box.add_child(UiD.row([UiD.button("Put it on every zombie", func() -> void: dev("status", {"id": id, "secs": 6, "power": 1}))]))
	return box

func _matrix() -> Control:
	var surfaces: Array = []
	for s: String in Data.t("surfaces"):
		if Data.t("surfaces")[s] is Dictionary:
			surfaces.append(s)
	var elements: Array = []
	var cells: Dictionary = {}
	var other: Array = []
	for id: String in Data.t("reactions"):
		var r: Variant = Data.t("reactions")[id]
		if not r is Dictionary:
			continue
		if str(r.get("when", "")) == "surface":
			cells.get_or_add("%s|%s" % [r.get("a"), r.get("b")], []).append(r)
			if not elements.has(r.get("a")):
				elements.append(r.get("a"))
			if not surfaces.has(r.get("b")):
				surfaces.append(r.get("b"))
		else:
			other.append([str(r.get("name", id)), str(r.get("when", "")), str(r.get("a", "")), str(r.get("b", "")), UiData.fill(r)])
	for s: String in Data.t("surfaces"):
		var el: String = str(Data.row("surfaces", s).get("element", ""))
		if el != "" and not elements.has(el):
			elements.append(el)
	var g: GridContainer = Ui.grid(surfaces.size() + 1, 2)
	g.add_child(UiD.label("comes down, on:", "Note", 12))
	for s: String in surfaces:
		var head: VBoxContainer = UiD.col([UiD.icon(str(Data.row("surfaces", s).get("icon", s)), 22), UiD.label(str(Data.row("surfaces", s).get("name", s)), "Strong", 12)], 1)
		head.custom_minimum_size.x = 76
		g.add_child(head)
	for el: String in elements:
		g.add_child(UiD.label(el, "Strong", 14))
		for s: String in surfaces:
			var list: Array = cells.get("%s|%s" % [el, s], [])
			var names: PackedStringArray = []
			var tip: PackedStringArray = []
			for r: Dictionary in list:
				names.append(str(r.get("name", "?")))
				tip.append(UiData.fill(r))
			var l: Label = UiD.label("\n".join(names) if not names.is_empty() else "·", "", 12, Color.TRANSPARENT, "\n".join(tip))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(60, 34)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var cell: PanelContainer = UiD.card(l, "SlipPanel" if names.is_empty() else "SunkPanel")
			g.add_child(cell)
	var box: VBoxContainer = UiD.col([UiD.heading("Element x surface"), UiD.note("A spell or bullet of the element on the left meets the patch on top. Hover a cell for what happens."), g], 8)
	box.add_child(UiD.label("Reactions that are not on the ground", "Big"))
	box.add_child(UiD.table(["reaction", "when", "a", "b", "what happens"], other))
	return box
