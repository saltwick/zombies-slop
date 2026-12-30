extends SimModule
## The mystery box: roll, take, moving on after too many uses, fire sale boxes, and the tier the gun comes in.
## Port of useBox / boxStep in ../server/game.js. G.box = the real one, G.sale = extra spots: fire sale boxes
## (extra: true, they leave again) and the permanent second box of the double box house rule.

var data: Dictionary
var uses: int = 0
var _hidden: Dictionary = {}   # spot id -> what the roll will show. Not in G: the clients must not see it early

func setup() -> void:
	data = Data.tables

func _cfg() -> Dictionary:
	return data.get("economy", {}).get("box", {})

func spots() -> Array:
	var out: Array = []
	for id: String in sim.grid.items:
		if str(sim.grid.items[id].get("kind", "")) == "box":
			out.append(id)
	out.sort()
	return out

func reset(_phase: String) -> void:
	uses = 0
	_hidden.clear()
	var start: Array = sim.grid.map.get("start_boxes", sim.grid.map.get("startBoxes", []))
	if start.is_empty():
		start = spots()
	var at: Variant = sim.pick(start)
	sim.G["box"] = _fresh(str(at) if at != null else "")
	sim.G["sale"] = {}
	sim.G["fireSale"] = false
	var others: Array = spots().filter(func(id: String) -> bool: return id != str(sim.G["box"]["at"]))
	for i: int in mini(others.size(), roundi(float(sim.grid.flags.get("boxes_mul", 1.0))) - 1):
		var id: String = str(others.pop_at(sim.rng.randi() % others.size()))
		sim.G["sale"][id] = _fresh(id)
	_solid()

## The grid knows where a claw machine stands. Whoever is in its way when it lands is put next to it.
func _solid() -> void:
	for id: String in sim.grid.show_boxes(sim.G):
		var at: Vector3 = sim.grid.items[id]["pos"]
		for p: SimPlayer in sim.players.values():
			if p.pos.distance_to(at) < 3.0 and sim.grid.blocked(p.pos, 0.35):
				sim.teleport(p, sim.grid.free_spot(p.pos, 0.42), p.yaw)
		for z: Zom in sim.zombies.values():
			if z.pos.distance_to(at) < 3.0 and sim.grid.blocked(z.pos, 0.35):
				z.pos = sim.grid.free_spot(z.pos, 0.42)
				z.ok_pos = z.pos

func _fresh(at: String) -> Dictionary:
	return {"at": at, "state": "idle", "weapon": "", "tier": 0, "by": 0, "t": 0.0}

func boxes() -> Array:
	return [sim.G["box"]] + (sim.G["sale"] as Dictionary).values()

## Everything a box says to the clients goes through here.
func _announce(b: Dictionary) -> void:
	_solid()
	sim.ev("box", {"state": b["state"], "at": b["at"], "by": b["by"], "weapon": b["weapon"], "tier": b["tier"]})
	sim.touch_state()

## Back to closed, and a sale box goes away once the sale is over.
func empty(b: Dictionary) -> void:
	b["state"] = "idle"
	b["weapon"] = ""
	b["tier"] = 0
	b["by"] = 0
	b["t"] = 0.0
	_sale_over(b)

func _sale_over(b: Dictionary) -> void:
	if b.get("extra", false) and b["state"] == "idle" and not sim.G["fireSale"]:
		(sim.G["sale"] as Dictionary).erase(b["at"])

func start_fire_sale(seconds: float) -> void:
	sim.start_fx("firesale", seconds)
	sim.G["fireSale"] = true
	for id: String in spots():
		if id != str(sim.G["box"]["at"]) and not sim.G["sale"].has(id):
			var b: Dictionary = _fresh(id)
			b["extra"] = true
			sim.G["sale"][id] = b
	_solid()

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "box":
		return false
	var b: Dictionary = Rules.box_at(sim.G, str(item["id"]))
	if b.is_empty():
		return false
	if b["state"] == "ready" and int(b["by"]) == p.id:
		var weapon: String = str(b["weapon"])
		var tier: int = int(b["tier"])
		empty(b)
		sim.ev("buy", {"pid": p.id, "what": weapon, "kind": "box"})
		sim.give_weapon(p, weapon, tier) # full hands: it replaces the gun you hold
	elif b["state"] == "idle":
		_roll(p, b, int(item.get("price", 0)))
	else:
		return false
	_announce(b)
	return true

