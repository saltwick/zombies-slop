class_name SpotText
extends RefCounted
## What a spot at an altar, the tutor or a bench says (core/spots.gd): the big line is what it does, names of upgrades are small.

static func row(s: Dictionary) -> Dictionary:
	match str(s["what"]):
		"spell": return Data.row("spells", s["id"])
		"up": return AbilityRules.tree(s["school"]).get(s["id"], {})
		"mod": return Data.row("mods", s["id"])
		"tier": return Guns.tier_row(int(s.get("to", s["tier"])))
		"done": return Data.row("spells", s["spell"]) if s["spell"] != "" else Data.row("blip", "base")
	return {}

static func icon(s: Dictionary) -> String:
	match str(s["what"]):
		"ammo": return "maxammo"
		"done": return str(row(s).get("icon", "blip")) if s["spell"] != "" else "blip"
		"mod": return str(row(s).get("icon", "glow_weapon")) if not row(s).is_empty() else "glow_weapon"
	return str(row(s).get("icon", s["id"]))

static func tone(s: Dictionary) -> Color:
	match str(s["what"]):
		"ammo": return Pal.TEAL
		"tier": return Color(str(row(s).get("color", "#b4bace")))
		"mod": return Pal.PINK
	return Pal.SCHOOL.get(s["school"], Pal.TEAL)

## The word over it in the world: which spell this track is about, or what the bench does there.
static func title(s: Dictionary) -> String:
	match str(s["what"]):
		"ammo", "mod": return Data.text("spot_at_" + str(s["what"]))
		"tier": return str(row(s).get("name", ""))
	return UiData.name_of("spells", s["spell"]) if s["spell"] != "" else str(Data.row("blip", "base").get("name", "Blip"))

## The big line under the crosshair.
static func line(s: Dictionary) -> String:
	var r: Dictionary = row(s)
	match str(s["what"]):
		"spell": return Data.text("spot_again" if s.get("paid", false) else "spot_spell", {"name": r.get("name", "")})
		"up", "mod": return UiData.fill(r, "short") if r.has("short") else Data.text("spot_at_mod")
		"ammo": return Data.text("spot_ammo", {"name": str(s["gun_name"])})
		"tier": return Data.text("spot_tier", {"name": r.get("name", ""), "gun": str(s["gun_name"])})
	return title(s)

## The small one: what a spell does, or where an upgrade belongs.
static func small(s: Dictionary) -> String:
	var r: Dictionary = row(s)
	match str(s["what"]):
		"spell": return UiData.fill(r, "short")
		"up": return Data.text("spot_up_of", {"spell": title(s), "name": r.get("name", ""), "n": int(s["have"]) + 1, "max": s["of"]})
		"mod": return Data.text("spot_mod_swap", {"name": r.get("name", "")}) if s.has("swap") else Data.text("spot_mod_of", {"name": r.get("name", ""), "n": int(s["have"]) + 1, "max": s["of"]})
		"tier":
			return Data.text("bench_tier_text", {"n": roundi((float(r.get("damage", 1.0)) / float(Guns.tier_row(int(s["tier"])).get("damage", 1.0)) - 1.0) * 100.0)})
	return ""

## The same shape as Rules.prompt, plus: small = the second line, warn = what it costs me besides points, page = holding the key opens the page now.
static func prompt(s: Dictionary, quiet: bool) -> Dictionary:
	var why: String = str(s["why"])
	var p: Dictionary = {"key": "spot", "vars": {}, "cost": int(s["cost"]), "ok": bool(s["ok"]), "text": "", "small": "", "warn": "", "page": quiet}
	if not s["ok"] and why != "poor":
		p["text"] = Data.text("spot_no_mine" if int(s.get("mine", -1)) >= 0 else "spot_no_" + why)
		p["small"] = title(s) if s["what"] == "done" else ""
		return p
	p["text"] = line(s)
	p["small"] = small(s)
	if s.get("full", false) or s.has("swap"):
		p["page"] = quiet and s.has("swap")
		p["keys"] = [] # which key puts it where: client/spot_aim.gd fills in what is there now
	if s["free"]:
		p["warn"] = Data.text("spot_free")
	return p
