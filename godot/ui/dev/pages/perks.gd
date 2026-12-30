extends "res://ui/dev/dev_page.gd"

func title() -> String:
	return "Perks"

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "id", "title": "id", "width": 70}, {"key": "cost", "title": "cost", "width": 60, "align": HORIZONTAL_ALIGNMENT_RIGHT}]

func rows() -> Array:
	return named_rows(Data.t("perks"), "", func(_id: String, r: Dictionary) -> Dictionary: return {"cost": float(r.get("cost", 0))})

func detail(id: String) -> Control:
	var r: Dictionary = Data.row("perks", id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", id)), [UiD.chip("%d points" % int(r.get("cost", 0)), Pal.GOLD)])], 8)
	box.add_child(UiD.kv([["base", UiData.fill(r, "base"), "The familiar boost"], ["twist", UiData.fill(r, "twist"), "The part that asks you to do something"], ["text", UiData.fill(r, "desc"), "What the shop says"]], 1, 620.0))
	box.add_child(UiD.label("Effects", "Big"))
	box.add_child(UiD.effects(r.get("effects", [])))
	box.add_child(UiD.raw(r, ["name", "desc", "icon", "base", "twist", "effects", "cost"]))
	var spots: Array = []
	for m: String in MapLoader.ids():
		for it: Dictionary in Data.map(m).get("items", []):
			if str(it.get("kind", "")) == "perk" and str(it.get("perk", "")) == id:
				spots.append([m, str(it.get("id", ""))])
	box.add_child(UiD.label("Vending spots in the maps (before the layout roll)", "Big"))
	box.add_child(UiD.table(["map", "item"], spots) if not spots.is_empty() else UiD.note("none"))
	if in_game():
		var has: bool = (ctx.me.get("perks", []) as Array).has(id)
		box.add_child(UiD.row([UiD.button("Take it away" if has else "Give it to me", func() -> void:
			dev("unperk" if has else "perk", {"id": id})
			win.get_tree().create_timer(0.25).timeout.connect(win.refresh_detail))]))
	return box
