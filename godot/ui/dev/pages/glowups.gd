extends "res://ui/dev/dev_page.gd"
## Glow-ups: filters by rarity, kind and school; odds per offer; requirements, stacking and quest conditions.

const Calc := preload("res://ui/dev/dev_calc.gd")

var rarity: String = "all"
var kind: String = "all"
var school: String = "all"
var luck: float = 0.0

func title() -> String:
	return "Glow-ups"

func list_width() -> float:
	return 620.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "rarity", "title": "rarity", "width": 72}, {"key": "kind", "title": "kind", "width": 62},
		{"key": "school", "title": "school", "width": 70}, {"key": "stack", "title": "stack", "width": 46, "align": HORIZONTAL_ALIGNMENT_RIGHT},
		{"key": "weight", "title": "wt", "width": 34, "align": HORIZONTAL_ALIGNMENT_RIGHT}]

static func school_of(r: Dictionary) -> String:
	var need: Dictionary = r.get("requires", {})
	if need.has("school"):
		return str(need["school"])
	if r.has("spell"):
		return str(Data.row("spells", str(r["spell"])).get("school", ""))
	return ""

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("glowups"):
		var r: Dictionary = Data.row("glowups", id)
		var s: String = school_of(r)
		if win.query == "" and ((rarity != "all" and r.get("rarity") != rarity) or (kind != "all" and r.get("kind") != kind) or (school != "all" and (s if s != "" else "none") != school)):
			continue
		out.append({"id": id, "icon": UiIcon.tex(str(r.get("icon", "glow"))), "color": Pal.RARITY.get(r.get("rarity"), Pal.GREY), "color_column": 1,
			"cells": {"name": str(r.get("name", id)), "rarity": str(r.get("rarity", "")), "kind": str(r.get("kind", "")), "school": s, "stack": float(r.get("stack", 1)), "weight": float(r.get("weight", 1))}})
	return out

func _values(key: String) -> Array:
	var out: Array = ["all"]
	for id: String in Data.t("glowups"):
		var v: String = school_of(Data.row("glowups", id)) if key == "school" else str(Data.row("glowups", id).get(key, ""))
		if v == "":
			v = "none"
		if not out.has(v):
			out.append(v)
	return out

func toolbar() -> Control:
	var box: VBoxContainer = UiD.col([], 4)
	box.add_child(UiD.choice(_values("rarity"), rarity, func(v: String) -> void:
		rarity = v
		win.rebuild.call_deferred()))
	box.add_child(UiD.choice(_values("kind"), kind, func(v: String) -> void:
		kind = v
		win.rebuild.call_deferred()))
	box.add_child(UiD.choice(_values("school"), school, func(v: String) -> void:
		school = v
		win.rebuild.call_deferred()))
	box.add_child(UiD.card(UiD.slider("luck (best player)", 0, 3, 1, luck, func(v: float) -> void:
		luck = v
		win.rebuild.call_deferred(), 90.0, Glossary.tip("luck"), true)))
	box.add_child(odds_table())
	return box

## Rarity chance of offer number n (1 based), one roll for the whole team. The game's own rule, core/progress.gd.
func offer_odds(n: int, luck_: float) -> Dictionary:
	return Calc.shares(Progress.odds(n - 1, luck_))

func odds_table() -> Control:
	var rows_: Array = []
	for n: int in [1, 2, 3, 4, 5, 6, 8]:
		var o: Dictionary = offer_odds(n, luck)
		rows_.append(["offer %d (after round %d)" % [n, n * int(Progress.cfg("glow")["every"])], Calc.pct(o["mild"]), Calc.pct(o["spicy"]), Calc.pct(o["unhinged"])])
	return UiD.card(UiD.table(["rarity odds", "mild", "spicy", "unhinged"], rows_, ["data/progress.json, core/progress.gd"]), "SunkPanel")

func detail(id: String) -> Control:
	var r: Dictionary = Data.row("glowups", id)
	if r.is_empty():
		return null
	var s: String = school_of(r)
	var chips: Array = [UiD.chip(str(r.get("rarity", "?")), Pal.RARITY.get(r.get("rarity"), Pal.GREY)), UiD.chip(str(r.get("kind", "?")), Pal.PAPER_DARK)]
	if s != "":
		chips.append(UiD.chip(s, Pal.SCHOOL.get(s, Pal.GREY)))
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", "glow")), chips)], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	var need: Dictionary = r.get("requires", {})
	var stack: int = int(r.get("stack", 1))
	box.add_child(UiD.kv([["requires", "the spell " + UiData.name_of("spells", str(r["spell"])) if r.has("spell") else "nothing, anybody can get it" if need.is_empty() else JSON.stringify(need), "All must hold to be offered. Cards that need your school weigh %s times as much, those of a spell you carry %s times. A glow-up of a spell sleeps while the spell is away." % [Progress.cfg("glow")["school_weight"], Progress.cfg("glow")["spell_weight"]]],
		["stacking", "once" if stack <= 1 else "up to %d times" % stack, "How often one player can take it"], ["weight", Progress.weight(id), "Share of the draw within its rarity, school bonus included"]], 1, 520.0))
	if r.has("quest"):
		var q: Dictionary = r["quest"]
		box.add_child(UiD.label("Quest condition", "Big"))
		box.add_child(UiD.kv([["counts", "%s events" % q.get("event"), "Event name, docs/CONTENT.md section 5"], ["only if", JSON.stringify(q.get("filter", {})), "Conditions, section 6"],
			["needed", float(q.get("need", 1)), "How many"], ["who counts", "the whole team" if q.get("team", false) else "the player", ""], ["reward", str(q.get("reward", "")), ""]], 1, 520.0))
	if r.has("grant"):
		box.add_child(UiD.label("Given at once", "Big"))
		box.add_child(UiD.raw(r["grant"]))
	box.add_child(UiD.label("Effects", "Big"))
	box.add_child(UiD.effects(r.get("effects", [])))
	var pool: Dictionary = {}
	for other: String in Data.t("glowups"):
		var o: Dictionary = Data.row("glowups", other)
		if o.get("rarity") == r.get("rarity") and ((o.get("requires", {}) as Dictionary).is_empty() or other == id):
			pool[other] = Progress.weight(other)
	var share: float = Calc.shares(pool).get(id, 0.0)
	var first: float = offer_odds(1, luck).get(r.get("rarity"), 0.0)
	var at_least: float = 1.0 - pow(1.0 - share, int(Progress.cfg("glow")["cards"]))
	if r.has("offer_scale"):
		at_least = Progress.weight(id) / float(r.offer_scale)
	box.add_child(UiD.note("Rough chance to see it in the first offer%s: %s (rarity %s x about %s among the %d cards of that rarity it competes with)." % [
		" when you qualify" if not need.is_empty() else "", Calc.pct(first * at_least), Calc.pct(first), Calc.pct(at_least), pool.size()]))
	if in_game():
		box.add_child(UiD.row([UiD.button("Give it to me", func() -> void: dev("glow", {"id": id}))]))
	return box
