class_name MagicRig
extends SimRig
## SimRig with schools: gives players spells and upgrades, casts for them.

var rh: float

func _init(players: int = 1, map: Dictionary = {}) -> void:
	super(players, map)
	rh = Hooks.rh(sim)
	for q: SimPlayer in sim.players.values():
		q.god = false

## All spells of a school, the old ones too, and these upgrades. No prices, no conditions.
func learn(q: SimPlayer, school: String, ups: Array = []) -> void:
	var row: Dictionary = Data.row("schools", school)
	var spells: Array = [] if school == "blip" else (row["spells"] as Array) + (row.get("old", []) as Array)
	for up: String in ups:
		var gives: String = str(AbilityRules.tree(school)[up].get("gives", ""))
		if gives != "":
			spells.append(gives)
	q.schools[school] = {"ups": ups.duplicate()} # what the altars once sold still works, it is only not for sale
	for id: String in spells:
		if not q.spells.has(id):
			q.spells.append(id)
	sim.refresh_stats(q)

## Gives a glow-up without its card: one of the `with` rows of the spell.
func trick(q: SimPlayer, spell: String, name: String) -> void:
	(q.stats._add.get_or_add("spell_trick", []) as Array).append([spell + "." + name, 1.0])
	q.stats._cache = {}

func magic() -> Abilities:
	return sim.module("abilities")

func eye(q: SimPlayer) -> Vector3:
	return SpellKit.eye(q)

## Presses the button, aimed at a point. more: a, at, id.
func cast(q: SimPlayer, spell: String, to: Vector3, more: Dictionary = {}) -> void:
	var o: Vector3 = eye(q)
	q.yaw = atan2(o.x - to.x, o.z - to.z)
	sim.message(q, {"t": "cast", "spell": spell, "a": "press", "o": o, "d": (to - o).normalized()}.merged(more, true))

## At a zombie's chest.
func at_zom(q: SimPlayer, spell: String, z: Zom) -> void:
	cast(q, spell, z.chest(), {"id": z.id})

## At a place on the floor.
func on_spot(q: SimPlayer, spell: String, to: Vector3) -> void:
	cast(q, spell, to, {"at": to})

## The key stays down for so long, ten times a second as the client says it.
func hold(q: SimPlayer, spell: String, secs: float, to: Vector3 = Vector3.INF) -> void:
	var t: float = 0.0
	while t < secs - 0.001:
		var o: Vector3 = eye(q)
		var d: Vector3 = (to - o).normalized() if to.is_finite() else AbilityRules.look(q.yaw, 0.0)
		sim.message(q, {"t": "cast", "spell": spell, "a": "hold", "o": o, "d": d})
		run(0.1)
		t += 0.1

func let_go(q: SimPlayer, spell: String, to: Vector3 = Vector3.INF) -> void:
	var o: Vector3 = eye(q)
	sim.message(q, {"t": "cast", "spell": spell, "a": "release", "o": o, "d": (to - o).normalized() if to.is_finite() else AbilityRules.look(q.yaw, 0.0)})

## Full mana, no cooldowns.
func rest(q: SimPlayer) -> void:
	q.mem.erase("magic")

## Everybody gets this much health, so nothing dies and damage can be read.
func tank(at_: Vector3, ty: String = "walker") -> Zom:
	return dummy(at_, 1.0e7, ty)

## Health lost so far, in walker healths.
func lost(z: Zom) -> float:
	return (z.max_hp - z.hp) / rh

func st(z: Zom, id: String) -> bool:
	return sim.status.call("has", z, id)

func surf(pos: Vector3, kind: String) -> SurfacePatch:
	return sim.surfaces.call("kind_at", pos, kind)

func lay(kind: String, pos: Vector3, q: SimPlayer, r: float = 2.0) -> SurfacePatch:
	return sim.surfaces.call("add", kind, pos, {"by": q, "r": r})

func air(q: SimPlayer, on: bool) -> void:
	q.flags = int(E.F["AIR"]) if on else 0
