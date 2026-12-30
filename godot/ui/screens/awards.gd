class_name Awards
extends RefCounted
## Prizes from the numbers of a finished game. Names and words from the string table `awards` ({id: {name, desc}}); only what the sim counts can be won.
## Each prize goes to one player, each player gets at most one, at most five a night. Everybody else was there.

const MAX := 5
## [award, stat in the row, at least, icon]. "least_" looks for the smallest number.
const LIST := [
	["most_kills", "kills", 10, "skull"], ["most_revives", "revives", 2, "revive"], ["most_ping", "ping", 120, "clock"], ["most_headshots", "heads", 5, "headshot"], ["most_downs", "downs", 2, "floor"], ["least_kills", "kills", 1 << 30, "halo"], ["most_reactions", "reactions", 3, "chain_lightning"],
	["most_melee", "melee", 5, "knife"], ["most_doors", "doors", 2, "door"], ["most_boards", "boards", 10, "board"], ["most_chair", "chair", 30, "clock"], ["most_boxes", "boxes", 3, "box"], ["most_flushes", "flushes", 2, "wet"],
	["most_blips", "blips", 15, "blip"], ["most_slides", "slides", 20, "speedlines"], ["most_goose", "goose", 1, "goose"], ["most_spent", "spent", 5000, "coins"], ["most_unspent", "points", 3000, "points"], ["least_downs", "downs", 0, "halo"],
]

static func row(id: String) -> Dictionary:
	var all: Variant = Data.strings.get("awards", {})
	if all is Dictionary and (all as Dictionary).has(id):
		return all[id]
	return {"name": Data.text("award_rest"), "desc": Data.text("award_rest_text")}

## {player id: [award id, icon, number]}
static func give(rows: Array) -> Dictionary:
	var out: Dictionary = {}
	for a: Array in LIST:
		if out.size() >= MAX:
			break
		var least: bool = str(a[0]).begins_with("least")
		if least and rows.size() < 2:
			continue # "fewest" alone is no feat
		var best: Dictionary = {}
		for r: Dictionary in rows:
			if r.has(a[1]) and (best.is_empty() or (int(r[a[1]]) < int(best[a[1]]) if least else int(r[a[1]]) > int(best[a[1]]))):
				best = r
		if best.is_empty() or out.has(int(best["id"])) or (int(best[a[1]]) > int(a[2]) if least else int(best[a[1]]) < int(a[2])):
			continue
		out[int(best["id"])] = [a[0], a[3], int(best[a[1]])]
	for r: Dictionary in rows:
		if not out.has(int(r["id"])):
			out[int(r["id"])] = ["rest", "trophy", 0]
	return out
