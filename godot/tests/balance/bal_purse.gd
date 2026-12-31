extends RefCounted
## A bot's shopping: takes the first open wish of its plan (bal_plans.gd), finds the nearest place that sells it, buys the doors on the way,
## walks there when it can pay and does what a player does there. Glow-up cards and mods are picked here as well.

const Plans := preload("res://tests/balance/bal_plans.gd")

var bot: RefCounted
var sim: Sim
var p: SimPlayer
var ways: RefCounted
var plan: String = "wall"
var school: String = ""          # for plan "school"
var main: String = ""            # the gun I put money into
var wish: Array = []             # the open one
var place: Dictionary = {}       # {item, cost, nodes, doors, key}
var look_t: float = 0.0
var use_t: float = 0.0
var keep_t: float = 0.0          # do not change guns until
var tries: int = 0
var never: Dictionary = {}       # wish or item -> time until which I gave up on it
var rolls: int = 0
var box_wait: float = 0.0        # stands at the box until
var spent: Dictionary = {}       # kind of thing -> points
var log: Array = []              # [round, second, what]
var stabs: bool = false
var jumps: bool = false
var close_up: bool = false
var no_spells: bool = false
var card_t: float = -1.0
var card_row: Dictionary = {}
var mods: Dictionary = {}        # last event of the bench
var _nodes: Dictionary = {}      # item -> nodes to stand on

func _init(b: RefCounted) -> void:
	bot = b
	sim = b.sim
	p = b.p
	ways = b.team["ways"]

func brave(ttc: float) -> bool: # people with a blade let them come
	return close_up and ttc > 0.15 and p.hp > p.max_hp * 0.6 and bot.near5 < 5

func going() -> bool:
	return not place.is_empty() and p.points >= int(place["cost"])

# ---- what a gun is worth ----
## Roughly damage per second into a crowd.
func worth(w: Dictionary) -> float:
	var d: Dictionary = Guns.def(w["id"])
	var rate: float = float(d["rpm"]) / 60.0
	var mult: float = Guns.damage_mult(w)
	match str(d["kind"]):
		"melee": return float(d["dmg"]) * 2.2 * mult * (1.0 if plan == "toys" else 0.5)
		"shield": return float(d["dmg"]) * 1.6 * mult
		"cards": return 1600.0 * mult
		"flame": return float(d["dmg"]) * 5.0 * mult
	if w["id"] == "golden":
		return 900.0
	if not d.get("auto", false):
		rate = minf(rate, float(bot.skill["click"]))
	var mag: float = float(d["mag"])
	rate = mag / (mag / rate + float(d["reload"]))
	if d["kind"] == "projectile":
		return float(d["dmg"]) * rate * 2.2 * mult * (0.45 if d.has("fx") else 1.0) * (0.5 if int(d["reserve"]) < 15 else 1.0)
	var head: float = 1.0 + float(bot.skill["head"]) * (float(d["head"]) - 1.0)
	return float(d["dmg"]) * float(d["pellets"]) * rate * head * mult * (0.45 if int(d["pellets"]) > 1 else 0.8) * (1.0 + 0.25 * (int(d.get("pierce", 1)) - 1))

func gun(id: String) -> Dictionary:
	for w: Dictionary in p.weapons:
		if w["id"] == id:
			return w
	return {}

func _best() -> void:
	if main == "" or gun(main).is_empty():
		var s: float = -1.0
		for w: Dictionary in p.weapons:
			if worth(w) > s:
				s = worth(w)
				main = w["id"]
	var kind: String = bot.gun_kind(gun(main)) if not gun(main).is_empty() else ""
	close_up = kind == "melee"
	jumps = close_up

# ---- wishes ----
func _wishes() -> Array:
	var list: Array = []
	if sim.active().size() == 1 and bot.skill_id != "new":
		list.append(["perk", "revive"])
	var own: Array = Plans.PLANS[plan]
	list = own.slice(0, 2) + list + own.slice(2) if plan != "pistol" else own.slice(0, 1) + list + own.slice(1)
	if int(p.mem.get("grenades", 0)) == 0 and p.points >= 1000 and not _all("grenades").is_empty():
		list.push_front(["grenades"])
	return list + Plans.TAIL

func _me() -> Dictionary:
	return sim.module("shop").call("row_of", p)

