class_name Stations
extends SimModule
## One press, one purchase: the spots in front of altars, the tutor and benches (core/spots.gd says what stands there).
## {t: "use", id: item, spot: i, want: what the player saw there, slot: the slot whose key was pressed at a spell, none = F}. The host sells only what stands there right now,
## so a second press that was already on its way never buys the next step by accident. A `use` without `spot` goes the old way (bots, tests).
## Event spot{pid, id, i, what, got}. {t: "plan", up, on} marks an upgrade as wanted next, {t: "order", a, b, spells?} swaps two gun slots (only in the quiet) or two spells (always).
## Also says when it is quiet: G.quiet, the only time a page may open (Rules.quiet).

func reset(_phase: String) -> void:
	sim.G["quiet"] = false

func on_start() -> void:
	for p: SimPlayer in sim.players.values():
		p.mem.erase("plan")

func tick(_dt: float) -> void:
	var now: bool = _quiet()
	if now != sim.G.get("quiet", false):
		sim.G["quiet"] = now
		sim.touch_state()

## Between two rounds, or nobody more to come and one zombie left at most. Never with a boss or the llama about.
func _quiet() -> bool:
	if sim.G["phase"] != "play" or sim.G.get("boss") != null or int(sim.G["quest"].get("step", 0)) == 5:
		return false
	if float(sim.G["inter"]) > 0.0:
		return true
	if int(sim.G["left"]) > 1 or int(sim.G["round"]) < 1:
		return false
	for z: Zom in sim.zombies.values():
		if z.ty == "llama":
			return false
	return true

## The player as core/spots.gd wants them.
func me_of(p: SimPlayer) -> Dictionary:
	var me: Dictionary = sim.module("shop").call("row_of", p)
	_extra(p, me)
	for k: String in ["free_ups", "free_spells"]:
		me[k] = int(p.mem.get(k, 0))
	return me

func _extra(p: SimPlayer, row: Dictionary) -> void:
	row["plan"] = p.mem.get("plan", [])
	var bench: SimModule = sim.module("bench")
	if bench != null:
		var table: Dictionary = {}
		for w: Dictionary in p.weapons:
			table[str(w["id"])] = bench.call("choices", p, w)
		row["bench"] = table

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if p.bot:
		return
	_extra(p, row)
	for k: String in ["plan", "bench"]: # the sim goes on changing its own
		row[k] = row[k].duplicate(true)

func before_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "use" or not m.get("spot") is int or not m.get("id") is String:
		return false
	var item: Dictionary = sim.grid.items.get(m["id"], {})
	if not Spots.sells(item):
		return false
	if sim.G["phase"] == "play" and p.alive() and sim.bucket(p, "spot", 6.0, 4.0) and near(p, item):
		buy(p, item, m["spot"], str(m.get("want", "")), int(m["slot"]) if m.get("slot") is int else -1)
	return true

func near(p: SimPlayer, item: Dictionary) -> bool:
	var c: Dictionary = Spots.cfg()
	var at: Vector3 = item["pos"]
	return Vector2(at.x - p.pos.x, at.z - p.pos.z).length() <= float(c["host_reach"]) and absf(at.y - p.pos.y) <= float(c["height"])

## True = bought.
func buy(p: SimPlayer, item: Dictionary, i: int, want: String, slot: int = -1) -> bool:
	var me: Dictionary = me_of(p)
	var spots: Array[Dictionary] = Spots.of(item, sim.G, me, p.stats)
	if i < 0 or i >= spots.size() or spots[i].is_empty():
		return false
	var s: Dictionary = spots[i]
	if want != "" and want != s["id"]: # they saw something else there
		return false
	if int(s.get("mine", -1)) >= 0 and slot >= 0 and slot < p.spells.size() and slot != int(s["mine"]): # mine already: the two change keys
		Loadout.put(sim, p, s["id"], slot)
		return true
	if not s["ok"]:
		var key: String = "prompt_poor" if s["why"] == "poor" else "spot_no_" + str(s["why"])
		sim.toast(p, key, {"cost": s["cost"]})
		return false
	var done: bool = false
	if s["what"] == "spell":
		done = sim.module("altars").call("take", p, s["id"], slot)
	elif s["what"] == "up":
		done = sim.module("altars").call("upgrade", p, s["id"])
	else:
		done = sim.module("bench").call("take", p, s, i - 2, slot)
	if done:
		sim.ev("spot", {"pid": p.id, "id": item["id"], "i": i, "what": s["what"], "got": s["id"]})
	return done

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("t", "")):
		"plan":
			if m.get("up") is String and sim.bucket(p, "plan", 6.0, 6.0):
				_mark(p, m["up"], m.get("on") == true)
			return true
		"order":
			if m.get("a") is int and m.get("b") is int and p.alive() and sim.bucket(p, "order", 6.0, 40.0): # many at once: a paused game has no clock
				if m.get("spells") == true:
					if mini(m["a"], m["b"]) >= 0 and maxi(m["a"], m["b"]) < p.spells.size() and p.spells[m["a"]] != "":
						Loadout.put(sim, p, p.spells[m["a"]], m["b"])
				elif sim.G["quiet"]:
					_order(p, m["a"], m["b"])
			return true
	return false

## One Blip upgrade I want next: a new one takes the place of the old one.
func _mark(p: SimPlayer, up: String, on: bool) -> void:
	if not AbilityRules.tree("blip").has(up):
		return
	var plan: Array = p.mem.get_or_add("plan", [])
	plan.clear()
	if on:
		plan.append(up)
	sim.touch_state()

func _order(p: SimPlayer, a: int, b: int) -> void:
	var n: int = p.weapons.size()
	if a == b or mini(a, b) < 0 or maxi(a, b) >= n:
		return
	var held: Dictionary = p.weapon()
	var w: Dictionary = p.weapons[a]
	p.weapons[a] = p.weapons[b]
	p.weapons[b] = w
	p.cur = p.weapons.find(held)
	sim.touch_state()
