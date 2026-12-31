class_name Spots
extends RefCounted
## What an altar, the tutor and a bench have standing in front of them: a few things, each bought by looking at it and pressing F once.
## Pure and shared: the client draws and aims with it, sim/stations.gd sells with it. The tutor's track: data/tracks.json, sizes: data/stations.json.
## `me` = my row of `g` (sim: stations.gd me_of()). A spot is {what, id, school, spell, cost, ok, why, have, of, free} or {} for a place that stays empty.
## A spell at an altar also has mine (the slot it is in), paid (bought before) and full (no empty slot: the key of a slot says what goes).
## what: spell | up | ammo | tier | mod | done. why (when not ok): poor | power | full | top | none | banana | known.

const KINDS: Array[String] = ["altar", "tutor", "bench"]

static func cfg(kind: String = "") -> Dictionary:
	return Data.t("stations") if kind == "" else Data.row("stations", kind)

static func sells(item: Dictionary) -> bool:
	return KINDS.has(str(item.get("kind", "")))

static func of(item: Dictionary, G: Dictionary, me: Dictionary, st: Stats) -> Array[Dictionary]:
	match str(item.get("kind", "")):
		"altar": return _altar(str(item.get("school", "")), G, me)
		"tutor": return _tutor(G, me)
		"bench": return _bench(G, me, st)
	return []

## Where they stand: side by side in front of the item, the first one on the left of whoever faces it. The middle of each.
static func places(item: Dictionary, n: int) -> PackedVector3Array:
	var c: Dictionary = cfg(str(item["kind"]))
	var f: Vector3 = item.get("facing", Vector3.BACK)
	var right := Vector3(f.z, 0.0, -f.x) # of somebody who looks at it, so against `facing`
	var out: PackedVector3Array = []
	for i: int in n:
		out.append(item["pos"] + f * float(c["out"]) + right * (i - (n - 1) * 0.5) * float(c["gap"]) + Vector3.UP * float(c["up"]))
	return out

# ---- tracks ----
static func tracks(school: String) -> Array:
	return Data.t("tracks").get(school, [])

## The next thing on one track, "" = all of it bought. `have` = {ups} of it, plan = upgrades I want first.
static func next_on(school: String, track: Dictionary, have: Dictionary, plan: Array = []) -> String:
	var mine: Array = have.get("ups", [])
	for up: String in track["ups"]:
		if plan.has(up) and not mine.has(up):
			var want: String = up
			for _i: int in 4: # what it needs comes first
				var gap: Dictionary = AbilityRules.missing(school, want, have)
				if gap.is_empty():
					return want
				if not gap.has("up"):
					break
				want = str(gap["up"])
			break
	for up: String in track["ups"]:
		if not mine.has(up) and AbilityRules.missing(school, up, have).is_empty():
			return up
	return ""

## The two spells of a school. `mine` = the slot it is in, -1 = I do not carry it. full = it has to take the place of another: press the key of that one.
static func _altar(school: String, G: Dictionary, me: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var carried: Array = me.get("spells", [])
	for id: String in Data.row("schools", school).get("spells", []):
		var s: Dictionary = {"what": "spell", "id": id, "school": school, "spell": id, "cost": 0, "ok": false, "why": "known", "have": 0, "of": 0, "free": false,
			"mine": carried.find(id), "full": not carried.has(id) and not carried.has("")}
		if s["mine"] >= 0:
			s["what"] = "done"
		else:
			s["paid"] = (me.get("bought", []) as Array).has(id)
			s["free"] = not s["paid"] and int(me.get("free_spells", 0)) > 0
			_priced(s, 0 if s["paid"] or s["free"] else AbilityRules.price(float(Data.row("spells", id)["cost"]), G, me), me)
		out.append(s)
	return out

static func _tutor(G: Dictionary, me: Dictionary) -> Array[Dictionary]:
	var track: Dictionary = tracks("blip")[0]
	var have: Dictionary = (me.get("schools", {}) as Dictionary).get("blip", {})
	var got: int = 0
	for up: String in track["ups"]:
		got += int((have.get("ups", []) as Array).has(up))
	var out: Dictionary = {"what": "done", "id": "blip", "school": "blip", "spell": "", "cost": 0, "ok": false, "why": "known", "have": got, "of": (track["ups"] as Array).size(), "free": false}
	var id: String = next_on("blip", track, have, me.get("plan", []))
	if id == "":
		return [out]
	out["what"] = "up"
	out["id"] = id
	out["free"] = int(me.get("free_ups", 0)) > 0
	return [_priced(out, 0 if out["free"] else AbilityRules.price(float(AbilityRules.tree("blip")[id]["cost"]), G, me), me)]

static func _priced(s: Dictionary, cost: int, me: Dictionary) -> Dictionary:
	s["cost"] = cost
	s["ok"] = int(me.get("points", 0)) >= cost
	s["why"] = "" if s["ok"] else "poor"
	return s

static func _no(s: Dictionary, why: String) -> Dictionary:
	s["ok"] = false
	s["why"] = why
	s["cost"] = 0
	return s

# ---- the bench: always the gun in my hands ----
static func _bench(G: Dictionary, me: Dictionary, st: Stats) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var weapons: Array = me.get("weapons", [])
	var cur: int = int(me.get("cur", 0))
	if cur < 0 or cur >= weapons.size():
		return out
	var w: Dictionary = weapons[cur]
	for what: String in ["ammo", "tier", "mod", "mod"]:
		out.append({"what": what, "id": what, "gun": str(w["id"]), "gun_name": Guns.display_name(w), "cost": 0, "ok": false, "why": "", "free": false})
	var tier: int = maxi(int(w.get("tier", 0)), Guns.native_tier(w["id"]))
	out[1].merge({"tier": tier, "have": tier + 1, "of": E.TIERS.size()})
	var fill: int = Progress.ammo_cost(w, G, me)
	if fill > 0:
		_priced(out[0], fill, me)
	else:
		_no(out[0], "none")
	var up: Dictionary = Progress.next_tier(w, G, me)
	if up.is_empty():
		_no(out[1], "top")
	else:
		out[1]["to"] = int(up["to"])
		_priced(out[1], int(up["cost"]), me)
		if int(me.get("bananas", 0)) < int(up["bananas"]):
			_no(out[1], "banana")
	var table: Array = (me.get("bench", {}) as Dictionary).get(str(w["id"]), [])
	var used: int = (w.get("mods", []) as Array).size()
	var room: int = Guns.slots_of(w, st)
	var swap: bool = used >= room and used > 0
	var price: int = Progress.mod_cost(w, G, me, swap)
	for i: int in 2:
		var s: Dictionary = out[2 + i]
		s.merge({"have": used, "of": room})
		if i < table.size():
			s["id"] = str(table[i])
		if swap:
			s["swap"] = w["mods"] # one of these goes
		if used >= room and not swap:
			_no(s, "full")
		elif i >= table.size():
			_no(s, "none")
		else:
			_priced(s, price, me)
	if not bool(G.get("power", false)):
		for s: Dictionary in out:
			_no(s, "power")
	return out