## What this wish needs now: {kind, items: [ids], cost, what...}. {} = fulfilled or impossible.
func _need(w: Array) -> Dictionary:
	var me: Dictionary = _me()
	var g: Dictionary = gun(main)
	var power: bool = sim.G["power"]
	match str(w[0]):
		"grenades":
			return {"kind": "grenades", "items": _all("grenades")}
		"keep":
			main = "pistol"
		"gun":
			var ids: Array = (w[1] as Array).filter(func(id: String) -> bool: return gun(id).is_empty())
			if ids.size() < (w[1] as Array).size(): # has one
				if (w[1] as Array)[0] == "ak" and gun("ak").is_empty() and gun(w[1][0]).is_empty():
					ids = ["ak"]
				else:
					return {}
			for have: Dictionary in p.weapons:
				if worth(have) > worth(Guns.fresh(ids[0])) * 1.3:
					return {}
			var at: Array = []
			for item: Dictionary in sim.grid.items_of("wallbuy"):
				if ids.has(item["weapon"]):
					at.append(item["id"])
			return {"kind": "gun", "items": at}
		"power":
			if not power:
				return {"kind": "power", "items": _all("power")}
		"perk":
			if p.perks.has(w[1]) or p.perks.size() >= int(me["perk_slots"]) or (not power and w[1] != "revive"):
				return {}
			if w[1] == "revive" and int(p.mem.get("bal_revives", 0)) >= 3:
				return {}
			return {"kind": "perk", "items": _all("perk", "perk", w[1])}
		"perks":
			if p.perks.size() < mini(int(w[1]), int(me["perk_slots"])):
				for id: String in Plans.PERKS:
					if not p.perks.has(id) and not _off("perk " + id):
						return _need(["perk", id])
		"wash":
			if not g.is_empty() and not g["pap"] and power:
				return {"kind": "wash", "items": _all("machine")}
		"reroll":
			if p.points > 25000 and not g.is_empty() and g["pap"] and str(g["el"]) != "":
				return {"kind": "wash", "items": _all("machine")}
		"tier", "mod":
			if g.is_empty() or not power:
				return {}
			if w[0] == "tier":
				var step: Dictionary = Progress.next_tier(g, sim.G, me)
				if step.is_empty() or int(step["to"]) > int(w[1]) or int(step["bananas"]) > p.bananas:
					return {}
				return {"kind": "tier", "items": _all("bench"), "cost": step["cost"]}
			if (g["mods"] as Array).size() < mini(int(w[1]), Guns.slots_of(g, p.stats)) and not Progress.mod_pool(g).is_empty():
				return {"kind": "mod", "items": _all("bench"), "cost": Progress.mod_cost(g, sim.G, me)}
		"box", "toy":
			var toy: bool = w[0] == "toy"
			if toy and (Plans.TOYS.has(main) or rolls >= 12) or not toy and (rolls >= int(w[1]) or not g.is_empty() and worth(g) / maxf(1.0, Guns.damage_mult(g)) > 1500.0):
				return {}
			var at: Array = []
			for b: Dictionary in sim.module("box").call("boxes"):
				if b["state"] == "idle" or int(b["by"]) == p.id:
					at.append(b["at"])
			return {"kind": "box", "items": at}
		"school", "school2", "spell", "spell2": # one spell per slot: the first of the wanted school, later whatever it lacks
			var have: int = p.spells.size() - p.spells.count("")
			if have >= (2 if str(w[0]).ends_with("2") or int(w[1]) > 1 else 1) or not p.spells.has(""):
				return {}
			var at: Array = []
			for item: Dictionary in sim.grid.items_of("altar"):
				if (str(w[1]) != "mine" or item["school"] == school) and not AbilityRules.schools_in(p.spells).has(item["school"]):
					at.append(item["id"])
			if at.size() > 1:
				at = [at[(p.id * 7 + sim.game_seed + have) % at.size()]]
			return {"kind": "school", "items": at, "cost": 2500}
		"up", "up2": # nothing is sold on top of a spell any more
			return {}
		"blip":
			var mine: Dictionary = p.schools.get("blip", {"spells": [], "ups": []})
			if not mine["ups"].has(w[1]) and AbilityRules.missing("blip", w[1], mine).is_empty():
				return _learn("blip", w[1], float(AbilityRules.tree("blip")[w[1]]["cost"]))
		"knife":
			if int(p.mem.get("bal_knives", 0)) < 2:
				return {"kind": "case", "items": _all("case")}
	return {}

