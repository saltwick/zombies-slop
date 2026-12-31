extends SimModule
## Pressing F, and what this file sells itself: doors, window boards, wall guns and ammo, the power switch.
## Port of onUse in ../server/game.js. For every interactable: distance, then Rules.prompt, then the first module
## whose on_use returns true. The price is taken HERE afterwards, so no module charges for a `use` itself.

var data: Dictionary

func setup() -> void:
	data = Data.tables

func reset(_phase: String) -> void:
	var G: Dictionary = sim.G
	G["power"] = bool(sim.grid.flags.get("power_on", false))
	var doors: Dictionary = {}
	for id: String in sim.grid.doors:
		if sim.grid.open.get(id, false): # the layout roll may start a door open
			doors[id] = true
	G["doors"] = doors
	var boards: Dictionary = {}
	for id: String in sim.grid.windows:
		boards[id] = int(_cfg("board").get("max", 6))
	G["boards"] = boards
	_reprice()

func on_round_start(_n: int) -> void:
	_reprice()
	for p: SimPlayer in sim.players.values():
		_mem(p)["board_pts"] = 0
		var bonus: int = int(p.stats.ask("grenades", 0.0))
		if bonus > 0:
			p.mem.grenades = mini(_max(p), int(p.mem.get("grenades", 0)) + bonus)

func _reprice() -> void:
	var mul: float = float(sim.diff.call("price", maxi(1, int(sim.G.get("round", 1))))) if sim.diff != null else 1.0
	sim.G["price_mul"] = mul * float(sim.grid.flags.get("price_mul", 1.0)) # a house rule may raise all prices

func _cfg(key: String) -> Dictionary:
	return data.get("economy", {}).get(key, {})

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("shop", {"use_t": 0.0, "board_t": 0.0, "board_pts": 0})

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "use":
		return false
	var id: Variant = m.get("id")
	if not id is String or sim.G.get("phase") != "play":
		return true
	return use(p, id)

## False = the id is none of ours (a rune, say), let another module have the message.
func use(p: SimPlayer, id: String) -> bool:
	if p.down or p.dead:
		return true
	if sim.grid.windows.has(id):
		_repair(p, id, sim.grid.windows[id])
		return true
	var item: Dictionary = sim.grid.items.get(id, {})
	var door: bool = item.is_empty()
	if door:
		if not sim.grid.doors.has(id):
			return false
		item = sim.grid.doors[id]
	var mem: Dictionary = _mem(p)
	if sim.now < float(mem["use_t"]):
		return true
	mem["use_t"] = sim.now + float(_cfg("use").get("cooldown", 0.15))
	var it: Dictionary = item.duplicate()
	it["id"] = id
	if door:
		it["kind"] = "door"
		it["label"] = sim.grid.door_destination(item, p.pos)
		if _far_from_door(p, item):
			return true
	elif _far(p, WorldState.vec(item.get("pos", item)), float(_cfg("use").get("reach", 4.2))):
		return true
	var q: Dictionary = Rules.prompt(it, sim.G, row_of(p), data)
	if q.is_empty():
		return true
	if not q["ok"]:
		sim.toast(p, "prompt_poor" if p.points < int(q["cost"]) else str(q["key"]), q["vars"])
		return true
	if float(q.get("hold", 0.0)) > 0.0 and str(p.mem.get("held", "")) != id: # sim/hold_use.gd calls again when F was held long enough
		return true
	it["price"] = int(q["cost"])
	for m: SimModule in sim.modules:
		if m.on_use(p, it):
			sim.pay(p, int(q["cost"]), "pull" if q.get("flat", false) else "spend")
			sim.touch_state()
			break
	return true

## The player as Rules sees it: the same fields the client gets in its `g` row.
func row_of(p: SimPlayer) -> Dictionary:
	var row: Dictionary = {
		"id": p.id, "points": p.points, "weapons": p.weapons, "cur": p.cur, "lately": p.lately, "perks": p.perks,
		"schools": p.schools, "spells": p.spells, "bought": p.bought, "knife": p.knife, "gloves": p.gloves, "slots": p.slots(),
		"price": p.prices(), "perk_slots": int(p.stats.ask("perk_slots", 5)), "spell_slots": AbilityRules.slots(p.stats), "glow": p.glow, "bananas": p.bananas,
	}
	player_row(p, row)
	return row

func player_row(p: SimPlayer, row: Dictionary) -> void:
	row.grenades = int(p.mem.get("grenades", 0))
	row.grenade_max = _max(p)

func _max(p: SimPlayer) -> int:
	return int(Data.row("combat", "grenade").max) + int(p.stats.ask("grenades", 0.0))

func refill(p: SimPlayer) -> void:
	p.mem.grenades = _max(p)
	sim.touch_state()

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "grenades":
		return false
	refill(p)
	return true

func _far(p: SimPlayer, at: Vector3, reach: float) -> bool:
	return Vector2(at.x - p.pos.x, at.z - p.pos.z).length() > reach or absf(at.y - p.pos.y) > float(_cfg("use").get("height", 3.2))

## Doors are wide: measure to the nearest point of the doorway (row.size = its extents), not to its middle.
func _far_from_door(p: SimPlayer, door: Dictionary) -> bool:
	var at: Vector3 = WorldState.vec(door.get("pos", door))
	var size: Vector3 = WorldState.vec(door.get("size", Vector3.ZERO))
	var dx: float = maxf(0.0, absf(p.pos.x - at.x) - size.x * 0.5)
	var dz: float = maxf(0.0, absf(p.pos.z - at.z) - size.z * 0.5)
	return Vector2(dx, dz).length() > float(_cfg("use").get("reach", 4.2)) or absf(at.y - p.pos.y) > float(_cfg("use").get("height", 3.2))

func _repair(p: SimPlayer, id: String, window: Dictionary) -> void:
	var cfg: Dictionary = _cfg("board")
	var mem: Dictionary = _mem(p)
	var n: int = int(sim.G["boards"].get(id, cfg.get("max", 6)))
	if sim.now < float(mem["board_t"]) or n >= int(cfg.get("max", 6)):
		return
	if _far(p, WorldState.vec(window.get("pos", window)), float(cfg.get("reach", 4.2))):
		return
	mem["board_t"] = sim.now + float(cfg.get("cooldown", 0.5))
	sim.G["boards"][id] = n + 1
	sim.ev("board", {"id": id, "n": n + 1, "by": p.id})
	sim.touch_state()
	if int(mem["board_pts"]) < int(cfg.get("per_round_cap", 400)):
		var pts: int = int(data.get("economy", {}).get("points", {}).get("board", 10))
		mem["board_pts"] = int(mem["board_pts"]) + pts
		sim.points(p, pts, "board")

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	var id: String = str(item["id"])
	match str(item.get("kind", "")):
		"door":
			sim.G["doors"][id] = true
			sim.grid.set_open(id)
			sim.nav.refresh()
			sim.ev("door", {"id": id, "by": p.id})
		"grenades":
			p.mem.pouch = true
			refill(p)
			sim.ev("buy", {"pid": p.id, "what": "grenades", "kind": "grenades"})
		"wallbuy":
			var weapon: String = str(item["weapon"])
			var own: int = Rules.slot_of(p.weapons, weapon)
			sim.ev("buy", {"pid": p.id, "what": weapon, "kind": "wallbuy"})
			if own >= 0:
				sim.ev("ammo", {"pid": p.id, "slot": own})
			else:
				sim.give_weapon(p, weapon)
		"power":
			sim.G["power"] = true
			sim.ev("poweron", {"by": p.id})
		_:
			return false
	return true
