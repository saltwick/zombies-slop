class_name NoodleReach
extends RefCounted
## What a noodle fist can reach: the same rules the server uses (core/gum_rules.gd), asked with the zombies as I see them.

## Zombies this move reaches right now, nearest first.
static func find(ctx, cfg: Dictionary, move: String, o: Vector3, d: Vector3) -> Array[ZView]:
	var list: Array[ZView] = []
	var rule: Dictionary = cfg[move]
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		if z.pos.distance_squared_to(o) > pow(float(rule["range"]) + 4.0, 2.0) or z.state == E.ZS.SPAWN:
			continue
		var h: float = z.height * (float(cfg["rules"]["tiny"]) if z.status & 128 else 1.0)
		if GumRules.in_reach(move, o, d, z.pos, z.radius, h) and (not ctx.grid is MapGrid or GumRules.sees(ctx.grid, o, z.pos, z.radius, h)):
			list.append(z)
	list.sort_custom(func(a: ZView, b: ZView) -> bool: return a.pos.distance_squared_to(o) < b.pos.distance_squared_to(o))
	return list.slice(0, int(rule["max"]))

## Where on this body the fist lands.
static func spot(z: ZView, o: Vector3, d: Vector3) -> Vector3:
	var flat: float = Vector2(z.pos.x - o.x, z.pos.z - o.z).length()
	var at := Vector3(z.pos.x, z.pos.y + clampf(o.y + d.y * flat - z.pos.y, z.height * 0.4, z.height * 0.88), z.pos.z)
	return at - (at - o).normalized() * z.radius * 0.7

static func wall(ctx, o: Vector3, d: Vector3, most: float) -> float:
	return ctx.grid.ray(o, d, most) if ctx.grid else most