func _learn(s: String, up: String, base: float) -> Dictionary:
	var at: Array = _all("tutor") if s != "blip" or true else []
	for item: Dictionary in sim.grid.items_of("altar"):
		if item["school"] == s or s == "blip":
			at.append(item["id"])
	return {"kind": "learn", "items": at, "up": up, "cost": AbilityRules.price(base, sim.G, {"price": p.prices()})}

func _all(kind: String, key: String = "", val: String = "") -> Array:
	var out: Array = []
	for item: Dictionary in sim.grid.items_of(kind):
		if key == "" or str(item.get(key, "")) == val:
			out.append(item["id"])
	return out

func _off(key: String) -> bool:
	return sim.now < float(never.get(key, -1.0))

func _stand(id: String) -> Dictionary:
	if not _nodes.has(id):
		var item: Dictionary = sim.grid.items[id]
		var at: Vector3 = item.get("stand", item["pos"])
		var got: Dictionary = ways.around(at, 1.6)
		_nodes[id] = got if not got.is_empty() else ways.around(item["pos"], 3.2)
	return _nodes[id]

## The nearest of these things, with the doors on the way.
func _find(need: Dictionary) -> Dictionary:
	var goals: Dictionary = {}
	for id: String in need["items"]:
		if _off(id) or sim.module("zombies").map.away(sim.grid.node_at(sim.grid.items[id].get("stand", sim.grid.items[id]["pos"]))):
			continue
		for n: int in _stand(id):
			goals[n] = id
	if goals.is_empty():
		return {}
	var from: int = bot.legs.here()
	if from < 0:
		return {}
	var r: Dictionary = ways.route(from, goals, 900.0)
	if r.is_empty():
		return {}
	var id: String = goals[r["goal"]]
	var item: Dictionary = sim.grid.items[id]
	var cost: int = int(need.get("cost", -1))
	if cost < 0:
		var q: Dictionary = Rules.prompt(item.merged({"id": id}), sim.G, _me(), Data.tables)
		cost = int(q.get("cost", 0))
	var out: Dictionary = {"id": id, "nodes": _stand(id), "cost": cost, "door": "", "kind": need["kind"], "up": need.get("up", "")}
	if not (r["doors"] as Array).is_empty():
		var door: String = r["doors"][0]
		out["door"] = door
		out["cost"] = Rules.cost_for(float(sim.grid.doors[door].get("cost", 0)), sim.G, _me(), "door")
		out["nodes"] = _door_nodes(door)
	return out

func _door_nodes(id: String) -> Dictionary:
	var key: String = "door:" + id
	if not _nodes.has(key):
		var got: Dictionary = {}
		for a: int in ways.n:
			for i: int in ways.gates[a].size():
				if (ways.gates[a][i] as Array).has(id):
					got[a] = true
		_nodes[key] = got
	return _nodes[key]

# ---- every tick ----
func tick() -> void:
	_cards()
	if bot.plain:
		return
	_best()
	if box_wait > sim.now:
		_at_box()
		return
	if sim.now >= look_t:
		look_t = sim.now + 1.0 + bot.rng.randf() * 0.5
		_choose()
	if place.is_empty() or p.points < int(place["cost"]) or bot.legs.helping >= 0:
		if bot.legs.goal_key.begins_with("buy"):
			bot.legs.go_to("", {})
		return
	bot.legs.go_to("buy:" + str(place["id"]) + str(place["door"]), place["nodes"])
	if bot.legs.arrived() and sim.now >= use_t:
		_buy()

func _choose() -> void:
	place = {}
	var need: Dictionary = _ammo_need()
	if need.is_empty():
		for w: Array in _wishes():
			if _off(str(w)):
				continue
			need = _need(w)
			if not need.is_empty():
				wish = w
				place = _find(need)
				if not place.is_empty():
					break
				never[str(w)] = sim.now + 20.0
	else:
		wish = ["ammo"]
		place = _find(need)
		if place.is_empty():
			never["ammo"] = sim.now + 15.0
	if place.is_empty():
		return
	for b: RefCounted in bot.team["bots"]: # one buys the door or the lever, the others save up
		if b != bot and str(place["door"]) != "" and not b.purse.place.is_empty() and b.purse.place["door"] == place["door"] and b.purse.going() and (not going() or b.p.id < p.id):
			place = {}
			look_t = sim.now + 2.0
			return

