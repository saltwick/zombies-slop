class_name SpellBook
extends RefCounted
## What my spells cost me: mana, cooldowns and spare casts, by the rules the sim uses too (core/ability_rules.gd). The client owns these
## numbers and the HUD draws them; the sim only stops what cannot be. No nodes, so tests can run it.

var cds: Dictionary = {}         # spell -> seconds until it is ready, 0 = ready
var spare: Dictionary = {}       # spell -> [spares used, seconds until the next one is back]
var paid: Dictionary = {}        # spell -> [mana, was a spare] of the last cast, for when the sim says no

func reset() -> void:
	cds.clear()
	spare.clear()
	paid.clear()

func tick(dt: float, st: Stats) -> void:
	for id: String in cds:
		if cds[id] > 0.0:
			cds[id] = maxf(0.0, cds[id] - dt)
	for id: String in spare:
		var s: Array = spare[id]
		if s[0] > 0:
			s[1] -= dt
			if s[1] <= 0.0:
				s[0] -= 1
				s[1] += float(AbilityRules.charges(st, id)["secs"])

func spares(st: Stats, id: String) -> int:
	var n: int = int(AbilityRules.charges(st, id)["n"])
	return n - int(spare[id][0]) if spare.has(id) else n

## "" = go ahead, else what is missing: "cooldown" or "mana". A spare cast needs neither.
func refuses(st: Stats, id: String, mana: float, cost: float) -> String:
	if spares(st, id) > 0:
		return ""
	if float(cds.get(id, 0.0)) > 0.0:
		return "cooldown"
	return "mana" if mana < cost else ""

## Books one cast and returns the mana it takes. A spare is used when there is one and the cast is not free anyway, as in the sim.
func pay(st: Stats, id: String, mana: float, cost: float, start_cd: bool = true) -> float:
	var short: bool = float(cds.get(id, 0.0)) > 0.0 or mana < cost
	if spares(st, id) > 0 and (short or cost > 0.0):
		var s: Array = spare.get_or_add(id, [0, 0.0])
		if s[0] == 0:
			s[1] = float(AbilityRules.charges(st, id)["secs"])
		s[0] += 1
		paid[id] = [0.0, true]
		return 0.0
	if start_cd:
		cds[id] = AbilityRules.cooldown(st, id)
	paid[id] = [cost, false]
	return cost

## The sim said no: gives the last cast back. Returns the mana. why "cooldown" keeps a short wait, so a held key does not hammer.
func undo(id: String, why: String) -> float:
	if not paid.has(id):
		return 0.0
	var was: Array = paid[id]
	paid.erase(id)
	if was[1]:
		spare[id][0] = maxi(0, int(spare[id][0]) - 1)
	else:
		cds[id] = 0.35 if why == "cooldown" else 0.0
	return was[0]

func cool(id: String, secs: float) -> void:
	cds[id] = maxf(0.0, secs)

## Gift of an effect: less waiting. what = a spell, a school, "blip", or "spells" for all but Blip. n = seconds, frac = share of the whole cooldown.
func hurry(what: String, n: float, frac: float, st: Stats) -> void:
	for id: String in cds:
		if cds[id] <= 0.0:
			continue
		var fits: bool = what == id or what == "all" or (id != "blip" and (what == "spells" or str(Data.row("spells", id).get("school", "")) == what))
		if fits:
			cds[id] = maxf(0.0, cds[id] - n - frac * AbilityRules.cooldown(st, id))
