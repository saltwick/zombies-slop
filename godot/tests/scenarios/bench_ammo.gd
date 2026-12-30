extends Scenario
## Tinker Bench: an emptied box gun gets filled up by a real click. (The ground stab of the Sleeve Surprise: blade_sweep.gd.)

func run(_c: Ctx) -> void:
	dev("god")
	dev("power")
	dev("points", {"n": 9000})
	dev("freeze", {"on": true})
	ctx.player.auto = true
	dev("give", {"w": "raygun", "tier": 4})
	await wait(1.5)
	var s: WeaponSlot = ctx.weapons.slots.active()
	s.reserve = 7
	var b: Dictionary = ctx.grid.items_of("bench")[0]
	var stand: Vector3 = b["pos"] + b["facing"] * 1.6
	await tp(stand)
	look_at(b["pos"] + Vector3.UP)
	await wait(0.3)
	dev("break", {"n": 60})
	await until(func() -> bool: return Rules.quiet(ctx.G), 2.0)
	await press("interact", 0.5)
	await until(func() -> bool: return ctx.hud.shop.visible, 2.0)
	await wait(0.4)
	await shot("before")
	var had: int = int(ctx.me["points"])
	var button: Node = ctx.hud.shop.find_child("ammo", true, false)
	check(button is Button and not (button as Button).disabled, "the bench offers ammo")
	if button is Button:
		(button as Button).pressed.emit()
	await wait(0.6)
	check(s.reserve >= s.reserve_max and int(ctx.me["points"]) < had, "%s: %d of %d in reserve, paid %d" % [s.id, s.reserve, s.reserve_max, had - int(ctx.me["points"])])
	await shot("after")
