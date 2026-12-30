extends SimModule
## A gun as a gift. Room in the hands: it goes straight in. Full hands: it lies on the floor next to you, F swaps it for the gun in your hand
## (Rules.floor_gun says which), walking on keeps what you have. Only the one it is `for` can take it (sim/drops.gd).

## True = it is in the hands now.
func offer(p: SimPlayer, weapon: String, seconds: float = 60.0, tier: int = -1) -> bool:
	if Rules.slot_of(p.weapons, weapon) >= 0 or p.weapons.size() < p.slots():
		sim.give_weapon(p, weapon, tier)
		return true
	sim.module("drops").call("toss", "gun", p.pos + Vector3.UP * 1.2, _spot(p, p.pos), 0.45,
		{"w": weapon, "tier": maxi(tier, Guns.native_tier(weapon)), "for": p.id, "t": seconds})
	return false

## Within reach and in view: a step or so ahead, else beside, else behind, else under the feet.
func _spot(p: SimPlayer, from: Vector3) -> Vector3:
	for reach: float in [1.5, 1.0]:
		for turn: float in [0.0, 0.6, -0.6, 1.3, -1.3, 2.2, -2.2, PI]:
			var at: Vector3 = from + Vector3(-sin(p.yaw + turn), 0.0, -cos(p.yaw + turn)) * reach
			at.y = sim.grid.floor_at(at + Vector3.UP * 0.1)
			if absf(at.y - from.y) < 1.0 and AbilityRules.stands(sim.grid, at):
				return at
	return from

## Brought somewhere else while it lies there (the boss is dead, everybody goes up): it comes along.
func on_teleport(p: SimPlayer, to: Vector3) -> void:
	for d: Dictionary in sim.G["drops"]:
		if int(d.get("for", 0)) == p.id and d["kind"] == "gun" and (d["pos"] as Vector3).distance_to(to) > float(Data.row("economy", "offers")["follow"]):
			d["pos"] = _spot(p, to)
			sim.touch_state()
