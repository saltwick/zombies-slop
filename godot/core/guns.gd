class_name Guns
extends RefCounted
## Rules about weapon instances, shared by sim and client (slot rules are in core/rules.gd). Instance = {id, tier, pap, el, mods: [], sig}. Tables: weapons.json, tiers.json, combat.json.

const UNCOMMON := 1
const EPIC := 3
const UNREAL := 4

## A new instance. tier -1 = the tier the gun is balanced for.
static func fresh(id: String, tier: int = -1) -> Dictionary:
	return {"id": id, "tier": maxi(tier, native_tier(id)), "pap": false, "el": "", "mods": [], "sig": false}

static func def(id: String) -> Dictionary:
	return Data.row("weapons", id)

static func tier_row(tier: int) -> Dictionary:
	return Data.row("tiers", E.TIERS[clampi(tier, 0, E.TIERS.size() - 1)])

static func native_tier(id: String) -> int:
	return maxi(0, E.TIERS.find(str(def(id).get("native", "common"))))

## The tier that counts: never under the native one, plus `up` from glow-ups (set by wake()), which stops at unreal.
static func tier_of(w: Dictionary) -> int:
	var t: int = maxi(int(w.get("tier", 0)), native_tier(w["id"]))
	var up: int = int(w.get("up", 0))
	return t if up <= 0 else maxi(t, mini(t + up, UNREAL))

## Fills the parts of an instance that follow from its owner's stats: `up` (extra tiers) and `sig` (signature awake).
static func wake(w: Dictionary, stats: Stats) -> void:
	var up: int = int(stats.ask("tier_up", 0.0, tags(w)))
	if up > 0:
		w["up"] = up
	else:
		w.erase("up")
	w["sig"] = (w.get("pap", false) and tier_of(w) >= EPIC) or (native_tier(w["id"]) <= UNCOMMON and stats.has("sig_early"))

## Tier times machine, relative to the tier the base damage was balanced for.
static func damage_mult(w: Dictionary) -> float:
	var m: float = float(tier_row(tier_of(w)).get("damage", 1.0)) / float(tier_row(native_tier(w["id"])).get("damage", 1.0))
	return m * float(Data.row("combat", "machine").get("damage", 2.5)) if w.get("pap", false) else m

static func mag(w: Dictionary) -> int:
	if w["id"] == "cards":
		return int(def("cards")["mag"])
	return roundi(float(def(w["id"]).get("mag", 1)) * (float(Data.row("combat", "machine").get("mag", 1.5)) if w.get("pap", false) else 1.0))

static func reserve(w: Dictionary) -> int:
	var steps: int = tier_of(w) - native_tier(w["id"])
	return roundi(float(def(w["id"]).get("reserve", 0)) * (1.0 + steps * float(Data.row("combat", "machine").get("reserve_per_tier", 0.1))) * (float(Data.row("combat", "machine").get("reserve", 1.5)) if w.get("pap", false) else 1.0))

static func mod_slots(id: String) -> int:
	return int(def(id).get("mods", 1))

## Slots of this gun in these hands. Mods that were forced in (a glow-up) make their own room.
static func slots_of(w: Dictionary, stats: Stats) -> int:
	var base: float = mod_slots(w["id"])
	return maxi(int(stats.ask("mod_slots", base, tags(w))), (w.get("mods", []) as Array).size())

static func display_name(w: Dictionary) -> String:
	var d: Dictionary = def(w["id"])
	return str(d.get("pap_name" if w.get("pap", false) else "name", w["id"]))

## Tags of a normal hit: bullet / explosive / ..., the class (smg, sniper...), "gun" and the element.
static func tags(w: Dictionary) -> PackedStringArray:
	var d: Dictionary = def(w["id"])
	var out: PackedStringArray = PackedStringArray(d.get("tags", []))
	out.append(str(d.get("class", "special")))
	out.append("gun")
	if str(w.get("el", "")) != "" and not out.has(w["el"]):
		out.append(w["el"])
	if native_tier(w["id"]) <= UNCOMMON:
		out.append("underdog")
	return out

## Effect sources that only count for this gun: mods, the element of the wash, the signature. A signature that says player_bound belongs to the player.
static func sources(w: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for m: String in w.get("mods", []):
		out.append("mod:" + m)
	if str(w.get("el", "")) != "":
		out.append("mod:el_" + str(w["el"]))
	if w.get("sig", false) and not player_bound(w["id"]):
		out.append("sig:" + str(w["id"]))
	return out

static func player_bound(id: String) -> bool:
	return Data.row("signatures", id).get("player_bound", false)

## Chance that a wearing gun (golden) shatters on its n-th shot.
static func break_chance(w: Dictionary, n: int) -> float:
	var wear: Dictionary = def(w["id"]).get("wear", {})
	if wear.is_empty():
		return 0.0
	return maxf(0.0, n - float(wear["safe"])) * float(wear["step"]) * (0.5 if w.get("pap", false) else 1.0)
