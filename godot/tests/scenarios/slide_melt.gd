extends "res://tests/scenarios/spells_show.gd"
## The Ice Slide in the air while it lies there and while it melts, then the Ice Wall at its end. Pictures: .shots/slide_melt/

func run(c: Ctx) -> void:
	dev("god")
	dev("calm", {"on": true})
	await wait(1.0)
	_find_room()
	at = _fwd(1.0)
	await tp(at, yaw)
	dev("spell", {"id": "frost_shot", "slot": 0, "with": ["slide"]})
	await until(func() -> bool: return ctx.abilities.carries("frost_shot"), 3.0)
	ctx.player.pitch = 0.32
	await _fresh("frost_shot")
	var ride: SpellRide = c.abilities.schools["ice"].get("ride")
	hold("cast", true)
	await wait(1.3)
	await shot("ride")
	await wait(0.4)
	hold("cast", false)
	await wait(0.4)
	var born: float = ride._born[2]
	var mid: Vector3 = ride._pos[maxi(0, ride._next / 2)]
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	ctx.player.free_cam = true
	ctx.hud.visible = false
	camera(mid + side * 6.0 + Vector3(0, 0.3, 0), mid + Vector3(0, -0.3, 0), 75.0)
	for t: float in [3.0, 10.8, 11.3]:
		await until(func() -> bool: return c.abilities.clock - born >= t, 15.0)
		await shot("slide_%.1f" % t)
	await camera(Vector3.INF)
	ctx.player.free_cam = false
	if Args.has("slide"):
		return
	await tp(at, yaw)
	dev("spell", {"id": "ice_wall", "slot": 0, "with": []})
	await until(func() -> bool: return ctx.abilities.carries("ice_wall"), 3.0)
	await _fresh("ice_wall")
	_aim(6.0, 0.0, 0.0)
	_cast("ice_wall")
	await wait(1.6)
	var view: IceWallView = c.abilities.schools["ice"].wall
	await until(func() -> bool: return not view._dying.is_empty(), 14.0)
	for i_: int in 5:
		await wait(0.2)
		await shot("wall_%d" % i_)
	ctx.hud.visible = true
