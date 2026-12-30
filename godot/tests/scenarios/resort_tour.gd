extends "res://tests/scenarios/env_tour.gd"
## Soggy Bottom Resort, room by room and along its best sight lines: tools/run.sh --scenario=resort_tour [--picks=bridge:broken,pool:flooded]
## Without the game: godot --path . res://tests/env_view.tscn -- --view=resort_tour

## name, eye, looks at
const VIEWS: Array[Array] = [
	["01_start", Vector3(41, 1.65, 51), Vector3(41, 2.5, 37)],
	["02_lobby_to_mezzanine", Vector3(49, 1.65, 53), Vector3(29, 4.5, 41)],
	["03_mezzanine_over_two_rooms", Vector3(47, 5.65, 39), Vector3(41, 2.0, 21)],
	["04_hall_from_the_door", Vector3(43, 1.65, 36.5), Vector3(42, 5.0, 14)],
	["05_deep_end_looking_up", Vector3(47, 0.05, 15), Vector3(33, 7.0, 29)],
	["06_duck_bridge", Vector3(31, 5.65, 14), Vector3(55, 4.0, 15)],
	["07_diving_board", Vector3(31, 5.65, 11), Vector3(55, 4.5, 11)],
	["08_skybridge", Vector3(27, 9.65, 30), Vector3(57, 8.5, 30)],
	["09_big_slide", Vector3(45, 0.05, 14), Vector3(34, 3.8, 20)],
	["10_lazy_river", Vector3(5, 1.65, 5), Vector3(19, 1.5, 33)],
	["11_slide_tower", Vector3(16.5, 9.65, 28.5), Vector3(18, 8.8, 20)],
	["12_neon_sign_from_the_tower", Vector3(15, 9.65, 31), Vector3(13, 9.5, 41)],
	["13_arcade", Vector3(5, 1.65, 53), Vector3(24, 1.2, 41)],
	["14_spa", Vector3(23, 5.65, 41), Vector3(5, 4.0, 53)],
	["15_laundry", Vector3(23, -2.35, 53), Vector3(7, -3.0, 41)],
	["16_pump_room", Vector3(55, -2.35, 39), Vector3(31, -3.0, 51)],
	["17_ballroom", Vector3(77, 1.65, 21), Vector3(63, 4.0, 7)],
	["18_balcony_to_the_roof", Vector3(69, 5.65, 5), Vector3(67, 8.5, 27)],
	["19_kitchen", Vector3(59.5, 1.65, 33), Vector3(77, 1.2, 27)],
	["20_buffet", Vector3(77, 1.65, 49), Vector3(61, 4.0, 37)],
	["21_skylight", Vector3(65, 1.65, 51), Vector3(61, 9.0, 47)],
	["22_staff_only", Vector3(77, 5.65, 25), Vector3(61, 4.5, 33)],
	["23_rooftop_bar", Vector3(77, 9.65, 53), Vector3(63, 8.0, 29)],
	["24_roof_over_the_wedding", Vector3(71, 9.65, 25), Vector3(69, 2.0, 9)],
]

func run(_ctx: Ctx) -> void:
	var app: Node = get_node_or_null("/root/App")
	if app and app.get("ui") and app.ui.has_method("hide"):
		app.ui.hide()
	_open("resort", Args.text("picks", "pool:drained,bridge:whole,lift:shut,slide:runs,chandelier:up,cellar:dry,closed:none"))
	await wait(0.4)
	ctx.G["power"] = true
	ctx.emit("g", ctx.G)
	world.lights.set_power(true, true)
	world.mats.set_power(1.0)
	await wait(0.6)
	for v: Array in VIEWS:
		var feet: Vector3 = v[1] - Vector3(0, 1.6, 0)
		check(not ctx.grid.blocked(feet, 0.3), "%s: somebody can stand there" % v[0])
		_cam.look_at_from_position(v[1], v[2])
		ctx.camera.global_transform = _cam.global_transform
		world._enter(ctx.grid.room_at(feet), true)
		await frames(4)
		world.lights.tick(9.0, _cam.global_position)
		world.lights.tick(9.0, _cam.global_position)
		await frames(6)
		await shot(str(v[0]) + Args.text("tag"))
	_hold.queue_free()
