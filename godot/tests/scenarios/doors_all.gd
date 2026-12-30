extends Scenario
## Every door of a map from every spot around it: does looking at it bring up its prompt, and does the key open it? --map=resort --seed=N
## Walks nowhere (teleports), so it checks the prompt and the server's answer, not the route.

func run(_c: Ctx) -> void:
	dev("god")
	dev("points", {"n": 90000})
	dev("freeze", {"on": true})
	ctx.player.auto = true
	await wait(1.5)
	var spots: int = 0
	var opened: int = 0
	var ids: Array = ctx.grid.doors.keys()
	for id: String in ids:
		var d: Dictionary = ctx.grid.doors[id]
		if ctx.grid.open.has(id):
			print("[doors] %s is open already" % id)
			continue
		if Rules.door_prompt(d, ctx.G, ctx.me).is_empty():
			print("[doors] %s has no price in this layout" % id)
			continue
		var stands: Array[Vector3] = _stands(d)
		var sides: Dictionary = {}
		for p: Vector3 in stands:
			sides[ctx.grid.room_at(p)] = true
			await tp(p)
			look_at(ctx.interact._door_point(d, p) + Vector3.UP * 1.2)
			await wait(0.1)
			spots += 1
			var other: String = str(ctx.interact.target.get("id", ""))
			if other != id and not (ctx.interact.target.get("type") == "door" and ctx.grid.doors.has(other)): # two doors in one corner: the nearer one is right
				check(false, "%s (%s) from %s at %s: prompt is %s" % [id, d.get("label"), ctx.grid.room_at(p), p, ctx.interact.target.get("prompt", {}).get("key", "none") + " " + str(ctx.interact.target.get("id", ""))])
		if stands.is_empty():
			check(false, "%s: nowhere to stand" % id)
			continue
		if sides.size() < 2:
			print("[doors] %s: only from %s" % [id, sides.keys()])
		await wait(0.15)
		await press("interact")
		var ok: bool = await until(func() -> bool: return ctx.grid.open.has(id), 1.5)
		if ok:
			opened += 1
		else:
			check(false, "%s (%s): the key does nothing from %s, target %s, me %s" % [id, d.get("label"), stands[-1], ctx.interact.target, ctx.me.get("points")])
	check(opened > 0, "%s: %d of %d doors opened, %d spots looked at" % [ctx.G["map"], opened, ids.size(), spots])

func _stands(d: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var half: Vector3 = d["size"] * 0.5
	for x: int in range(int((d["pos"].x - half.x) / 2.0) - 2, int((d["pos"].x + half.x) / 2.0) + 3):
		for z: int in range(int((d["pos"].z - half.z) / 2.0) - 2, int((d["pos"].z + half.z) / 2.0) + 3):
			var n: int = ctx.grid.node_at(Vector3(x * 2.0 + 1.0, d["pos"].y + 0.5, z * 2.0 + 1.0))
			if n < 0:
				continue
			var p: Vector3 = ctx.grid.node_center(n)
			var near: Vector3 = ctx.interact._door_point(d, p)
			var gap: float = Vector2(near.x - p.x, near.z - p.z).length()
			if gap > 0.4 and gap < 2.1 and absf(p.y - d["pos"].y) < 1.9 and not ctx.grid.blocked(p, 0.4):
				out.append(p)
	return out
