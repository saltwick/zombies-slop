class_name Altars
extends SimModule
## Where spells are bought, and the tutor who makes Blip better. An altar has two of them standing there, one press each: sim/stations.gd calls take().
## A spell goes into a slot (sim/loadout.gd). The first empty one, or the one whose key was pressed; what was in there goes. Paid once is paid for good.
## Bots and tests may also send a `use` without a spot: the first spell of the altar they do not carry, into an empty slot.
## {t:'learn', id: tutor, up: id of a Blip upgrade} from the page of the tutor in the quiet.
## Event learn{pid, school, up, kind: spell|upgrade, cost, swap: the spell that went, spell, slot}. Refusals are toasts, texts in data/strings/abilities.json.

func before_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "use" or not m.get("id") is String or m.has("spot"): # a spot: sim/stations.gd
		return false
	var item: Dictionary = sim.grid.items.get(m["id"], {})
	if not ["altar", "tutor"].has(str(item.get("kind", ""))):
		return false
	if item["kind"] == "altar" and p.alive() and sim.bucket(p, "altar", 4.0, 4.0) and _near(p, item):
		for id: String in Data.row("schools", str(item.get("school", ""))).get("spells", []):
			if not p.spells.has(id):
				take(p, id, -1)
				break
	return true

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "learn":
		return false
	if not p.alive() or not m.get("up") is String or not sim.bucket(p, "altar", 4.0, 4.0):
		return true
	if not AbilityRules.tree("blip").has(m["up"]):
		return true
	if _tutor(p).is_empty():
		sim.toast(p, "altar_far")
	else:
		upgrade(p, m["up"])
	return true

func _tutor(p: SimPlayer) -> Dictionary:
	for item: Dictionary in sim.grid.items_of("tutor"):
		if _near(p, item):
			return item
	return {}

func _near(p: SimPlayer, item: Dictionary) -> bool:
	var c: Dictionary = Data.row("abilities", "shop")
	var at: Vector3 = WorldState.vec(item.get("pos", item))
	return Vector2(at.x - p.pos.x, at.z - p.pos.z).length() <= float(c["reach"]) and absf(at.y - p.pos.y) <= float(c["height"])

# ---- buying ----
func price(p: SimPlayer, base: float) -> int:
	return AbilityRules.price(base, sim.G, {"price": p.prices()})

func _pay(p: SimPlayer, cost: int) -> bool:
	if p.points < cost:
		sim.toast(p, "prompt_poor", {"cost": cost})
		return false
	sim.pay(p, cost)
	return true

## One spell into one slot, -1 = the first empty one. True = it is there now.
func take(p: SimPlayer, id: String, slot: int = -1) -> bool:
	var row: Dictionary = Data.row("spells", id)
	if row.is_empty() or row.get("off", false) or slot >= p.spells.size():
		return false
	if p.spells.has(id) and (slot < 0 or p.spells[slot] == id):
		return false
	if slot < 0 and not p.spells.has(""):
		sim.toast(p, "altar_full")
		return false
	var cost: int = 0
	if not p.bought.has(id):
		var gift: int = int(p.mem.get("free_spells", 0))
		cost = 0 if gift > 0 else price(p, float(row["cost"]))
		if gift > 0:
			p.mem["free_spells"] = gift - 1
		elif not _pay(p, cost):
			return false
		p.bought.append(id)
	var gone: String = Loadout.put(sim, p, id, slot)
	_done(p, {"school": str(row["school"]), "up": id, "kind": "spell", "cost": cost, "swap": gone, "spell": id, "slot": p.spells.find(id)})
	return true

func upgrade(p: SimPlayer, id: String) -> bool:
	var row: Dictionary = AbilityRules.tree("blip")[id]
	var mine: Dictionary = p.schools.get("blip", {"spells": [], "ups": []})
	if (mine["ups"] as Array).has(id):
		return false
	if not AbilityRules.missing("blip", id, mine).is_empty():
		sim.toast(p, "altar_needs", {"name": str(row["name"])})
		return false
	var cost: int = price(p, float(row["cost"]))
	var free: int = int(p.mem.get("free_ups", 0)) # a gift
	if free > 0:
		p.mem["free_ups"] = free - 1
		cost = 0
	elif not _pay(p, cost):
		return false
	mine["ups"].append(id)
	p.schools["blip"] = mine
	sim.refresh_stats(p)
	_done(p, {"school": "blip", "up": id, "kind": "upgrade", "cost": cost, "swap": "", "spell": "", "slot": -1})
	return true

func _done(p: SimPlayer, what: Dictionary) -> void:
	sim.ev("learn", {"pid": p.id}.merged(what))
	sim.ev("buy", {"pid": p.id, "what": what["up"], "kind": "altar"})
	sim.send_state()
