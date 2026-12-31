extends SimModule
## Tinker Bench: raises the held gun a tier, puts a mod into a free slot or swaps one. Prices and rules: core/progress.gd, client and sim compute the same.
## In a round one press on a spot buys (sim/stations.gd calls take()). The page of the quiet: `use` sends the choice as event `bench`, buying is
## {t: "bench", id, what: "tier" | "mod" | "ammo" | "look", i, slot: which mod goes when the gun is full}. This module takes the points itself, `use` is free.

var _dice := RandomNumberGenerator.new() # what lies on the table goes out with every state: it must not shift the dice of the game

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("bench", {}) # weapon id -> mods on offer: the same until one is bought or the round ends

func reset(_phase: String) -> void:
	_dice.seed = hash([sim.game_seed, "bench"])

func on_round_end(_n: int) -> void:
	for p: SimPlayer in sim.players.values():
		_mem(p).clear()

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "bench":
		return false
	_show(p, str(item["id"]))
	return true

func _me(p: SimPlayer) -> Dictionary:
	return sim.module("shop").call("row_of", p)

func choices(p: SimPlayer, w: Dictionary) -> Array:
	var offers: Dictionary = _mem(p)
	if not offers.has(w["id"]):
		var c: Dictionary = Progress.cfg("bench")
		var pool: Dictionary = Progress.mod_pool(w)
		var out: Array = []
		for i: int in int(c["shown"]):
			if not pool.is_empty():
				out.append(_draw(pool))
				pool.erase(out[-1])
		offers[w["id"]] = out
	return (offers[w["id"]] as Array).filter(func(id: String) -> bool: return not (w["mods"] as Array).has(id))

func _draw(pool: Dictionary) -> String:
	var ids: Array = pool.keys()
	return str(ids[_dice.rand_weighted(PackedFloat32Array(pool.values()))])

func _show(p: SimPlayer, at: String) -> void:
	var w: Dictionary = p.weapon()
	if w.is_empty():
		return
	var me: Dictionary = _me(p)
	sim.ev_to(p, "bench", {"pid": p.id, "id": at, "gun": w["id"], "next": Progress.next_tier(w, sim.G, me), "bananas": p.bananas,
		"mods": choices(p, w), "mod_cost": Progress.mod_cost(w, sim.G, me, _full(p, w)), "used": (w["mods"] as Array).size(), "slots": Guns.slots_of(w, p.stats)})

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if m["t"] != "bench":
		return false
	var item: Dictionary = sim.grid.items.get(m.get("id"), {}) if m.get("id") is String else {}
	if item.get("kind", "") != "bench" or not p.alive() or not sim.G["power"] or not sim.bucket(p, "bench", 5.0, 5.0):
		return true
	if sim.module("shop").call("_far", p, WorldState.vec(item.get("pos", item)), 4.2):
		return true
	var w: Dictionary = p.weapon()
	match m.get("what"):
		"tier": _buy_tier(p, w)
		"ammo": _buy_ammo(p, w)
		"mod": _buy_mod(p, w, int(m["i"]) if m.get("i") is int else -1, int(m["slot"]) if m.get("slot") is int else -1)
	_show(p, m["id"])
	return true

func _afford(p: SimPlayer, cost: int) -> bool:
	if p.points >= cost:
		return true
	sim.toast(p, "prompt_poor", {"cost": cost})
	return false

func _buy_tier(p: SimPlayer, w: Dictionary) -> bool:
	var step: Dictionary = Progress.next_tier(w, sim.G, _me(p))
	if step.is_empty() or not _afford(p, step["cost"]):
		return false
	if p.bananas < int(step["bananas"]):
		sim.toast(p, "bench_no_banana")
		return false
	p.bananas -= int(step["bananas"])
	sim.pay(p, step["cost"])
	lift(p, w, 1, E.TIERS.size() - 1)
	return true

