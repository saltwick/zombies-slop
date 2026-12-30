extends "res://ui/dev/dev_page.gd"
## Weapon mods and the signature of every gun.

func title() -> String:
	return "Mods"

func list_width() -> float:
	return 480.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "type", "title": "type", "width": 84}, {"key": "fits", "title": "fits", "width": 160},
		{"key": "weight", "title": "wt", "width": 40, "align": HORIZONTAL_ALIGNMENT_RIGHT}]

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("mods"):
		var r: Dictionary = Data.row("mods", id)
		out.append({"id": "mod:" + id, "icon": UiIcon.tex(str(r.get("icon", id))), "cells": {"name": str(r.get("name", id)), "type": "mod" if r.get("pool", true) else "wash only", "fits": ", ".join(r.get("kinds", [])), "weight": float(r.get("weight", 1))}})
	for id: String in Data.t("signatures"):
		var r: Dictionary = Data.row("signatures", id)
		out.append({"id": "sig:" + id, "icon": UiIcon.tex(UiIcon.GUNS.get(id, "gun_rifle")), "cells": {"name": str(r.get("name", id)), "type": "signature", "fits": str(Guns.def(id).get("name", id)), "weight": ""}})
	return out

func detail(key: String) -> Control:
	var sig: bool = key.begins_with("sig:")
	var id: String = key.get_slice(":", 1)
	var r: Dictionary = Data.row("signatures" if sig else "mods", id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id)), [UiD.chip("signature" if sig else "mod", Pal.MAGIC if sig else Pal.PAPER_DARK)])], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	if sig:
		var d: Dictionary = Guns.def(id)
		box.add_child(UiD.note("Belongs to %s. Wakes when the gun has been through the machine and is epic or better." % d.get("name", id)))
		box.add_child(UiD.row([UiD.button("Show the gun", func() -> void:
			win.show_page("Weapons")
			win.select(id))]))
	else:
		var guns: PackedStringArray = []
		for w: String in Data.t("weapons"):
			if (r.get("kinds", []) as Array).has(str(Guns.def(w).get("kind", ""))) and int(Guns.def(w).get("mag", 1)) >= int(r.get("min_mag", 0)):
				guns.append(str(Guns.def(w).get("name", w)))
		box.add_child(UiD.kv([["fits", ", ".join(guns), "Guns whose kind the mod accepts"]], 1, 640.0))
	box.add_child(UiD.label("Effects", "Big"))
	box.add_child(UiD.effects(r.get("effects", [])))
	box.add_child(UiD.raw(r, ["name", "desc", "icon", "flavor", "effects", "kinds"]))
	return box
