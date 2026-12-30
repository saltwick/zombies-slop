class_name Loadout
extends RefCounted
## What a player carries: one spell per slot (p.spells, "" = empty), and the ones that are paid for (p.bought). Rules of the shop: sim/altars.gd.

static func clear(p: SimPlayer) -> void:
	p.spells = ["", ""]
	p.bought = []

## At least as many places as the player has slots.
static func fit(p: SimPlayer) -> void:
	while p.spells.size() < AbilityRules.slots(p.stats):
		p.spells.append("")

## Puts a spell into a slot, -1 = the first empty one. When it is in another slot already, the two change places. "" empties the slot.
## Returns the spell that had to go. Its glow-ups sleep until it comes back.
static func put(sim: Sim, p: SimPlayer, id: String, slot: int = -1) -> String:
	fit(p)
	if slot < 0:
		slot = p.spells.find("") if not p.spells.has(id) else p.spells.find(id)
	if slot < 0 or slot >= p.spells.size() or p.spells[slot] == id:
		return ""
	var before: String = p.spells[slot]
	var other: int = p.spells.find(id) if id != "" else -1
	p.spells[slot] = id
	if other >= 0:
		p.spells[other] = before
		before = ""
	var magic: Abilities = sim.module("abilities") as Abilities
	if magic != null:
		if before != "":
			magic.dropped(p, before)
		if id != "":
			magic.chosen[p.id] = id
	sim.refresh_stats(p)
	return before
