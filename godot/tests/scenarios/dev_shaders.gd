extends "res://tests/scenarios/enemies_maps.gd"
## Same cast and camera across the six looks. Use --dev --map=classic|big|resort.
const Host := preload("res://ui/dev/dev_host.gd")

func run(_c: Ctx) -> void:
	scenario = "dev_get"
	var map := Args.text("map", "classic")
	check(is_equal_approx(WorldLook.amount(), 0.6), "new default")
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	dev("god")
	dev("round", {"n": 3})
	dev("calm")
	dev("killall")
	ctx.hud.visible = false
	ctx.player.free_cam = true
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	for o: Node in ctx.crowd.get_children():
		if o is CanvasLayer or o is Control:
			o.visible = false
	var host: CanvasLayer = Host.ensure(get_tree())
	from = STAGE[map][0]
	ahead = STAGE[map][1]
	side = Vector3.UP.cross(-ahead)
	ctx.camera.fov = 55.0
	_row(5.5, 1.14, 3)
	_look(1.0)
	await wait(0.6)
	_own[901].state = E.ZS.ATTACK
	await wait(0.19)
	await shot(map + "_power_off")
	dev("power")
	await wait(2.3)
	host.open("Shaders")
	await frames(6)
	check(App.paused, "paused for preview")
	var page: RefCounted = host.window.page()
	var initial: float = ctx.world.env.tonemap_exposure
	page._change(1.25, "exposure")
	check(is_equal_approx(ctx.world.env.tonemap_exposure, initial * 1.25), "exposure slider while paused")
	page._pick("Darker")
	await frames(6)
	await shot(map + "_shaders")
	for preset: String in WorldLook.PRESETS:
		page._pick(preset)
		host.visible = false
		await frames(6)
		check(is_equal_approx(ctx.world.mats.world.get_shader_parameter("dark"), WorldLook.amount()), preset)
		await shot(map + "_" + preset.to_snake_case())
	host.visible = true
	page._pick("Darker")
	host.close()
	await frames(6)
	clear()
	var door: Dictionary = ctx.grid.doors.values()[0]
	var at: Vector3 = door.pos + Vector3.UP * 1.45
	var best := Vector3.ZERO
	for way: Vector3 in [door.dir, -door.dir]:
		for n: int in range(6, 2, -1):
			var here: Vector3 = at + way * n
			if not ctx.grid.blocked(here, 0.33) and here.distance_to(at) > best.length():
				best = way * n
	ctx.camera.look_at_from_position(at + best, at - Vector3.UP * 0.2)
	await wait(0.35)
	App.hold("staging", true)
	await frames(6)
	var spot := at + best * 0.48 + best.normalized().cross(Vector3.UP) * 1.1
	spot.y = ctx.grid.floor_at(spot)
	ctx.world.pickups._want("sample", "maxammo", spot, 20.0, {})
	ctx.world.pickups._live.sample.born -= 1.0
	ctx.world.pickups.tick(0.0)
	await shot(map + "_door_pickup")
	App.hold("staging", false)