func _ammo_need() -> Dictionary:
	if _off("ammo"):
		return {}
	var g: Dictionary = gun(main)
	if g.is_empty() or bot.gun_kind(g) in ["melee", "shield", "cards"]:
		return {}
	var b: Dictionary = bot.bag(g)
	if int(b["mag"]) + int(b["reserve"]) > (bot.mag_of(g) + bot.reserve_of(g)) * 0.3:
		return {}
	var at: Array = []
	for item: Dictionary in sim.grid.items_of("wallbuy"):
		if item["weapon"] == main:
			at.append(item["id"])
	if at.is_empty() and sim.G["power"] and Progress.ammo_cost(g, sim.G, _me()) > 0: # a box gun: the bench fills it up
		return {"kind": "ammo", "items": _all("bench"), "cost": Progress.ammo_cost(g, sim.G, _me())}
	if at.is_empty(): # no more bullets for this one: whatever the wall has, when nothing else shoots
		if int(b["mag"]) + int(b["reserve"]) == 0:
			for w: Dictionary in p.weapons:
				if bot.has_ammo(w):
					return {}
			for item: Dictionary in sim.grid.items_of("wallbuy"):
				at.append(item["id"])
		if at.is_empty():
			return {}
	return {"kind": "ammo", "items": at}

func _note(what: String, cost: int) -> void:
	log.append([int(sim.G["round"]), snappedf(sim.now, 1.0), what, cost])

func _hold(id: String) -> void:
	for i: int in p.weapons.size():
		if p.weapons[i]["id"] == id and i != p.cur:
			bot.say({"t": "cur", "i": i})
	keep_t = sim.now + 1.0

## Hold the big gun I can do without, so that this is the one that goes.
func _hold_worst() -> void:
	var worst: int = -1
	var s: float = INF
	for i: int in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		if not Rules.is_handgun(w["id"]) and w["id"] != main and worth(w) < s:
			s = worth(w)
			worst = i
	if worst >= 0:
		_hold(p.weapons[worst]["id"])

func _buy() -> void:
	use_t = sim.now + 0.4
	var had: int = p.points
	var id: String = place["id"]
	if str(place["door"]) != "":
		bot.say({"t": "use", "id": place["door"]})
		_after(had, "door", str(place["door"]))
		return
	match str(place["kind"]):
		"grenades":
			bot.say({"t": "use", "id": id})
			_after(had, "grenades", id)
		"gun":
			_hold_worst()
			bot.say({"t": "use", "id": id})
			var got: String = sim.grid.items[id]["weapon"]
			if not gun(got).is_empty() and (main == "" or plan != "pistol") and worth(gun(got)) >= worth(gun(main)) * 0.8:
				main = got
			_after(had, "gun", got)
		"ammo":
			if sim.grid.items[id]["kind"] == "bench":
				_hold(main)
				bot.say({"t": "bench", "id": id, "what": "ammo"})
				_after(had, "ammo", main + " at the bench")
				return
			var gun_there: String = sim.grid.items[id]["weapon"]
			if gun_there != main:
				_hold_worst()
			bot.say({"t": "use", "id": id})
			_after(had, "ammo", gun_there)
		"perk":
			bot.say({"t": "use", "id": id})
			var perk: String = sim.grid.items[id]["perk"]
			if perk == "revive" and p.perks.has("revive"):
				p.mem["bal_revives"] = int(p.mem.get("bal_revives", 0)) + 1
			_after(had, "perk", perk)
		"wash":
			_hold(main)
			bot.say({"t": "use", "id": id})
			_after(had, "wash", main)
		"tier", "mod":
			_hold(main)
			mods = {}
			bot.say({"t": "use", "id": id})
			if place["kind"] == "tier":
				bot.say({"t": "bench", "id": id, "what": "tier"})
				_after(had, "tier", "%s %d" % [main, int(gun(main)["tier"])])
			else:
				var list: Array = mods.get("mods", [])
				if not list.is_empty():
					var i: int = _pick_mod(list)
					bot.say({"t": "bench", "id": id, "what": "mod", "i": i})
					_after(had, "mod", list[i])
				else:
					_after(had, "mod", "none")
		"school":
			bot.say({"t": "use", "id": id})
			_after(had, "school", sim.grid.items[id]["school"])
		"learn":
			bot.say({"t": "learn", "id": id, "up": place["up"]})
			_after(had, "learn", place["up"])
		"box":
			bot.say({"t": "use", "id": id})
			if p.points < had:
				rolls += 1
				box_wait = sim.now + 14.0
			_after(had, "box", "")
		"power":
			bot.say({"t": "use", "id": id})
			if sim.G["power"]:
				had += 1
			_after(had, "power", "")
		"case":
			bot.say({"t": "use", "id": id})
			if p.points < had:
				p.mem["bal_knives"] = int(p.mem.get("bal_knives", 0)) + 1
				sim.later(8.0, _collect.bind(id))
			_after(had, "case", "")

