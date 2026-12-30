class_name Effects
extends RefCounted
## Looks up what an effect source does. Source id = "<kind>:<id>"; the table for each kind is listed here. OPEN: add a kind, nothing else.
## "glow:class_act@smg": the part after @ replaces the word "$class" in the effects (a glow-up bound to what you held when you took it).

const TABLES := {
	"perk": "perks", "glow": "glowups", "glove": "gloves", "knife": "knives", "mod": "mods", "sig": "signatures", "tier": "tiers",
	"power": "powerups", "house": "house_rules", "drink": "drinks",
}

static func of(source: String) -> Array:
	var at: int = source.find("@")
	if at > 0:
		return _bound(of(source.substr(0, at)), source.substr(at + 1))
	var cut: int = source.find(":")
	var kind: String = source.substr(0, cut)
	var id: String = source.substr(cut + 1)
	if kind == "up": # ability upgrades: up:fire.wide_wall
		var dot: int = id.find(".")
		var tree: Dictionary = (Data.row("blip", "tree") if id.begins_with("blip.") else Data.row("schools", id.substr(0, dot)).get("ups", {}))
		return (tree.get(id.substr(dot + 1), {}) as Dictionary).get("effects", [])
	if kind == "trick": # what a glow-up of a spell does, without the glow-up: trick:frost_shot.slide, for the dev panel
		return [{"stat": "spell_trick", "tag": id, "add": 1.0}]
	return Data.row(TABLES.get(kind, kind), id).get("effects", [])

## The id without what it is bound to: class_act@smg -> class_act.
static func base_id(id: String) -> String:
	return id.get_slice("@", 0)

static func _bound(list: Array, word: String) -> Array:
	var out: Array = []
	for e: Dictionary in list:
		var copy: Dictionary = e.duplicate(true)
		for k: String in copy:
			if copy[k] is String and copy[k] == "$class":
				copy[k] = word
		out.append(copy)
	return out
