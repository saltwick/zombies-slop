class_name Progress
extends RefCounted
## Rules of glow-ups, the Tinker Bench and the Gun Wash that sim and client share. Pure. Numbers: data/progress.json, tiers.json, mods.json.
## `me` = a player's row from `g` (or what sim/shop.gd row_of() makes), G = the world state.

const RARITIES: Array[String] = ["mild", "spicy", "unhinged"]

static func cfg(part: String) -> Dictionary:
	return Data.row("progress", part)

# ---- bench ----
## The next tier of a gun: {to, cost, bananas}, {} at the top. Glow-ups that lift a class do not count here: you pay for the gun's own tier.
static func next_tier(w: Dictionary, G: Dictionary, me: Dictionary) -> Dictionary:
	var native: int = Guns.native_tier(w["id"])
	var to: int = maxi(int(w.get("tier", 0)), native) + 1
	if to >= E.TIERS.size():
		return {}
	var row: Dictionary = Guns.tier_row(to)
	return {"to": to, "cost": Rules.cost_for(float(row["price"]) * float(Guns.tier_row(native)["price_factor"]), G, me, "bench"), "bananas": int(row.get("golden_bananas", 0))}

## On a full gun a new one replaces an old one (`swap`), for what the last one cost.
static func mod_cost(w: Dictionary, G: Dictionary, me: Dictionary, swap: bool = false) -> int:
	var c: Dictionary = cfg("bench")
	return Rules.cost_for(float(c["mod_price"]) + float(c["mod_step"]) * ((w.get("mods", []) as Array).size() - int(swap)), G, me, "bench")

## Filling up a gun at the bench: the only shop for ammo of box guns. 0 = nothing to fill (blades, lids, the deck) or not for sale (the trophy).
static func ammo_cost(w: Dictionary, G: Dictionary, me: Dictionary) -> int:
	var d: Dictionary = Guns.def(w["id"])
	if d.get("kind") in ["melee", "shield", "cards"] or w["id"] == "golden" or int(d.get("reserve", 0)) <= 0:
		return 0
	var c: Dictionary = cfg("bench")
	var tier: int = clampi(maxi(int(w.get("tier", 0)), Guns.native_tier(w["id"])), 0, (c["ammo"] as Array).size() - 1)
	return Rules.cost_for(float(c["ammo"][tier]) * (float(c["wonder"]) if d.get("class") == "wonder" else 1.0), G, me, "bench")

## Mods this gun could still get: id -> weight.
static func mod_pool(w: Dictionary) -> Dictionary:
	var d: Dictionary = Guns.def(w["id"])
	var out: Dictionary = {}
	for id: String in Data.t("mods"):
		var m: Dictionary = Data.row("mods", id)
		if m.get("pool", true) and (m["kinds"] as Array).has(d.get("kind")) and int(d.get("mag", 1)) >= int(m.get("min_mag", 0)) and not (w.get("mods", []) as Array).has(id):
			out[id] = float(m["weight"])
	return out

# ---- glow-ups ----
static func offers_after(n: int) -> bool:
	var rounds: Array = cfg("glow").rounds
	return n in PackedInt32Array(rounds) or (n > int(rounds[-1]) and (n - int(rounds[-1])) % _interval(rounds) == 0)

static func _interval(rounds: Array) -> int:
	return int(rounds[-1]) - int(rounds[-2])

## Round that just ended, counting glow-up offers from one.
static func offer_round(n: int) -> int:
	var rounds: Array = cfg("glow").rounds
	if n <= rounds.size():
		return int(rounds[n - 1])
	return int(rounds[-1]) + (n - rounds.size()) * _interval(rounds)

## Chance of each rarity for the nth offer (0 = the first).
static func odds(nth: int, luck: float) -> Dictionary:
	var c: Dictionary = cfg("glow")
	var out: Dictionary = {}
	for r: String in RARITIES:
		out[r] = maxf(0.0, float(c["odds"][r]) + maxi(0, nth - 1) * float(c["per_offer"][r]) + luck * float(c["per_luck"][r]))
	return out

## The spell a glow-up belongs to, "" = it stands on its own.
static func spell_of(id: String) -> String:
	return str(Data.row("glowups", Effects.base_id(id)).get("spell", ""))

## A glow-up of a spell works only while that spell is in one of my slots.
static func awake(id: String, carried: Array) -> bool:
	var s: String = spell_of(id)
	return s == "" or carried.has(s)

static func times_taken(id: String, glow: Array) -> int:
	return glow.filter(func(g: String) -> bool: return Effects.base_id(g) == id).size()

## May this player be offered it? players = how many are online.
static func fits(id: String, me: Dictionary, players: int) -> bool:
	var row: Dictionary = Data.row("glowups", id)
	if times_taken(id, me.get("glow", [])) >= int(row.get("stack", 1)):
		return false
	var need: Dictionary = row.get("requires", {})
	var spells: Array = me.get("spells", [])
	var schools: Array[String] = AbilityRules.schools_in(spells)
	var weapons: Array = me.get("weapons", [])
	var cur: int = int(me.get("cur", 0))
	var gun: Dictionary = Guns.def(weapons[cur]["id"]) if cur < weapons.size() else {}
	if need.has("weapon") and Rules.slot_of(weapons, need["weapon"]) < 0:
		return false
	if need.has("school") and not schools.has(need["school"]):
		return false
	if row.has("spell") and not spells.has(row["spell"]):
		return false
	if (me.get("glow", []) as Array).any(func(g: String) -> bool: return (Data.row("glowups", Effects.base_id(g)).get("replaces", []) as Array).has(id)):
		return false # the stronger version of it is there already
	if need.get("any_school", false) and schools.is_empty():
		return false
	if need.has("perk") and not (me.get("perks", []) as Array).has(need["perk"]):
		return false
	if need.has("class") and not (need["class"] as Array).has(gun.get("class")):
		return false
	if need.has("native") and not (need["native"] as Array).has(gun.get("native")):
		return false
	return players >= int(need.get("players", 0))

static func weight(id: String) -> float:
	var row: Dictionary = Data.row("glowups", id)
	var c: Dictionary = cfg("glow")
	return float(row["weight"]) * (float(c["spell_weight"]) if row.has("spell") or row.get("requires", {}).has("weapon") else float(c["school_weight"]) if (row.get("requires", {}) as Dictionary).has("school") else 1.0)
