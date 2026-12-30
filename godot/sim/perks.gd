extends SimModule
## Snack stalls: what you buy there is a list of effects (data/perks.json). Price, power and slots are checked by core/rules.gd, sim/shop.gd takes the points.
## Going down costs nothing, bleeding out costs all of them (sim/players.gd). The one that gets you up alone is used up by it.

func slots(p: SimPlayer) -> int:
	return int(p.stats.ask("perk_slots", float(Data.t("economy").get("perk_slots", 5))))

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "perk":
		return false
	var id: String = str(item.get("perk", ""))
	var before: float = p.max_hp
	if p.perks.size() >= slots(p) or not give(p, id):
		return false
	if p.max_hp > before: # a big lunch fills you up, whatever was missing
		p.hp = p.max_hp
	sim.ev("buy", {"pid": p.id, "what": id, "kind": "perk"})
	return true

func give(p: SimPlayer, id: String) -> bool:
	if p.perks.has(id) or Data.row("perks", id).is_empty():
		return false
	p.perks.append(id)
	sim.refresh_stats(p)
	return true

## Some you do not have yet, for free (glow-ups).
func gift(p: SimPlayer, n: int) -> void:
	for i: int in n:
		var left: Array = Data.t("perks").keys().filter(func(id: String) -> bool: return not p.perks.has(id))
		if left.is_empty() or p.perks.size() >= slots(p):
			return
		var id: String = sim.pick(left)
		give(p, id)
		sim.ev("buy", {"pid": p.id, "what": id, "kind": "perk", "free": true})

func player_row(p: SimPlayer, row: Dictionary) -> void:
	row["perk_slots"] = slots(p)
	row["spell_slots"] = AbilityRules.slots(p.stats)
	for k: String in ["free_ups", "free_spells"]:
		if int(p.mem.get(k, 0)) > 0:
			row[k] = int(p.mem[k])

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "perk": # {id?, off?}: this one, or every one; off takes it away
		return false
	for id: String in Data.t("perks"):
		if str(m.get("id", id)) != id:
			continue
		if m.get("off", false) == true:
			p.perks.erase(id)
		else:
			give(p, id)
	sim.refresh_stats(p)
	return true
