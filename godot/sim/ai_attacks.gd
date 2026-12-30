class_name AiAttacks
extends RefCounted
## Attacks that more than one kind of zombie uses. All announce themselves first and land later.

const SPIT: PackedStringArray = ["zombie", "spit"]
const SLAM: PackedStringArray = ["zombie", "slam"]

## Feet close to the ground right now. In the air or on something = false.
static func grounded(sim: Sim, p: SimPlayer, h: float) -> bool:
	return p.pos.y - sim.grid.floor_at(p.pos) < h

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## A circle on the floor that hits whoever still stands in it after `wait`. Event slam{pos, r, dur}.
static func slam(sim: Sim, at: Vector3, r: float, wait: float, dmg: float, owner: Zom = null, rain: bool = false) -> void:
	var pos := Vector3(at.x, sim.grid.floor_at(at), at.z)
	sim.ev("slam", {"pos": pos, "r": r, "t": wait, "rain": rain})
	sim.later(wait, func() -> void:
		if owner != null and owner.gone:
			return
		for p: SimPlayer in sim.standing().duplicate():
			var k: float = flat(p.pos, pos)
			if k < r and absf(p.pos.y - pos.y) < 3.0 and grounded(sim, p, 1.2):
				sim.damage_player(p, dmg * (1.0 - 0.35 * k / r), pos, SLAM))

## A blob that flies to a spot and hurts whoever still stands there. Event spit{from, to, dur, id}.
static func spit(sim: Sim, z: Zom, at: Vector3, dmg: float, mouth: float = -1.0, r: float = -1.0) -> void:
	var s: Dictionary = Data.t("ai")["spit"]
	if mouth < 0.0:
		mouth = float(s["mouth"])
	if r < 0.0:
		r = float(s["radius"])
	var t: float = clampf(flat(at, z.pos) / float(s["speed"]), float(s["t_min"]), float(s["t_max"]))
	var from: Vector3 = z.pos + Vector3(0.0, mouth, 0.0)
	sim.ev("spit", {"from": from, "to": at, "t": t, "id": z.id})
	sim.later(t, func() -> void:
		var magic: Abilities = sim.module("abilities") as Abilities
		for p: SimPlayer in sim.standing().duplicate():
			if flat(p.pos, at) < r and absf(p.pos.y - at.y) < 2.0 and not (magic != null and magic.stops(from, p, dmg)):
				sim.damage_player(p, dmg, at, SPIT))