func _buy_ammo(p: SimPlayer, w: Dictionary) -> bool:
	var cost: int = Progress.ammo_cost(w, sim.G, _me(p))
	if cost <= 0 or not _afford(p, cost):
		return false
	sim.pay(p, cost)
	sim.ev("ammo", {"pid": p.id, "slot": p.weapons.find(w)})
	return true

func _full(p: SimPlayer, w: Dictionary) -> bool:
	return not (w["mods"] as Array).is_empty() and (w["mods"] as Array).size() >= Guns.slots_of(w, p.stats)

## slot = the mod that goes when there is no room, the first one if nobody says.
func _buy_mod(p: SimPlayer, w: Dictionary, i: int, slot: int = -1) -> bool:
	var list: Array = choices(p, w)
	var swap: bool = _full(p, w)
	var cost: int = Progress.mod_cost(w, sim.G, _me(p), swap)
	if i < 0 or i >= list.size() or (swap and slot >= (w["mods"] as Array).size()) or (not swap and (w["mods"] as Array).size() >= Guns.slots_of(w, p.stats)) or not _afford(p, cost):
		return false
	sim.pay(p, cost)
	_mem(p).erase(w["id"])
	var luck: float = p.stats.ask("luck", 0.0) # lucky people get the one they left lying there too
	if swap:
		(w["mods"] as Array)[maxi(0, slot)] = list[i]
		sim.refresh_stats(p)
		sim.ev("mod", {"pid": p.id, "w": w["id"], "mod": list[i], "free": false})
		return true
	_add(p, w, list[i])
	if luck > 0.0 and list.size() > 1 and (w["mods"] as Array).size() < Guns.slots_of(w, p.stats) and sim.chance(luck * float(Progress.cfg("bench")["both_per_luck"])):
		_add(p, w, list[1 - i], true)
	return true

## One press on a spot: what core/spots.gd showed there. i = which mod.
func take(p: SimPlayer, s: Dictionary, i: int, slot: int = -1) -> bool:
	var w: Dictionary = p.weapon()
	match str(s["what"]):
		"tier": return _buy_tier(p, w)
		"ammo": return _buy_ammo(p, w)
	return _buy_mod(p, w, choices(p, w).find(s["id"]) if i >= 0 else -1, slot)

func _add(p: SimPlayer, w: Dictionary, mod: String, free: bool = false) -> void:
	(w["mods"] as Array).append(mod)
	sim.refresh_stats(p)
	sim.ev("mod", {"pid": p.id, "w": w["id"], "mod": mod, "free": free})

## Raises a gun some tiers, never past `most` and never down.
func lift(p: SimPlayer, w: Dictionary, n: int, most: int) -> void:
	var from: int = maxi(int(w["tier"]), Guns.native_tier(w["id"]))
	w["tier"] = maxi(from, mini(from + n, most))
	sim.refresh_stats(p)
	if int(w["tier"]) > from:
		sim.ev("tier", {"pid": p.id, "w": w["id"], "tier": w["tier"], "sig": w["sig"]})

## A random mod for nothing. False when there is no room (forced: it makes room) or nothing fits.
func gift_mod(p: SimPlayer, w: Dictionary, forced: bool = false) -> bool:
	if w.is_empty() or (not forced and (w["mods"] as Array).size() >= Guns.slots_of(w, p.stats)):
		return false
	var mod: Variant = sim.weighted(Progress.mod_pool(w))
	if mod == null:
		return false
	_add(p, w, mod, true)
	return true

func dev(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("cmd", "")):
		"mod": # {id?}: this one, or a random one
			if m.has("id") and not Data.row("mods", str(m["id"])).is_empty() and not (p.weapon()["mods"] as Array).has(m["id"]):
				_add(p, p.weapon(), str(m["id"]), true)
			elif not m.has("id"):
				gift_mod(p, p.weapon(), true)
		"tier": # {n}: steps
			lift(p, p.weapon(), int(m.get("n", 1)), E.TIERS.size() - 1)
		"banana":
			p.bananas += int(m.get("n", 1))
		_:
			return false
	return true
