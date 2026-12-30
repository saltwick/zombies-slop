class_name WorldState
extends RefCounted
## The `g` message: a fresh G for a new game, and G plus one row per player as the clients see it.

## G for a new game or the lobby. Modules fill their own keys in reset().
static func fresh(sim: Sim, phase: String) -> Dictionary:
	return {
		"phase": phase, "map": sim.map_id, "difficulty": sim.difficulty, "seed": sim.game_seed,
		"round": 0, "left": 0, "inter": 0.0, "special": null,
		"power": false, "doors": {}, "boards": {}, "fireSale": false, "sale": {}, "box": {}, "portal": {"cd": 0.0, "inside": 0.0},
		"goose": 0, "ducks": [], "chair": null, "runes": [], "quest": {}, "boss": null, "drops": [],
		"fx": {"insta": 0.0, "double": 0.0, "zoomies": 0.0, "time": 0.0},
		"layout": layout_picks(sim),
	}

static func layout_picks(sim: Sim) -> Dictionary:
	if sim.layout == null:
		return {}
	return {"seed": sim.layout.seed, "picks": sim.layout.picks.duplicate(true)}

## A deep copy: the sim thread keeps the original.
static func build(sim: Sim) -> Dictionary:
	var g: Dictionary = sim.G.duplicate(true)
	g["t"] = "g"
	g["inter"] = snappedf(float(g["inter"]), 0.1)
	for k: String in g["fx"]:
		g["fx"][k] = snappedf(float(g["fx"][k]), 0.1)
	var rows: Array = []
	for p: SimPlayer in sim.active():
		rows.append(player_row(sim, p))
	g["players"] = rows
	for m: SimModule in sim.modules:
		m.world_state(g)
	return g

static func player_row(sim: Sim, p: SimPlayer) -> Dictionary:
	var row: Dictionary = {
		"id": p.id, "name": p.name, "color": p.color, "bot": p.bot, "points": p.points, "kills": p.kills, "heads": p.heads, "downs": p.downs, "revives": p.revives,
		"hp": ceili(p.hp), "maxHp": roundi(p.max_hp), "down": p.down, "dead": p.dead, "bleed": snappedf(p.bleed, 0.1), "rev": snappedf(p.rev, 0.01), "ping": p.ping,
		"perks": p.perks.duplicate(), "weapons": p.weapons.duplicate(true), "cur": p.cur, "lately": p.lately.duplicate(),
		"knife": p.knife, "gloves": p.gloves, "kout": p.kout and not p.down, "glow": p.glow.duplicate(), "schools": p.schools.duplicate(true), "spells": p.spells.duplicate(), "bought": p.bought.duplicate(), "bananas": p.bananas,
		"fx": p.stats.sources.duplicate(), "slots": p.slots(),
	}
	for m: SimModule in sim.modules:
		m.player_row(p, row)
	return row

## Vector3 from the forms map files use: Vector3, [x, y, z] or {x, y, z}.
static func vec(v: Variant) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	if v is Dictionary:
		return Vector3(float(v.get("x", 0.0)), float(v.get("y", 0.0)), float(v.get("z", 0.0)))
	return Vector3.ZERO
