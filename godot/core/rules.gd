class_name Rules
extends RefCounted
## What pressing F on a thing does and costs right now, and the three-slot swap rules. Shared by the client HUD and the sim:
## pure and stateless. `data` is Data.tables, `me` is the player's row from `g`. Port of ../shared/rules.js and ../shared/guns.js.
## Result: {key, vars, cost, ok} or {} (show nothing). Text = Data.text(key, vars), the HUD adds the cost when cost > 0.

const MAX_WEAPONS := 3
const RARITY_RANK := {"grey": 0, "blue": 1, "purple": 2, "pink": 3, "gold": 4}

# ---- slots ----
static func is_handgun(id: String) -> bool:
	return E.HANDGUNS.has(id)

## The gun you use when downed: a handgun, or the first gun when there is none.
static func hand_slot(weapons: Array) -> int:
	for i: int in weapons.size():
		if is_handgun(str(weapons[i]["id"])):
			return i
	return 0

static func slot_of(weapons: Array, id: String) -> int:
	for i: int in weapons.size():
		if str(weapons[i]["id"]) == id:
			return i
	return -1

## Which slot a new gun takes over, -1 = there is a free one. Any three guns go (Sam): it takes the place of the one in my hands.
static func swap_slot(weapons: Array, cur: int, max_slots: int = MAX_WEAPONS) -> int:
	return -1 if weapons.size() < max_slots else clampi(cur, 0, weapons.size() - 1)

# ---- shared lookups ----
## State of one mystery box spot, {} when no box stands there. In a fire sale every other spot has its own box in G.sale.
static func box_at(G: Dictionary, id: String) -> Dictionary:
	var box: Dictionary = G.get("box", {})
	if str(box.get("at", "")) == id:
		return box
	return (G.get("sale", {}) as Dictionary).get(id, {})

## A price after the difficulty's price factor (G.price_mul, set by the sim). Untouched at factor 1.
static func price(base: float, G: Dictionary) -> int:
	var mul: float = float(G.get("price_mul", 1.0))
	if is_equal_approx(mul, 1.0):
		return roundi(base)
	return roundi(base * mul / 10.0) * 10

## The same for one player: `me.price` holds what their effects make of prices (sim/sim_player.gd prices()), never below half.
static func cost_for(base: float, G: Dictionary, me: Dictionary, tag: String) -> int:
	var mine: Dictionary = me.get("price", {})
	var full: int = price(base, G)
	if mine.is_empty():
		return full
	return roundi(full * float(mine.get(tag, mine.get("", 1.0))) / 10.0) * 10

static func perk_cost(id: String, data: Dictionary) -> int:
	var row: Dictionary = (data.get("perks", {}) as Dictionary).get(id, {})
	return int(row.get("cost", 0))

## `tier_names`: another name for each tier above the first ("Seventy Percent Off").
static func weapon_name(id: String, data: Dictionary, packed: bool = false, tier: int = -1) -> String:
	var row: Dictionary = (data.get("weapons", {}) as Dictionary).get(id, {})
	if packed:
		return str(row.get("pap_name", row.get("name", id)))
	var names: Array = row.get("tier_names", [])
	var up: int = tier - E.TIERS.find(str(row.get("native", "common")))
	if tier >= 0 and up > 0 and not names.is_empty():
		return str(names[mini(up, names.size()) - 1])
	return str(row.get("name", id))

static func _row(data: Dictionary, table: String, id: String) -> Dictionary:
	return (data.get(table, {}) as Dictionary).get(id, {})

static func _p(me: Dictionary, key: String, cost: int = 0, vars: Dictionary = {}, ok: bool = true) -> Dictionary:
	vars["cost"] = cost
	return {"key": "prompt_" + key, "vars": vars, "cost": cost, "ok": ok and int(me.get("points", 0)) >= cost}

## Buying or taking `id` with full hands: says which gun it replaces.
static func _with_drop(out: Dictionary, me: Dictionary, id: String, data: Dictionary) -> Dictionary:
	var weapons: Array = me.get("weapons", [])
	if slot_of(weapons, id) >= 0:
		return out
	var at: int = swap_slot(weapons, int(me.get("cur", 0)), int(me.get("slots", MAX_WEAPONS)))
	if at < 0 or at >= weapons.size():
		return out
	out["key"] = str(out["key"]) + "_drop"
	out["vars"]["drop"] = weapon_name(str(weapons[at]["id"]), data, bool(weapons[at].get("pap", false)), Guns.tier_of(weapons[at]))
	return out

