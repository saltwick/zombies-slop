class_name UiData
extends RefCounted
## Names, descriptions and pictures of game things for the interface. Every lookup survives a missing table or row.

const TABLE := {"perk": "perks", "glow": "glowups", "glove": "gloves", "knife": "knives", "mod": "mods", "sig": "signatures", "tier": "tiers", "power": "powerups", "house": "house_rules", "weapon": "weapons", "school": "schools", "drink": "drinks"}
const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
static var _num: RegEx

static func row(kind: String, id: String) -> Dictionary:
	return Data.row(TABLE.get(kind, kind), id)

static func name_of(kind: String, id: String) -> String:
	return str(row(kind, id).get("name", id.capitalize()))

static func icon_of(kind: String, id: String) -> String:
	if UiIcon.has(id) and kind in ["perk", "power", "tier", "school"]:
		return id
	return str(row(kind, id).get("icon", id))

static func desc_of(kind: String, id: String) -> String:
	return fill(row(kind, id))

## Descriptions quote their own numbers: "{0.r} m" is effects[0].r, "{0.pow%}%" the same times 100, "{0.mul~}%" how far from 1 it is, "{max}" a field of the row,
## "{spell.with.slide.slide_after}" a field of the spell a glow-up belongs to.
static func fill(r: Dictionary, key: String = "desc") -> String:
	var s: String = str(r.get(key, ""))
	if not s.contains("{"):
		return s
	if _num == null:
		_num = RegEx.create_from_string("\\{(?:(\\d+)\\.)?([\\w.]+)([%~]?)\\}")
	for m: RegExMatch in _num.search_all(s):
		var from: Variant = r
		if m.get_string(1) != "":
			var list: Array = r.get("effects", [])
			from = list[int(m.get_string(1))] if int(m.get_string(1)) < list.size() else {}
		for part: String in m.get_string(2).split("."):
			if part == "spell" and from == r and r.has("spell"):
				from = Data.row("spells", str(r["spell"]))
				continue
			from = (from as Dictionary).get(part) if from is Dictionary else null
		if from == null:
			continue
		var v: String = str(from)
		if from is float or from is int:
			var f: float = float(from)
			match m.get_string(3):
				"%": f *= 100.0
				"~": f = absf(f - 1.0) * 100.0
			v = str(roundi(f)) if is_equal_approx(f, roundf(f)) else str(snappedf(f, 0.01))
		s = s.replace(m.get_string(), v)
	return s

## Taken more than once: "Longer Chain II". nth = which one of it this is.
static func glow_name(id: String, nth: int) -> String:
	var r: Dictionary = row("glow", Effects.base_id(id))
	return str(r.get("name", id.capitalize())) + (" " + ROMAN[mini(nth, ROMAN.size()) - 1] if nth > 1 else "")

static func gun_name(w: Dictionary) -> String:
	return Guns.display_name(w) if w.has("id") else "?"

static func tier_of(w: Dictionary) -> String:
	var t: Variant = w.get("tier", Data.row("weapons", str(w.get("id", ""))).get("native", "common"))
	return TierBadge.id_of(t)

## [{id, name, desc}] in menu order. Files in data/maps, drawn picture or painted stand-in.
static func maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: String in DirAccess.get_files_at("res://data/maps"):
		if f.ends_with(".json"):
			var id: String = f.get_basename()
			if _maps.get(id) == null:
				var m: Dictionary = Data.map(id)
				_maps[id] = {"id": id, "name": str(m.get("name", id)), "desc": str(m.get("desc", Ui.tr_or("map_%s_desc" % id, ""))), "hidden": bool(m.get("hidden", false)), "order": float(m.get("order", 5 if id != "resort" else 0))}
			if not _maps[id]["hidden"]:
				out.append(_maps[id])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])
	return out
static var _maps: Dictionary = {}

static func map_name(id: String) -> String:
	for m: Dictionary in maps():
		if m["id"] == id:
			return m["name"]
	return id.capitalize()

static func difficulties() -> Array[String]:
	var out: Array[String] = []
	for id: String in ["casual", "normal", "overtime"]:
		if Data.t("difficulty").has(id):
			out.append(id)
	for id: String in Data.t("difficulty"):
		if not id.begins_with("_") and not out.has(id):
			out.append(id)
	return out