func _roll(p: SimPlayer, b: Dictionary, paid: int) -> void:
	var cfg: Dictionary = _cfg()
	var sale: bool = sim.G["fireSale"]
	if not sale:
		uses += 1
	var safe: int = int(cfg.get("safe_uses", 4))
	var step: float = float(cfg.get("move_step", 0.25)) * float(sim.grid.flags.get("box_move_mul", 1.0))
	var moves: bool = not sale and uses > safe and sim.chance((uses - safe) * step)
	b["state"] = "roll"
	b["by"] = p.id
	b["t"] = float(cfg.get("roll_time", 4.0))
	b["weapon"] = ""
	var weapon: String = roll_weapon(p)
	_hidden[b["at"]] = {"moves": moves, "paid": paid, "weapon": weapon, "tier": roll_tier(p, weapon)}
	sim.ev("buy", {"pid": p.id, "what": "box", "kind": "box"})

## Weighted by `box` in weapons.json, never a gun you already hold.
func roll_weapon(p: SimPlayer) -> String:
	var weapons: Dictionary = data.get("weapons", {})
	var pool: Dictionary = {}
	for id: String in weapons:
		if float(weapons[id].get("box", 0.0)) > 0.0 and Rules.slot_of(p.weapons, id) < 0:
			pool[id] = weapons[id]["box"]
	if pool.has("cards"):
		pool.erase("cards")
		if sim.module("cards") and sim.rng.randi_range(1, int(Data.row("card_rules", "deck").odds)) == 1:
			return "cards"
	var got: Variant = sim.weighted(pool)
	return "pistol" if got == null else str(got)

## Native tier, sometimes +1 to +3. The odds grow with the round, and each point of the `luck` stat (and of `more`) adds box.luck_bonus of them.
func roll_tier(p: SimPlayer, weapon: String, more: float = 0.0) -> int:
	var cfg: Dictionary = _cfg()
	var plus: Array = [0.0, 0.0, 0.0]
	for row: Dictionary in cfg.get("tier_bonus", []):
		if int(row["from"]) <= maxi(1, int(sim.G["round"])):
			plus = row["plus"]
	var luck: float = 1.0 + (maxf(0.0, p.stats.value("luck", 0.0)) + more) * float(cfg.get("luck_bonus", 0.5))
	var t: float = sim.rng.randf()
	var bonus: int = 0
	var share: float = 0.0
	for n: int in [3, 2, 1]:
		share += float(plus[n - 1]) * luck
		if t < share:
			bonus = n
			break
	var native: int = Guns.native_tier(weapon)
	var cap: int = maxi(native, E.TIERS.find(str(cfg.get("tier_max", "unreal"))))
	return mini(native + bonus, cap)

func tick(dt: float) -> void:
	if sim.G["fireSale"] and not sim.fx_on("firesale"):
		sim.G["fireSale"] = false
		for b: Dictionary in (sim.G["sale"] as Dictionary).values():
			if b["state"] == "idle": # boxes in use finish first
				_sale_over(b)
		_solid()
		sim.touch_state()
	for b: Dictionary in boxes():
		_step(b, dt)

func _step(b: Dictionary, dt: float) -> void:
	if b["state"] == "idle":
		return
	if b["state"] == "ready":
		var owner: SimPlayer = sim.players.get(int(b["by"]))
		if owner == null or not owner.online:
			b["t"] = minf(b["t"], 1.0)
	b["t"] = float(b["t"]) - dt
	if float(b["t"]) > 0.0:
		return
	match str(b["state"]):
		"roll":
			var roll: Dictionary = _hidden.get(b["at"], {})
			_hidden.erase(b["at"])
			if roll.get("moves", false):
				b["state"] = "moving"
				b["t"] = float(_cfg().get("move_time", 5.0))
				var p: SimPlayer = sim.players.get(int(b["by"]))
				if p != null:
					sim.points(p, int(roll["paid"]), "refund", true)
			else:
				b["state"] = "ready"
				b["t"] = float(_cfg().get("take_time", 10.0))
				b["weapon"] = roll.get("weapon", "pistol")
				b["tier"] = roll.get("tier", 0)
		"moving":
			_move(b)
		_:
			empty(b)
	_sale_over(b)
	_announce(b)

func _move(b: Dictionary) -> void:
	var sale: Dictionary = sim.G["sale"]
	var from: String = str(b["at"])
	var free: Array = spots().filter(func(id: String) -> bool:
		if id == from or id == str(sim.G["box"]["at"]):
			return false
		return not sale.has(id) or (sale[id].get("extra", false) and sale[id]["state"] == "idle"))
	if not free.is_empty():
		var to: String = str(sim.pick(free))
		sale.erase(to)
		if is_same(b, sale.get(from)): # the second box is filed under its spot
			sale.erase(from)
			sale[to] = b
		b["at"] = to
	b["state"] = "idle"
	b["by"] = 0
	b["t"] = 0.0
	uses = 0