## Comes back for a knife, for gloves and for a gun that costs none of mine. Walking there again is not worth simulating.
func _collect(id: String) -> void:
	var k: Dictionary = sim.G["cases"].get(id, {})
	if k.get("s") != "wait" or int(k["by"]) != p.id or not p.alive():
		return
	if k["item"][0] != "gun" or Rules.slot_of(p.weapons, k["item"][1]) >= 0 or p.weapons.size() < p.slots():
		sim.module("crates").on_use(p, {"id": id, "kind": "case"})

func _after(had: int, kind: String, what: String) -> void:
	look_t = 0.0
	if p.points < had:
		tries = 0
		spent[kind] = int(spent.get(kind, 0)) + had - p.points
		_note(kind + " " + what, had - p.points)
		return
	tries += 1
	if tries >= 4:
		tries = 0
		never[str(wish)] = sim.now + 30.0
		never[str(place["id"])] = sim.now + 30.0
		var f: Dictionary = bot.team["meter"].failed
		f[kind + " " + what] = int(f.get(kind + " " + what, 0)) + 1

func _at_box() -> void:
	var b: Dictionary = Rules.box_at(sim.G, str(place.get("id", "")))
	if b.is_empty() or b["state"] == "idle" or int(b["by"]) != p.id:
		box_wait = 0.0
		return
	if b["state"] != "ready" or sim.now < use_t or not bot.legs.arrived():
		return
	var fresh: Dictionary = Guns.fresh(b["weapon"], int(b["tier"]))
	var best: float = 0.0
	for w: Dictionary in p.weapons:
		best = maxf(best, worth(w))
	var toy: bool = plan == "toys" and Plans.TOYS.has(fresh["id"])
	if toy or worth(fresh) > best * 1.05 or p.weapons.size() < p.slots():
		_hold_worst()
		bot.say({"t": "use", "id": place["id"]})
		if not gun(fresh["id"]).is_empty():
			if toy or plan != "pistol" and worth(fresh) > best * 1.05:
				main = fresh["id"]
			_note("took %s %d" % [fresh["id"], fresh["tier"]], 0)
	box_wait = 0.0
	look_t = 0.0

# ---- cards ----
func bench(m: Dictionary) -> void:
	mods = m

func _pick_mod(list: Array) -> int:
	if not bot.chance(float(bot.skill["smart"])):
		return bot.rng.randi() % list.size()
	var best: int = 0
	for i: int in list.size():
		if Plans.MODS.find(list[i]) < Plans.MODS.find(list[best]):
			best = i
	return best

func cards(m: Dictionary) -> void:
	card_row = m
	card_t = sim.now + 2.0 + bot.rng.randf() * 6.0

func _cards() -> void:
	if card_t < 0.0 or sim.now < card_t:
		return
	card_t = -1.0
	var list: Array = card_row["offer"]
	if list.is_empty():
		return
	_hold(main)
	var pick: int = bot.rng.randi() % list.size()
	if card_row.get("ability", false):
		for i: int in list.size():
			if Data.row("spells", list[i]).school == school:
				pick = i
	elif bot.chance(float(bot.skill["smart"])):
		for i: int in list.size():
			if float(Plans.GLOW.get(list[i], 1.0)) > float(Plans.GLOW.get(list[pick], 1.0)):
				pick = i
	bot.say({"t": "glow", "i": pick})
	_note(("ability " if card_row.get("ability", false) else "glow ") + str(list[pick]), 0)
