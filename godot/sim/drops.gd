extends SimModule
## Power-ups on the floor: what a kill drops, picking them up and what each one does.
## Port of dropAt / powerup and the drop part of kill() in ../server/game.js.

var data: Dictionary
var round_drops: int = 0
var _bag: Array = []

func setup() -> void:
	data = Data.tables

func _cfg() -> Dictionary:
	return data.get("economy", {}).get("drops", {})

func reset(_phase: String) -> void:
	_bag.clear()
	round_drops = 0
	sim.G["drops"] = []
	sim.G["bananas_taken"] = {}

func on_round_start(_n: int) -> void:
	round_drops = 0

func drop_at(kind: String, pos: Vector3) -> void:
	var life: float = float(_cfg().get("life_banana", 120.0) if kind == "banana" else _cfg().get("life", 26.0))
	var longest: float = 1.0
	for p: SimPlayer in sim.active(): # one magnet in the team and everybody's drops lie longer
		longest = maxf(longest, p.stats.value("drop_life", 1.0))
	var at := Vector3(pos.x, sim.grid.floor_at(pos), pos.z)
	sim.G["drops"].append({"id": sim.new_id(), "kind": kind, "pos": at, "t": life * longest})
	sim.touch_state()

## The same, thrown: it flies from `from` for `air` seconds and nobody can take it before it lands. Its time starts on the floor.
## `extra` goes into the row. Kinds that only come this way: "points" {n} and "gun" {w, tier, for: only this player may take it}.
func toss(kind: String, from: Vector3, to: Vector3, air: float, extra: Dictionary = {}) -> void:
	drop_at(kind, to)
	(sim.G["drops"][-1] as Dictionary).merge(extra.merged({"from": from, "fly": air, "air": air}), true)

func tick(dt: float) -> void:
	var drops: Array = sim.G["drops"]
	for i: int in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		if float(d.get("air", 0.0)) > 0.0:
			d["air"] = maxf(0.0, float(d["air"]) - dt)
			if d["air"] == 0.0 and d["kind"] == "gun": # from now on F takes it
				sim.touch_state()
			continue
		d["t"] = float(d["t"]) - dt
		var by: SimPlayer = null if d["kind"] == "gun" else _picker(d["pos"]) # a gun waits for F, on_message()
		if by == null and float(d["t"]) > 0.0:
			continue
		drops.remove_at(i)
		sim.touch_state()
		if by == null:
			continue
		match str(d["kind"]):
			"points":
				sim.ev("loot", {"pid": by.id, "kind": "points", "n": int(d["n"]), "pos": d["pos"]})
				sim.points(by, int(d["n"]), "bonus", true)
			_:
				collect(str(d["kind"]), by)

## F on a gun that lies on the floor: use{id: "gun:<drop id>"}. It takes the place Rules.floor_gun() named, the old one is gone: laid down it would come back with full ammo.
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "use" or not m.get("id") is String or not str(m["id"]).begins_with("gun:"):
		return false
	if sim.G["phase"] != "play" or not p.alive():
		return true
	var reach: float = float(data.get("economy", {}).get("use", {}).get("reach", 4.2))
	var drops: Array = sim.G["drops"]
	for i: int in drops.size():
		var d: Dictionary = drops[i]
		if d["kind"] != "gun" or "gun:%d" % int(d["id"]) != m["id"] or float(d.get("air", 0.0)) > 0.0 or int(d.get("for", p.id)) != p.id:
			continue
		var at: Vector3 = d["pos"]
		if Vector2(at.x - p.pos.x, at.z - p.pos.z).length() <= reach and absf(at.y - p.pos.y) < float(_cfg().get("height", 2.2)):
			if d.w == "cards" and Rules.slot_of(p.weapons, "cards") >= 0:
				return true # no refill, keep both trays intact
			drops.remove_at(i)
			sim.ev("loot", {"pid": p.id, "kind": "gun", "w": d["w"], "tier": d["tier"], "pap": d.get("pap", false), "pos": at})
			sim.module("players").call("give_weapon", p, str(d["w"]), int(d["tier"]), -1, int(d["id"]))
			sim.touch_state()
		break
	return true

func _picker(at: Vector3) -> SimPlayer:
	var base: float = float(_cfg().get("reach", 1.7))
	var height: float = float(_cfg().get("height", 2.2))
	for p: SimPlayer in sim.standing():
		var reach: float = p.stats.value("pickup_radius", base)
		var dx: float = p.pos.x - at.x
		var dz: float = p.pos.z - at.z
		if dx * dx + dz * dz < reach * reach and absf(p.pos.y - at.y) < height:
			return p
	return null

