extends Scenario
## The pause of somebody alone, with real keys and without --dev: Esc stops zombies, clock and sounds, Esc again and all goes on from there. Then F2 and F6.
func options() -> Dictionary:
	return {"map": "classic", "seed": 14, "round": 4}

func run(_c: Ctx) -> void:
	await wait(1.0)
	dev("god")
	var fwd := Vector3(-sin(ctx.player.yaw), 0, -cos(ctx.player.yaw))
	for i: int in 4:
		dev("spawn", {"n": 1, "ty": "walker", "pos": ctx.player.pos + fwd * (7.0 + i)})
	await wait(2.6) # up and walking
	check(not Args.dev(), "started like a player's copy, without --dev")
	var hidden: Node = get_tree().root.get_node("DevHost")
	hold("move_forward", true)
	hold("fire", true)
	await wait(0.3)
	tap(KEY_ESCAPE)
	check(await until(func() -> bool: return App.paused, 1.0), "Esc stops the time")
	await wait(0.3)
	hold("fire", false)
	hold("move_forward", false)
	var was: Array = _state()
	await wait(2.5)
	await shot("paused")
	check(_state() == was, "nothing moved in 2.5 s")
	check(ctx.zombies.size() > 0, "%d zombies were there to move" % ctx.zombies.size())
	tap(KEY_ESCAPE)
	check(await until(func() -> bool: return not App.paused, 1.0), "Esc again goes on")
	var mag: int = ctx.weapons.ammo["mag"]
	await wait(0.1)
	var step: float = 0.0
	var before: Dictionary = _spots()
	for i: int in 40:
		await frames(1)
		var now: Dictionary = _spots()
		for id: int in now:
			if before.has(id):
				step = maxf(step, (now[id] as Vector3).distance_to(before[id]))
		before = now
	await wait(0.8)
	check(_spots() != was[0] and step > 0.005, "the zombies walk again")
	check(step < 0.6, "nobody jumps after the pause: %.2f m at most" % step)
	check(ctx.weapons.ammo["mag"] == mag, "the trigger is not stuck")
	print("[scenario] hp %s, buffer %d ms" % [ctx.me.get("hp"), roundi(App.net.snaps.delay * 1000.0)])
	tap(KEY_F2)
	check(await until(func() -> bool: return hidden.is_open, 1.0), "F2 opens the menu")
	await wait(0.4)
	await shot("f2")
	dev("give", {"w": "ak", "tier": 2})
	check(await until(func() -> bool: return str(ctx.me.get("weapons", [])).contains("ak"), 1.5), "and its commands work for the host")
	tap(KEY_F2)
	await wait(0.3)
	tap(KEY_F6)
	check(await until(func() -> bool: return hidden.noting != null, 3.0), "F6 opens the note")
	check(await until(func() -> bool: return App.paused, 1.0), "and stops the time")
	await wait(0.3)
	await shot("f6")
	tap(KEY_ESCAPE)
	check(await until(func() -> bool: return hidden.noting == null and not App.paused, 2.0), "Esc puts it away")

func _spots() -> Dictionary:
	var out: Dictionary = {}
	for z: ZView in ctx.zombies.values():
		out[z.id] = z.pos
	return out

func _state() -> Array:
	return [_spots(), ctx.player.pos, ctx.me.get("hp"), ctx.time]

func tap(code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await frames(2)