## The only time a full page may open: between two rounds or with one zombie left at most. The host decides (sim/stations.gd).
static func quiet(G: Dictionary) -> bool:
	return G.get("phase") == "play" and bool(G.get("quiet", false))

static func door_prompt(door: Dictionary, G: Dictionary, me: Dictionary, destination: String = "") -> Dictionary:
	if (G.get("doors", {}) as Dictionary).get(str(door.get("id", "")), false):
		return {}
	return _p(me, "door", cost_for(float(door.get("cost", 0)), G, me, "door"), {"name": destination if destination != "" else str(door.get("label", door.get("name", "")))})

static func prompt(item: Dictionary, G: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	var eco: Dictionary = data.get("economy", {})
	var kind: String = str(item.get("kind", "door" if item.has("cost") else ""))
	var id: String = str(item.get("id", ""))
	var power: bool = bool(G.get("power", false))
	var quest: Dictionary = G.get("quest", {})
	var step: int = int(quest.get("step", 0))
	match kind:
		"door":
			return door_prompt(item, G, me)
		"window":
			var max_boards: int = int(eco.get("board", {}).get("max", 6))
			var n: int = int((G.get("boards", {}) as Dictionary).get(id, max_boards))
			return _p(me, "window", 0, {"n": n, "max": max_boards}) if n < max_boards else {}
		"grenades":
			var pouch: Dictionary = _row(data, "combat", "grenade")
			var cap: int = int(me.get("grenade_max", pouch.max))
			if int(me.get("grenades", 0)) >= cap:
				return _p(me, "grenades_full", 0, {}, false)
			return _p(me, "grenades", cost_for(float(pouch.cost), G, me, "gun"), {"n": cap})
		"wallbuy":
			return _wallbuy(item, G, me, data)
		"perk":
			var perk: String = str(item.get("perk", ""))
			var perks: Array = me.get("perks", [])
			if perks.has(perk):
				return {}
			var row: Dictionary = _row(data, "perks", perk)
			var named := {"name": str(row.get("name", perk)), "desc": str(row.get("desc", ""))}
			if not power and perk != "revive":
				return _p(me, "power_off", 0, named, false)
			if perks.size() >= int(me.get("perk_slots", eco.get("perk_slots", 5))):
				return _p(me, "perk_full", 0, named, false)
			return _p(me, "perk", cost_for(perk_cost(perk, data), G, me, "perk"), named)
		"altar", "tutor":
			return AbilityRules.altar_prompt(item, G, me, int(me.get("spell_slots", eco.get("spell_slots", 2))))
		"bench":
			return _p(me, "bench") if power else _p(me, "power_off", 0, {}, false)
		"machine", "pap":
			var weapons: Array = me.get("weapons", [])
			var cur: int = int(me.get("cur", 0))
			if cur < 0 or cur >= weapons.size():
				return {}
			var w: Dictionary = weapons[cur]
			var packed: bool = bool(w.get("pap", false))
			var vars := {"name": weapon_name(str(w["id"]), data, packed, Guns.tier_of(w))}
			if not packed:
				return _p(me, "machine", cost_for(float(eco.get("machine", {}).get("cost", 5000)), G, me, "wash"), vars)
			if str(w.get("el", "")) != "":
				return _p(me, "machine_reroll", cost_for(float(eco.get("machine", {}).get("reroll", 10000)), G, me, "wash"), vars)
			return _p(me, "machine_done", 0, vars, false)
		"power":
			return {} if power else _p(me, "power")
		"box":
			return _box(id, G, me, data)
		"portal":
			var portal: Dictionary = G.get("portal", {})
			if not power:
				return _p(me, "portal_off", 0, {}, false)
			if float(portal.get("cd", 0.0)) > 0.0:
				return _p(me, "portal_wait", 0, {"secs": ceili(float(portal["cd"]))}, false)
			return _p(me, "portal_void" if step == 4 else "portal")
		"exit":
			return {} if step == 5 else _p(me, "exit")
		"goose":
			var bribes: int = int(eco.get("goose", {}).get("bribes", 3))
			var given: int = int(G.get("goose", 0))
			if given >= bribes:
				return _p(me, "goose_done")
			return _p(me, "goose", cost_for(float(eco.get("goose", {}).get("cost", 500)), G, me, ""), {"n": given, "max": bribes})
		"shrine":
			var placed := {"n": int(quest.get("placed", 0)), "max": int(quest.get("need", 5))}
			if step == 6:
				return _p(me, "shrine_wake", int(eco.get("shrine_wake", 10000)))
			if step == 1:
				return _p(me, "shrine_place", 0, placed) if int(quest.get("held", 0)) > 0 else _p(me, "shrine_runes", 0, placed, false)
			if step == 2:
				return _p(me, "shrine_souls", 0, {"n": int(quest.get("souls", 0)), "max": int(quest.get("soulsNeed", 0))}, false)
			return {}
		"dial":
			return _p(me, "dial") if step == 3 else {}
		"chair":
			var sitter: int = _sitter(G)
			if sitter < 0:
				return _p(me, "chair")
			return _p(me, "chair_stand") if sitter == int(me.get("id", -2)) else _p(me, "chair_taken", 0, {}, false)
		"toilet":
			return _p(me, "toilet")
		"bar":
			var bar: Dictionary = (G.get("bar", {}) as Dictionary).get(id, {})
			var drink: Dictionary = _row(data, "drinks", str(bar.get("drink", "")))
			if drink.is_empty():
				return {}
			if float(bar.get("turn", 0.0)) > 0.0:
				return _p(me, "bar_turning", 0, {}, false)
			return _p(me, "bar", cost_for(float(drink.get("cost", 0)), G, me, "bar"), {"name": str(drink.get("name", ""))})
		"slots":
			var reel: Dictionary = (G.get("reels", {}) as Dictionary).get(id, {})
			match str(reel.get("s", "")):
				"idle": # always the same few points: rounding them like other prices would make them nothing
					return _p(me, "slots", int(data.get("slots", {}).get("cost", 5))).merged({"flat": true})
				"rest":
					return _p(me, "slots_rest", 0, {}, false)
				"spit":
					return _p(me, "slots_win", 0, {}, false)
				"":
					return {}
			return _p(me, "slots_busy", 0, {}, false)
		"case":
			return _case(item, G, me, data)
		"surge", "pump":
			return machinery(item, G, me, data)
		"banana":
			return {} if (G.get("bananas_taken", {}) as Dictionary).has(id) else _p(me, "banana")
	return {}

## The resort's own machines: buttons that clear a room and the pumps that feed them. `hold` = seconds to hold F.
static func machinery(item: Dictionary, G: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	var power: bool = bool(G.get("power", false))
	var pumps: Dictionary = G.get("pumps", {})
	if item["kind"] == "pump":
		var pump: String = str(item.get("pump", ""))
		var key: String = "pump_" + pump
		if pumps.get(str(item["id"]), false):
			return {}
		return _p(me, key).merged({"hold": float(_row(data, "pumps", pump).get("hold", 3.0)), "work": "prompt_pump_%s_work" % pump}) if power else _p(me, key + "_off", 0, {}, false)
	var what: String = str(item.get("surge", ""))
	var row: Dictionary = _row(data, "surges", what)
	var now: Dictionary = (G.get("surges", {}) as Dictionary).get(str(item["id"]), {})
	if not power:
		return _p(me, "power_off", 0, {}, false)
	if not pumps.get(str(item.get("feed", "")), true):
		return _p(me, what + "_dry", 0, {}, false)
	match str(now.get("s", "ready")):
		"ready":
			return _p(me, what, cost_for(float(row.get("cost", 0)), G, me, "")).merged({"hold": float(row.get("hold", 0.0)), "work": "prompt_%s_work" % what})
		"rest":
			var left: int = int(now.get("left", 1))
			return _p(me, what + ("_rest_1" if left <= 1 else "_rest"), 0, {"n": left}, false)
	return _p(me, what + "_busy", 0, {}, false)

static func _sitter(G: Dictionary) -> int:
	var v: Variant = G.get("chair")
	return -1 if v == null else int(v)

static func _wallbuy(item: Dictionary, G: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	var id: String = str(item.get("weapon", ""))
	var weapons: Array = me.get("weapons", [])
	var own: int = slot_of(weapons, id)
	var vars := {"name": weapon_name(id, data)}
	var base: float = float(item.get("cost", 0))
	if own < 0:
		return _with_drop(_p(me, "buy", cost_for(base, G, me, "gun"), vars), me, id, data)
	if str(_row(data, "weapons", id).get("kind", "")) == "melee":
		return {} # nothing to refill
	var ammo: Dictionary = data.get("economy", {}).get("ammo", {})
	vars["name"] = weapon_name(id, data, bool(weapons[own].get("pap", false)), Guns.tier_of(weapons[own]))
	var refill: float = float(ammo.get("packed", 2500)) if bool(weapons[own].get("pap", false)) else roundf(base * float(ammo.get("refill", 0.5)))
	return _p(me, "refill", cost_for(refill, G, me, "gun"), vars)

static func _box(id: String, G: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	var b: Dictionary = box_at(G, id)
	if b.is_empty():
		return {}
	var cfg: Dictionary = data.get("economy", {}).get("box", {})
	if str(b.get("state", "")) == "idle":
		var sale: bool = bool(G.get("fireSale", false))
		var cost: int = int(cfg.get("sale_cost", 10)) if sale else cost_for(float(cfg.get("cost", 950)), G, me, "box")
		return _p(me, "box", cost)
	if str(b.get("state", "")) == "ready" and int(b.get("by", -1)) == int(me.get("id", -2)):
		var weapon: String = str(b.get("weapon", ""))
		var tier: String = E.TIERS[clampi(int(b.get("tier", 0)), 0, E.TIERS.size() - 1)]
		var vars := {"name": weapon_name(weapon, data, false, E.TIERS.find(tier)), "tier": str(_row(data, "tiers", tier).get("name", tier.capitalize()))}
		return _with_drop(_p(me, "take", 0, vars), me, weapon, data)
	if int(b.get("by", -1)) == int(me.get("id", -2)): # so the door next to it does not ask for money meanwhile
		return _p(me, "box_busy", 0, {}, false)
	return {}

## A gun lying on the floor (a row of G.drops). It takes the place of the one in my hand, and the prompt says so. {} = it was laid there for somebody else.
static func floor_gun(row: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	if int(row.get("for", me.get("id", 0))) != int(me.get("id", 0)):
		return {}
	var id: String = str(row["w"])
	var tier: int = clampi(int(row.get("tier", 0)), 0, E.TIERS.size() - 1)
	var vars := {"name": weapon_name(id, data, row.get("pap", false), tier), "tier": str(_row(data, "tiers", E.TIERS[tier]).get("name", ""))}
	var weapons: Array = me.get("weapons", [])
	var own: int = slot_of(weapons, id)
	if own < 0:
		return _with_drop(_p(me, "take", 0, vars), me, id, data)
	return _p(me, "case_better" if tier > int(weapons[own].get("tier", 0)) else "gun_ammo", 0, vars)

## Idle: open it. My reel stopped: take what is in it, and what that costs me from my hands.
static func _case(item: Dictionary, G: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	var c: Dictionary = _row(data, "crates", str(item.get("crate", "stash")))
	var now: Dictionary = (G.get("cases", {}) as Dictionary).get(str(item.get("id", "")), {})
	var s: String = str(now.get("s", "idle"))
	if s == "idle":
		return _p(me, "case", cost_for(float(c.get("cost", 1500)), G, me, "crate"), {"name": str(c.get("name", ""))})
	var mine: bool = int(now.get("by", 0)) == int(me.get("id", -1))
	if not mine and not now.get("shared", false):
		return _p(me, "case_busy", 0, {}, false)
	if s != "wait":
		return {}
	var out: Dictionary = _case_take(now["item"], c, me, data)
	if mine:
		out["also"] = ["no"] if now.get("shared", false) else ["share", "no"] # client/interact.gd puts keys to them
		out["refund"] = int(c.get("refund", 750))
	elif out["key"] == "prompt_case_spare" or out["vars"].get("same", false):
		return _p(me, "case_have", 0, {"name": out["vars"]["name"]}, false)
	return out

static func _case_take(it: Array, c: Dictionary, me: Dictionary, data: Dictionary) -> Dictionary:
	if str(it[0]) != "gun":
		var table: String = "gloves" if str(it[0]) == "gloves" else "knives"
		var have: String = str(me.get("gloves" if table == "gloves" else "knife", ""))
		return _p(me, "case_wear", 0, {"name": str(_row(data, table, str(it[1])).get("name", it[1])), "drop": str(_row(data, table, have).get("name", have)), "same": have == str(it[1])})
	var weapons: Array = me.get("weapons", [])
	var own: int = slot_of(weapons, str(it[1]))
	var vars := {"name": weapon_name(str(it[1]), data, false, int(it[2])), "tier": str(_row(data, "tiers", E.TIERS[int(it[2])]).get("name", "")), "n": int(c.get("refund", 750))}
	if own < 0:
		return _with_drop(_p(me, "take", 0, vars), me, str(it[1]), data)
	return _p(me, "case_better" if int(it[2]) > int(weapons[own].get("tier", 0)) else "case_spare", 0, vars)