func on_kill(z: Zom, p: SimPlayer, h: Hit) -> void:
	if z.ty == "boss" or z.ty == "heart" or (h != null and h.quiet) or sim.hold_rounds:
		return
	var cfg: Dictionary = _cfg()
	if (cfg.get("banana_from", Hit.NONE) as Array).has(z.ty):
		drop_at("banana", _landing(z))
	if z.ty == "llama": # it bursts into its own loot
		return
	if sim.zombies.is_empty() and sim.G.get("special") == "hound":
		var rounds: SimModule = sim.module("rounds")
		var waiting: Variant = rounds.get("queue") if rounds != null else null
		if waiting == null or (waiting as Array).is_empty():
			drop_at("maxammo", _landing(z))
			return
	if round_drops < int(cfg.get("per_round", 4)) and sim.chance(float(cfg.get("chance_brute" if z.ty == "brute" else "chance", 0.03))):
		round_drops += 1
		drop_at(_from_bag(), _landing(z))

## Killed outside a window: the drop lands on the inside, where somebody can reach it.
func _landing(z: Zom) -> Vector3:
	var tube: SlidePath = SlidePath.of(sim.grid, z.pos)
	if tube != null: # washed out at the bottom
		return tube.foot_at
	if z.win.is_empty():
		return z.pos
	var inside: Variant = z.win.get("into") # the window row of the map
	return WorldState.vec(inside) if inside != null else z.pos

## Every power-up once before any repeats.
func _from_bag() -> String:
	if _bag.is_empty():
		var powerups: Dictionary = data.get("powerups", {})
		_bag = powerups.keys().filter(func(k: String) -> bool: return powerups[k].get("in_bag", false))
	if _bag.is_empty():
		return "maxammo"
	return str(_bag.pop_at(sim.rng.randi() % _bag.size()))

func collect(kind: String, p: SimPlayer) -> void:
	sim.ev("powerup", {"kind": kind, "by": p.id}) # other modules hear it through on_event
	var row: Dictionary = data.get("powerups", {}).get(kind, {})
	var seconds: float = float(row.get("dur", 0.0))
	if kind == "firesale":
		var box: SimModule = sim.module("box")
		if box != null:
			box.call("start_fire_sale", seconds)
	elif seconds > 0.0:
		sim.start_fx(kind, seconds)
	match kind:
		"crate":
			sim.points(p, int(row.get("points", 750)), "bonus", true)
		"banana":
			p.bananas += 1
		"maxammo":
			for q: SimPlayer in sim.active():
				if q.mem.has("pouch"):
					sim.module("shop").call("refill", q)
				sim.ev("ammo", {"pid": q.id, "slot": "all"})
		"carpenter":
			_carpenter(p)
		"nuke":
			_nuke(p)
	sim.touch_state()

func _points(key: String, fallback: int) -> int:
	return int(data.get("economy", {}).get("points", {}).get(key, fallback))

func _carpenter(p: SimPlayer) -> void:
	var full: int = int(data.get("economy", {}).get("board", {}).get("max", 6))
	for id: String in sim.grid.windows:
		if int(sim.G["boards"].get(id, full)) < full:
			sim.G["boards"][id] = full
			sim.ev("board", {"id": id, "n": full, "by": p.id})
	for q: SimPlayer in sim.active():
		sim.points(q, _points("carpenter", 200), "carpenter")

## Small ones die, big ones lose a slice. The last hound of a hound round still drops its ammo.
func _nuke(p: SimPlayer) -> void:
	var quiet: bool = str(sim.G.get("special", "")) != "hound"
	for z: Zom in sim.zombies.values():
		if z.gone:
			continue
		if z.big:
			sim.hit(Hit.make(z, null, z.max_hp * 0.04, ["explosive"], "nuke"))
		else:
			var h: Hit = Hit.make(z, p, z.hp, ["explosive"], "nuke")
			h.quiet = quiet
			sim.kill(z, p, h)
	for q: SimPlayer in sim.active():
		sim.points(q, _points("nuke", 400), "nuke")

## A Golden Banana lying somewhere on the map.
func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "banana":
		return false
	sim.G["bananas_taken"][str(item["id"])] = true
	p.bananas += 1
	sim.ev("banana", {"pid": p.id, "id": item["id"]})
	return true

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("cmd", "")) != "drop" or not m.get("kind") is String:
		return false
	drop_at(m["kind"], p.pos)
	return true
