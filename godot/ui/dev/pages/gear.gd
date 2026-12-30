extends "res://ui/dev/dev_page.gd"
## Knives, gloves and crates with their real odds.

const Calc := preload("res://ui/dev/dev_calc.gd")
const Viewer := preload("res://ui/dev/dev_viewer.gd")

func title() -> String:
	return "Gear"

func list_width() -> float:
	return 560.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "type", "title": "type", "width": 74}, {"key": "rarity", "title": "rarity", "width": 62},
		{"key": "dmg", "title": "dmg", "width": 46, "align": HORIZONTAL_ALIGNMENT_RIGHT}, {"key": "cooldown", "title": "swing s", "width": 62, "align": HORIZONTAL_ALIGNMENT_RIGHT},
		{"key": "dps", "title": "dps", "width": 46, "align": HORIZONTAL_ALIGNMENT_RIGHT, "tip": "damage / cooldown"}]

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("knives"):
		var k: Dictionary = Data.row("knives", id)
		out.append(_row("knife:" + id, k, "knife" if not k.get("off", false) else "knife, off", "knife_" + id, {"dmg": float(k.get("dmg", 0)), "cooldown": float(k.get("cooldown", 0)), "dps": roundf(float(k.get("dmg", 0)) / maxf(0.01, float(k.get("cooldown", 1))))}))
	for id: String in Data.t("gloves"):
		out.append(_row("glove:" + id, Data.row("gloves", id), "glove" if not Data.row("gloves", id).get("off", false) else "glove, off", "glove_" + id, {}))
	for id: String in Data.t("crates"):
		out.append(_row("crate:" + id, Data.row("crates", id), "crate", "crate_" + id, {}))
	return out

func _row(key: String, r: Dictionary, type: String, icon_id: String, extra: Dictionary) -> Dictionary:
	var rarity: String = str(r.get("rarity", ""))
	var out: Dictionary = {"id": key, "icon": UiIcon.tex(str(r.get("icon", icon_id))), "cells": {"name": str(r.get("name", key)), "type": type, "rarity": rarity, "dmg": "", "cooldown": "", "dps": ""}}
	out["cells"].merge(extra, true)
	if Pal.LOOT.has(rarity):
		out["color"] = Pal.LOOT[rarity]
		out["color_column"] = 2
	return out

func detail(key: String) -> Control:
	var type: String = key.get_slice(":", 0)
	var id: String = key.get_slice(":", 1)
	var r: Dictionary = Data.row({"knife": "knives", "glove": "gloves", "crate": "crates"}[type], id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", type + "_" + id)))], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	match type:
		"knife", "glove":
			var path: String = str((Data.t("assets").get("arms", {}) as Dictionary).get(id, ""))
			if path != "" and ResourceLoader.exists(path):
				box.add_child(Viewer.make((load(path) as PackedScene).instantiate(), Vector2(0, 220)))
			else:
				box.add_child(UiD.note("No model in data/assets.json for '%s'." % id))
			if r.get("off", false):
				box.add_child(UiD.note("Not in the luggage for now. docs/CONTENT.md says what it would need."))
			box.add_child(UiD.label("Effects", "Big"))
			box.add_child(UiD.effects(r.get("effects", [])))
			box.add_child(UiD.raw(r, ["name", "desc", "icon", "effects"]))
			var from: Array = []
			for c: String in Data.t("crates"):
				var share: Dictionary = _odds(c)
				var k: String = ("knife:" if type == "knife" else "gloves:") + id
				if share.has(k):
					from.append([str(Data.row("crates", c).get("name", c)), Calc.pct(share[k])])
			if not from.is_empty():
				box.add_child(UiD.label("Where it comes from", "Big"))
				box.add_child(UiD.table(["crate", "chance"], from))
		"crate":
			box.add_child(UiD.raw(r, ["name", "desc", "icon", "guns", "knives", "gloves"]))
			box.add_child(UiD.label("Real odds", "Big"))
			box.add_child(UiD.note("Knives and gloves you carry, or of a lower rarity than yours, are left out of the draw. A gun you carry gets the better tier, or gives ammo and points."))
			var share: Dictionary = _odds(id)
			var keys: Array = share.keys()
			keys.sort_custom(func(a: String, b: String) -> bool: return share[a] > share[b])
			var rows_: Array = []
			for k: String in keys:
				var table: String = {"gun": "weapons", "knife": "knives", "gloves": "gloves"}[k.get_slice(":", 0)]
				var item: Dictionary = Data.row(table, k.get_slice(":", 1))
				var bar := ProgressBar.new()
				bar.custom_minimum_size = Vector2(180, 14)
				bar.show_percentage = false
				bar.max_value = share[keys[0]]
				bar.step = 0.0001
				bar.value = share[k]
				bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
				var fill := StyleBoxFlat.new()
				fill.bg_color = Pal.LOOT.get(str(item.get("rarity", "")), Pal.tier(str(item.get("native", "common"))))
				bar.add_theme_stylebox_override("fill", fill)
				rows_.append([str(item.get("name", k)), str(item.get("rarity", item.get("native", ""))), Calc.pct(share[k]), bar])
			box.add_child(UiD.table(["item", "rarity", "chance", ""], rows_))
	return box

func _odds(crate: String) -> Dictionary:
	var c: Dictionary = Data.row("crates", crate)
	var kinds: Dictionary = Calc.shares(c.get("odds", {}))
	var out: Dictionary = {}
	for kind: String in kinds:
		var share: Dictionary = Calc.shares(c.get({"gun": "guns", "knife": "knives", "gloves": "gloves"}[kind], {}))
		for id: String in share:
			out[kind + ":" + id] = share[id] * kinds[kind]
	return out
